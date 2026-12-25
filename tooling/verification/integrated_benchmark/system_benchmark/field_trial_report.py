"""Summarize private app exports without treating observer input as validated truth.

Usage: python3 field_trial_report.py /private/field-*.json --output /private/report.json
Only one export per workout per run. Re-export after synchronization if needed.
"""
import argparse
from collections import defaultdict
from datetime import datetime
import json
import math
from pathlib import Path
import statistics


def time_of(value):
    return datetime.fromisoformat(value.replace('Z', '+00:00'))


def number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value) and value >= 0


def transition_results(markers, observations, finish):
    """First matching observation before the next physical marker; no invented latency."""
    result = []
    if not markers:
        return result
    # Repeated marks of the same environment do not create transitions.
    changes = [markers[0]]
    for row in markers[1:]:
        if row['environment'] != changes[-1]['environment']:
            changes.append(row)
    for i, marker in enumerate(changes[1:], 1):
        t = time_of(marker['timestamp'])
        end = time_of(changes[i+1]['timestamp']) if i+1 < len(changes) else finish
        target = marker['environment']
        earlier = [(at, env) for at, env in observations if at < t]
        current = [(at, env) for at, env in observations if t <= at < end]
        base = {'from': changes[i-1]['environment'], 'to': target,
                'marked_at': marker['timestamp'], 'latency_s': None}
        if end <= t:
            status = 'invalid_clock_or_window'
        elif earlier and earlier[-1][1] == target:
            # Already matching before the reference tap: exact transition delay unknown.
            status = 'already_target_before_marker'
        else:
            match = next((at for at, env in current if env == target), None)
            if match is not None:
                status = 'matched'
                base['latency_s'] = (match-t).total_seconds()
                base['detected_at'] = match.isoformat()
            else:
                status = 'not_detected' if observations else 'no_observations'
        result.append(dict(base, status=status))
    return result


def error(measured, reference):
    if not number(measured) or not number(reference):
        return None
    signed = measured-reference
    return {'measured': measured, 'reference': reference, 'signed_error': signed,
            'absolute_error': abs(signed),
            'absolute_percentage_error': abs(signed)/reference*100 if reference else None}


