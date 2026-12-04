"""Freeze and normalize Cycling TU Wien and Running OxIOD source members."""

import argparse
from collections import Counter
import csv
from decimal import Decimal
import hashlib
import json
import math
from pathlib import Path
import sys
from zipfile import ZipFile

from dataset import PRE, POST, sha256, stream_audit

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'benchmark'))
from historical_core_replay import distance, window  # noqa: E402
from prepare_tu_wien_bike_reference import reference_rows  # noqa: E402

CYCLE_MD5 = '5436ed4db6b21d10347bd4c10158ea9e'
OXIOD = 'Oxford Inertial Odometry Dataset'
PHASE = 'GNSSPhaseMeasuredRTK'
CODE = 'GNSSCodeMeasuredRTK'


def optional(value):
    try:
        n = float(value)
        return n if math.isfinite(n) else None
    except ValueError:
        return None


def vector(row):
    values = [optional(value) for value in row]
    return values if all(value is not None for value in values) else None


def phone_log(archive, member):
    samples = {'gps': [], 'Accel': [], 'UncalAccel': [], 'Gyro': [], 'UncalGyro': [],
               'Mag': [], 'UncalMag': [], 'Pressure': []}
    kinds = Counter()
    with archive.open(member) as stream:
        for line in stream:
            key = line.split(b',', 1)[0]
            if key.startswith(b'#'):
                continue
            key = key.decode().strip()
            kinds[key] += 1
            if key != 'Fix' and key not in samples:
                continue
            row = line.decode().strip().split(',')
            if key == 'Fix':
                if row[1] != 'FLP':
                    continue
                lat, lon = vector(row[2:4]) or (None, None)
                acc = optional(row[6])
                if lat is None or lon is None or not -90 <= lat <= 90 or not -180 <= lon <= 180 or not acc or acc < 0:
                    continue
                stamp = int(row[8]) * 1000
                samples['gps'].append([stamp, 'gps', lat, lon, acc, optional(row[5]), optional(row[7]),
                                       optional(row[4]), optional(row[9]), optional(row[10]), optional(row[12])])
            else:
                stamp = int(row[1]) * 1000
                if key == 'Pressure':
                    if (value := optional(row[3])) is not None:
                        samples[key].append([stamp, 'pressure', value])
                    continue
                val = vector(row[3:6])
                if val is None:
                    continue
                bias = vector(row[6:9]) if key.startswith('Uncal') else None
                if bias:
                    val = [x - b for x, b in zip(val, bias)]
                if key.endswith('Mag'):
                    samples[key].append([stamp, 'mag', val])
                else:
                    samples[key].append([stamp, 'imu', val if key.endswith('Accel') else None,
                                         None, val if key.endswith('Gyro') else None])
    selected = {key: samples[key] or samples['Uncal' + key] for key in ('Accel', 'Gyro', 'Mag')}
    return samples['gps'], [*selected['Accel'], *selected['Gyro'], *selected['Mag'], *samples['Pressure']], dict(kinds)


def gps_second(t):
    return (t + 500_000) // 1_000_000 * 1000


def phone_index(fixes):
    nearest = {}
    for row in fixes:
        second = gps_second(row[0])
        if second not in nearest or abs(row[0] - second * 1000) < abs(nearest[second][0] - second * 1000):
            nearest[second] = row
    return nearest


