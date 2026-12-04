import unittest

from final_score import EXPECTED, differences, measure, report_hapt, same
from final_replay import project_identical_gps_rows


class FinalIntegratedScoreTest(unittest.TestCase):
    def test_projects_only_exact_postgres_gps_key_duplicates(self):
        point = {
            "timestamp": "2026-12-04T03:00:00.000001Z",
            "latitude": 45,
            "longitude": 0,
            "device_source": "geolocator_position_stream",
        }
        same_instant = {**point, "timestamp": "2026-12-04T04:00:00.000001+01:00"}
        coordinate_conflict = {**point, "longitude": 1}
        separate_microsecond = {**point, "timestamp": "2026-12-04T03:00:00.000002Z"}
        gps = [point, same_instant, coordinate_conflict, separate_microsecond]
        self.assertEqual(
            project_identical_gps_rows(gps), [point, coordinate_conflict, separate_microsecond]
        )
        self.assertEqual(len(gps), 4)
        with self.assertRaisesRegex(ValueError, "different payloads"):
            project_identical_gps_rows([point, {**point, "device_source": "recovery"}])

    def test_cycling_dispatch_must_match_the_profile_for_the_runtime_pin(self):
        row = {
            "id": "cycling/fixture",
            "gps_algorithm": "cartesian_cv",
            "reconstruction_method": "fritschCarlsonS2",
            "cadence_epochs": [],
        }
        ref = {"dataset": "TuWienBike", "group": "fixture"}
        updated = {**EXPECTED, "cycling": ("cartesian_cv", "fritschCarlsonS2")}
        self.assertFalse(measure(row, ref, "cycling", None, None, EXPECTED)["correct_selection"])
        self.assertTrue(measure(row, ref, "cycling", None, None, updated)["correct_selection"])

    def test_d1_display_filter_override_accepts_accepted_gnss_and_rejects_mismatches(self):
        d1_expected = {
            **EXPECTED,
            "running": ("accepted_gnss", EXPECTED["running"][1]),
            "cycling": ("accepted_gnss", "fritschCarlsonS2"),
        }
        running_accept = {
            "id": "running/fixture",
            "gps_algorithm": "accepted_gnss",
            "reconstruction_method": "fritschCarlsonS2",
            "cadence_epochs": [],
        }
        running_reject = {**running_accept, "gps_algorithm": "aekf_4state"}
        cycling_accept = {
            "id": "cycling/fixture",
            "gps_algorithm": "accepted_gnss",
            "reconstruction_method": "fritschCarlsonS2",
            "cadence_epochs": [],
        }
        cycling_reject = {**cycling_accept, "gps_algorithm": "cartesian_cv"}
        self.assertTrue(
            measure(running_accept, {"dataset": "SHL", "group": "fixture"}, "running", None, None, d1_expected)[
                "correct_selection"
            ]
        )
        self.assertFalse(
            measure(running_reject, {"dataset": "SHL", "group": "fixture"}, "running", None, None, d1_expected)[
                "correct_selection"
            ]
        )
        self.assertTrue(
            measure(cycling_accept, {"dataset": "TuWienBike", "group": "fixture"}, "cycling", None, None, d1_expected)[
                "correct_selection"
            ]
        )
        self.assertFalse(
            measure(cycling_reject, {"dataset": "TuWienBike", "group": "fixture"}, "cycling", None, None, d1_expected)[
                "correct_selection"
            ]
        )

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
