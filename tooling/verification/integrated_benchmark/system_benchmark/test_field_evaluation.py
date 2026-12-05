"""Synthetic importer/schema tests only: no measured field performance claims."""

from copy import deepcopy
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from field_evaluation import import_field, validate_field


def field(platform="ios"):
    return {
        "schema_version": "1.0", "dataset_id": "future-field-study",
        "session_id": "trial-1", "recording_id": "record-1",
        "group_id": "person-1/course-1", "participant_id": "person-1",
        "device_id": "phone-1", "platform": platform, "activity": "walking",
        "evaluation_domain": "field_evaluation", "designation": "INDEPENDENT_FIELD",
        "recording_duration_ms": 12000,
        "sensor_provenance": {"capture_software": "field-app/version-1",
                              "clock_domain": "recording_elapsed_ms",
                              "recording_evidence_id": "capture-log-1"},
        "channels": {
            "gps": {"available": True, "origin": "phone_native",
                    "native_api": "CoreLocation" if platform == "ios" else "FusedLocationProvider",
                    "source_device_id": "phone-1"},
            "imu": {"available": True, "origin": "phone_native",
                    "native_api": "CoreMotion" if platform == "ios" else "SensorManager",
                    "source_device_id": "phone-1"},
            "native_steps": {"available": False, "reason": "not_recorded"},
        },
        "events": [
            {"timestamp_ms": 100, "type": "gps", "latitude": 10.0,
             "longitude": 106.0, "horizontal_accuracy_m": 8},
            {"timestamp_ms": 200, "type": "imu", "acceleration_mps2": [0, 1, 9.81]},
        ],
        "references": {
            "wheel": {"distance_m": 100.25, "scope": "whole_recording",
                      "wheel_id": "wheel-1", "observer_id": "operator-1",
                      "measurement_method": "measuring_wheel", "evidence_id": "wheel-log-1",
                      "independent_from_app": True,
                      "calibration": {"status": "calibrated", "evidence_id": "cal-log-1"}},
            "steps": {"count": 120, "scope": "whole_recording",
                      "observer_id": "step-counter", "measurement_method": "manual_count",
                      "evidence_id": "manual-log-1", "independent_from_app": True},
            "transitions": {"observer_id": "door-observer",
                            "measurement_method": "observer_live_timestamp",
                            "evidence_id": "door-log-1", "independent_from_app": True,
                            "clock_alignment": "common start marker",
                            "events": [
                                {"timestamp_ms": 4000, "timestamp_basis": "observer_physical",
                                 "from_environment": "indoor", "to_environment": "outdoor"},
                                {"timestamp_ms": 9000, "timestamp_basis": "observer_physical",
                                 "from_environment": "outdoor", "to_environment": "indoor"},
                            ]},
        },
    }


