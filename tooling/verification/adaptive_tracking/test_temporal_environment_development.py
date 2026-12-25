"""Contract tests for the read-only DEV input audit, never classifier scores."""

from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from temporal_environment_development import (
    SOURCES,
    audit,
    audit_aetron_session,
    audit_public_sources,
)


def record(second, label="indoor", *, mag=42.0, accuracy=8.0, fix_age=0):
    """Transport-only fixture; numeric values never used to fit a threshold."""
    timestamp = datetime(2026, 12, 5, 10, tzinfo=timezone.utc) + timedelta(
        seconds=second
    )
    return {
        "session_id": "structural-test-only",
        "epoch_index": second,
        "timestamp": timestamp.isoformat(),
        "snapshot": {
            "timestamp": timestamp.isoformat(),
            "has_imu_data": mag is not None,
            "magnetic_magnitude_mean": mag,
            "magnetic_variance": 0.0,
            "has_gps_fix": accuracy is not None,
            "horizontal_accuracy": accuracy,
            "gps_fix_age_seconds": fix_age,
        },
        "ground_truth": label,
    }


class TemporalEnvironmentDevelopmentAuditTests(unittest.TestCase):
    def test_missing_exposed_source_is_a_blocker_and_never_emits_scores(self):
        with TemporaryDirectory() as temp:
            report = audit(Path(temp))
        self.assertFalse(report["ready_to_fit"])
        self.assertEqual(len(report["sources"]), len(SOURCES))
        self.assertTrue(all(not source["eligible"] for source in report["sources"]))
        self.assertTrue(
            all(
                "input_file_not_available_in_selected_data_root"
                in source["blockers"]
                for source in report["sources"]
            )
        )
        self.assertNotIn("macro_f1", report)
        self.assertNotIn("calibration", report)

    def test_normalized_columns_cannot_masquerade_as_native_fix_timestamps(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "advio" / "public_iod_epochs.csv"
            path.parent.mkdir()
            path.write_text(
                "recording,second,label,mag,gps_accuracy\n"
                "advio-07,0,indoor,45,7\n"
                "advio-07,1,indoor,46,7\n",
                encoding="utf-8",
            )
            candidates = audit_public_sources(Path(temp))
        advio = next(s for s in candidates if s["source"] == "ADVIO")
        self.assertTrue(advio["present"])
        self.assertEqual(advio["sample"]["nonempty_sample_fields"]["gps_accuracy"], 2)
        self.assertFalse(advio["eligible"])
        self.assertIn(
            "original_per_fix_timestamps_not_retained_in_normalized_csv",
            advio["blockers"],
        )

    def test_current_iod_jsonl_with_ten_structural_epochs_still_lacks_ground_truth_provenance(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            with path.open("w", encoding="utf-8") as stream:
                for second in range(20):
                    stream.write(
                        json.dumps(record(second, "indoor" if second < 10 else "outdoor"))
                        + "\n"
                    )
            report = audit_aetron_session(path)
        self.assertEqual(report["rows_examined"], 20)
        self.assertEqual(report["observed_magnetic_epoch_means"], 20)
        self.assertEqual(report["observed_positive_gps_accuracy_with_zero_recorded_fix_age"], 20)
        self.assertEqual(report["structural_ten_epoch_joint_windows"], 2)
        self.assertFalse(report["eligible"])
        self.assertIn("missing_device_key_or_empty_session", report["blockers"])
        self.assertIn("missing_independent_label_provenance", report["blockers"])
        self.assertIn("missing_original_gps_fix_capture_timestamp", report["blockers"])

    def test_duplicate_and_missing_epoch_prevent_ten_epoch_joint_support(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            rows = [record(i) for i in range(9)]
            rows.append(record(8))
            rows.append(record(10, fix_age=4))
            rows.append(record(11, mag=None))
            path.write_text(
                "".join(json.dumps(item) + "\n" for item in rows),
                encoding="utf-8",
            )
            report = audit_aetron_session(path)
        self.assertEqual(report["structural_ten_epoch_joint_windows"], 0)
        self.assertFalse(report["eligible"])

    def test_integer_second_crossing_cannot_compress_ten_physical_epochs(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            rows = []
            for second in range(10):
                entry = record(second)
                captured = datetime(2026, 12, 5, 10, tzinfo=timezone.utc) + timedelta(
                    seconds=second, milliseconds=999 if second == 0 else 1
                )
                entry["snapshot"]["timestamp"] = captured.isoformat()
                rows.append(entry)
            path.write_text(
                "".join(json.dumps(item) + "\n" for item in rows),
                encoding="utf-8",
            )
            report = audit_aetron_session(path)
        self.assertEqual(report["aware_capture_timestamps"], 10)
        self.assertEqual(report["structural_ten_epoch_joint_windows"], 0)
        self.assertFalse(report["eligible"])

    def test_magnetometer_window_only_requires_gps_at_decision_epoch(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            rows = [
                record(i, accuracy=8.0 if i == 9 else None)
                for i in range(10)
            ]
            path.write_text(
                "".join(json.dumps(item) + "\n" for item in rows),
                encoding="utf-8",
            )
            report = audit_aetron_session(path)
        self.assertEqual(report["observed_magnetic_epoch_means"], 10)
        self.assertEqual(report["observed_positive_gps_accuracy_with_zero_recorded_fix_age"], 1)
        self.assertEqual(report["structural_ten_epoch_joint_windows"], 1)
        self.assertFalse(report["eligible"])

    def test_invalid_accuracy_naive_timestamps_and_invalid_json_are_not_evidence(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            row = record(0, mag=13.0, accuracy=0.0)
            row["snapshot"]["timestamp"] = "2026-12-05T10:00:00"  # no tz
            path.write_text(
                json.dumps(row) + "\n" + "{bad-json\n", encoding="utf-8"
            )
            report = audit_aetron_session(path)
        self.assertEqual(report["observed_positive_gps_accuracy_with_zero_recorded_fix_age"], 0)
        self.assertEqual(report["aware_capture_timestamps"], 0)
        self.assertIn("missing_timezone_aware_epoch_timestamps", report["blockers"])
        self.assertIn("malformed_rows_1", report["blockers"])
        self.assertFalse(report["eligible"])

    def test_claimed_provenance_in_same_jsonl_does_not_replace_external_review(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / "session_a.jsonl"
            rows = []
            for i in range(10):
                item = record(i)
                item["device_key"] = "iphone-replay-test"
                item["gps_fix_capture_timestamp"] = item["timestamp"]
                item["independent_label_provenance"] = {
                    "observer": "unverified-string"
                }
                rows.append(item)
            path.write_text(
                "".join(json.dumps(item) + "\n" for item in rows),
                encoding="utf-8",
            )
            report = audit_aetron_session(path)
        self.assertNotIn("missing_device_key_or_empty_session", report["blockers"])
        self.assertNotIn("missing_independent_label_provenance", report["blockers"])
        self.assertFalse(report["eligible"])
        self.assertIn(
            "original_sensor_and_label_provenance_requires_external_review",
            report["blockers"],
        )


if __name__ == "__main__":
    unittest.main()
