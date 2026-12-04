"""Synthetic checks for sealed FDA metadata handoff."""

import hashlib
import json
import unittest

from prepare_fda_walking_custody import prepare_handoff


def fixture():
    group = {
        "participant_group": "S001",
        "placement_pair": "iOSback_ANDROIDthigh",
        "orientation_deg": 0,
        "acquisition_folder": "syn10",
        "aligned_offerings": {"straight": ["syn11", 1], "curve": ["syn12", 1]},
        "raw_files": {
            "iPhone10/AccelerometerUncalibrated.csv": ["syn13", 1],
            "SamsungGalaxyS22/AccelerometerUncalibrated.csv": ["syn14", 1],
            "IMU_iPhone10/ref.txt": ["syn15", 1],
            "IMU_SamsungGalaxyS22/ref.txt": ["syn16", 1],
            "Walkway/session - contact.txt": ["syn17", 1],
            "Walkway/session - sensors .txt": ["syn18", 1],
        },
    }
    offers = [
        {"source_entity": entity, "version": version, "participant_group": "S001",
         "ios_placement": "back", "orientation_deg": 0, "bout": task}
        for task, (entity, version) in group["aligned_offerings"].items()
    ]
    canonical = json.dumps(offers, sort_keys=True, separators=(",", ":")).encode()
    return (
        {"groups": [group], "sensor_payloads_opened": 0},
        {"participant_to_entity_versions": {"S001": ["syn11@1", "syn12@1"]},
         "publisher_participant_groups": 1, "source_entity_versions": 2,
         "canonical_source_metadata_sha256": hashlib.sha256(canonical).hexdigest()},
    )


class FdaWalkingCustodyTest(unittest.TestCase):
    def test_assigns_six_exact_assets_to_one_custodian_acquisition(self):
        receipt, freeze = fixture()
        observation, reference, blocked = prepare_handoff(receipt, freeze)
        self.assertEqual(blocked, [])
        self.assertEqual(observation[0]["raw_iphone_accelerometer"], ["syn13", 1])
        self.assertNotIn("raw_files", observation[0])
        self.assertEqual(reference[0]["raw_support_files"]["walkway_contact"], ["syn17", 1])
        self.assertEqual(reference[0]["raw_support_files"]["walkway_sensors"], ["syn18", 1])
        self.assertEqual(reference[0]["aligned_offerings"], {"straight": ["syn11", 1], "curve": ["syn12", 1]})

    def test_blocks_entire_acquisition_without_sensors(self):
        receipt, freeze = fixture()
        receipt["groups"][0]["raw_files"].pop("Walkway/session - sensors .txt")
        receipt["groups"][0]["missing_raw_files"] = ["Walkway Sensors.txt"]
        observation, reference, blocked = prepare_handoff(receipt, freeze)
        self.assertEqual((observation, reference), ([], []))
        self.assertEqual(blocked[0]["reason"], "missing_walkway_sensors_metadata")
        self.assertEqual(len(blocked[0]["aligned_offerings"]), 2)

    def test_cannot_reclassify_role_or_silently_reuse_asset(self):
        receipt, freeze = fixture()
        receipt["groups"][0]["raw_files"]["Walkway/session - contact.txt"] = ["syn13", 1]
        with self.assertRaisesRegex(ValueError, "reuse"):
            prepare_handoff(receipt, freeze)

    def test_rejects_placement_change_against_frozen_version(self):
        receipt, freeze = fixture()
        receipt["groups"][0]["placement_pair"] = "iOSthigh_ANDROIDback"
        with self.assertRaisesRegex(ValueError, "frozen"):
            prepare_handoff(receipt, freeze)

    def test_rejects_payload_receipt(self):
        receipt, freeze = fixture()
        receipt["sensor_payloads_opened"] = 1
        with self.assertRaisesRegex(ValueError, "metadata"):
            prepare_handoff(receipt, freeze)
