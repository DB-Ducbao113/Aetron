"""Synthetic analysis invariants; no empirical accuracy is asserted."""
import math
import unittest
from summarize_final_research import scalar_summary, summarize_run
from system_benchmark.cli import _status_row


def row(key, group, error, module="outdoor"):
    return {"dataset_id": "synthetic", "session_id": key, "group_id": group,
            "module": module, "status": "EVALUATED", "metrics": {"distance": {
                "status": "EVALUATED", "mae_m": abs(error), "bias_m": error,
                "rmse_m": abs(error), "mape_pct": None}},
            "diagnostics": {"sample_n": 2, "source_change_n": 1,
                            "engine_coverage": {"gps_accepted": 2, "gps_rejected": 0}}}


class FinalSummaryTests(unittest.TestCase):
    def test_rmse_uses_squared_errors_and_correlated_views_share_weight(self):
        rows = [row(str(i), "a", 1) for i in range(10)] + [row("b", "b", -3)]
        result = scalar_summary(rows, "distance", "m")
        self.assertEqual(result["mae_m"], 2)
        self.assertEqual(result["bias_m"], -1)
        self.assertAlmostEqual(result["rmse_m"], math.sqrt(5))
        self.assertIsNone(result["mape_pct"])
        self.assertEqual(result["mae_m_physical_groups"], 2)

    def test_absent_endpoint_is_unsupported_not_zero(self):
        result = scalar_summary([], "steps", "steps")
        self.assertEqual(result["status"], "NOT_SUPPORTED")
        self.assertIsNone(result["mae_steps"])

    def test_execution_failure_remains_unavailable_with_no_numeric_score(self):
        failed = {"status": "ENGINE_FAILURE", "metrics": {}}
        result = scalar_summary([failed], "distance", "m")
        self.assertEqual(result["status"], "UNAVAILABLE")
        self.assertIsNone(result["mae_m"])

    def test_source_diagnostics_count_original_session_once(self):
        rows = [row("a", "a", 1), row("a", "a", 1, "coverage")]
        result = summarize_run({"results": rows, **{key: "synthetic" for key in (
            "run_id", "engine_commit", "configuration_hash", "benchmark_version",
            "methodology_hash", "scoring_source_sha256", "dataset_manifest_hash")}})
        self.assertEqual(result["source_units"], 1)
        self.assertEqual(result["attempted_module_units"], 2)
        self.assertEqual(result["datasets"]["synthetic"]["observational_diagnostics"]["source_change_n"], 1)
        self.assertEqual(result["datasets"]["synthetic"]["physical_source_ownership_accuracy"], "NOT_SUPPORTED")

    def test_reference_tiers_are_reported_separately_for_the_same_ride(self):
        phase, phase_code = row("a", "ride", 1), row("b", "ride", 9)
        phase["reference_tier"], phase_code["reference_tier"] = "phase", "phase_code"
        result = summarize_run({"results": [phase, phase_code], **{key: "synthetic" for key in (
            "run_id", "engine_commit", "configuration_hash", "benchmark_version",
            "methodology_hash", "scoring_source_sha256", "dataset_manifest_hash")}})
        tiers = result["datasets"]["synthetic"]["modules"]["outdoor"]["reference_tiers"]
        self.assertEqual(tiers["phase"]["mae_m"], 1)
        self.assertEqual(tiers["phase_code"]["mae_m"], 9)
        self.assertEqual(tiers["phase"]["mae_m_physical_groups"], 1)
        self.assertEqual(result["datasets"]["synthetic"]["modules"]["outdoor"]["distance"]["mae_m"], 5)

    def test_real_unsupported_status_rows_preserve_supported_diagnostics(self):
        supported = row("a", "a", 1)
        unsupported = _status_row(supported, "indoor", "NOT_SUPPORTED", "No reference")
        for rows in ([unsupported, supported], [supported, unsupported], [unsupported]):
            with self.subTest(rows=rows):
                result = summarize_run({"results": rows, **{key: "synthetic" for key in (
                    "run_id", "engine_commit", "configuration_hash", "benchmark_version",
                    "methodology_hash", "scoring_source_sha256", "dataset_manifest_hash")}})
                diagnostics = result["datasets"]["synthetic"]["observational_diagnostics"]
                self.assertEqual(diagnostics["sample_n"], 2 if supported in rows else 0)
                self.assertEqual(result["source_units"], 1)
                self.assertEqual(result["status_counts"]["NOT_SUPPORTED"], 1)


if __name__ == "__main__":
    unittest.main()