def member_hash(archive, member):
    with archive.open(member) as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def cycling(archive_path, catalog_path):
    digest = sha256(archive_path)
    with archive_path.open('rb') as stream:
        is_full = hashlib.file_digest(stream, 'md5').hexdigest() == CYCLE_MD5
    catalog = json.loads(catalog_path.read_text()) if catalog_path else None
    if not is_full and catalog is None:
        raise ValueError('Use full TU Wien zip or the official ZIP directory receipt with its extracted members')
    with ZipFile(archive_path) as archive:
        members = sorted(k for k in (catalog if catalog is not None else archive.namelist())
                         if k.startswith('dataset_bike/') and ('/gnss_log_' in k and k.endswith('.txt') or k.endswith('/RTK_points.txt')))
        if len(members) != 14:
            raise ValueError('Unexpected roster of 10 phones and 4 RTK logs')
        if catalog is not None:
            for k in members:
                info = archive.getinfo(k)
                if (info.CRC, info.file_size) != (catalog[k][1], catalog[k][3]):
                    raise ValueError(f'Member CRC or size mismatch: {k}')
        tracks, raw_audit, inputs, refs = [], [], [], {}
        for member in (k for k in members if not k.endswith('/RTK_points.txt')):
            _, route, device, _ = member.split('/')
            rtk = f'dataset_bike/{route}/RTK_points.txt'
            truth = {t: [lat, lon, role] for t, lat, lon, role in reference_rows(archive.read(rtk))}
            logs, sensors, counts = phone_log(archive, member)
            fixes = sorted(logs, key=lambda r: r[0])
            index = phone_index(fixes)
            clock_audit = stream_audit([r[0] - fixes[0][0] for r in logs], fixes[-1][0] - fixes[0][0], 6_000_000)
            row = {'route': route, 'device': device, 'phone_sha256': member_hash(archive, member),
                   'reference_sha256': member_hash(archive, rtk), 'record_type_counts': counts,
                   'fix_clock_audit': clock_audit, 'reference_roles': dict(Counter(p[2] for p in truth.values())),
                   'prior_exposure': 'B04.4 and historical PRE/POST GNSS replays'}
            raw_audit.append(row)
            for tier, roles in (('phase', {PHASE}), ('phase_code', {PHASE, CODE})):
                eligible = {t: r[:2] for t, r in truth.items() if r[2] in roles}
                times = window(eligible, index)
                track = {'track': f'{tier}/{route}/{device}', 'tier': tier, 'route': route, 'device': device,
                         'cohort': 'scored' if len(times) >= 61 else 'excluded', 'longest_ref_epochs': len(times)}
                tracks.append(track)
                if len(times) < 61:
                    continue
                a = times[0] * 1000
                b = times[-1] * 1000
                origin = index[times[0]][0]
                last = index[times[-1]][0]
                observed = [fix for fix in fixes if origin <= fix[0] <= last]
                if not observed:
                    raise ValueError(f'No fixes in {track["track"]}')
                pairing = {t: index[t][0] - origin for t in times if t in index}
                track['ref_duration_s'] = (b - a) / 1e6
                track['duration_s'] = (last - origin) / 1e6
                track['endpoint_skew_ms'] = [(origin - a) / 1000, (last - b) / 1000]
                track['ref_role_counts'] = dict(Counter(truth[t][2] for t in times))
                track['reference_m'] = sum(distance(eligible[x], eligible[y]) for x, y in zip(times, times[1:]))
                track['gps_epochs'] = len(pairing)
                track['input_fixes'] = len(observed)
                events = [*observed, *(e for e in sensors if origin <= e[0] <= last)]
                events.sort(key=lambda r: r[0])
                track['input_channels'] = dict(Counter(e[1] for e in events))
                inputs.append({'id': track['track'], 'activity': 'Cycling', 'end_us': last - origin,
                               'events': [[e[0] - origin, *e[1:]] for e in events]})
                refs[track['track']] = {'ref': {t: eligible[t] for t in times}, 'pairs': pairing,
                                        'raw': {t: index[t][2:6] for t in pairing},
                                        'fix_seconds': [[r[0] - origin, gps_second(r[0])] for r in observed]}
    return {'dataset': '10.48436/0g1we-dm372 v1', 'archive_sha256': digest,
            'publisher_full_md5': CYCLE_MD5, 'verified_full_md5': is_full,
            'verified_members': len(members), 'recordings': raw_audit, 'tracks': tracks}, inputs, refs


