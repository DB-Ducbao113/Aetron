"""Synthetic contract checks only; not empirical replay or dataset approval."""

import csv
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

MODULE = Path(__file__).with_name("dataset_readiness.py")
SPEC = importlib.util.spec_from_file_location("dataset_readiness", MODULE)
readiness = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(readiness)


def write_csv(path: Path, columns: list[str], rows: list[list[str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(columns)
        writer.writerows(rows)


class DatasetReadinessTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)

    def tearDown(self):
        self.temp.cleanup()

    def test_unseen_dataset_is_not_a_full_replay(self):
        report = readiness.audit(self.root)
        self.assertEqual(report["full_replay_input_candidates"], 0)
        self.assertFalse(report["independent_full_pipeline_ready"])
        self.assertEqual(len(report["sources"]), 8)
        self.assertTrue(all(not source["source_bytes_checked"]
                            for source in report["sources"]))
        self.assertTrue(all(not source["component_only"]
                            for source in report["sources"]))

    def test_full_evidence_requires_same_session_joint_acquisition(self):
        signals = {name: readiness.entry("observed", "synthetic evidence")
                   for name in readiness.FIELDS}
        blocked = readiness.assess(signals, "running",
                                   joint_observations=False, verified_source=True)
        self.assertEqual(blocked["full_pipeline_replay"], "BLOCKED")
        self.assertIn("no_same_session_joint_observation_contract",
                      blocked["missing_or_unproven"])
        full = readiness.assess(signals, "running",
                                joint_observations=True, verified_source=True)
        self.assertEqual(full["full_pipeline_replay"], "ELIGIBLE_INPUTS_ONLY")
        self.assertEqual(full["independent_evaluation"], "NOT_APPROVED")

    def test_component_or_derived_or_truth_only_cannot_fill_observed_channel(self):
        signals = {name: readiness.entry("observed", "synthetic")
                   for name in readiness.FIELDS}
        signals["android_type_step_counter"] = readiness.entry(
            "reference_only", "reference device counter")
        signals["magnetic_1s_epoch_means"] = readiness.entry(
            "derived_candidate", "normalized magnitude")
        result = readiness.assess(signals, "walking",
                                  joint_observations=True, verified_source=True)
        self.assertIn("android_type_step_counter", result["missing_or_unproven"])
        self.assertIn("magnetic_1s_epoch_means", result["missing_or_unproven"])

    def test_cycling_requires_no_pedestrian_counter_or_steps(self):
        signals = {name: readiness.entry("observed", "synthetic")
                   for name in readiness.FIELDS}
        signals["android_type_step_counter"] = readiness.entry("unavailable", "cycling")
        signals["independent_reference_steps"] = readiness.entry("unavailable", "cycling")
        outcome = readiness.assess(signals, "cycling", joint_observations=True,
                                   verified_source=True)
        self.assertEqual(outcome["full_pipeline_replay"], "ELIGIBLE_INPUTS_ONLY")
        self.assertNotIn("android_type_step_counter", outcome["missing_or_unproven"])

    def test_missing_verified_source_is_not_promoted(self):
        signals = {name: readiness.entry("observed", "synthetic")
                   for name in readiness.FIELDS}
        outcome = readiness.assess(signals, "walking", joint_observations=True,
                                   verified_source=False)
        self.assertEqual(outcome["full_pipeline_replay"], "BLOCKED")
        self.assertIn("source_bytes_not_verified", outcome["missing_or_unproven"])

    def test_caramaschi_observed_columns_cannot_invent_android_or_magnetic(self):
        path = self.root / "caramaschi_dryad_2024/Data.zip"
        path.parent.mkdir(parents=True)
        with ZipFile(path, "w") as archive:
            archive.writestr("data/metadata_tracks.csv",
                             "subject,testName,device,distanceReference\n"
                             "0,0_0,Apple iPhone,100\n")
            archive.writestr("data/subject_0/0_0/positions.csv",
                             "ms,latitude,longitude,confInterval\n"
                             "1,50.0,10.0,5\n")
        source = readiness.caramaschi(self.root)
        self.assertTrue(source["source_bytes_checked"])
        self.assertEqual(source["signals"]["independent_reference_metres"]["state"],
                         "observed")
        self.assertEqual(source["signals"]["true_capture_time"]["state"],
                         "derived_candidate")
        self.assertEqual(source["signals"]["android_type_step_counter"]["state"],
                         "unavailable")
        self.assertEqual(source["full_replay"][0]["full_pipeline_replay"], "BLOCKED")

    def test_tu_wien_observed_capture_and_reference_still_component_only(self):
        base = self.root / "tu_wien_scientific/Pixel_7_Pro/dataset_31"
        fixes = [[str(i * 1000), str(i * 1000 + 100), "1", "2", "3"]
                 for i in range(1, 63)]
        truth = [[str(i * 1000), "1", "2", "GNSSPhaseMeasuredRTK"]
                 for i in range(1, 63)]
        write_csv(base / "raw_gps.csv",
                  ["time_ms", "logger_time_ms", "latitude", "longitude", "accuracy"],
                  fixes)
        write_csv(base / "truth.csv",
                  ["time_ms", "latitude", "longitude", "quality"],
                  truth)
        source = readiness.tu_wien_walk(self.root)
        self.assertEqual(source["signals"]["true_capture_time"]["state"], "observed")
        self.assertEqual(source["signals"]["gps_uncertainty_m"]["state"], "observed")
        self.assertEqual(source["signals"]["magnetic_1s_epoch_means"]["state"],
                         "unavailable")
        self.assertEqual(source["full_replay"][0]["full_pipeline_replay"], "BLOCKED")

    def test_tu_wien_without_phase_rtk_truth_is_not_ready(self):
        base = self.root / "tu_wien_scientific/Pixel_7_Pro/dataset_31"
        write_csv(base / "raw_gps.csv",
                  ["time_ms", "logger_time_ms", "latitude", "longitude", "accuracy"],
                  [["1000", "1100", "1", "2", "3"]])
        write_csv(base / "truth.csv",
                  ["time_ms", "latitude", "longitude", "quality"],
                  [["1000", "1", "2", "GNSSCodeOnly"]])
        self.assertFalse(readiness.tu_wien_walk(self.root)["source_bytes_checked"])

    def test_tu_wien_bad_capture_or_nonpositive_uncertainty_rejects_pair(self):
        base = self.root / "tu_wien_scientific/Pixel_7_Pro/dataset_31"
        times = [[str(i * 1000), str(i * 1000 - 1), "1", "2", "0"]
                 for i in range(1, 63)]
        refs = [[str(i * 1000), "1", "2", "GNSSPhaseMeasuredRTK"]
                for i in range(1, 63)]
        write_csv(base / "raw_gps.csv",
                  ["time_ms", "logger_time_ms", "latitude", "longitude", "accuracy"],
                  times)
        write_csv(base / "truth.csv",
                  ["time_ms", "latitude", "longitude", "quality"], refs)
        self.assertFalse(readiness.tu_wien_walk(self.root)["source_bytes_checked"])

    def test_bike_raw_magnetic_is_not_an_observed_one_second_epoch_mean(self):
        path = self.root / "tu_wien_scenarios_20261117/bike_fix_reference_source.zip"
        path.parent.mkdir(parents=True)
        with ZipFile(path, "w") as archive:
            archive.writestr("dataset_bike/dataset_04/RTK_points.txt", "reference")
            archive.writestr(
                "dataset_bike/dataset_04/Phone_A/gnss_log_test.txt",
                "Fix,GPS,48.1,16.3,210,0,2.5,0,1788872715000\n"
                "UncalMag,1788872715000,500000000,30.0,45.0,5.0,0,0,0\n",
            )
        source = readiness.tu_wien_cycle(self.root)
        self.assertTrue(source["source_bytes_checked"])
        self.assertEqual(source["signals"]["gps_uncertainty_m"]["state"], "observed")
        self.assertEqual(source["signals"]["magnetic_1s_epoch_means"]["state"],
                         "derived_candidate")
        self.assertEqual(source["full_replay"][0]["full_pipeline_replay"], "BLOCKED")

    def test_iod_normalized_mag_does_not_become_captured_one_second_mean(self):
        base = self.root / "har_pmd/public_iod_epochs.csv"
        write_csv(base, ["recording", "second", "mag", "label"],
                  [["trial", "0", "45", "indoor"]])
        source = readiness.iod(self.root, "HAR-PMD",
                               "har_pmd/public_iod_epochs.csv")
        self.assertEqual(source["signals"]["magnetic_1s_epoch_means"]["state"],
                         "derived_candidate")
        self.assertEqual(source["signals"]["gps_uncertainty_m"]["state"],
                         "unavailable")
        self.assertEqual(source["signals"]["true_capture_time"]["state"],
                         "unavailable")

    def test_oxford_reference_device_not_independent_manual_steps(self):
        path = self.root / "oxford_wpd_validation_20261118/validation/user1_bag.csv"
        path.parent.mkdir(parents=True)
        path.write_text("1,0,0,0,0,1,1\n2,0,0,0,0,2,2\n", encoding="utf-8")
        source = readiness.oxford(self.root)
        self.assertTrue(source["source_bytes_checked"])
        self.assertEqual(source["signals"]["independent_reference_steps"]["state"],
                         "reference_only")
        self.assertEqual(source["signals"]["android_type_step_counter"]["state"],
                         "derived_candidate")
        self.assertEqual(source["full_replay"][0]["full_pipeline_replay"], "BLOCKED")

    def test_invalid_evidence_and_activity_are_rejected(self):
        with self.assertRaises(ValueError):
            readiness.entry("invented", "evidence")
        with self.assertRaises(ValueError):
            readiness.entry("observed", "")
        with self.assertRaises(ValueError):
            readiness.assess(readiness.empty_signals(), "swimming",
                             joint_observations=False, verified_source=False)

    def test_report_is_json_without_nonfinite_values_or_truth_data(self):
        report = readiness.audit(self.root)
        wire = json.dumps(report, allow_nan=False)
        decoded = json.loads(wire)
        self.assertEqual(decoded["scope"], report["scope"])
        self.assertNotIn('"truth":', wire)
        self.assertNotIn('"wheel_distance_values":', wire)


if __name__ == "__main__":
    unittest.main()
