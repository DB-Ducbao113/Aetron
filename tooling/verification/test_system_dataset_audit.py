"""Unit checks for dataset admission; no benchmark fixtures or synthetic sensor data."""

import csv
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from audit_system_datasets import (
    ASSETS, audit_hervanta_archive, audit_iod_epochs, audit_oxford_wpd,
    audit_shakeunlock, inventory, digest,
)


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

    def test_oxford_reference_requires_source_hash_and_independent_column(self):
        # Fixture exercises admission boundaries; it is not a benchmark sample.
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "oxford_wpd_validation_20261118"
            folder = root / "validation"
            folder.mkdir(parents=True)
            names = [f"{who}_{position}_1.csv" for who in ("user1", "user2")
                     for position in ("hand", "bag", "backpocket", "frontpocket", "neckpouch", "armband")]
            files = []
            for name in names:
                path = folder / name
                with path.open("w", newline="") as stream:
                    writer = csv.writer(stream)
                    for i in range(110):
                        writer.writerow([i + 1, 0.1, 0.2, 0.3, 0, i, i if name.startswith("user2") else 0])
                files.append({"path": str(path.relative_to(root)), "bytes": path.stat().st_size,
                              "sha256": digest(path)})
            (root / "manifest.json").write_text(json.dumps({"commit": "test-source", "files": files}))
            summary = audit_oxford_wpd(Path(temporary))
            self.assertEqual(summary["valid_units"], 12)
            self.assertEqual(summary["hardware_counter_traces"], 6)
            self.assertNotIn("native_pedometer_accuracy", summary["eligible_metrics"])
            namespaced_file = folder / names[0]
            namespaced_file.write_text(namespaced_file.read_text().replace(",0,1,0", ",0,2,0"))
            with self.assertRaisesRegex(ValueError, "publisher"):
                audit_oxford_wpd(Path(temporary))

    def test_shakeunlock_rejects_missing_trials(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "shakeunlock_2014"
            root.mkdir()
            (root / "metadata.csv").write_text(
                "file_Name,subject_ID,device_Model,experimentalPosture\n"
                "first.log,001,GTI9505,sitting\n"
            )
            with self.assertRaisesRegex(ValueError, "580-trial roster"):
                audit_shakeunlock(Path(temporary))

    def test_shakeunlock_excludes_nonmonotonic_trial_and_holds_rights(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "shakeunlock_2014"
            logs = root / "acceleration"
            logs.mkdir(parents=True)
            with (root / "metadata.csv").open("w", newline="") as stream:
                writer = csv.DictWriter(stream, fieldnames=[
                    "file_Name", "subject_ID", "device_Model", "experimentalPosture"])
                writer.writeheader()
                for n in range(580):
                    name = f"subj{n // 20:03d}-try{n:03d}.log"
                    writer.writerow({
                        "file_Name": name, "subject_ID": f"{n // 20:03d}",
                        "device_Model": "GTI9505",
                        "experimentalPosture": "sitting" if n % 2 else "standing"})
                    with (logs / name).open("w") as file:
                        for i in range(21):
                            file.write(f"{4 if (n == 0 and i == 10) else i} 1.0 2.0 3.0\n")
            result = audit_shakeunlock(Path(temporary))
            self.assertEqual(result["status"], "SCHEMA_VERIFIED_RIGHTS_PENDING")
            self.assertEqual(result["valid_units"], 579)
            self.assertEqual(len(result["excluded_trials"]), 1)
            self.assertFalse(result["redistribution_approved"])
            self.assertEqual(result["participant_groups"], 29)

    def test_hervanta_missing_stationary_reference_fails_closed(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary) / "grenier_hervanta_20261130"
            root.mkdir()
            with ZipFile(root / "hervanta-selected.zip", "w") as archive:
                for i in range(5):
                    archive.writestr(f"Android_GNSS_Dataset_Hervanta/S1_static/raw/log_{i}.txt",
                                     b"invalid_header")
                archive.writestr("Android_GNSS_Dataset_Hervanta/readme.md", "Not a stationary dataset")
                archive.writestr("Android_GNSS_Dataset_Hervanta/LICENSE.txt",
                                 "Creative Commons Attribution 4.0 International Public License")
            with self.assertRaisesRegex(ValueError, "S1 independent stationary description"):
                audit_hervanta_archive(Path(temporary))

if __name__ == "__main__":
    unittest.main()
