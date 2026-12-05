"""Compare isolated Group A source rules on the pinned Round 1 development inputs."""

import argparse
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
from importlib.metadata import version
import json
from math import acos, ceil, degrees, dist, hypot, sqrt
from pathlib import Path
import platform
import runpy
from statistics import mean
import subprocess

import pandas as pd
from pyproj import Transformer
from shapely import Point

from dataset import sha256
from factorial_score import reconstructed
from global_score import distance


RESEARCH = Path(__file__).resolve().parents[3] / 'docs/research'
AUTHOR_PIN = '722cfd27b9ca3c24f95c3f0ec123465270042473'
SECOND = 1_000_000
CYCLE_LIMIT_KMH = 50
LISSNER_LIMIT_MPS = 25
STOP_LIMIT_MPS = 2 / 3.6
STOP_DURATION_US = 12 * SECOND
SOURCE_DISRUPTION_US = 30 * SECOND


def records(path):
    with path.open() as data:
        yield from map(json.loads, data)


def speed_gate(times, points):
    kept = [0]
    for index in range(1, len(times)):
        last = kept[-1]
        if dist(points[last], points[index]) * (3600 * SECOND / 1000) <= CYCLE_LIMIT_KMH * (times[index] - times[last]):
            kept.append(index)
    return kept


def reported_speed(value):
    return value if value is not None and value >= 0 else None


def lissner(value):
    speed = reported_speed(value)
    return None if speed is None else speed > LISSNER_LIMIT_MPS


def stop_stream(times, speeds):
    """Emit the stop predicate at confirmation, with no retroactive label edits."""
    start = previous = None
    result = []
    for time, value in zip(times, speeds, strict=True):
        speed = reported_speed(value)
        if previous is not None and time - previous > SOURCE_DISRUPTION_US:
            start = None
        if speed is None or speed > STOP_LIMIT_MPS:
            start = None
        elif start is None:
            start = time
        result.append(None if speed is None else start is not None and time - start > STOP_DURATION_US)
        previous = time
    return result


def interval_oracle(times, speeds):
    result = []
    for index, (time, speed) in enumerate(zip(times, speeds, strict=True)):
        if speed is None or speed < 0:
            result.append(None)
            continue
        start = index
        while start >= 0 and speeds[start] is not None and 0 <= speeds[start] <= STOP_LIMIT_MPS:
            if time - times[start] > STOP_DURATION_US:
                break
            if start == 0 or times[start] - times[start - 1] > SOURCE_DISRUPTION_US:
                start = -1
                break
            start -= 1
        result.append(start >= 0 and speeds[start] is not None
                      and 0 <= speeds[start] <= STOP_LIMIT_MPS and time - times[start] > STOP_DURATION_US)
    return result


def source_rules(path):
    pin = subprocess.check_output(['git', '-C', str(path), 'rev-parse', 'HEAD'], text=True).strip()
    dirty = subprocess.check_output(['git', '-C', str(path), 'status', '--porcelain'], text=True).strip()
    if pin != AUTHOR_PIN or dirty:
        raise ValueError('CycleTrajectory author checkout differs from the registered pin')
    gate = runpy.run_path(str(path / 'filteration_rules.py'))['filter_by_speed_threshold']
    notebook = json.loads((path / '1_timestamp.ipynb').read_text())
    cell, = [c for c in notebook['cells'] if 'def resample_gpx(' in ''.join(c['source'])]
    # The isolated cell wraps pandas output as a GeoDataFrame. Distance uses
    # the returned latitude and longitude arrays, so only the container varies.
    scope = {'Point': Point, 'gpd': type('GeoFrameAdapter', (), {
        'GeoDataFrame': staticmethod(lambda data, **_: pd.DataFrame(data)),
    })}
    exec(''.join(cell['source']), scope)
    return gate, scope['resample_gpx']


def author_keep(gate, times, points):
    frame = pd.DataFrame({'time': pd.to_datetime(times, unit='us'),
                          'geometry': [Point(*point) for point in points]})
    return list(gate(frame, CYCLE_LIMIT_KMH).index)


