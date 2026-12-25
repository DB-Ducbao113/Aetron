"""Deterministic readiness-gate tests. Fixtures never represent real sensor truth."""

import hashlib
import json
import tempfile
import unittest
from pathlib import Path

from system_benchmark_readiness import REGISTRY, assess, main, validate_registry


class ReadinessGateTests(unittest.TestCase):
    def _registry(self):
        return json.loads(REGISTRY.read_text(encoding="utf-8"))

    def test_owner_authorizes_all_nine_scoped_groups_without_holdout(self):
        report = assess(self._registry(), registry_sha256="synthetic-test")
        scoped = report["scoped_system_benchmark"]
        self.assertTrue(scoped["authorized"])
        self.assertEqual(len(scoped["approved_dataset_groups"]), 9)
        self.assertFalse(scoped["independent_holdout_required"])
        self.assertFalse(scoped["algorithm_superiority_required"])
        self.assertFalse(scoped["complete_dataset_coverage_required"])
        self.assertEqual(scoped["unsupported_metric_status"], "NOT_SUPPORTED")
        self.assertEqual(scoped["remaining_screening"], ["FITREC", "TAMPERE_NANTES_2024"])

    def test_actual_historical_roster_stays_nonindependent(self):
        registry = self._registry()
        raw = REGISTRY.read_bytes()
        report = assess(registry, registry_sha256=hashlib.sha256(raw).hexdigest())
        self.assertEqual(report["historical_dataset_groups"], 27)
        self.assertEqual(report["historical_status_counts"]["READY_SCOPED_EXPOSED"], 9)
        self.assertEqual(report["official_system_benchmark"]["decision"], "HOLD")
        self.assertFalse(report["official_system_benchmark"]["authorized"])
        self.assertEqual(report["field_evaluation"]["decision"], "NOT_TESTED")
        self.assertTrue(report["scoped_development_endpoints"]
                        ["walking_distance_wheel_or_rtk"]["supported_for_scoped_development"])
        self.assertFalse(report["scoped_development_endpoints"]
                         ["running_independent_distance"]["supported_for_scoped_development"])
        self.assertFalse(report["scoped_development_endpoints"]
                         ["complete_record_isar_cloud_worker_replay"]["supported_for_scoped_development"])
        self.assertFalse(any(row["independent_system_evidence"]
                             for row in report["scoped_development_endpoints"].values()))

    def test_changing_exposed_label_to_independent_fails_closed(self):
        registry = self._registry()
        registry["historical_sources"][0]["independent_eligibility"] = "approved"
        with self.assertRaisesRegex(ValueError, "exposure"):
            validate_registry(registry)
        registry = self._registry()
        registry["historical_sources"][0]["local_audit"]["independent_eligible"] = True
        with self.assertRaisesRegex(ValueError, "independent"):
            validate_registry(registry)
        registry = self._registry()
        registry["historical_sources"][0]["local_audit"]["split"] = "protected_holdout"
        with self.assertRaisesRegex(ValueError, "split"):
            validate_registry(registry)

    def test_ready_requires_reference_and_metrics(self):
        registry = self._registry()
        registry["historical_sources"][0]["local_audit"]["reference"] = None
        with self.assertRaisesRegex(ValueError, "reference"):
            validate_registry(registry)
        registry = self._registry()
        registry["historical_sources"][0]["local_audit"]["eligible_metrics"] = []
        with self.assertRaisesRegex(ValueError, "metrics"):
            validate_registry(registry)

    def test_ambiguous_rights_do_not_promote_exposed_source(self):
        registry = self._registry()
        entry = next(e for e in registry["historical_sources"]
                     if e["dataset"] == "ShakeUnlock")
        entry["local_audit"]["redistribution_approved"] = True
        with self.assertRaisesRegex(ValueError, "rights"):
            validate_registry(registry)
        registry = self._registry()
        entry = next(e for e in registry["historical_sources"]
                     if e["dataset"] == "ShakeUnlock")
        entry["local_audit"]["status"] = "READY_SCOPED_EXPOSED"
        with self.assertRaisesRegex(ValueError, "unapproved rights"):
            validate_registry(registry)

    def test_unverified_directory_cannot_claim_valid_units(self):
        registry = self._registry()
        entry = next(e for e in registry["historical_sources"]
                     if e["local_audit"]["status"] == "PRESENT_UNVERIFIED")
        entry["local_audit"]["valid_units"] = 42
        with self.assertRaisesRegex(ValueError, "unverified payload"):
            validate_registry(registry)

    def test_cli_persists_report_but_fail_gate_is_nonzero(self):
        with tempfile.TemporaryDirectory() as temporary:
            target = Path(temporary) / "report.json"
            self.assertEqual(main(["--output", str(target)]), 0)
            report = json.loads(target.read_text())
            self.assertEqual(report["official_system_benchmark"]["decision"], "HOLD")
            self.assertEqual(main(["--output", str(target), "--require-official-ready"]), 2)
            self.assertTrue(target.exists())

    def test_bad_registry_is_reported_without_scoring(self):
        with tempfile.TemporaryDirectory() as temporary:
            registry = Path(temporary) / "invalid.json"
            registry.write_text('{"historical_sources": []}')
            self.assertEqual(main(["--registry", str(registry)]), 2)
            registry.write_text("{ malformed")
            self.assertEqual(main(["--registry", str(registry)]), 2)


if __name__ == "__main__":
    unittest.main()
