import json
import tempfile
import unittest
from pathlib import Path

from tooling.field_sync.bridge import (
    GPS_COLUMNS, STEP_COLUMNS, Owner, SnapshotSide, SupabaseSide, _equivalent, _jwt_role,
    _raw_plan, plan_transfer,
)


SOURCE_UID = '9fdcab62-e956-4d35-a2c3-304028a3ac99'
TARGET_UID = 'c85d175d-7afd-4ebd-b9cf-921b4e352c4a'
WORKOUT_ID = '3ea5c4e8-f2c5-4d23-b10b-bd2f7029fd99'


class FakeSide:
    def __init__(self, user_id, workouts, gps=None, steps=None, email='verified@example.test', host='source.test'):
        self.url = 'https://' + host
        self.host = host
        self._owner = Owner(user_id, email)
        self._tables = {
            'workout_sessions': workouts,
            'raw_gps_points': gps or [],
            'raw_step_intervals': steps or [],
        }
        self.writes = []

    def owner(self):
        return self._owner

    def rows(self, table, columns, filters):
        if table == 'workout_sessions':
            return [dict(r) for r in self._tables[table] if r.get('user_id') == filters['user_id'][3:]]
        return [dict(r) for r in self._tables[table] if r.get('workout_id') == filters['workout_id'][3:]]

    def insert(self, table, rows):
        self.writes.append((table, rows))
        self._tables[table].extend(rows)


def workout(owner=SOURCE_UID):
    return {
        'id': WORKOUT_ID, 'user_id': owner,
        'activity_type': 'walking', 'mode': 'outdoor',
        'started_at': '2026-12-12T08:00:00Z',
        'ended_at': '2026-12-12T08:02:00Z',
        'duration_sec': 120, 'moving_time_sec': 90,
        'distance_km': 0.065, 'steps': 101,
        'avg_speed_kmh': 1.95, 'calories_kcal': 1,
        'created_at': '2026-12-12T08:02:01Z',
        'lap_splits': [], 'filtered_route_json': [],
        'client_research_result_json': {'version': 1, 'session_id': WORKOUT_ID},
        'processing_status': 'client_finished_pending_processing',
        'metrics_version': 1,
    }


def gps_sample():
    return {
        'workout_id': WORKOUT_ID,
        'timestamp': '2026-12-12T08:00:01Z',
        'latitude': 10.7, 'longitude': 106.6,
        **{key: None for key in GPS_COLUMNS if key not in ('workout_id', 'timestamp', 'latitude', 'longitude')},
    }


