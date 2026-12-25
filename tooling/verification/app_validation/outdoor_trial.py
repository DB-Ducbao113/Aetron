#!/usr/bin/env python3
"""Prepare private, single-workout outdoor GPS data; no filter or database writes."""
import argparse
import csv
from datetime import datetime
import hashlib
import io
import json
import math
import os
from pathlib import Path
import uuid

ACTIVITIES = ('walking', 'running', 'cycling')
SPLITS = ('development', 'final', 'diagnostic')
FIELDS = ('workout_id', 'activity_type', 'mode', 'started_at', 'ended_at',
          'point_id', 'captured_at', 'latitude', 'longitude', 'altitude',
          'speed', 'accuracy', 'heading', 'device_source', 'ingested_at',
          'received_at', 'heading_accuracy', 'has_future_at_receipt',
          'has_future_recovery_at_receipt')
OPTIONAL_FIELDS = ('speed_accuracy', 'altitude_accuracy', 'is_mocked')


def replay_input(raw, manifest):
    """Keep nullable exported values; the replay reports unrepresentable rows."""
    mapping = {'timestamp': 'captured_at', **{f: f for f in (
        'received_at', 'latitude', 'longitude', 'altitude', 'speed', 'accuracy',
        'heading', 'heading_accuracy', 'speed_accuracy', 'altitude_accuracy',
        'is_mocked', 'device_source')}}
    return {
        'id': manifest['workout_id'], 'activity_type': manifest['recorded_activity'],
        'actual_activity': manifest['actual_activity'],
        'reference_distance_m': manifest['reference_distance_m'],
        'scope': 'operator-supplied trial; reference and actual activity require independent verification',
        'raw_points': [{key: row.get(column) or None for key, column in mapping.items()}
                       for row in csv.DictReader(io.StringIO(raw.decode('utf-8-sig'), newline=''))],
    }


def export_sql(workout_id, owner_id):
    # UUID parsing prevents injection and enforces explicit owner/workout scope.
    workout_id, owner_id = str(uuid.UUID(workout_id)), str(uuid.UUID(owner_id))
    return f"""SELECT w.id AS workout_id, w.activity_type, w.mode, w.started_at,
       w.ended_at, p.id AS point_id, p.timestamp AS captured_at,
       p.latitude, p.longitude, p.altitude, p.speed, p.accuracy, p.heading,
       p.device_source, p.ingested_at,
       to_jsonb(p)->>'received_at' AS received_at,
       to_jsonb(p)->>'heading_accuracy' AS heading_accuracy,
       p.has_future_at_receipt, p.has_future_recovery_at_receipt,
       to_jsonb(p)->>'speed_accuracy' AS speed_accuracy,
       to_jsonb(p)->>'altitude_accuracy' AS altitude_accuracy,
       to_jsonb(p)->>'is_mocked' AS is_mocked
FROM public.workout_sessions w
JOIN public.raw_gps_points_for_audit p ON p.workout_id = w.id
WHERE w.id = '{workout_id}'::uuid AND w.user_id = '{owner_id}'::uuid
ORDER BY p.timestamp, p.id;"""


def stamp(value):
    result = datetime.fromisoformat(value.replace('Z', '+00:00'))
    if result.tzinfo is None or result.utcoffset() is None:
        raise ValueError('Timestamp must include timezone')
    return result


def optional_number(value):
    try:
        n = float(value)
        return n if math.isfinite(n) else None
    except (TypeError, ValueError):
        return None


