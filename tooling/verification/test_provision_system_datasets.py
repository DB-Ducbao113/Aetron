"""Checksum and rights regression tests for dataset acquisition."""

import hashlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

import provision_system_datasets as provisioner


class ProvisioningTest(unittest.TestCase):
    @staticmethod
    def publisher_record(checksum, *, key="record.zip", license_id="cc-by-4.0"):
        return {
            "id": 5948678,
            "metadata": {"license": {"id": license_id}, "access_right": "open"},
            "files": [{"key": key, "size": 0, "checksum": "md5:" + checksum}],
        }

    def test_checksums_and_zip_directory_are_actual_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "IPIN2021_TRACK3" / "record.zip"
            path.parent.mkdir()
            with ZipFile(path, "w") as archive:
                archive.writestr("labels.csv", "indoor,outdoor\n1,0\n")
            md5 = hashlib.md5(path.read_bytes()).hexdigest()
            metadata = self.publisher_record(md5)
            metadata["files"][0]["size"] = path.stat().st_size
            candidate = {"id": "IPIN2021_TRACK3",
                         "archive": {"name": "record.zip", "publisher_md5": md5}}
            with patch.object(provisioner, "DATA", Path(directory)), patch.object(provisioner, "ROOT", Path(directory)):
                result = provisioner.provision(candidate, metadata, download=False)
            self.assertEqual(result["status"], "ARCHIVES_VERIFIED_SCHEMA_PENDING")
            self.assertEqual(result["files"][0]["inventory"]["members"], 1)
            self.assertEqual(len(result["files"][0]["sha256"]), 64)
            self.assertFalse(result["ground_truth_verified"])
            self.assertFalse(result["independent_eligible"])

    def test_publisher_checksum_drift_is_blocked(self):
        candidate = {"id": "IPIN2021_TRACK3",
                     "archive": {"name": "record.zip", "publisher_md5": "0" * 32}}
        with self.assertRaisesRegex(ValueError, "checksum differ"):
            provisioner.provision(candidate, self.publisher_record("1" * 32), False)

    def test_unsafe_archive_path_is_blocked(self):
        candidate = {"id": "IPIN2021_TRACK3"}
        with self.assertRaisesRegex(ValueError, "Unsafe archive name"):
            provisioner.provision(candidate,
                                  self.publisher_record("0" * 32, key="../escape.zip"), False)

    def test_rights_gate_blocks_unapproved_license(self):
        candidate = {"id": "IPIN2021_TRACK3"}
        result = provisioner.provision(
            candidate, self.publisher_record("1" * 32, license_id="restricted"), False)
        self.assertEqual(result["status"], "RIGHTS_OR_ACCESS_REVIEW_REQUIRED")
        self.assertEqual(result["files"], [])

    def test_existing_file_tamper_is_detected(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "IPIN2021_TRACK3" / "record.zip"
            path.parent.mkdir()
            path.write_bytes(b"bad")
            candidate = {"id": "IPIN2021_TRACK3"}
            record = self.publisher_record("0" * 32)
            record["files"][0]["size"] = 3
            with patch.object(provisioner, "DATA", Path(directory)), patch.object(provisioner, "ROOT", Path(directory)):
                with self.assertRaisesRegex(ValueError, "differs"):
                    provisioner.provision(candidate, record, False)


if __name__ == "__main__":
    unittest.main()
