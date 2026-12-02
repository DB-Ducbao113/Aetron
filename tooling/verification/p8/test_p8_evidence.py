import contextlib
import io
import json
import plistlib
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

import p8_evidence as p8


class EvidenceToolTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.folder = Path(self.temp.name) / "evidence"
        p8.init(self.folder)

    def write(self, name, value):
        (self.folder / name).write_text(json.dumps(value))

    def render(self):
        with contextlib.redirect_stdout(io.StringIO()) as stdout:
            p8.report(self.folder)
        return stdout.getvalue()

    def test_default_and_host_data_do_not_become_physical_passes(self):
        manifest = p8.read_json(self.folder / "evidence.json")
        manifest["environment"] = "host_synthetic"
        manifest["artifacts"] = {"log": "raw.log"}
        (self.folder / "raw.log").write_text("private lat/lon test string")
        self.write("evidence.json", manifest)
        result = self.render()
        self.assertEqual(result.count("**NOT TESTED**"), 14)
        self.assertNotIn("private lat/lon test string", result)
        self.assertNotIn("raw.log", result)
        scenario = manifest["records"]["R01"]["scenarios"]["F01"]
        scenario.update(outcome="PASS", evidence=["log"], reason="Synthetic observation")
        self.write("evidence.json", manifest)
        with self.assertRaisesRegex(ValueError, "requires identified physical"):
            self.render()

    def test_exact_ms_missing_values_and_separate_layers(self):
        coverage = {"elapsed_active_ms": 1900, "manual_paused_ms": 200,
                    "confirmed_stationary_ms": 100, "supported_moving_ms": 999,
                    "unknown_active_ms": 801, "coverage_version": 1, "moving_availability": "partial",
                    "metric_availability": {"calories": "unavailable",
                                            "distance": "partial_estimate"}}
        self.write("R01-local.json", {
            "row_found": True, "distance_km": 0.003, "calories_kcal": 0,
            "route_match_metrics_json": {"coverage": coverage},
        })
        self.write("R01-remote.json", {
            "distance_km": 0, "processing_status": "client_finalized", "metrics_version": 2,
            "client_research_result_json": {"distance_km": 0.003, "coverage": coverage},
            "route_match_metrics_json": {"client_scientific_reconciliation": {
                "exact_replay": False, "reason": "rejected", "selected": False}},
            "user_id": "private-account-example", "filtered_route_json": ["private-trace"],
        })
        report = p8.compare(self.folder, "R01")
        local = report["stages"]["local_isar_snapshot"]
        self.assertEqual(local["supported_moving_ms"], 999)
        self.assertEqual(local["unknown_active_ms"], 801)
        self.assertEqual(local["active_partition_delta_ms"], 0)
        self.assertEqual(local["calories_kcal"], 0)
        self.assertEqual(local["metric_availability"]["calories"], "unavailable")
        self.assertEqual(local["metric_availability"]["distance"], "partial_estimate")
        self.assertEqual(local["moving_availability"], "partial")
        self.assertIsNone(local["metric_availability"]["cadence"])
        self.assertEqual(report["deltas"]["remote_minus_archive"]["distance_m"], "-3.000")
        self.assertIsNone(report["deltas"]["remote_minus_archive"]["supported_moving_ms"])
        self.assertFalse(report["canonical_worker_readback_supported"])
        for secret in ("private-account-example", "private-trace"):
            self.assertNotIn(secret, json.dumps(report))

    def test_stage_fingerprint_and_marker_domains(self):
        file = self.folder / "Synthetic.ipa"
        with ZipFile(file, "w") as bundle:
            bundle.writestr("Payload/Synthetic.app/Info.plist", plistlib.dumps({
                "CFBundleIdentifier": "local.synthetic", "CFBundleShortVersionString": "1.0",
                "CFBundleVersion": "3",
            }))
        result = p8.fingerprint(self.folder, file, Path(__file__).resolve().parents[3])
        self.assertEqual(result["artifact_sha256"], p8.digest(file))
        self.assertEqual(result["build"], "3")
        self.assertIsNone(result["codesign_verified_on_host"])
        with self.assertRaises(FileExistsError):
            p8.fingerprint(self.folder, file, Path(__file__).resolve().parents[3])
        item = p8.entry({"markers": [{"kind": "receipt", "clock": "session_monotonic",
                                     "time": 999, "epoch": "record1"}]}, False, {})
        self.assertEqual(item["markers"][0]["time"], 999)
        with self.assertRaisesRegex(ValueError, "explicit zone"):
            p8.entry({"markers": [{"kind": "capture", "clock": "device_utc_wall",
                                  "time": "2026-12-01T01:03:00"}]}, False, {})
        with self.assertRaisesRegex(ValueError, "inside the private folder"):
            p8.artifact_hashes(self.folder, {"log": "../other.log"})


if __name__ == "__main__":
    unittest.main()