def verify_vectors(gate, resample):
    # 125 m in 9 seconds is exactly 50 km/h. The next fixture point
    # overshoots, and the final fix must use the previous retained anchor.
    t = [0, 9 * SECOND, 10 * SECOND, 11 * SECOND]
    points = [(0, 0), (125, 0), (200, 0), (145, 0)]
    assert author_keep(gate, t, points) == speed_gate(t, points) == [0, 1, 3]
    assert [lissner(value) for value in [None, -1, 0, 25, 26]] == [None, None, False, False, True]
    t = [i * SECOND for i in range(15)]
    speeds = [STOP_LIMIT_MPS] * 14 + [1]
    expected = [False] * 13 + [True, False]
    assert stop_stream(t, speeds) == interval_oracle(t, speeds) == expected
    assert stop_stream(t, speeds[:6] + [None] + speeds[7:]) == [False] * 6 + [None] + [False] * 8
    assert stop_stream([0, 12 * SECOND], [0, 0]) == [False, False]
    assert stop_stream([0, 20 * SECOND], [0, 0]) == [False, True]
    assert stop_stream([0, 31 * SECOND], [0, 0]) == [False, False]
    frame = pd.DataFrame({'time': pd.to_datetime([0, 2], unit='s'),
                          'lat': [1, 2], 'lon': [3, 4], 'ele': [0, 0], 'trajectory_id': 0})
    assert list(resample(frame).lat) == [1, 2, 2]
    # Two worlds share the same 180-degree positional reversal. In one it is
    # a true U-turn, in the other the third position is corrupted. The source
    # speed gate accepts both; a perpendicular turn passes at the same speed.
    for third in [(0, 0), (0, 8), (8, 8)]:
        assert speed_gate([0, SECOND, 2 * SECOND], [(0, 0), (8, 0), third]) == [0, 1, 2]
    # A clean 15 m/s continuation is eligible in Round 1's Cycling contract.
    assert speed_gate([0, SECOND, 2 * SECOND], [(0, 0), (15, 0), (30, 0)]) == [0]
    return {'cycle_gate_boundary_and_reanchor': 'PASS', 'lissner_boundary_and_missing': 'PASS',
            'biljecki_confirmation_resume_missing_disruption': 'PASS',
            'author_nearest_copies_future_fix_on_tie': 'PASS',
            'speed_gate_cannot_separate_real_turn_from_position_error': 'PASS',
            'cycle_gate_rejects_supported_15_mps_fix': 'PASS'}


def describe(values):
    if not values:
        return {'n': 0}
    return {'n': len(values), 'mae': mean(map(abs, values)), 'rmse': sqrt(mean(v * v for v in values)),
            'p95_abs': sorted(map(abs, values))[ceil(.95 * len(values)) - 1], 'max_abs': max(map(abs, values)),
            'signed_bias': mean(values)}


def position_turns(times, reference, projection):
    """Reference-angle diagnostic using Round 1's 120-degree reversal boundary."""
    positions = {int(t): projection.transform(lon, lat) for t, (lat, lon) in reference.items()}
    for a, b, c in zip(times, times[1:], times[2:]):
        if a not in positions or b not in positions or c not in positions:
            continue
        ax, ay = positions[a]
        bx, by = positions[b]
        cx, cy = positions[c]
        u, v = (bx - ax, by - ay), (cx - bx, cy - by)
        denominator = hypot(*u) * hypot(*v)
        if denominator:
            cosine = (u[0] * v[0] + u[1] * v[1]) / denominator
            yield c, degrees(acos(max(-1, min(1, cosine)))), min(hypot(*u), hypot(*v))


