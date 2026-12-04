import csv
import json
from pathlib import Path
import unittest

from exhaustive_matrix import EXPECTED, enumerate_mode, pedestrian_unidentifiable
from exhaustive_score import compare, distance_metrics, matched_accuracy, pareto, reference_velocity
from multisport import distance

RESEARCH = Path(__file__).resolve().parents[3] / "docs/research"


class ExhaustiveSystemTest(unittest.TestCase):
    def test_full_matrix_counts_ids_and_runtime_signatures(self):
        audit = json.loads((RESEARCH / "global_system_compatibility_matrix.json").read_text())["modes"]
        for mode, expected in EXPECTED.items():
            axes = tuple(audit[mode]["runtime_levels"])
            rows = list(enumerate_mode(mode, audit[mode]))
            self.assertEqual(len({r["id"] for r in rows}), expected)
            self.assertEqual(len({tuple(r[k] for k in axes) for r in rows}), expected)
            self.assertEqual(sum(pedestrian_unidentifiable(mode, r) for r in rows),
                             33120 if mode == "running" else 0)

    def test_candidate_registry_excludes_no_runtime_level_by_old_performance(self):
        with (RESEARCH / "global_system_candidates.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        audit = json.loads((RESEARCH / "global_system_compatibility_matrix.json").read_text())["modes"]
        for mode, marker in (("walking", "W"), ("running", "R"), ("cycling", "C")):
            expected = {r["id"] for r in entries if marker in r["modes"] and r["status"] in ("runtime", "current")}
            self.assertEqual(expected, {item for levels in audit[mode]["runtime_levels"].values() for item in levels})

    def test_reference_velocity_uses_reference_clock_and_maskable_predecessor(self):
        a, b, c = [10, 106], [10, 106.00001], [10, 106.00003]
        result = reference_velocity({"ref": {"1000": a, "1800": b, "3000": c},
                                     "pairs": {"1000": 0, "3000": 2_700_000}})
        self.assertAlmostEqual(result[2_700_000], distance(b, c) / 1.2)
        self.assertNotIn(0, result)

    def test_zero_reference_is_not_a_mape_sample(self):
        self.assertEqual(distance_metrics([0], [])["distance_mae_m"], 0)
        self.assertIsNone(distance_metrics([0], [])["distance_mape_pct"])
        self.assertIsNone(distance_metrics([], [])["distance_mae_m"])

    def test_pairwise_support_excludes_missing_epochs_without_removing_other_pairs(self):
        left = {"workout": {"cohort": "phase", "position": {1: 4, 2: 100},
                            "speed": {1: 1}, "reconstructed": {}}}
        right = {"workout": {"cohort": "phase", "position": {1: 9},
                             "speed": {2: 2}, "reconstructed": {}}}
        report = matched_accuracy(right, left)
        self.assertEqual(report, {"phase": {"position": {"pairs": 1, "control": 2, "candidate": 3}}})

    def test_missing_accuracy_or_guard_only_excludes_affected_cell(self):
        def arm(uid, err, coverage=1., failures=None):
            return {"status": "COMPLETE", "failures": failures or {}, "cell": {"id": uid},
                    "metrics": {"wheel": {"distance_mae_m": err, "distance_rmse_m": err,
                                           "distance_mape_pct": err, "distance_scored_coverage": coverage,
                                           "distance_available_coverage": 1., "worker_agreement": 1.}}}
        control = arm("a", 10.)
        self.assertIsNone(compare("walking", arm("missing", None), control))
        self.assertIsNone(compare("walking", arm("less-support", 3., .5), control))
        self.assertIsNone(compare("walking", arm("new-custody", 3., failures={"case": "missing"}), control))
        better = compare("walking", arm("b", 4.), control)
        tied = compare("walking", arm("c", 4.), control)
        self.assertEqual(better[0], tied[0])
        self.assertLess(better[1], tied[1])
        self.assertEqual(pareto([better[0], tied[0], compare("walking", control, control)[0]]), {better[0]})


if __name__ == "__main__":
    unittest.main()
