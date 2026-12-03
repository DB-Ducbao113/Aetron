from itertools import product
import unittest

from factorial_matrix import designs, masked_cycling
from factorial_score import factorial_effects, pareto, reconstructed


class FactorialTest(unittest.TestCase):
    def test_registry_is_complete_and_reuses_identical_walking_cells(self):
        cells, blocks = designs()
        self.assertEqual(len(cells), 34)
        self.assertEqual([len(b["cells"]) for b in blocks.values()], [4, 18, 4, 8, 4])
        for block in blocks.values():
            self.assertEqual(len(block["cells"]), len(list(product(*block["factors"].values()))))

    def test_cycling_mask_keeps_imu_and_withholds_all_observations_at_masked_epochs(self):
        times = list(range(0, 6_000, 1_000))
        ref = {"pairs": {str(t): 1000 * t for t in times},
               "fix_seconds": [(1000 * t, t) for t in times] + [(2_012_000, 2_000)]}
        original = {"id": "candidate", "events": [(1000 * t, "gps") for t in times] +
                    [(2_012_000, "gps"), (2_012_000, "imu")]}
        masked, epochs = masked_cycling(original, ref)
        self.assertEqual(epochs, [2000, 3000])
        self.assertIn((2_012_000, "imu"), masked["events"])
        self.assertNotIn((2_012_000, "gps"), masked["events"])

    def test_interaction_sign_and_baseline_differences(self):
        cells = [{"k": {"id": "k", "group": "one", "client_m": 100 + error, "reference_m": 100}}
                 for error in (0, 2, 3, 11)]
        report = factorial_effects(cells, {"a": ["control", "alt"], "b": ["control", "alt"]},
                                   ["client_abs_m"], {})
        self.assertEqual(report["a=alt"]["client_abs_m"]["contrast"], 6)
        self.assertEqual(report["b=alt"]["client_abs_m"]["contrast"], 5)
        self.assertEqual(report["a=alt × b=alt"]["client_abs_m"]["contrast"], 6)

    def test_reconstructed_points_keep_unbridged_intervals_unknown(self):
        path = [(0, 0.0, 0.0, False, "nominalDense"),
                (1_000_000, 1.0, 1.0, True, "sparseRecoverable"),
                (2_000_000, 2.0, 2.0, False, "indeterminateOutage")]
        self.assertEqual(reconstructed(path, 500_000), [0.5, 0.5])
        self.assertIsNone(reconstructed(path, 1_500_000))
        self.assertIsNone(reconstructed(path, 0))

    def test_pareto_requires_complete_objectives_and_valid_integrity(self):
        candidates = {"a": {"m": 2, "r": 1}, "b": {"m": 1, "r": 2}, "c": {"m": 3, "r": 2},
                      "fail": {"m": 0, "r": 0}, "missing": {"m": None, "r": 0}}
        self.assertEqual(pareto(candidates, [lambda p: p["m"], lambda p: p["r"]],
                                {"a", "b", "c", "missing"}), ["a", "b"])


if __name__ == "__main__":
    unittest.main()