class ValidFieldTests(unittest.TestCase):
    def test_observer_whole_scene_references_enable_only_matching_wheel_course(self):
        data = field()
        data["references"].pop("transitions")
        scene = {
            "measurement_method": "observer_whole_recording",
            "environment": "indoor", "observer_id": "observer-1",
            "evidence_id": "room-log", "independent_from_app": True,
        }
        data["references"] = {"scene": scene, **data["references"]}
        parsed = validate_field(data)
        self.assertTrue(parsed["truth"]["indoor_reference_verified"])
        self.assertNotIn("outdoor_reference_verified", parsed["truth"])
        self.assertEqual(parsed["truth"]["whole_recording_environment"], "indoor")
        self.assertEqual(parsed["truth"]["distance_m"], 100.25)
        data["references"]["wheel"]["scope"] = "bounded_course"
        data["references"]["wheel"]["start_timestamp_ms"] = 0
        data["references"]["wheel"]["end_timestamp_ms"] = 12000
        bounded = validate_field(data)
        self.assertNotIn("indoor_reference_verified", bounded["truth"])
        self.assertNotIn("distance_m", bounded["truth"])
        data["references"].pop("wheel")
        no_wheel = validate_field(data)
        self.assertNotIn("indoor_reference_verified", no_wheel["truth"])

    def test_whole_scene_conflicts_with_observed_mixed_transitions(self):
        data = field()
        data["references"]["scene"] = {
            "measurement_method": "observer_whole_recording",
            "environment": "outdoor", "observer_id": "observer-1",
            "evidence_id": "scene-evidence", "independent_from_app": True,
        }
        with self.assertRaisesRegex(ValueError, "conflicts"):
            validate_field(data)

    def test_ios_schema_deep_copy_independent_oracle(self):
        original = field()
        kept = deepcopy(original)
        parsed = validate_field(original)
        self.assertEqual(original, kept)
        self.assertEqual(parsed["events"], original["events"])
        self.assertEqual(parsed["channels"], original["channels"])
        self.assertEqual(parsed["references"], original["references"])
        self.assertEqual(parsed["truth"]["distance_m"], 100.25)
        self.assertEqual(parsed["truth"]["steps"], 120)
        self.assertEqual(parsed["truth"]["transitions"], original["references"]["transitions"]["events"])
        self.assertEqual(parsed["group_id"], "person-1/course-1")
        self.assertEqual(parsed["evaluation_domain"], "field_evaluation")
        parsed["truth"]["transitions"][0]["timestamp_ms"] = 17
        self.assertEqual(original["references"]["transitions"]["events"][0]["timestamp_ms"], 4000)
        self.assertTrue(all("truth" not in event for event in parsed["events"]))

    def test_android_json_roundtrip_preserves_exact_event_order(self):
        original = field("android")
        original["events"].reverse()
        with TemporaryDirectory() as temp:
            file = Path(temp) / "field.json"
            file.write_text(json.dumps(original), encoding="utf-8")
            parsed = import_field(file)
        self.assertEqual(parsed["platform"], "android")
        self.assertEqual(parsed["events"], original["events"])
        self.assertEqual(parsed["channels"]["gps"]["native_api"], "FusedLocationProvider")
        self.assertEqual(parsed["channels"]["imu"]["native_api"], "SensorManager")
        self.assertFalse(parsed["channels"]["native_steps"]["available"])

    def test_zero_wheel_and_manual_steps_are_real_observations(self):
        data = field()
        data["references"]["wheel"]["distance_m"] = 0
        data["references"]["steps"]["count"] = 0
        parsed = validate_field(data)
        self.assertEqual(parsed["truth"]["distance_m"], 0)
        self.assertEqual(parsed["truth"]["steps"], 0)

    def test_missing_categories_never_fabricated(self):
        data = field()
        data["references"] = {"steps": data["references"]["steps"]}
        parsed = validate_field(data)
        self.assertEqual(parsed["truth"], {"steps": 120})

    def test_bounded_course_and_manual_interval_not_whole_recording(self):
        data = field()
        data["references"]["wheel"].update(scope="bounded_course",
                                           start_timestamp_ms=1000, end_timestamp_ms=5000)
        data["references"]["steps"].update(scope="bounded_interval",
                                           start_timestamp_ms=2000, end_timestamp_ms=4500)
        parsed = validate_field(data)
        self.assertNotIn("distance_m", parsed["truth"])
        self.assertNotIn("steps", parsed["truth"])
        self.assertEqual(len(parsed["truth"]["transitions"]), 2)
        self.assertEqual(parsed["references"], data["references"])

    def test_actual_capture_failure_can_have_empty_events(self):
        data = field()
        data["events"] = []
        data["channels"] = {"gps": {"available": False, "reason": "permission_denied"}}
        parsed = validate_field(data)
        self.assertEqual(parsed["events"], [])
        self.assertFalse(parsed["channels"]["gps"]["available"])

    def test_declared_external_sensor_keeps_provider_and_ownership(self):
        data = field()
        data["channels"]["external_hr"] = {"available": True, "origin": "external",
                                             "provider": "external-monitor", "source_device_id": "sensor-2"}
        data["events"].append({"timestamp_ms": 230, "type": "external_hr", "bpm": 90})
        parsed = validate_field(data)
        self.assertEqual(parsed["channels"]["external_hr"]["source_device_id"], "sensor-2")


