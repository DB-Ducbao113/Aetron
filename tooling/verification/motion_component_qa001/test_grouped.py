"""Dataset-independent controls for QA001 component-only replay."""

import math
import tempfile
import unittest
from pathlib import Path

import numpy as np

from run_grouped import (
    ARMS,
    G,
    complete_feature,
    diagnostic_choice,
    extract_windows,
    predict,
    read_shake,
    split_for_subject,
    support_failure_reason,
)


class GroupedComponentTests(unittest.TestCase):
    def setUp(self):
        self.acc = np.array(
            [[i * 20.0, math.sin(i / 8), 0.0, G] for i in range(401)],
            dtype=float,
        )
        self.gyro = np.array(
            [[i * 20.0, 8.0, 0.0, 0.0] for i in range(401)],
            dtype=float,
        )

    def test_registered_arms_and_frozen_policy_identity(self):
        self.assertEqual(len(ARMS), 24)
        windows = extract_windows(self.acc, self.gyro, 0.0)
        self.assertIsNotNone(windows)
        lookup = {arm[0]: predict(arm, windows) for arm in ARMS}
        self.assertEqual(lookup["A0"], 0)
        self.assertEqual(lookup["FROZEN"], 1)
        self.assertEqual(lookup["FROZEN"], lookup["COUPLED_7.5_6250"])

        quiet_gyro = self.gyro.copy()
        quiet_gyro[:, 1] = 0.1
        quiet = extract_windows(self.acc, quiet_gyro, 0.0)
        self.assertEqual(predict(next(x for x in ARMS if x[0] == "FROZEN"), quiet), 0)

    def test_causal_edges_gaps_and_insufficient_duration(self):
        self.assertIsNotNone(complete_feature(self.acc, self.gyro, 0.0, 2500.0))
        too_short = self.gyro[self.gyro[:, 0] < 6200]
        self.assertIsNone(extract_windows(self.acc, too_short, 0.0))
        self.assertEqual(
            support_failure_reason(self.acc, too_short, 0.0),
            "gyro_insufficient_duration_or_edge",
        )
        gyro_gap = self.gyro[~((self.gyro[:, 0] > 2000) & (self.gyro[:, 0] < 2340))]
        self.assertIsNone(extract_windows(self.acc, gyro_gap, 0.0))
        self.assertEqual(support_failure_reason(self.acc, gyro_gap, 0.0),
                         "gyro_gap_over_120ms")

    def test_shake_non_increasing_sample_repair_keeps_time_not_synthesizing(self):
        with tempfile.TemporaryDirectory() as td:
            source = Path(td) / "trial.log"
            source.write_text("1\t0\t0\t9\n2\t0\t0\t9\n2\t0\t0\t9\n1\t0\t0\t9\n3\t0\t0\t9\n")
            retained, dropped = read_shake(source)
            self.assertEqual(dropped, 2)
            np.testing.assert_array_equal(retained[:, 0], np.array([1, 2, 3]))

    def test_subject_level_split_no_cross_fold(self):
        groups = {k: {subject for subject in range(1, 31)
                      if split_for_subject(subject) == k}
                  for k in ("train", "validation", "diagnostic")}
        self.assertEqual(len(groups["train"]), 18)
        self.assertEqual(len(groups["validation"]), 6)
        self.assertEqual(len(groups["diagnostic"]), 6)
        self.assertFalse(groups["train"] & groups["validation"])
        self.assertFalse(groups["validation"] & groups["diagnostic"])

    def test_missing_validation_support_must_not_select_threshold(self):
        self.assertEqual(diagnostic_choice([]), "NO_ELIGIBLE_ARM")


if __name__ == "__main__":
    unittest.main()
