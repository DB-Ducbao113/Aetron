"""Unit checks for dataset admission; no benchmark fixtures or synthetic sensor data."""

import csv
import tempfile
import unittest
from pathlib import Path

from audit_system_datasets import ASSETS, audit_iod_epochs, inventory, digest


class DatasetAdmissionTest(unittest.TestCase):
    def _epochs(self, root, records):
        path = root / "epochs.csv"
        with path.open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=[
                "recording", "label", "second", "light", "mag", "acc"])
            writer.writeheader()
            writer.writerows(records)
        return path

    def test_valid_recordings_and_labels_are_kept_separate(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = self._epochs(Path(temporary), [
                dict(recording="route1", label="indoor", second="0"),
                dict(recording="route1", label="indoor", second="1"),
                dict(recording="route2", label="outdoor", second="0")])
            result = audit_iod_epochs(path, expected_recordings=2)
            self.assertEqual(result["valid_units"], 2)
            self.assertEqual(result["labeled_rows"], 3)
            self.assertEqual(result["eligible_metrics"], [
                "environment_accuracy", "macro_f1", "iod_precision_recall"])
            self.assertNotIn("transition_latency", result["eligible_metrics"])
            self.assertFalse(result.get("independent_eligible", False))

    def test_invalid_ground_truth_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = self._epochs(Path(temporary), [
                dict(recording="r1", label="indoor", second="1"),
                dict(recording="r1", label="unobserved", second="2"),
                dict(recording="r2", label="outdoor", second="0")])
            with self.assertRaisesRegex(ValueError, "label"):
                audit_iod_epochs(path, 2)

    def test_backwards_epoch_or_missing_class_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = self._epochs(Path(temporary), [
                dict(recording="r1", label="indoor", second="2"),
                dict(recording="r1", label="indoor", second="1")])
            with self.assertRaisesRegex(ValueError, "reverses"):
                audit_iod_epochs(path, 1)
            path = self._epochs(Path(temporary), [
                dict(recording="r1", label="indoor", second="0")])
            with self.assertRaisesRegex(ValueError, "support"):
                audit_iod_epochs(path, 1)

    def test_missing_payload_is_never_ready(self):
        with tempfile.TemporaryDirectory() as temporary:
            findings = inventory(Path(temporary))
            self.assertEqual(set(findings), set(ASSETS))
            self.assertTrue(all(x["status"] == "NOT_LOCATED" for x in findings.values()))
            self.assertTrue(all(x["valid_units"] == 0 for x in findings.values()))
            self.assertTrue(all(not x["independent_eligible"] for x in findings.values()))

    def test_sha256_matches_real_file_bytes(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "receipt.bin"
            path.write_bytes(b"dataset-source")
            first = digest(path)
            path.write_bytes(b"dataset-source!")
            self.assertNotEqual(digest(path), first)


if __name__ == "__main__":
    unittest.main()
