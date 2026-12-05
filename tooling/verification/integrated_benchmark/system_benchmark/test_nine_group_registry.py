"""Synthetic contracts for the two additional *scoped* original-data sources.

No synthetic observation is part of a scientific score. Tests deliberately
require missing measurement modalities to stay NOT_SUPPORTED/NOT_TESTED rather
than manufacture a coherent full Record/native workout from unlike sources.
"""

from __future__ import annotations

import csv
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

from tooling.verification.integrated_benchmark.system_benchmark import datasets


class NineGroupRegistration(unittest.TestCase):
    def test_existing_seven_unchanged_and_two_scoped_groups_added(self):
        old = ("caramaschi", "tu-wien-walking", "tu-wien-cycling",
               "shl-running", "ciod", "har-pmd", "advio")
        self.assertEqual(datasets.DATASET_IDS[:7], old)
        self.assertEqual(datasets.DATASET_IDS[7:9], ("oxford-wpd", "hervanta"))
        self.assertEqual(set(datasets.LOADERS), set(datasets.DATASET_IDS[:9]))
        self.assertEqual(datasets.MODULES["oxford-wpd"], "steps")
        self.assertEqual(datasets.MODULES["hervanta"], "stationary")
        for ident in ("oxford-wpd", "hervanta"):
            source = datasets._registry()[datasets.TITLES[ident]]
            self.assertEqual(source["local_audit"]["status"], "READY_SCOPED_EXPOSED")
            self.assertEqual(source["independent_eligibility"], "not_approved")
            self.assertFalse(source["local_audit"]["independent_eligible"])
        self.assertEqual(datasets._source_file(Path("/tmp/store"), "oxford-wpd"),
                         Path("/tmp/store/oxford_wpd_validation_20261118/validation"))
        self.assertEqual(datasets._source_file(Path("/tmp/store"), "hervanta"),
                         Path("/tmp/store/grenier_hervanta_20261130/hervanta-selected.zip"))

    def test_missing_new_groups_do_not_claim_ready(self):
        with tempfile.TemporaryDirectory() as directory:
            inventory = {row["dataset_id"]: row
                         for row in datasets.inventory(Path(directory))}
            for dataset in ("oxford-wpd", "hervanta"):
                self.assertEqual(inventory[dataset]["status"], "MISSING")
                self.assertEqual(inventory[dataset]["designation"], "EXPOSED_DEVELOPMENT")
                self.assertFalse(inventory[dataset]["independent_eligible"])


