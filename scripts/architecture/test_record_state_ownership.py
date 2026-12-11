import unittest

from check_record_state_ownership import COMMIT, run, violations
from pathlib import Path


class RecordStateOwnerTests(unittest.TestCase):
    def test_real_source_has_one_commit_owner(self):
        self.assertEqual(run(Path(__file__).resolve().parents[2]), [])

    def test_second_write_is_rejected(self):
        self.assertTrue(violations(COMMIT + "\n state = old;", {}))

    def test_part_direct_state_write_is_rejected(self):
        findings = violations(COMMIT, {"gps.dart": "state = next;"})
        self.assertTrue(any("gps.dart" in finding for finding in findings))

    def test_qualified_direct_state_write_is_rejected(self):
        for write in ("this.state = next;", "super.state = next;"):
            with self.subTest(write=write):
                self.assertTrue(violations(COMMIT, {"motion.dart": write}))

    def test_processors_can_read_without_publishing(self):
        self.assertEqual(
            violations(COMMIT, {"gps.dart": "final previous = _processingState;"}),
            [],
        )

    def test_gps_cannot_write_step_distance(self):
        self.assertIn(
            "GPS processor writes motion-owned distance",
            violations(
                COMMIT,
                {"record_gps_processing_part.dart": "stepDistanceMeters: 42"},
            ),
        )

    def test_motion_cannot_write_gps_distance(self):
        self.assertIn(
            "Motion processor writes GPS-owned distance",
            violations(
                COMMIT,
                {"record_motion_processing_part.dart": "gpsDistanceMeters: 42"},
            ),
        )

    def test_obsolete_notifier_field_cannot_return(self):
        self.assertIn(
            "Deprecated shared runtime state in notifier: _speedSamples",
            violations(COMMIT + "\nfinal _speedSamples = Queue<double>();", {}),
        )


if __name__ == "__main__":
    unittest.main()