def running(source, catalog_path):
    archive_root = source / OXIOD / 'running' / 'data1'
    catalog = json.loads(catalog_path.read_text()) if catalog_path else None
    tracks, inputs = [], []
    for number in range(1, 8):
        files = {f'{kind}_{stream}': archive_root / kind / f'{stream}{number}.csv'
                 for kind in ('raw', 'syn') for stream in ('imu', 'vi')}
        hashes = {name: sha256(path) for name, path in files.items()}
        if catalog is not None:
            from zlib import crc32
            for path in files.values():
                if (crc32(path.read_bytes()), path.stat().st_size) != tuple(
                        catalog[path.relative_to(source).as_posix()][k] for k in (1, 3)):
                    raise ValueError(f'OxIOD ZIP directory mismatch: {path.name}')
        clock = []; events = []
        with files['raw_imu'].open(newline='') as stream:
            for row in csv.reader(stream):
                timestamp = int(Decimal(row[0]) * 1_000_000)
                values = vector(row[1:])
                clock.append(timestamp)
                if values is None or len(values) != 15:
                    raise ValueError(f'Invalid OxIOD sensor row in sequence {number}')
                linear = [v * 9.80665 for v in values[9:12]]
                accel = [a + g * 9.80665 for a, g in zip(linear, values[6:9])]
                events.extend(([timestamp, 'imu', accel, linear, values[3:6]],
                               [timestamp, 'mag', values[12:15]]))
        origin = min(clock)
        end = max(clock) - origin
        events.sort(key=lambda row: row[0])
        with files['syn_vi'].open(newline='') as file:
            vicon = [vector(r[2:4]) for r in csv.reader(file)]
        if any(point is None for point in vicon):
            raise ValueError(f'Invalid Vicon row in sequence {number}')
        with files['syn_imu'].open(newline='') as file:
            sync_time_values = Counter(row[0] for row in csv.reader(file))
        with files['raw_vi'].open(newline='') as file:
            raw_reference_count = sum(1 for _ in file)
        name = f'OxIOD/running/data1/{number}'
        tracks.append({'track': name, 'cohort': 'imu_only_runtime', 'device': 'OxIOD running phone',
                       'reference_m': None, 'vicon_synchronized_xy_path_m_context': sum(math.dist(a,b) for a,b in zip(vicon,vicon[1:])),
                       'raw_imu_timing': stream_audit([t - origin for t in clock], end, 50_000),
                       'synchronized_imu_rows': sum(sync_time_values.values()),
                       'distinct_synchronized_imu_timestamps': len(sync_time_values),
                       'vicon_synchronized_rows': len(vicon), 'raw_vicon_rows': raw_reference_count,
                       'native_steps': False, 'phone_gnss': False, 'source_sha256': hashes})
        inputs.append({'id': name, 'activity': 'Running', 'end_us': end,
                       'events': [[e[0] - origin, *e[1:]] for e in events]})
    return {'dataset': 'OxIOD 2.0 Running', 'verified_member_crcs': catalog is not None,
            'tracks': tracks}, inputs, {}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode', choices=('cycling', 'running'))
    p.add_argument('source', type=Path)
    p.add_argument('manifest', type=Path)
    p.add_argument('--catalog', type=Path)
    p.add_argument('--replay-dir', type=Path)
    args = p.parse_args()
    reader = cycling if args.mode == 'cycling' else running
    audit, inputs, refs = reader(args.source, args.catalog)
    audit.update(pre=PRE, post=POST)
    if args.replay_dir:
        frozen = json.loads(args.manifest.read_text())
        # A full publisher ZIP and the exact checked subset contain the same
        # relevant bytes. Their container digests are expected to differ.
        if args.mode == 'cycling':
            for key in ('archive_sha256', 'verified_full_md5'):
                audit.pop(key)
                frozen.pop(key)
        if audit != frozen:
            raise ValueError('Inputs differ from the frozen cohort')
        args.replay_dir.mkdir(parents=True, exist_ok=True)
        with (args.replay_dir / 'input.jsonl').open('w') as stream:
            for row in inputs:
                stream.write(json.dumps(row, separators=(',', ':'), allow_nan=False) + '\n')
        (args.replay_dir / 'references.json').write_text(json.dumps(refs, allow_nan=False))
    else:
        args.manifest.write_text(json.dumps(audit, indent=2, allow_nan=False) + '\n')


if __name__ == '__main__':
    main()