class InvalidFieldTests(unittest.TestCase):
    def assert_bad(self, data, message=None):
        with self.assertRaisesRegex(ValueError, message or "."):
            validate_field(data)

    def test_no_independent_reference(self):
        data = field()
        data["references"] = {}
        self.assert_bad(data, "independently measured reference")

    def test_null_reference_claim_rejected(self):
        for kind in ("wheel", "steps", "transitions"):
            data = field()
            data["references"][kind] = None
            with self.subTest(kind=kind):
                self.assert_bad(data, f"references.{kind}")

    def test_missing_claimed_distance_count_or_observer(self):
        for kind, name in (("wheel", "distance_m"), ("steps", "count"),
                           ("transitions", "observer_id")):
            data = field()
            del data["references"][kind][name]
            with self.subTest(kind=kind):
                self.assert_bad(data)

    def test_independence_must_be_explicit(self):
        for kind in ("wheel", "steps", "transitions"):
            for value in (False, None):
                data = field()
                data["references"][kind]["independent_from_app"] = value
                with self.subTest(kind=kind, value=value):
                    self.assert_bad(data, "independent_from_app")

    def test_untraceable_and_uncalibrated_wheel_claims_rejected(self):
        for calibration in (None, {"status": "uncalibrated", "evidence_id": "log"},
                            {"status": "calibrated", "evidence_id": ""}):
            data = field()
            data["references"]["wheel"]["calibration"] = calibration
            self.assert_bad(data, "calibration")

    def test_map_or_app_distance_cannot_be_called_wheel_reference(self):
        data = field()
        data["references"]["wheel"]["measurement_method"] = "google_maps"
        self.assert_bad(data, "measuring_wheel")

    def test_negative_boolean_and_nonfinite_references_rejected(self):
        for value in (-1, float("inf"), float("nan"), True):
            data = field()
            data["references"]["wheel"]["distance_m"] = value
            with self.subTest(value=str(value)):
                self.assert_bad(data)

    def test_unbounded_whole_recording_claim_rejected(self):
        data = field()
        data["references"]["steps"]["start_timestamp_ms"] = 100
        self.assert_bad(data, "whole_recording")

    def test_bounded_reference_requires_real_in_bounds_endpoints(self):
        data = field()
        data["references"]["steps"].update(scope="bounded_interval",
                                           start_timestamp_ms=2000, end_timestamp_ms=13000)
        self.assert_bad(data, "exceeds recording_duration_ms")
        data["references"]["steps"]["end_timestamp_ms"] = 1000
        self.assert_bad(data, "end must exceed start")

    def test_missing_or_inferred_observer_time_rejected(self):
        for timestamp, basis in ((None, "observer_physical"), (2000, "sample_index"),
                                 (2000, "inferred")):
            data = field()
            mark = data["references"]["transitions"]["events"][0]
            mark["timestamp_ms"] = timestamp
            mark["timestamp_basis"] = basis
            with self.subTest(timestamp=timestamp, basis=basis):
                self.assert_bad(data)

    def test_reversed_or_equal_observer_times_rejected(self):
        data = field()
        data["references"]["transitions"]["events"][1]["timestamp_ms"] = 4000
        self.assert_bad(data, "strictly increase")

    def test_observer_must_supply_direction_and_clock_alignment(self):
        for alignment in ("", "unknown", "unsynchronized"):
            data = field()
            data["references"]["transitions"]["clock_alignment"] = alignment
            with self.subTest(alignment=alignment):
                self.assert_bad(data)
        data = field()
        data["references"]["transitions"]["events"][0]["to_environment"] = "indoor"
        self.assert_bad(data, "direction")

    def test_raw_truth_and_engine_outputs_rejected(self):
        for key in ("truth", "ground_truth", "engine_result", "reference_steps"):
            data = field()
            data[key] = {"distance_m": 500}
            with self.subTest(key=key):
                self.assert_bad(data, "Raw field JSON")

    def test_nested_oracle_event_payload_rejected(self):
        for payload in ({"reference_distance_m": 100}, {"payload": {"manual_steps": 9}},
                        {"ground_truth": 1}, {"to_environment": "outdoor"},
                        {"sensor": {"oracle_label": "indoor"}}):
            data = field()
            data["events"][0].update(payload)
            with self.subTest(payload=payload):
                self.assert_bad(data, "Ground truth / reference leak")

    def test_sensor_capture_and_channel_oracle_leaks_rejected(self):
        data = field()
        data["channels"]["gps"]["reference_distance_m"] = 100
        self.assert_bad(data, "Ground truth / reference leak")
        data = field()
        data["sensor_provenance"]["truth"] = {"label": "indoor"}
        self.assert_bad(data, "Ground truth / reference leak")

    def test_unavailable_sensor_cannot_emit_events(self):
        data = field()
        data["channels"]["gps"] = {"available": False, "reason": "permission_denied"}
        self.assert_bad(data, "unavailable sensor")

    def test_bad_channel_availability_or_native_provenance(self):
        data = field()
        data["channels"]["gps"]["available"] = "yes"
        self.assert_bad(data, "available must be boolean")
        data = field()
        data["channels"]["gps"].pop("native_api")
        self.assert_bad(data, "native_api")
        data = field()
        data["channels"]["gps"]["source_device_id"] = "other-phone"
        self.assert_bad(data, "source_device_id")

    def test_ios_api_cannot_be_claimed_as_android_native_and_vice_versa(self):
        data = field("android")
        data["channels"]["gps"]["native_api"] = "CoreLocation"
        self.assert_bad(data, "contradicts platform")
        data = field()
        data["channels"]["imu"]["native_api"] = "SensorManager"
        self.assert_bad(data, "contradicts platform")

    def test_missing_sensor_provenance_and_clock_rejected(self):
        data = field()
        data["sensor_provenance"].pop("recording_evidence_id")
        self.assert_bad(data, "recording_evidence_id")
        data = field()
        data["sensor_provenance"]["clock_domain"] = "sample_index"
        self.assert_bad(data, "clock_domain")
        data = field()
        data["events"][0]["timestamp_ms"] = None
        self.assert_bad(data, "timestamp_ms")

    def test_historical_data_or_domain_cannot_masquerade_as_field(self):
        data = field()
        data["evaluation_domain"] = "system_benchmark"
        self.assert_bad(data, "evaluation_domain")
        data = field()
        data["dataset_id"] = "caramaschi"
        self.assert_bad(data, "Historical")

    def test_simulated_platform_rejected(self):
        data = field()
        data["platform"] = "simulated"
        self.assert_bad(data, "platform")

    def test_nonfinite_json_and_duplicate_keys_rejected(self):
        data = field()
        with TemporaryDirectory() as temp:
            file = Path(temp) / "bad.json"
            data["events"][0]["latitude"] = float("nan")
            file.write_text(json.dumps(data), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Invalid nonfinite JSON"):
                import_field(file)
            file.write_text('{"schema_version":"1.0","schema_version":"1.0"}', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
                import_field(file)

    def test_import_field_requires_path(self):
        with self.assertRaises(TypeError):
            import_field("field.json")


if __name__ == "__main__":
    unittest.main()
