#!/usr/bin/env python3
"""Deterministic regression suite for app_validation_eval.py (AV-01 through AV-04)."""

from __future__ import annotations

import json
import math
from pathlib import Path
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import app_validation_eval as ave  # noqa: E402


class AppValidationEvalV2Test(unittest.TestCase):
    def test_quality_aware_field_policy_does_not_impose_legacy_targets(self):
        payload = {"runtime_commit": "a" * 40, "trials": [
            {"trial_id": str(i), "activity_mode": "running",
             "route_reference_method": "surveyed_wheel", "reference_distance_m": 100,
             "aetron_source": {"kind": "inline", "outputs": {"distance_m": 120}}}
            for i in range(2)]}
        report = ave.evaluate_suite(payload, descriptive_only=True)
        self.assertEqual(20, report['by_mode']['running']['distance']['mape_pct'])
        self.assertIsNone(report['by_mode']['running']['distance']['target_mape_pct'])
        self.assertIsNone(report['any_mode_failed_or_exceeded_target'])
        self.assertFalse(report['global_application_pass'])
        self.assertTrue(all(g['distance']['target_mape_pct'] is None for g in report['grouped_aggregates']))

    def test_runtime_identity_is_explicit_for_new_field_suites(self):
        for revision in [None, "ee12eb0" + "0" * 33]:
            with self.subTest(revision=revision):
                report = ave.evaluate_suite({"runtime_commit": revision, "trials": []})
                self.assertEqual(report["frozen_runtime_commit"], revision)
                self.assertEqual(report["runtime_identity_basis"], "declared_input_unverified")
                self.assertEqual(report["ec_p6_03_active_defect"], "NOT_REASSESSED")
                self.assertFalse(report["global_application_pass"])
        legacy = ave.evaluate_suite({"trials": []})
        self.assertEqual(legacy["frozen_runtime_commit"], ave.p8.RUNTIME)
        self.assertEqual(legacy["ec_p6_03_active_defect"], "FAIL")

    def test_rejects_malformed_runtime_and_incompatible_p8_extraction(self):
        for revision in [True, 123, "main", "ee12eb0", "z" * 40]:
            with self.subTest(revision=revision), self.assertRaises(ValueError):
                ave.evaluate_suite({"runtime_commit": revision, "trials": []})
        with self.assertRaisesRegex(ValueError, "p8_private_dir"):
            ave.evaluate_suite({
                "runtime_commit": "a" * 40,
                "trials": [{"trial_id": "new-build", "aetron_source": {"kind": "p8_private_dir"}}],
            })

    def test_new_runtime_trial_integrity_preserves_observed_failures_without_legacy_defect(self):
        trials = [
            {"trial_id": "missing", "activity_mode": "walking", "aetron_source": {"kind": "inline", "outputs": {}}},
            {"trial_id": "mismatch", "activity_mode": "running", "aetron_source": {
                "kind": "inline", "outputs": {"integrity_checks": {"distance": {"expected": 1, "observed": 2}}},
            }},
        ]
        for revision in [None, "a" * 40]:
            report = ave.evaluate_suite({"runtime_commit": revision, "trials": trials})
            self.assertTrue(all(t["data_integrity"]["ec_p6_03_active_defect"] == "NOT_REASSESSED" for t in report["trials"]))
            self.assertEqual(report["trials"][1]["data_integrity"]["status"], "FAIL")
        legacy = ave.evaluate_suite({"trials": trials})
        self.assertTrue(all(t["data_integrity"]["ec_p6_03_active_defect"] == "FAIL" for t in legacy["trials"]))

    # --- AV-01: Matched step-count intervals ---

    def test_av01_matched_sub_bout_steps_vs_full_workout(self):
        """Required AV-01 regression: ref sub-bout 100, AETRON sub-bout 102, full workout 1200 -> 2% APE."""
        trial_matched = {
            "trial_id": "av01-subbout-matched",
            "activity_mode": "walking",
            "route_reference_method": "measured_athletics_track",
            "protocol_identity": "controlled_walking",
            "measurement_support": "sub_bout_manual_steps",
            "reference_step_interval": {
                "interval_id": "F03-bout-1",
                "interval_type": "sub_bout",
                "start_ms": 60000,
                "end_ms": 120000,
                "reference_steps": 100,
                "duration_sec": 60.0,
            },
            "aetron_source": {
                "kind": "inline",
                "outputs": {
                    "full_workout_steps": 1200,
                    "step_intervals": [
                        {
                            "interval_id": "F03-bout-1",
                            "interval_type": "sub_bout",
                            "start_ms": 60000,
                            "end_ms": 120000,
                            "aetron_steps": 102,
                        }
                    ],
                },
            },
        }
        res_ok = ave.evaluate_trial(trial_matched)
        st = res_ok["independent_metrics"]["steps"]
        self.assertEqual(st["status"], "EVALUATED")
        self.assertEqual(st["reference"], 100.0)
        self.assertEqual(st["estimated"], 102.0)
        self.assertEqual(st["absolute_error"], 2.0)
        self.assertEqual(st["absolute_percentage_error_pct"], 2.0)
        self.assertEqual(st["full_workout_aetron_steps"], 1200)

        # Without matched AETRON sub-bout: MUST return INCOMPATIBLE_INTERVAL and NO APE!
        trial_unmatched = {
            **trial_matched,
            "trial_id": "av01-subbout-unmatched",
            "aetron_source": {"kind": "inline", "outputs": {"full_workout_steps": 1200, "step_intervals": []}},
        }
        res_bad = ave.evaluate_trial(trial_unmatched)
        st_bad = res_bad["independent_metrics"]["steps"]
        self.assertEqual(st_bad["status"], "INCOMPATIBLE_INTERVAL")
        self.assertIsNone(st_bad["absolute_percentage_error_pct"])
        self.assertIsNone(st_bad["estimated"])
        self.assertEqual(st_bad["full_workout_aetron_steps"], 1200)

    # --- AV-02: Metric basis, exact-ms coverage, live UI guard, availability, step-length distinction ---

    def test_av02_basis_matching_exact_ms_and_live_ui_guards(self):
        trial = {
            "trial_id": "av02-guards",
            "activity_mode": "walking",
            "route_reference_method": "measured_athletics_track",
            "protocol_identity": "controlled_walking",
            "reference_distance_m": 1000.0,
            "reference_duration_sec": 600.0,
            "reference_moving_duration_sec": None,
            "aetron_source": {
                "kind": "inline",
                "outputs": {
                    "distance_m": 1000.0,
                    "duration_sec": 599.0,  # rounded compatibility seconds
                    "coverage": {"elapsed_active_ms": 600500, "supported_moving_ms": 580250},
                    "avg_speed_kmh": 6.20,
                    "avg_speed_basis": "moving",  # MUST NOT compare against elapsed ref speed!
                    "avg_pace_sec_per_km": 600.0,
                    "avg_pace_basis": "elapsed",
                    "avg_pace_from_live_ui": True,
                    "live_ui_support_matched": False,  # MUST block live UI mixing!
                    "cadence_spm": 120.0,
                    "cadence_from_live_ui": True,
                    "metric_availability": {"distance": "partial_estimate"},
                },
            },
        }
        res = ave.evaluate_trial(trial)
        # Exact ms (600.5 s) MUST be used instead of rounded compatibility 599.0 s.
        dur = res["independent_metrics"]["elapsed_duration"]
        self.assertEqual(dur["estimated"], 600.5)
        self.assertEqual(dur["measurement_basis"], "exact_coverage_ms")
        self.assertEqual(dur["absolute_error"], 0.5)

        # Elapsed ref speed vs moving speed output -> INCOMPATIBLE_BASIS
        self.assertEqual(res["derived_correlated_metrics"]["avg_speed"]["status"], "INCOMPATIBLE_BASIS")
        self.assertIsNone(res["derived_correlated_metrics"]["avg_speed"]["absolute_error"])

        # Live UI pace & cadence without live_ui_support_matched=True -> INCOMPATIBLE_LIVE_UI_SUPPORT
        self.assertEqual(res["derived_correlated_metrics"]["avg_pace"]["status"], "INCOMPATIBLE_LIVE_UI_SUPPORT")
        self.assertEqual(res["derived_correlated_metrics"]["cadence"]["status"], "INCOMPATIBLE_LIVE_UI_SUPPORT")

        # Partial availability preserved in distance & restrictions
        self.assertEqual(res["independent_metrics"]["distance"]["availability_state"], "partial_estimate")
        self.assertTrue(any("partial_estimate" in r for r in res["restrictions"]))

        # Derived full-route mean step length explicitly distinguished from estimator
        sl = res["derived_correlated_metrics"]["derived_full_route_mean_step_length"]
        self.assertEqual(sl["estimator_kind"], "derived_full_route_mean_step_length")

    def test_av02_unavailable_sentinel_not_scored(self):
        trial = {
            "trial_id": "av02-unavail-sentinel",
            "activity_mode": "walking",
            "route_reference_method": "measured_athletics_track",
            "reference_distance_m": 1000.0,
            "aetron_source": {
                "kind": "inline",
                "outputs": {
                    "distance_m": 0.0,  # storage sentinel
                    "metric_availability": {"distance": "unavailable"},
                },
            },
        }
        res = ave.evaluate_trial(trial)
        self.assertEqual(res["independent_metrics"]["distance"]["status"], "UNAVAILABLE_AETRON")
        self.assertIsNone(res["independent_metrics"]["distance"]["estimated"])
        self.assertIsNone(res["independent_metrics"]["distance"]["absolute_error"])

    # --- AV-03: Statistical aggregation, no cross-mode masking, duplicate ID rejection ---

    def test_av03_cross_mode_masking_prohibited(self):
        """Required AV-03 regression: Walking 2%, Running 10%, Cycling 1% (pooled 4.333%) MUST NOT produce global PASS."""
        suite = {
            "trials": [
                {
                    "trial_id": "w-01",
                    "activity_mode": "walking",
                    "route_reference_method": "measured_athletics_track",
                    "protocol_identity": "controlled_walking",
                    "measurement_support": "full_route_gnss",
                    "reference_distance_m": 1000.0,
                    "aetron_source": {"kind": "inline", "outputs": {"distance_m": 1020.0}},  # 2% APE
                },
                {
                    "trial_id": "r-01",
                    "activity_mode": "running",
                    "route_reference_method": "measured_athletics_track",
                    "protocol_identity": "p8_field_run",
                    "measurement_support": "full_route_gnss",
                    "reference_distance_m": 1000.0,
                    "aetron_source": {"kind": "inline", "outputs": {"distance_m": 1100.0}},  # 10% APE
                },
                {
                    "trial_id": "c-01",
                    "activity_mode": "cycling",
                    "route_reference_method": "google_maps_mapped_route",
                    "protocol_identity": "p8_field_cycle",
                    "measurement_support": "full_route_gnss",
                    "reference_distance_m": 5000.0,
                    "aetron_source": {"kind": "inline", "outputs": {"distance_m": 5050.0, "step_distance_m": 0.0}},  # 1% APE
                },
            ]
        }
        report = ave.evaluate_suite(suite)
        self.assertFalse(report["global_application_pass"])
        self.assertTrue(report["any_mode_failed_or_exceeded_target"])
        # Pooled average is (2 + 10 + 1) / 3 = 4.333333%, strictly descriptive ONLY!
        self.assertAlmostEqual(report["pooled_descriptive"]["distance"]["mape_pct"], 4.333333, places=5)
        self.assertEqual(report["pooled_descriptive"]["distance"]["verdict"], "DESCRIPTIVE_POOLED_ONLY")
        self.assertTrue(report["by_mode"]["running"]["distance_single_trial_exceeds_target"])
        self.assertEqual(report["by_mode"]["running"]["distance"]["single_trial_ape_pct"], 10.0)
        self.assertEqual(len(report["grouped_aggregates"]), 3)

    def test_av03_duplicate_trial_id_rejected_and_controlled_walking_scoping(self):
        with self.assertRaises(ValueError):
            ave.evaluate_suite({
                "trials": [
                    {"trial_id": "dup-1", "activity_mode": "walking"},
                    {"trial_id": "dup-1", "activity_mode": "running"},
                ]
            })

        # Uncontrolled walking trials MUST NOT enter steps_controlled_walking target.
        suite = {
            "trials": [
                {
                    "trial_id": "w-free-1",
                    "activity_mode": "walking",
                    "route_reference_method": "manual_step_count",
                    "protocol_identity": "free_living_walking",
                    "step_interval_matches_full_route": True,
                    "reference_step_interval": {"interval_id": "f1", "interval_type": "full_workout", "reference_steps": 1000},
                    "aetron_source": {"kind": "inline", "outputs": {"full_workout_steps": 1020}},
                },
                {
                    "trial_id": "w-free-2",
                    "activity_mode": "walking",
                    "route_reference_method": "manual_step_count",
                    "protocol_identity": "free_living_walking",
                    "step_interval_matches_full_route": True,
                    "reference_step_interval": {"interval_id": "f2", "interval_type": "full_workout", "reference_steps": 1000},
                    "aetron_source": {"kind": "inline", "outputs": {"full_workout_steps": 1020}},
                },
            ]
        }
        report = ave.evaluate_suite(suite)
        self.assertEqual(report["by_mode"]["walking"]["steps_controlled_walking"]["n_offered"], 0)
        self.assertEqual(report["by_mode"]["walking"]["steps_controlled_walking"]["verdict"], "NOT_TESTED")
        self.assertEqual(report["by_mode"]["walking"]["steps_descriptive"]["n_evaluated"], 2)
        self.assertEqual(report["by_mode"]["walking"]["steps_descriptive"]["verdict"], "DESCRIPTIVE")

    # --- AV-04: Integrity completeness, reconciliation policy, provenance verification ---

    def test_av04_partial_integrity_not_pass_and_bare_boolean_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            # Only local + live exist; no remote, no build.json, no evidence.json.
            (folder / "R01-local.json").write_text(json.dumps({
                "row_found": True,
                "distance_km": 1.04,
                "duration_sec": 600,
                "moving_time_sec": 580,
                "steps": 1240,
                "avg_speed_kmh": 6.24,
                "calories_kcal": 65.0,
                "synced": True,
                "unsynced_gps_rows": 0,
                "unsynced_step_rows": 0,
                "route_match_metrics_json": {
                    "coverage": {
                        "elapsed_active_ms": 600000,
                        "manual_paused_ms": 0,
                        "supported_moving_ms": 580000,
                        "confirmed_stationary_ms": 20000,
                        "unknown_active_ms": 0,
                    }
                },
            }), encoding="utf-8")
            (folder / "R01-live.json").write_text(json.dumps({
                "distance_km": 1.04,
                "duration_sec": 600,
                "moving_time_sec": 580,
                "steps": 1240,
                "avg_speed_kmh": 6.24,
                "calories_kcal": 65.0,
            }), encoding="utf-8")

            res = ave.evaluate_trial({
                "trial_id": "av04-partial-p8",
                "activity_mode": "walking",
                "route_reference_method": "measured_athletics_track",
                "reference_distance_m": 1000.0,
                "aetron_source": {
                    "kind": "p8_private_dir",
                    "private_dir": str(folder),
                    "record_id": "R01",
                    "approved_worker": True,  # Bare boolean MUST NOT be trusted!
                },
            })
            integ = res["data_integrity"]
            self.assertEqual(integ["status"], "PARTIAL_OBSERVED")
            self.assertFalse(integ["complete_verification"])
            self.assertFalse(integ["provenance"]["worker_provenance_verified"])
            self.assertEqual(integ["ec_p6_03_active_defect"], "FAIL")
            self.assertTrue(any("NOT trusted" in n for n in integ["notes"]))

    def test_av04_reconciliation_policy_delta_not_forced_zero(self):
        """Authorized worker reconciliation changing canonical distance != custody failure."""
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / "R01-local.json").write_text(json.dumps({
                "row_found": True,
                "distance_km": 1.00,
                "duration_sec": 600,
                "route_match_metrics_json": {"coverage": {"elapsed_active_ms": 600000, "manual_paused_ms": 0, "supported_moving_ms": 600000, "confirmed_stationary_ms": 0, "unknown_active_ms": 0}},
            }), encoding="utf-8")
            (folder / "R01-remote.json").write_text(json.dumps({
                "processing_status": "client_finalized",
                "metrics_version": 2,
                "distance_km": 0.98,  # Legitimately reconciled by worker policy
                "duration_sec": 600,
                "client_research_result_json": {"distance_km": 1.00, "duration_sec": 600},
                "route_match_metrics_json": {
                    "client_scientific_reconciliation": {
                        "reason": "speed_cap_policy",
                        "client_distance_policy": "canonical_reconcile",
                        "selected": False,
                        "exact_replay": True,
                    }
                },
            }), encoding="utf-8")

            res = ave.evaluate_trial({
                "trial_id": "av04-reconcile",
                "activity_mode": "walking",
                "route_reference_method": "measured_athletics_track",
                "aetron_source": {
                    "kind": "p8_private_dir",
                    "private_dir": str(folder),
                    "record_id": "R01",
                    "expected_canonical_outputs": {"distance_km": 0.98},
                },
            })
            integ = res["data_integrity"]
            # Custody passed (archive == local == 1.00) and expected canonical matched (0.98),
            # so status is PARTIAL_OBSERVED (missing build/evidence), NOT FAIL!
            self.assertEqual(integ["status"], "PARTIAL_OBSERVED")
            self.assertTrue(integ["custody_checks"]["archive_minus_local_exact_zero"]["passed"])
            self.assertTrue(integ["reconciliation_checks"]["expected_canonical_distance_km"]["passed"])

    # --- Existing core invariants preserved ---

    def test_zero_reference_and_exact_multi_trial_arithmetic(self):
        suite = {
            "trials": [
                {
                    "trial_id": "walk-01",
                    "activity_mode": "walking",
                    "route_reference_method": "measured_athletics_track",
                    "protocol_identity": "controlled_walking",
                    "reference_distance_m": 1000.0,
                    "reference_duration_sec": 600.0,
                    "step_interval_matches_full_route": True,
                    "reference_step_interval": {
                        "interval_id": "w1",
                        "interval_type": "full_workout",
                        "reference_steps": 1250,
                        "duration_sec": 600.0,
                        "distance_m": 1000.0,
                    },
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 1020.0,
                            "full_workout_steps": 1225,
                            "elapsed_duration_sec": 600.0,
                            "avg_speed_kmh": 6.12,
                            "avg_speed_basis": "elapsed",
                            "avg_pace_sec_per_km": 588.235294,
                            "avg_pace_basis": "elapsed",
                            "cadence_spm": 122.5,
                            "cadence_interval_compatible": True,
                        },
                    },
                },
                {
                    "trial_id": "walk-02",
                    "activity_mode": "walking",
                    "route_reference_method": "measured_athletics_track",
                    "protocol_identity": "controlled_walking",
                    "reference_distance_m": 2000.0,
                    "reference_duration_sec": 1200.0,
                    "step_interval_matches_full_route": True,
                    "reference_step_interval": {
                        "interval_id": "w2",
                        "interval_type": "full_workout",
                        "reference_steps": 2500,
                        "duration_sec": 1200.0,
                        "distance_m": 2000.0,
                    },
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 1920.0,
                            "full_workout_steps": 2550,
                            "elapsed_duration_sec": 1202.0,
                            "avg_speed_kmh": 5.750416,
                            "avg_speed_basis": "elapsed",
                            "avg_pace_sec_per_km": 626.041667,
                            "avg_pace_basis": "elapsed",
                            "cadence_spm": 127.5,
                            "cadence_interval_compatible": True,
                        },
                    },
                },
                {
                    "trial_id": "walk-zero",
                    "activity_mode": "walking",
                    "route_reference_method": "independent_stopwatch",
                    "protocol_identity": "stationary_control",
                    "reference_distance_m": 0.0,
                    "aetron_source": {"kind": "inline", "outputs": {"distance_m": 3.5}},
                },
            ]
        }
        report = ave.evaluate_suite(suite)
        w = report["by_mode"]["walking"]
        self.assertEqual(w["distance"]["n_offered"], 3)
        self.assertEqual(w["distance"]["n_evaluated"], 3)
        self.assertEqual(w["distance"]["n_ape_eligible"], 2)
        self.assertEqual(w["distance"]["n_excluded_zero_reference"], 1)
        self.assertEqual(w["distance"]["mape_pct"], 3.0)
        self.assertEqual(w["distance"]["verdict"], "PASS_TARGET")
        self.assertEqual(w["steps_controlled_walking"]["mape_pct"], 2.0)
        self.assertEqual(w["steps_controlled_walking"]["verdict"], "PASS_TARGET")
        self.assertIsNone(report["trials"][2]["independent_metrics"]["distance"]["absolute_percentage_error_pct"])


if __name__ == "__main__":
    unittest.main()
