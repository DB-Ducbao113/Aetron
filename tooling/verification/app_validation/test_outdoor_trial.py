import csv
import io
import unittest

from outdoor_trial import FIELDS, export_sql, prepare

ID = '00000000-0000-4000-8000-000000000001'
OWNER = '00000000-0000-4000-8000-000000000002'


def fixture(**updates):
    base = dict.fromkeys(FIELDS, '')
    base.update(workout_id=ID, activity_type='cycling', mode='outdoor',
                started_at='2026-12-07T00:00:00Z', ended_at='2026-12-07T00:01:00Z',
                latitude='10.0', longitude='106.0', speed='3', accuracy='5', heading='90',
                has_future_at_receipt='false', has_future_recovery_at_receipt='false')
    out = io.StringIO(newline='')
    writer = csv.DictWriter(out, FIELDS)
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
        self.assertEqual(prepare(fixture(), ID, 'motorcycle', 'diagnostic')['actual_activity'], 'motorcycle')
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


if __name__ == '__main__':
    unittest.main()
