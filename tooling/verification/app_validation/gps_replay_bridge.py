#!/usr/bin/env python3
"""Convert actual GPS replay/worker JSON to AV-07 v2 inputs. No scoring."""
import argparse
import json
import math
from pathlib import Path


def _number(value, name):
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or value < 0:
        raise ValueError(f"Invalid {name}: {value!r}")
    return float(value)


def _index(report):
    sessions = report['sessions']
    if not isinstance(sessions, list) or not sessions:
        raise ValueError('Empty or invalid sessions')
    result = {}
    for row in sessions:
        key = row['session']
        if not isinstance(key, str) or not key or key in result:
            raise ValueError(f'Invalid or duplicate session: {key!r}')
        result[key] = row
    return result


def rows_from_replay(raw, worker=None):
    activity = raw['activity']
    if activity not in ('walking', 'cycling'):
        raise ValueError(f'Unsupported activity: {activity}')
    sessions = _index(raw)
    worker_sessions = {}
    if worker is not None:
        for field in ('activity', 'reference_roles', 'skipped_sessions'):
            if raw[field] != worker[field]:
                raise ValueError(f'Worker mismatch: {field}')
        worker_sessions = _index(worker)
        if set(worker_sessions) != set(sessions):
            raise ValueError('Worker session membership mismatch')
    records = []
    for key, row in sessions.items():
        ref = _number(row['reference_distance_m'], 'reference distance')
        saved = _number(row['local_saved_distance_m'], 'finalizer distance')
        record = {'route_id': key, 'reference_distance_m': ref,
                  'aetron_recorded_distance_m': saved}
        # The existing raw runner does not expose independently measured
        # duration or observed pedestrian contribution. Leave these absent.
        if worker is not None:
            w = worker_sessions[key]
            if (_number(w['reference_distance_m'], 'worker reference') != ref or
                    _number(w['local_saved_distance_m'], 'worker local saved') != saved or
                    _number(w['distance_m']['local_saved'], 'worker distance local') != saved):
                raise ValueError(f'Worker distance custody mismatch: {key}')
            record['worker_distance_m'] = _number(w['distance_m']['worker_final'], 'worker final distance')
        records.append(record)
    return records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('raw', type=Path)
    parser.add_argument('--worker', type=Path)
    parser.add_argument('--protocol-id', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    raw = json.loads(args.raw.read_text(encoding='utf-8'))
    worker = json.loads(args.worker.read_text(encoding='utf-8')) if args.worker else None
    from offline_replay_adapter import adapt_tu_wien_gnss_replay
    suite = adapt_tu_wien_gnss_replay(rows_from_replay(raw, worker),
                                    activity_mode=raw['activity'], protocol_id=args.protocol_id)
    suite['replay_metadata'] = {
        'reference_roles': raw['reference_roles'],
        'skipped_sessions': raw['skipped_sessions'],
        'source': 'gps_saved_distance_replay_test / WorkoutSessionFinalizer',
        'scope': 'EXPOSED partial-input; no Isar readback or physical acquisition',
        'scoring_executed': False,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(suite, indent=2, allow_nan=False) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
