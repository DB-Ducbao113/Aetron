"""Score Cycling RTK on shared epochs and report Running IMU-only runtime coverage."""

import argparse
import csv
import json
import math
from pathlib import Path
import statistics

from multisport import distance
from score import load_arm, measurements, reconciliation
from dataset import sha256

ARMS = ('pre', 'post')


def epoch_error(reference, pre, post):
    truth = {int(t): p for t, p in reference['ref'].items()}
    pairs = {int(t): key for t, key in reference['pairs'].items()}
    raw = {int(t): p for t, p in reference['raw'].items()}
    estimates = {arm: {r[0]: r[1:] for r in values.get('epochs', [])} for arm, values in zip(ARMS, (pre, post))}
    pos = {arm: {t for t, key in pairs.items() if key in values and values[key][0] is not None}
           for arm, values in estimates.items()}
    speed = {arm: {t for t in pos[arm] if t - 1000 in truth and values[pairs[t]][2] is not None}
             for arm, values in estimates.items()}
    common_position = set.intersection(*pos.values())
    common_speed = set.intersection(*speed.values())
    raw_speed_support = {t for t in common_speed if raw[t][3] is not None and raw[t][3] >= 0}
    scores = {}
    for arm, values in estimates.items():
        scores[arm] = {
            'position_epochs': len(pos[arm]), 'speed_epochs': len(speed[arm]),
            'position_squared': [distance(values[pairs[t]][:2], truth[t]) ** 2 for t in sorted(common_position)],
            'speed_absolute': [abs(values[pairs[t]][2] - distance(truth[t-1000], truth[t])) for t in sorted(common_speed)],
            'speed_absolute_on_raw_support': [abs(values[pairs[t]][2] - distance(truth[t-1000], truth[t]))
                                              for t in sorted(raw_speed_support)],
        }
    scores['raw'] = {
        'position_squared': [distance(raw[t][:2], truth[t]) ** 2 for t in sorted(common_position)],
        'speed_absolute_on_raw_support': [abs(raw[t][3] - distance(truth[t-1000], truth[t]))
                                          for t in sorted(raw_speed_support)],
    }
    gaps = []
    fixes = reference['fix_seconds']
    for (left, a), (right, b) in zip(fixes, fixes[1:]):
        if right - left < 6_000_000 or a == b or not all(t in truth for t in range(a, b + 1, 1000)):
            continue
        if any(left not in estimates[arm] or right not in estimates[arm] or
               estimates[arm][left][3] is None or estimates[arm][right][3] is None for arm in ARMS):
            continue
        length = sum(distance(truth[t - 1000], truth[t]) for t in range(a+1000, b+1, 1000))
        gaps.append({'duration_s': (right - left) / 1e6, 'reference_m': length,
                     **{arm: estimates[arm][right][3] - estimates[arm][left][3] for arm in ARMS}})
    return scores, gaps


def reduce_accuracy(scores):
    stats = {}
    for name, values in scores.items():
        row = {}
        for metric, items in values.items():
            if not isinstance(items, list):
                row[metric] = items
            elif metric == 'position_squared':
                row['position_paired_epochs'] = len(items)
                row['position_rmse_m'] = math.sqrt(statistics.mean(items)) if items else None
            else:
                suffix = '_on_raw_support' if metric.endswith('_on_raw_support') else ''
                row[f'speed_paired_epochs{suffix}'] = len(items)
                row[f'speed_mae_mps{suffix}'] = statistics.mean(items) if items else None
        stats[name] = row
    return stats


def aggregate_epoch(rows):
    combined = {}
    for row in rows:
        for method, values in row.items():
            output = combined.setdefault(method, {})
            for name, value in values.items():
                if isinstance(value, list):
                    output.setdefault(name, []).extend(value)
                else:
                    output[name] = output.get(name, 0) + value
    return reduce_accuracy(combined)


def pair_distance(rows, boundary):
    paired = [row for row in rows if all(row[arm].get(boundary, {}).get('distance_m') is not None for arm in ARMS)]
    return {arm: measurements([(r['track']['reference_m'], r[arm][boundary]['distance_m']) for r in paired])
            for arm in ARMS}


def describe(rows):
    return {
        'sessions': len(rows),
        'client_coverage': {arm: sum('client' in row[arm] for row in rows) for arm in ARMS},
        'isar_readback': {arm: sum(row[arm].get('client', {}).get('storage') == 'isar_readback' for row in rows)
                          for arm in ARMS},
        'worker_coverage': {arm: sum('worker' in row[arm] for row in rows) for arm in ARMS},
        'client_worker': {arm: reconciliation(rows, arm) for arm in ARMS},
    }


def gap_metrics(gaps):
    return {arm: {'n': len(gaps), 'mae_m': statistics.mean(abs(gap[arm] - gap['reference_m']) for gap in gaps)
                  if gaps else None} for arm in ARMS}