class OxfordOriginalTrace(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.directory = self.root / "oxford_wpd_validation_20261118/validation"
        self.directory.mkdir(parents=True)

    def tearDown(self):
        self.temp.cleanup()

    def write_traces(self, *, corrupt: bool = False):
        for person in ("user1", "user2"):
            for placement in ("armband", "backpocket", "bag", "frontpocket",
                              "hand", "neckpouch"):
                path = self.directory / f"{person}_{placement}_1506423438471.csv"
                with path.open("w", newline="") as source:
                    writer = csv.writer(source)
                    writer.writerows([
                        # col4 author's ALGORITHM; col5 evaluator REFERENCE;
                        # col6 original author HARDWARE (only user2 changing).
                        [1_000_000_000, 1, 2, 3, 500, 5, 0],
                        [1_010_000_000, 2, 2, 3, 900, 6,
                         1 if person == "user2" else 0],
                        [1_020_000_000 if not corrupt else 999_999_999, 3, 2, 3,
                         1200, 7, 2 if person == "user2" else 0],
                    ])

    def test_real_source_fields_truth_firewall_and_batched_counter_time(self):
        self.write_traces()
        sessions = list(datasets.iter_sessions(self.root, "oxford-wpd"))
        self.assertEqual(len(sessions), 12)
        self.assertEqual(len({session["group_id"] for session in sessions}), 2)
        self.assertEqual({session["participant_id"] for session in sessions},
                         {"user1", "user2"})
        self.assertEqual(sum(session["channels"]["native_steps"] for session in sessions), 6)
        for item in sessions:
            self.assertEqual(item["designation"], "EXPOSED_DEVELOPMENT")
            self.assertTrue(item["component_only"])
            self.assertEqual(item["activity"], "walking")
            self.assertEqual(item["device_id"], "Samsung S6")
            self.assertIsNone(item["truth"]["distance_m"])
            self.assertEqual(item["truth"]["steps"], 2)  # reference DEVICE delta
            self.assertEqual(item["truth"]["steps_reference_kind"],
                             "author_ground_truth_device_not_manual")
            self.assertEqual(item["scoped_support"]["independent_manual_steps"],
                             "NOT_SUPPORTED")
            self.assertEqual(item["scoped_support"]["physical_transitions"],
                             "NOT_TESTED")
            self.assertEqual(item["scoped_support"]["indoor_distance"],
                             "NOT_SUPPORTED")
            self.assertFalse(item["truth"]["indoor_reference_verified"])
            self.assertEqual(item["truth"]["environment_labels"], [])
            self.assertEqual(item["truth"]["transitions"], [])
            imu = [row for row in item["events"] if row["type"] == "imu"]
            steps = [row for row in item["events"] if row["type"] == "steps"]
            self.assertEqual([row["timestamp_ms"] for row in imu], [0, 10, 20])
            self.assertEqual(imu[1]["acceleration_mps2"], [2.0, 2.0, 3.0])
            self.assertTrue(all("native_step_count" not in row for row in imu))
            self.assertTrue(all(row["timestamp_ms"] >= 0 for row in item["events"]))
            self.assertTrue(all("ground_truth" not in row for row in item["events"]))
            if item["participant_id"] == "user2":
                self.assertEqual([row["native_step_count"] for row in steps], [1, 2])
                self.assertEqual([row["timestamp_ms"] for row in steps], [10, 20])
                self.assertTrue(all(row["sensor_capture_timestamp_ms"] is None
                                    for row in steps))
                self.assertEqual(item["scoped_support"]["reference_device_step_count"],
                                 "COMPONENT_ONLY")
            else:
                self.assertEqual(steps, [])
                self.assertEqual(item["scoped_support"]["reference_device_step_count"],
                                 "NOT_SUPPORTED")
            # No fake native value 500, 900 or 1200 from algorithm col4.
            self.assertFalse(any(row.get("native_step_count") in {500, 900, 1200}
                                 for row in item["events"]))

    def test_cannot_invent_counter_or_reorder_source_capture(self):
        self.write_traces(corrupt=True)
        with self.assertRaisesRegex(ValueError, "source clock"):
            list(datasets.iter_sessions(self.root, "oxford-wpd"))

    def test_roster_cannot_silently_drop_participants(self):
        self.write_traces()
        next(self.directory.glob("user1_*.csv")).unlink()
        with self.assertRaisesRegex(ValueError, "roster"):
            list(datasets.iter_sessions(self.root, "oxford-wpd"))


class HervantaOriginalStationary(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.archive = (self.root /
                        "grenier_hervanta_20261130/hervanta-selected.zip")
        self.archive.parent.mkdir(parents=True)

    def tearDown(self):
        self.temp.cleanup()

    def write_zip(self, *, bad_fix: bool = False, short: bool = False):
        with ZipFile(self.archive, "w") as archive:
            for device, start in (
                ("GooglePixel7", "20230217095501"),
                ("OnePlusNord2", "20230303105504"),
                ("SamsungA52", "20230317141230"),
            ):
                lines = [
                    f"Fix,FLP,61.4492,23.8562,160.0,0.05,"
                    f"{(-1 if bad_fix else 4.0)},40,1676620500000{'' if not short else ''}\n"
                ]
                for index in range(1, 62 if not short else 3):
                    lines.append(
                        f"Fix,FLP,61.4492,23.8562,160.0,0.05,"
                        f"4.0,40,{1676620500000+1000*index}\n")
                archive.writestr(
                    f"Android_GNSS_Dataset_Hervanta/S1_static/raw/"
                    f"log_{device}_{start}.txt", "".join(lines),
                )

    def test_zero_distance_is_author_static_not_wheel_or_a_workout(self):
        self.write_zip()
        sessions = list(datasets.iter_sessions(self.root, "hervanta"))
        self.assertEqual(len(sessions), 3)
        self.assertEqual(len({session["group_id"] for session in sessions}), 3)
        for item in sessions:
            self.assertEqual(item["activity"], "stationary")
            self.assertEqual(item["platform"], "android")
            self.assertTrue(item["component_only"])
            self.assertEqual(item["truth"]["distance_m"], 0.0)
            self.assertIsNone(item["truth"]["steps"])
            self.assertEqual(item["truth"]["distance_reference_kind"],
                             "publisher_static_scenario_not_wheel")
            self.assertEqual(item["truth"]["environment_labels"], [])
            self.assertEqual(item["truth"]["transitions"], [])
            self.assertFalse(item["channels"]["native_steps"])
            self.assertFalse(item["channels"]["native_distance"])
            self.assertEqual(item["scoped_support"]["outdoor_moving_distance"],
                             "NOT_SUPPORTED")
            self.assertEqual(item["scoped_support"]["physical_transitions"],
                             "NOT_TESTED")
            self.assertEqual(len(item["events"]), 61)
            self.assertEqual([row["timestamp_ms"] for row in
                              (item["events"][0], item["events"][-1])],
                             [0, 60_000])
            for row in item["events"]:
                self.assertEqual(row["type"], "gps")
                self.assertEqual(row["horizontal_accuracy_m"], 4.0)
                self.assertNotIn("native_step_count", row)
                self.assertNotIn("truth", row)
                self.assertNotIn("label", row)

    def test_reject_short_or_invalid_original_flp_window(self):
        self.write_zip(short=True)
        with self.assertRaisesRegex(ValueError, "60-second"):
            list(datasets.iter_sessions(self.root, "hervanta"))
        self.write_zip(bad_fix=True)
        with self.assertRaisesRegex(ValueError, "invalid observed location"):
            list(datasets.iter_sessions(self.root, "hervanta"))


if __name__ == "__main__":
    unittest.main()