class FieldBridgeTests(unittest.TestCase):
    def test_source_to_target_copy_rewrites_owner_not_measurements(self):
        source = FakeSide(SOURCE_UID, [workout()], gps=[gps_sample()])
        dest = FakeSide(TARGET_UID, [], host='target.test')
        report, operations = plan_transfer(source, dest, max_sessions=10)
        self.assertEqual(report['new_workouts'], 1)
        self.assertEqual(report['raw_gps_points'], 1)
        self.assertEqual(dest.writes, [])  # A preview cannot mutate either DB.
        self.assertEqual(operations[0][1][0]['user_id'], TARGET_UID)
        self.assertEqual(operations[0][1][0]['id'], WORKOUT_ID)
        self.assertEqual(operations[0][1][0]['steps'], 101)
        for table, items in operations:
            dest.insert(table, items)
        result, _ = plan_transfer(source, dest, max_sessions=10)
        self.assertEqual(result['new_workouts'], 0)
        self.assertEqual(result['raw_gps_points'], 0)

    def test_different_verified_email_is_blocked(self):
        source = FakeSide(SOURCE_UID, [workout()])
        dest = FakeSide(TARGET_UID, [], host='target.test', email='someone-else@example.test')
        with self.assertRaisesRegex(ValueError, 'Verified account emails differ'):
            plan_transfer(source, dest, max_sessions=10)

    def test_existing_workout_must_match_original_measurements(self):
        source = FakeSide(SOURCE_UID, [workout()])
        existing = workout(TARGET_UID)
        existing['distance_km'] = 0.3
        existing['client_research_result_json']['distance_km'] = 0.3
        dest = FakeSide(TARGET_UID, [existing], host='target.test')
        with self.assertRaisesRegex(ValueError, 'different measurements'):
            plan_transfer(source, dest, max_sessions=10)

    def test_server_processed_metrics_can_differ_if_original_claim_is_identical(self):
        source = FakeSide(SOURCE_UID, [workout()])
        existing = workout(TARGET_UID)
        existing['distance_km'] = 0.3
        dest = FakeSide(TARGET_UID, [existing], host='target.test')
        result, _ = plan_transfer(source, dest, max_sessions=10)
        self.assertEqual(result['new_workouts'], 0)
        self.assertEqual(result['existing_identical_workouts'], 1)

    def test_existing_raw_sample_conflict_is_blocked(self):
        source = FakeSide(SOURCE_UID, [workout()], gps=[gps_sample()])
        existing = gps_sample()
        existing['accuracy'] = 700
        dest = FakeSide(TARGET_UID, [workout(TARGET_UID)], gps=[existing], host='target.test')
        with self.assertRaisesRegex(ValueError, 'Existing raw sample conflicts'):
            plan_transfer(source, dest, max_sessions=10)

    def test_pending_or_active_workout_is_not_promoted(self):
        source_workout = workout()
        source_workout['processing_status'] = 'client_recording'
        source = FakeSide(SOURCE_UID, [source_workout])
        dest = FakeSide(TARGET_UID, [], host='target.test')
        with self.assertRaisesRegex(ValueError, 'non-final'):
            plan_transfer(source, dest, max_sessions=10)

    def test_session_cap_blocks_unbounded_sync(self):
        source = FakeSide(SOURCE_UID, [workout()])
        dest = FakeSide(TARGET_UID, [], host='target.test')
        with self.assertRaisesRegex(ValueError, 'session limit'):
            plan_transfer(source, dest, max_sessions=0)

    def test_duplicate_raw_identity_is_blocked(self):
        with self.assertRaisesRegex(ValueError, 'duplicate source raw identity'):
            _raw_plan([gps_sample(), gps_sample()], [], GPS_COLUMNS, ('workout_id', 'timestamp', 'latitude', 'longitude'))

    def test_invalid_role_rejected(self):
        with self.assertRaises(ValueError):
            _jwt_role('not-a-jwt')
        with self.assertRaises(ValueError):
            SupabaseSide('https://example.supabase.co', 'anon-key', 'invalid')

    def test_timestamp_serialization_does_not_create_false_collision(self):
        self.assertTrue(_equivalent(
            {'timestamp': '2026-12-12T08:00:00.000Z'},
            {'timestamp': '2026-12-12T15:00:00+07:00'},
            ('timestamp',),
        ))

    def test_gps_identity_matches_equivalent_utc_instants(self):
        source = gps_sample()
        existing = {**source, 'timestamp': '2026-12-12T15:00:01+07:00'}
        self.assertEqual(_raw_plan(
            [source], [existing], GPS_COLUMNS,
            ('workout_id', 'timestamp', 'latitude', 'longitude'),
        ), [])
        self.assertEqual(source['timestamp'], '2026-12-12T08:00:01Z')

    def test_step_identity_matches_equivalent_utc_instants(self):
        source = {
            'workout_id': WORKOUT_ID,
            'interval_start': '2026-12-12T08:00:00.123456Z',
            'interval_end': '2026-12-12T08:00:02.123456Z',
            'steps_count': 3, 'device_source': 'ios',
        }
        existing = {
            **source, 'interval_start': '2026-12-12T08:00:00.123456+00:00',
            'interval_end': '2026-12-12T15:00:02.123456+07:00',
        }
        self.assertEqual(_raw_plan(
            [source], [existing], STEP_COLUMNS,
            ('workout_id', 'interval_start', 'interval_end'),
        ), [])

    def test_equivalent_raw_time_still_rejects_payload_conflict(self):
        source = gps_sample()
        existing = {
            **source, 'timestamp': '2026-12-12T08:00:01+00:00',
            'accuracy': 700,
        }
        with self.assertRaisesRegex(ValueError, 'Existing raw sample conflicts'):
            _raw_plan([source], [existing], GPS_COLUMNS,
                      ('workout_id', 'timestamp', 'latitude', 'longitude'))

    def test_equivalent_raw_time_rejects_duplicate_source(self):
        source = gps_sample()
        alias = {**source, 'timestamp': '2026-12-12T08:00:01.000+00:00'}
        with self.assertRaisesRegex(ValueError, 'duplicate source raw identity'):
            _raw_plan([source, alias], [], GPS_COLUMNS,
                      ('workout_id', 'timestamp', 'latitude', 'longitude'))

    def test_local_snapshot_owner_and_claims_are_checked(self):
        raw = {
            'format': 'aetron_field_owner_snapshot_v1',
            'source_user_id': SOURCE_UID,
            'workouts': [{
                'session': workout(),
                'raw_gps_points': [gps_sample()],
                'raw_step_intervals': [],
            }],
        }
        with tempfile.TemporaryDirectory() as directory:
            file = Path(directory) / 'snapshot.json'
            file.write_text(json.dumps(raw))
            snapshot = SnapshotSide(str(file))
            target = FakeSide(TARGET_UID, [], host='target.test')
            counts, _ = plan_transfer(snapshot, target, max_sessions=5)
            self.assertEqual(counts['new_workouts'], 1)
            raw['workouts'][0]['raw_gps_points'][0]['workout_id'] = SOURCE_UID
            file.write_text(json.dumps(raw))
            with self.assertRaisesRegex(ValueError, 'different workout'):
                SnapshotSide(str(file))


if __name__ == '__main__':
    unittest.main()
