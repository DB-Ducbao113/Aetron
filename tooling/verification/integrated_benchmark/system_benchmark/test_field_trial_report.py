import unittest
from datetime import datetime, timezone

from field_trial_report import aggregate, error, transition_results


class FieldReportTest(unittest.TestCase):
    def test_zero_reference_has_no_mape(self):
        errors = [dict(distance=error(4, 0)), dict(distance=error(95, 100))]
        result = aggregate(errors, 'distance')
        self.assertEqual(result['mae'], 4.5)
        self.assertEqual(result['mape_n'], 1)
        self.assertEqual(result['mape_percent'], 5)

    def test_transition_match_and_miss(self):
        def at(n):
            return datetime(2026, 12, 8, 1, 0, n, tzinfo=timezone.utc)
        marks = [{'timestamp': at(n).isoformat(), 'environment': env}
                 for n, env in [(1, 'indoor'), (10, 'outdoor'), (20, 'indoor')]]
        result = transition_results(marks, [(at(2), 'indoor'), (at(16), 'outdoor')], at(30))
        self.assertEqual(result[0]['latency_s'], 6)
        self.assertEqual(result[1]['status'], 'not_detected')
        self.assertIsNone(result[1]['latency_s'])

    def test_prior_matching_state_not_zero_latency(self):
        def at(n):
            return datetime(2026, 12, 8, 1, 0, n, tzinfo=timezone.utc)
        markers = [{'timestamp': at(1).isoformat(), 'environment': 'indoor'},
                   {'timestamp': at(10).isoformat(), 'environment': 'outdoor'}]
        result = transition_results(markers, [(at(9), 'outdoor')], at(30))[0]
        self.assertEqual(result['status'], 'already_target_before_marker')
        self.assertIsNone(result['latency_s'])


if __name__ == '__main__':
    unittest.main()