def cycling_scores(rows, references):
    aggregates, local = {}, {}
    for row in rows:
        key = row['track']['track']
        ref = references[key]
        points = list(ref['ref'].values())
        if len(points) != row['track']['longest_ref_epochs'] or not math.isclose(
                sum(distance(a, b) for a, b in zip(points, points[1:])), row['track']['reference_m'], abs_tol=1e-8):
            raise ValueError(f'Reference length or membership mismatch: {key}')
        score, gaps = epoch_error(ref, row['pre'], row['post'])
        local[key] = (score, gaps)
    for tier in ('phase', 'phase_code'):
        selected = [r for r in rows if r['track']['tier'] == tier]
        epoch_rows, gap_rows = zip(*(local[r['track']['track']] for r in selected))
        aggregates[tier] = {**describe(selected), 'routes': len({r['track']['route'] for r in selected}),
                            'reference_epochs': sum(r['track']['longest_ref_epochs'] for r in selected),
                            'client_distance': pair_distance(selected, 'client'),
                            'worker_distance': pair_distance(selected, 'worker'),
                            'epochs': aggregate_epoch(epoch_rows), 'gps_loss_live_distance': gap_metrics(sum(gap_rows, []))}
    return aggregates, local


def running_scores(rows):
    for row in rows:
        for arm in ARMS:
            if row[arm].get('client', {}).get('steps', 0) != 0 or row[arm].get('worker', {}).get('steps', 0) != 0:
                raise ValueError('Unexpected metric step count on an IMU-only run')
    return {**describe(rows), 'empirical_accuracy': None,
            'post_xu_observations': sum((row['post'].get('client', {}).get('xu_observations') or 0) for row in rows),
            'post_xu_intervals': sum(row['post'].get('client', {}).get('step_raw_count', 0) for row in rows)}


def csv_rows(rows, local):
    for row in rows:
        t = row['track']; key = t['track']
        record = {k: t.get(k) for k in ('track', 'tier', 'device', 'reference_m', 'vicon_synchronized_xy_path_m_context')}
        stats, gaps = local.get(key, ({}, []))
        reduced = reduce_accuracy(stats)
        for arm in ARMS:
            result = row[arm]
            record[f'{arm}_failure'] = result.get('failure') or result.get('worker_failure')
            for boundary, keys in {
                'client': ('storage', 'distance_m', 'duration_s', 'moving_s', 'steps', 'calories_kcal',
                           'avg_speed_kmh', 'gps_raw_count', 'step_raw_count', 'xu_observations'),
                'worker': ('distance_m', 'duration_s', 'moving_s', 'steps', 'calories_kcal', 'difference_m'),
            }.items():
                value = result.get(boundary, {})
                for k in keys:
                    record[f'{arm}_{boundary}_{k}'] = value.get(k)
            audit = result.get('worker', {}).get('reconciliation')
            record[f'{arm}_reconciliation'] = audit.get('reason') if audit else None
            record[f'{arm}_auto_pause_entries'] = result.get('auto_pause_entries')
            record[f'{arm}_position_rmse_m'] = reduced.get(arm, {}).get('position_rmse_m')
            record[f'{arm}_speed_mae_mps'] = reduced.get(arm, {}).get('speed_mae_mps')
            record[f'{arm}_gps_loss_mae_m'] = gap_metrics(gaps)[arm]['mae_m']
            record[f'{arm}_position_paired_epochs'] = reduced.get(arm, {}).get('position_paired_epochs')
            record[f'{arm}_speed_paired_epochs'] = reduced.get(arm, {}).get('speed_paired_epochs')
        record['gps_loss_pairs'] = len(gaps)
        yield {k: value if value is not None else '—' for k, value in record.items()}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode', choices=('running', 'cycling'))
    p.add_argument('manifest', type=Path)
    p.add_argument('results', type=Path)
    p.add_argument('summary', type=Path)
    p.add_argument('sessions', type=Path)
    args = p.parse_args()
    manifest = json.loads(args.manifest.read_text())
    tracks = [row for row in manifest['tracks'] if row['cohort'] != 'excluded']
    roster = [row['track'] for row in tracks]
    pre, pre_receipt = load_arm(args.results, 'pre', roster)
    post, post_receipt = load_arm(args.results, 'post', roster)
    if pre_receipt['input_sha256'] != post_receipt['input_sha256']:
        raise ValueError('Mismatched runtime input')
    rows = [{'track': t, 'pre': a, 'post': b} for t, a, b in zip(tracks, pre, post)]
    if args.mode == 'cycling':
        reference_path = args.results / 'references.json'
        reference = json.loads(reference_path.read_text())
        if set(reference) != set(roster):
            raise ValueError('Reference roster does not match the frozen cohort')
        aggregate, local = cycling_scores(rows, reference)
        reference_hash = sha256(reference_path)
    else:
        aggregate, local = running_scores(rows), {}
        reference_hash = None
    receipt = {'protocol': 'RUN-CYCLE-PAIR-v1', 'mode': args.mode, 'manifest_sha256': sha256(args.manifest),
               'reference_file_sha256': reference_hash, 'pre': pre_receipt, 'post': post_receipt, 'results': aggregate}
    args.summary.write_text(json.dumps(receipt, indent=2, allow_nan=False) + '\n')
    records = list(csv_rows(rows, local))
    with args.sessions.open('w', newline='') as file:
        writer = csv.DictWriter(file, fieldnames=list(records[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(records)


if __name__ == '__main__':
    main()