def sparse_stats(fixes, ref, runtime, resample, metrics, counts):
    masks = sorted(int(t) for t in ref.get('masked_rtk', {}))
    if not masks:
        return
    refs = {int(time): point for time, point in (ref['rtk'] | ref['masked_rtk']).items()}
    times = sorted(fixes)
    stops = [0] + [i for i in range(1, len(times)) if times[i] - times[i - 1] > 60 * SECOND] + [len(times)]
    if len(stops) != 2:
        raise ValueError('A registered masked trace now crosses a >60 s source split')
    frame = pd.DataFrame({'time': pd.to_datetime(times, unit='us'), 'lat': [fixes[t][0] for t in times],
                          'lon': [fixes[t][1] for t in times], 'ele': 0, 'trajectory_id': 0})
    grid = resample(frame)
    grid_points = {t.value // 1000: (lat, lon) for t, lat, lon in zip(grid.time, grid.lat, grid.lon)}
    # RTK reference epochs inherit the paired handset timestamp, which is
    # irregular. Use the last source grid tick at or before that epoch.
    brackets = set()
    for t in masks:
        left = bisect_left(times, t) - 1
        right = bisect_right(times, t)
        counts['withheld'] += 1
        if left < 0 or right == len(times):
            continue
        brackets.add((times[left], times[right]))
        tick = (t // SECOND) * SECOND
        counts['bracketed_withheld'] += 1
        if tick not in grid_points:
            continue
        after = bisect_left(times, tick)
        # pandas chooses the later observation on an exact nearest tie.
        nearest = min(times[max(0, after - 1):after + 1], key=lambda stamp: (abs(stamp - tick), -stamp))
        assert grid_points[tick] == fixes[nearest]
        counts['grid_origin_future_of_tick'] += nearest > tick
        counts['grid_origin_future_of_withheld_epoch'] += nearest > t
        metrics['grid_error_m'].append(distance(grid_points[tick], refs[t]))
        metrics['causal_last_fix_error_m'].append(distance(fixes[times[left]], refs[t]))
        if (point := reconstructed(runtime.get('timed_reconstruction', []), t)) is not None:
            metrics['round1_s2_error_m'].append(distance(point, refs[t]))
            metrics['grid_error_on_s2_support_m'].append(distance(grid_points[tick], refs[t]))

    for left, right in sorted(brackets):
        metrics['bracket_duration_s'].append((right - left) / SECOND)
        if left not in refs or right not in refs:
            continue
        truth = [refs[t] for t in sorted(refs) if left <= t <= right]
        path = sum(distance(a, b) for a, b in zip(truth, truth[1:]))
        interior = [p for t, p in grid_points.items() if left < t < right]
        points = [fixes[left], *interior, fixes[right]]
        chord = distance(fixes[left], fixes[right])
        augmented = sum(distance(a, b) for a, b in zip(points, points[1:]))
        assert abs(chord - augmented) < 1e-9, 'Source fills must copy endpoints inside each registered mask'
        metrics['author_nearest_path_signed_error_m'].append(augmented - path)
        if right - left > 5 * SECOND:
            metrics['no_credit_signed_error_if_blackout_m'].append(-path)
        counts['brackets_with_reference_endpoints'] += 1


def score(root, full, author):
    gate, resample = source_rules(author)
    vectors = verify_vectors(gate, resample)
    old = json.loads((RESEARCH / 'group_a_r1_component_comparison_20261205.json').read_text())
    final = json.loads((RESEARCH / 'benchmark_1a_group_a_round1_20261205.json').read_text())
    candidate = old['candidate_receipt']
    baseline = final['candidate']['receipt']
    checks = [(root, 'post-receipt.json', candidate), (full, 'post-receipt.json', baseline)]
    for path, filename, receipt in checks:
        if (json.loads((path / filename).read_text()) != receipt or
                sha256(path / 'post-results.jsonl') != receipt['host_result_sha256']):
            raise ValueError('Archived replay differs from published Round 1 evidence')
    refs = json.loads((full / 'reference.json').read_text())
    frozen = json.loads((RESEARCH / 'benchmark_1a_coordinated_final_20261205.json').read_text())['manifest']
    if (sha256(root / 'sensor-input.jsonl') != candidate['input_sha256'] or
            sha256(full / 'reference.json') != frozen['reference_sha256']):
        raise ValueError('Input or reference hash differs from the published receipt')
    cohorts = {'TuWienBike', 'TuWienWalk', 'Hervanta'}
    selected = {key for key, ref in refs.items() if ref['dataset'] in cohorts}
    runtime = {r['id']: r for r in records(full / 'post-results.jsonl') if r['id'] in selected}
    traces = {r['id']: r for r in records(root / 'post-results.jsonl') if r['id'] in selected}
    if len(selected) != 41 or runtime.keys() != selected or traces.keys() != selected:
        raise ValueError('Unexpected frozen component membership')

    counts = defaultdict(Counter)
    metrics = defaultdict(lambda: defaultdict(list))
    sparse = defaultdict(lambda: defaultdict(list))
    sparse_counts = defaultdict(Counter)
    cases = []
    vienna = Transformer.from_crs(4326, 32633, always_xy=True)
    hervanta = Transformer.from_crs(4326, 32635, always_xy=True)
    for row in records(root / 'sensor-input.jsonl'):
        key = row['id']
        if key not in selected:
            continue
        ref = refs[key]
        tier = ref['dataset'] + (':' + ref['tier'] if 'tier' in ref else '')
        c, m = counts[tier], metrics[tier]
        trace, base = traces[key], runtime[key]
        assert trace['client'] == base['client'] and trace['epochs'] == base['epochs']
        observations = [e for e in row['events'] if e[1] == 'gps']
        times = [e[0] for e in observations]
        assert times == sorted(set(times))
        fixes = {e[0]: tuple(e[2:4]) for e in observations}
        speeds = [e[5] for e in observations]
        projection = hervanta if ref.get('stationary') else vienna
        points = [projection.transform(lon, lat) for lat, lon in fixes.values()]
        retained = speed_gate(times, points)
        assert retained == author_keep(gate, times, points)
        kept = {times[i] for i in retained}
        states = stop_stream(times, speeds)
        assert states == interval_oracle(times, speeds)
        stops = dict(zip(times, states, strict=True))
        previous = None
        for t, status in stops.items():
            if status is True and previous is not True:
                c['biljecki_confirmations'] += 1
                if ref.get('stationary'):
                    m['first_static_confirmation_s'].append((t - times[0]) / SECOND)
                    break
            previous = status
        decisions = {d['capture_us']: d for d in trace['group_a_ledger'] if d['event'] == 'decision'}
        admitted = {t for t, d in decisions.items() if d['type'] != 'skip'}
        edges = {e['capture_us']: e for e in trace['group_a_ledger'] if e['event'] == 'edge'}
        headings = {t for t, d in decisions.items() if d['reason'] == 'headingSpike'}
        recovery = {t for t, d in decisions.items() if d['gap_s'] > 5}
        raw_returns = {b for a, b in zip(times, times[1:]) if b - a > 5 * SECOND}
        reference_turns = {t: shorter_leg for t, angle, shorter_leg in
                           position_turns(times, ref.get('rtk', {}), projection) if angle > 120}
        m['reference_high_angle_shorter_leg_m'].extend(reference_turns.values())
        retained_points = [fixes[t] for t in times if t in kept]
        gate_path = sum(distance(a, b) for a, b in zip(retained_points, retained_points[1:]))
        c.update(sessions=1, gps_observations=len(times), round1_raw_isar_fixes=base['client']['gps_raw_count'],
                 cycle_retained=len(kept), round1_route_admitted=len(admitted),
                 both_admitted=len(kept & admitted), heading_rejections=len(headings),
                 heading_rejections_kept_by_cycle_gate=len(headings & kept),
                 high_angle_reference_triples=len(reference_turns),
                 high_angle_reference_end_kept_by_cycle_gate=len(reference_turns.keys() & kept),
                 high_angle_reference_end_admitted_round1=len(reference_turns.keys() & admitted),
                 high_angle_reference_end_round1_heading_rejects=len(reference_turns.keys() & headings),
                 raw_returns_gt_5s=len(raw_returns), raw_returns_kept_by_cycle_gate=len(raw_returns & kept),
                 pending_blackout_decisions=len(recovery),
                 round1_gap_acceptances=sum(decisions[t]['type'] != 'skip' for t in recovery),
                 cycle_gate_keeps_during_pending_blackout=len(recovery & kept),
                 valid_reported_speed=sum(lissner(speed) is not None for speed in speeds),
                 lissner_removals=sum(lissner(speed) is True for speed in speeds),
                 positive_speed_accuracy=sum(len(e) > 8 and e[8] is not None and e[8] > 0 for e in observations),
                 biljecki_unknown=states.count(None), biljecki_stop=states.count(True),
                 round1_stationary_cue=sum(e['interim_stationary'] for e in edges.values()),
                 round1_zero_freeze=sum(e['zero_freeze'] for e in edges.values()))
        total = ref['distance_m']
        cases.append({'id': key, 'cohort': tier, 'reference_m': total, 'round1_terminal_m': base['client']['distance_m'],
                      'cycle_gate_only_path_m': gate_path, 'cycle_gate_kept': len(kept),
                      'round1_admitted': len(admitted), 'offered': len(times)})
        if total > 0:
            for name, path in [('round1_terminal', base['client']['distance_m']), ('cycle_gate_only_path', gate_path)]:
                m[name + '_signed_error_m'].append(path - total)
                m[name + '_signed_error_pct'].append(100 * (path - total) / total)
        for t, edge in edges.items():
            if (state := stops.get(t)) is not None:
                c['common_stop_cue_epochs'] += 1
                c['common_cue_disagreements'] += state != edge['interim_stationary']
        if ref.get('stationary'):
            m['round1_false_distance_m'].append(base['client']['distance_m'])
            m['gate_only_static_path_m'].append(gate_path)
        held = {e[0]: e[1:3] for e in base['epochs'] if e[1] is not None and e[2] is not None}
        gate_times = sorted(kept)
        for stamp, truth in ref.get('rtk', {}).items():
            t = int(stamp)
            c['reference_epochs'] += 1
            if t not in fixes:
                continue
            raw_error = distance(fixes[t], truth)
            m['raw_matched_m'].append(raw_error)
            if t in kept:
                m['cycle_gate_retained_m'].append(raw_error)
            else:
                m['cycle_gate_rejected_m'].append(raw_error)
            if t in admitted:
                m['round1_admitted_raw_m'].append(raw_error)
            if t in headings:
                m['round1_heading_rejected_raw_m'].append(raw_error)
                if t in kept:
                    m['round1_heading_rejected_gate_retained_raw_m'].append(raw_error)
            if t in held:
                m['round1_held_common_m'].append(distance(held[t], truth))
                m['cycle_gate_held_common_m'].append(distance(fixes[gate_times[bisect_right(gate_times, t) - 1]], truth))
        sparse_stats(fixes, ref, base, resample, sparse[tier], sparse_counts[tier])

    assert sum(c['sessions'] for c in counts.values()) == len(selected)
    return {'runtime_control': baseline['runtime_sha'], 'round1_variant_host_sha256': candidate['host_result_sha256'],
            'round1_runtime_host_sha256': baseline['host_result_sha256'], 'input_sha256': candidate['input_sha256'],
            'reference_sha256': frozen['reference_sha256'], 'author_pin': AUTHOR_PIN,
            'python': platform.python_version(),
            'dependencies': {k: version(k) for k in ('numpy', 'pandas', 'pyproj', 'shapely')},
            'vectors': vectors, 'scope': 'Stand-alone source limbs and archived Round 1 comparisons. No runtime replacement.',
            'groups': {k: {'counts': dict(c), 'metrics': {n: describe(v) for n, v in metrics[k].items()}}
                       for k, c in counts.items()},
            'per_session_distance_and_retention': cases,
            'masked_resampling': {k: {'counts': dict(c), 'metrics': {n: describe(v) for n, v in sparse[k].items()}}
                                  for k, c in sparse_counts.items() if c},
            'integrated_runs': 0, 'benchmark_1b': 'SEALED', 'benchmark_2': 'NOT TESTED'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ('round1_trace', 'round1_full', 'cycletrajectory_checkout', 'receipt'):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    result = score(args.round1_trace, args.round1_full, args.cycletrajectory_checkout)
    args.receipt.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + '\n')


if __name__ == '__main__':
    main()
