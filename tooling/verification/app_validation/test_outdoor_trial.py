import csv
import io
import unittest

from outdoor_trial import FIELDS, OPTIONAL_FIELDS, export_sql, prepare, replay_input

ID = '00000000-0000-4000-8000-000000000001'
OWNER = '00000000-0000-4000-8000-000000000002'


def fixture(**updates):
    base = dict.fromkeys(FIELDS, '')
    base.update(workout_id=ID, activity_type='cycling', mode='outdoor',
                started_at='2026-12-07T00:00:00Z', ended_at='2026-12-07T00:01:00Z',
                latitude='10.0', longitude='106.0', speed='3', accuracy='5', heading='90',
                has_future_at_receipt='false', has_future_recovery_at_receipt='false')
    out = io.StringIO(newline='')
    writer = csv.DictWriter(out, (*FIELDS, *(f for f in OPTIONAL_FIELDS if f in updates)))
    writer.writeheader()
    for i, seconds in enumerate((0, 1, 1, 9), start=1):
        writer.writerow(dict(base, point_id=str(i), captured_at=f'2026-12-07T00:00:{seconds:02d}Z', **updates))
    return out.getvalue().encode()


class OutdoorTrialTests(unittest.TestCase):
    def test_preserves_ties_gaps_and_missing_receipt(self):
        raw = fixture()
        m = prepare(raw, ID, 'cycling', 'development', 100)
        self.assertEqual(m['gps_rows'], 4)
        self.assertEqual(m['equal_timestamp_edges'], 1)
        self.assertEqual(m['gaps_over_5s'], 1)
        self.assertEqual(m['missing_fields']['heading_accuracy'], 4)
        self.assertFalse(m['receipt_time_complete'])
        self.assertEqual(len(m['raw_sha256']), 64)

    def test_motorcycle_is_diagnostic_only(self):
        manifest = prepare(fixture(), ID, 'motorcycle', 'diagnostic')
        self.assertEqual(manifest['actual_activity'], 'motorcycle')
        self.assertIsNone(manifest['activity_group'])
        with self.assertRaises(ValueError):
            prepare(fixture(), ID, 'motorcycle', 'final', 100)

    def test_reference_required_for_scientific_split(self):
        for reference in (None, 0, float('nan')):
            with self.subTest(reference=reference), self.assertRaises(ValueError):
                prepare(fixture(), ID, 'cycling', 'final', reference)

    def test_wrong_workout_rejected(self):
        with self.assertRaises(ValueError):
            prepare(fixture(), OWNER, 'cycling', 'diagnostic')

    def test_sql_scope_and_injection_guard(self):
        q = export_sql(ID, OWNER)
        self.assertIn(f"w.id = '{ID}'::uuid AND w.user_id = '{OWNER}'::uuid", q)
        self.assertTrue(q.startswith('SELECT '))
        with self.assertRaises(ValueError):
            export_sql("x'; DROP TABLE workouts; --", OWNER)

    def test_receipt_not_substituted_from_ingestion(self):
        m = prepare(fixture(ingested_at='2026-12-07T00:02:00Z'), ID, 'cycling', 'diagnostic')
        self.assertEqual(m['missing_fields']['received_at'], 4)

    def test_new_metadata_is_optional_and_exported_without_inference(self):
        legacy = prepare(fixture(), ID, 'cycling', 'diagnostic')
        self.assertEqual(legacy['missing_fields']['speed_accuracy'], 4)
        self.assertEqual(legacy['missing_fields']['altitude_accuracy'], 4)
        self.assertEqual(legacy['missing_fields']['is_mocked'], 4)
        raw = fixture(speed_accuracy='0.5', altitude_accuracy='2', is_mocked='true')
        current = prepare(raw, ID, 'cycling', 'development', 100)
        self.assertEqual(current['activity_group'], 'Outdoor Cycling')
        self.assertEqual(current['mock_location_rows'], 4)
        for field in OPTIONAL_FIELDS:
            self.assertEqual(current['missing_fields'][field], 0)
            self.assertIn(f'AS {field}', export_sql(ID, OWNER))

    def test_three_activity_groups_keep_independent_wheel_reference(self):
        for activity in ('walking', 'running', 'cycling'):
            with self.subTest(activity=activity):
                manifest = prepare(fixture(activity_type=activity), ID, activity, 'development', 123.4)
                self.assertEqual(manifest['activity_group'], f'Outdoor {activity.title()}')
                self.assertEqual(manifest['reference_distance_m'], 123.4)
                self.assertEqual(manifest['gps_rows'], 4)

    def test_replay_preserves_missing_metadata_and_never_uses_reference_as_input(self):
        raw = fixture(speed='-1', accuracy='-1', heading='')
        first = prepare(raw, ID, 'cycling', 'diagnostic', 100)
        second = prepare(raw, ID, 'cycling', 'diagnostic', 200)
        a, b = replay_input(raw, first), replay_input(raw, second)
        self.assertEqual(a['raw_points'], b['raw_points'])
        self.assertEqual(len(a['raw_points']), 4)
        self.assertEqual(a['raw_points'][0]['speed'], '-1')
        self.assertEqual(a['raw_points'][0]['accuracy'], '-1')
        self.assertIsNone(a['raw_points'][0]['heading'])
        self.assertIsNone(a['raw_points'][0]['received_at'])
        self.assertIsNone(a['raw_points'][0]['speed_accuracy'])


if __name__ == '__main__':
    unittest.main()
