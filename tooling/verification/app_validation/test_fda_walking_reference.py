"""Synthetic checks for evaluator-only FDA Walking reference preparation."""

import unittest

from fda_walking_reference import ContactFrame, ReferenceInterval, prepare_reference_intervals


class FdaWalkingReferenceTest(unittest.TestCase):
    def test_counts_bilateral_rises_once_on_current_frame(self):
        frames = [
            ContactFrame(20, 0, 0, "first"),
            ContactFrame(21, 1, 1, "first"),
            ContactFrame(22, 1, 1, "first"),
            ContactFrame(23, 0, 1, "first"),
            ContactFrame(24, 1, 0, "first"),
        ]

        self.assertEqual(prepare_reference_intervals(frames), [ReferenceInterval(21, 25, 2, 1)])

    def test_missing_and_off_plate_frames_do_not_form_edges(self):
        frames = [
            ContactFrame(1, 0, 0, "first"),
            ContactFrame(2, 1, 0, "first"),
            ContactFrame(3, 0, None, None),
            ContactFrame(4, 0, 0, None),  # Exported zeros are not proof of support.
            ContactFrame(5, 1, 1, "first"),
            ContactFrame(6, 1, 0, "first"),
            ContactFrame(7, 1, 1, "first"),
        ]

        self.assertEqual(
            prepare_reference_intervals(frames),
            [ReferenceInterval(2, 3, 1, 0), ReferenceInterval(6, 8, 0, 1)],
        )

    def test_missing_frame_and_contiguous_pass_boundary_reset_predecessor(self):
        frames = [
            ContactFrame(1, 0, 0, "first"),
            ContactFrame(2, 0, 0, "first"),
            ContactFrame(4, 1, 0, "first"),
            ContactFrame(5, 0, 0, "first"),
            ContactFrame(6, 1, 1, "second"),
            ContactFrame(7, 1, 1, "second"),
        ]

        self.assertEqual(
            prepare_reference_intervals(frames),
            [
                ReferenceInterval(2, 3, 0, 0),
                ReferenceInterval(5, 6, 0, 0),
                ReferenceInterval(7, 8, 0, 0),
            ],
        )

    def test_empty_or_isolated_support_has_no_scorable_interval(self):
        self.assertEqual(prepare_reference_intervals([]), [])
        self.assertEqual(prepare_reference_intervals([ContactFrame(1, 0, 0, "first")]), [])

    def test_rejects_unobserved_or_malformed_contact_on_a_verified_pass(self):
        for right in (None, 2, -1, 1.0, True):
            with self.subTest(right=right), self.assertRaisesRegex(ValueError, "binary"):
                prepare_reference_intervals([ContactFrame(1, 0, right, "first")])

    def test_rejects_unidentified_pass_id(self):
        for pass_id in ("", " ", 1):
            with self.subTest(pass_id=pass_id), self.assertRaisesRegex(ValueError, "pass"):
                prepare_reference_intervals([ContactFrame(1, 0, 0, pass_id)])

    def test_rejects_duplicate_decreasing_or_invalid_frame_id(self):
        for later in (6, 1, 0, -1, 6.5, True):
            with self.subTest(later=later), self.assertRaisesRegex(ValueError, "frame"):
                prepare_reference_intervals(
                    [ContactFrame(6, 0, 0, "first"), ContactFrame(later, 0, 0, "first")]
                )


if __name__ == "__main__":
    unittest.main()