def prepare(raw, workout_id, actual_activity, split, reference_m=None):
    workout_id = str(uuid.UUID(workout_id))
    if split not in SPLITS or actual_activity not in (*ACTIVITIES, 'motorcycle', 'unknown'):
        raise ValueError('Unsupported activity or split')
    if reference_m is not None and (not math.isfinite(reference_m) or reference_m <= 0):
        raise ValueError('Reference distance must be finite and positive')
    reader = csv.DictReader(io.StringIO(raw.decode('utf-8-sig'), newline=''))
    if reader.fieldnames is None or len(set(reader.fieldnames)) != len(reader.fieldnames) or not set(FIELDS) <= set(reader.fieldnames):
        raise ValueError('CSV does not match the export query')
    rows = list(reader)
    if not rows:
        raise ValueError('No raw GPS rows; verify owner/workout and upload completion')
    if any(None in r or any(r[f] is None for f in FIELDS) for r in rows):
        raise ValueError('Malformed CSV row')
    header = tuple(rows[0][f] for f in ('workout_id', 'activity_type', 'mode', 'started_at', 'ended_at'))
    if str(uuid.UUID(header[0])) != workout_id or any(tuple(r[f] for f in ('workout_id', 'activity_type', 'mode', 'started_at', 'ended_at')) != header for r in rows):
        raise ValueError('Expected exactly one matching workout')
    activity = header[1].lower()
    if activity not in ACTIVITIES:
        raise ValueError('Unsupported recorded activity')
    started = stamp(header[3])
    ended = stamp(header[4]) if header[4] else None
    if ended is not None and ended < started:
        raise ValueError('Workout end precedes start')
    if split != 'diagnostic' and (actual_activity != activity or header[2].lower() != 'outdoor' or ended is None or reference_m is None):
        raise ValueError('Development/final requires completed outdoor workout, matching actual activity and wheel distance')
    keys = [(stamp(r['captured_at']), int(r['point_id'])) for r in rows]
    if keys != sorted(keys) or len({k[1] for k in keys}) != len(keys):
        raise ValueError('Rows must be ordered by capture timestamp and unique point ID')
    times = [k[0] for k in keys]
    if split != 'diagnostic' and len(set(times)) < 2:
        raise ValueError('At least two distinct capture timestamps required')
    gaps = [(b-a).total_seconds() for a,b in zip(times,times[1:])]
    missing = {f: sum(optional_number(r[f]) is None for r in rows) for f in ('speed', 'accuracy', 'heading', 'heading_accuracy')}
    missing.update({f: sum(optional_number(r.get(f)) is None for r in rows)
                    for f in ('speed_accuracy', 'altitude_accuracy')})
    missing['is_mocked'] = sum(r.get('is_mocked', '').lower() not in ('true', 'false', 't', 'f') for r in rows)
    missing['received_at'] = sum(not r['received_at'] for r in rows)
    for r in rows:
        if r['received_at']:
            stamp(r['received_at'])
    invalid_coordinates = sum(not (-90 <= (optional_number(r['latitude']) if optional_number(r['latitude']) is not None else math.inf) <= 90 and -180 <= (optional_number(r['longitude']) if optional_number(r['longitude']) is not None else math.inf) <= 180) for r in rows)
    return {
        'schema_version': 2, 'workout_id': workout_id, 'recorded_activity': activity,
        'actual_activity': actual_activity, 'mode': header[2], 'split': split,
        'activity_group': f'Outdoor {activity.title()}' if actual_activity == activity and header[2].lower() == 'outdoor' else None,
        'reference_distance_m': reference_m, 'reference_method': 'operator_declared_measuring_wheel' if reference_m is not None else None,
        'started_at': header[3], 'ended_at': header[4] or None,
        'raw_sha256': hashlib.sha256(raw).hexdigest(), 'gps_rows': len(rows),
        'distinct_capture_times': len(set(times)), 'equal_timestamp_edges': sum(d == 0 for d in gaps),
        'gaps_over_5s': sum(d > 5 for d in gaps), 'outside_workout_rows': sum(t < started or (ended is not None and t > ended) for t in times),
        'invalid_coordinate_rows': invalid_coordinates, 'missing_fields': missing,
        'receipt_time_complete': missing['received_at'] == 0,
        'mock_location_rows': sum(r.get('is_mocked', '').lower() in ('true', 't') for r in rows),
        'capture_order': 'timestamp_then_point_id_not_delivery_order',
        'notes': 'Raw bytes preserved; no filtering, no inferred receipt time, no accuracy claim. Operator must verify route/reference and split custody.'
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sql = sub.add_parser('sql', help='Print a read-only owner-scoped SELECT')
    sql.add_argument('--workout-id', required=True)
    sql.add_argument('--owner-id', required=True)
    build = sub.add_parser('prepare', help='Validate and package exported CSV privately')
    build.add_argument('--csv', type=Path, required=True)
    build.add_argument('--workout-id', required=True)
    build.add_argument('--actual-activity', choices=(*ACTIVITIES, 'motorcycle', 'unknown'), required=True)
    build.add_argument('--split', choices=SPLITS, required=True)
    build.add_argument('--reference-m', type=float)
    build.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.command == 'sql':
            print(export_sql(args.workout_id, args.owner_id))
            return
        raw = args.csv.read_bytes()
        manifest = prepare(raw, args.workout_id, args.actual_activity, args.split, args.reference_m)
        # Refuse existing destinations; keep raw GPS private and outside tracked files.
        args.output.mkdir(mode=0o700, parents=True, exist_ok=False)
        for name, content in (('raw.csv', raw),
                              ('manifest.json', (json.dumps(manifest, indent=2, allow_nan=False) + '\n').encode('utf-8')),
                              ('replay.json', (json.dumps(replay_input(raw, manifest), allow_nan=False) + '\n').encode('utf-8'))):
            with os.fdopen(os.open(args.output / name, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), 'wb') as out:
                out.write(content)
        print(f"Prepared {manifest['gps_rows']} raw GPS rows; missing fields: {manifest['missing_fields']}")
    except (ValueError, OSError) as exc:
        parser.exit(2, f'Error: {exc}\n')


if __name__ == '__main__':
    main()
