import unittest

from final_score import differences, report_hapt, same


class FinalIntegratedScoreTest(unittest.TestCase):
    def test_reproduction_checks_metrics_and_ignore_provenance_labels(self):
        previous = {"client": {"distance_m": 10}, "worker": {"distance_m": 10},
                    "timed_reconstruction": [[2_000_000, 51.1, 1.2, True, "sparseRecoverable"]]}
        final = {**previous, "gps_algorithm": "cartesian_cv"}
        self.assertEqual(differences(final, previous), [])
        final["worker"] = {"distance_m": 9}
        self.assertEqual(differences(final, previous), ["worker.distance_m"])
        self.assertFalse(same(False, 0))

    def test_hapt_unknowns_count_only_on_independently_labelled_support(self):
        row = {
            "states": [[11_000_000], [12_000_000], [13_000_000]],
            "motion_intervals": {"moving": [], "stationary": [[11_000_000, 12_000_000]]},
        }
        ref = {"activity_intervals_us": [[10_000_000, 11_000_000, True],
                                         [11_000_000, 12_000_000, False]]}
        counts = report_hapt(row, ref)["terminal_moving"]
        self.assertEqual(dict(counts), {"unknown_positive": 1, "tn": 1})