def summarize(data):
    trial = data['trial']
    uid = data['workout_id']
    if data.get('schema_version') != 1 or trial.get('workout_id') != uid or trial.get('owner_id') != data['owner_id']:
        raise ValueError('Invalid export identity or schema')
    journal = data['journal']
    if not journal or journal[0] != trial:
        raise ValueError('Trial header mismatch')
    original = data.get('original_client') or {}
    client = original.get('client_research_result_json') or {}
    if original and (original.get('workout_id') != uid or original.get('user_id') != data['owner_id']):
        raise ValueError('Original client identity mismatch')
    local = data['local_workout']
    if local.get('workout_id') != uid or local.get('owner_id') != data['owner_id']:
        raise ValueError('Local workout identity mismatch')
    marker_rows = [r for r in journal if r['type'] == 'ground_truth']
    states = [r for r in journal if r['type'] == 'state']
    canonical = [(time_of(r['timestamp']), r['environment']) for r in states if r['status'] == 'active']
    # Older IOD snapshots are capture times, not decision times. Exclude from latency.
    iod = [(time_of(r['prediction_at']), r['prediction']['state'])
           for r in data['iod_samples'] if r.get('prediction_at')]
    finish = time_of(local['ended_at'])
    clock_ordered = all(a <= b for seq in (canonical, iod) for (a, _), (b, _) in zip(seq, seq[1:]))
    times = [time_of(r['timestamp']) for r in journal if 'timestamp' in r]
    clock_ordered = clock_ordered and all(a <= b for a, b in zip(times, times[1:]))
    simulated = trial.get('simulated_test_build') is True or any(r.get('is_mocked') is True for r in data['raw_gps'])
    issues = list(data.get('evidence_issues', []))
    if journal[-1]['type'] != 'finalized':
        issues.append('no_finalized_marker')
    if not clock_ordered:
        issues.append('wall_clock_reversal')
    if not client:
        issues.append('no_original_client_result')
    measured = client.get('distance_km')
    measured = measured * 1000 if number(measured) else None
    ref_steps = data.get('reference_steps_after')
    if ref_steps is None:
        ref_steps = trial.get('reference_steps')
    # Numeric errors describe the recorded claim even when coverage is incomplete.
    # Keep such trials, flag them, and do not mix with complete-evidence aggregates.
    availability = (client.get('coverage') or {}).get('metric_availability', {})
    if not trial.get('trial_id') or not number(trial.get('reference_m')):
        issues.append('reference_or_trial_missing')
    record_transitions = transition_results(marker_rows, canonical, finish) if clock_ordered else []
    iod_transitions = transition_results(marker_rows, iod, finish) if clock_ordered and data.get('iod_status') != 'not_applicable_cycling' else []
    return {
        'workout_id': uid, 'trial_id': trial.get('trial_id'),
        'scenario': trial.get('scenario'), 'activity': trial.get('activity_type'),
        'platform': trial.get('platform'), 'source_revision': trial.get('source_revision'),
        'simulated': simulated, 'issues': sorted(set(issues)),
        'distance': error(measured, trial.get('reference_m')),
        'steps': error(client.get('steps'), ref_steps),
        'metric_availability': availability,
        'canonical_transitions': record_transitions, 'iod_transitions': iod_transitions,
        'source_events': [{'timestamp': r['timestamp'], 'status': r['status'], 'source': r['source']}
                          for i, r in enumerate(states) if i == 0 or r['source'] != states[i-1]['source']],
        'raw_gps_count': len(data['raw_gps']), 'raw_step_count': len(data['raw_steps']),
        'remote_status': data.get('remote_status'),
        'eligibility_status': (data.get('remote_workout') or {}).get('achievement_eligibility_status'),
    }


def aggregate(rows, metric):
    errors = [r[metric] for r in rows if r[metric] is not None]
    pct = [r['absolute_percentage_error'] for r in errors if r['absolute_percentage_error'] is not None]
    return {'n': len(errors), 'mape_n': len(pct),
            'mae': statistics.mean(r['absolute_error'] for r in errors) if errors else None,
            'rmse': math.sqrt(statistics.mean(r['signed_error']**2 for r in errors)) if errors else None,
            'mean_signed_error': statistics.mean(r['signed_error'] for r in errors) if errors else None,
            'mape_percent': statistics.mean(pct) if pct else None}


def build_report(datasets):
    rows = [summarize(data) for data in datasets]
    if len({r['workout_id'] for r in rows}) != len(rows):
        raise ValueError('Duplicate workout exports: select one export per workout')
    groups = defaultdict(list)
    for row in rows:
        # No physical accuracy claim: simulator and incomplete evidence stay separate.
        scope = 'simulated' if row['simulated'] else ('incomplete' if row['issues'] else 'observer_reported')
        groups[(scope, row['platform'], row['activity'], row['scenario'], row['source_revision'])].append(row)
    return {'scope': 'Descriptive field diagnostics; independently verify reference and provenance before scientific acceptance.',
            'trials': rows,
            'groups': [
                {'scope': k[0], 'platform': k[1], 'activity': k[2], 'scenario': k[3],
                 'source_revision': k[4], 'trials': len(v),
                 'distance': aggregate(v, 'distance'), 'steps': aggregate(v, 'steps')}
                for k, v in groups.items()
            ]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('exports', nargs='+', type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    report = build_report([json.loads(p.read_text()) for p in args.exports])
    with args.output.open('x', encoding='utf-8') as out:
        json.dump(report, out, indent=2, allow_nan=False)
        out.write('\n')
    print(f'Summarized {len(report["trials"])} trials; keep the output private.')


if __name__ == '__main__':
    main()
