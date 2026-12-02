#!/usr/bin/env python3
"""Deterministic fixture verification for app_validation_eval.py (Workstream D)."""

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


class AppValidationEvalTest(unittest.TestCase):
    def test_exact_expected_arithmetic_multi_trial_walking(self):
        """Verify AE, APE, MAE, RMSE, signed bias, MAPE, and derived metrics against hand-calculated oracles."""
        # Trial 1: ref 1000 m, est 1020 m -> bias +20, AE 20, APE 2.0%
        #          ref 1250 steps, est 1225 steps -> bias -25, AE 25, APE 2.0%
        #          ref duration 600 s, est 600 s -> ref speed 6.0 km/h, ref pace 600 s/km
        #          matched step interval 600 s -> ref cadence 125.0 spm; matched dist 1000 m -> ref step len 80.0 cm
        # Trial 2: ref 2000 m, est 1920 m -> bias -80, AE 80, APE 4.0%
        #          ref 2500 steps, est 2550 steps -> bias +50, AE 50, APE 2.0%
        #          ref duration 1200 s, est 1202 s -> bias +2, AE 2
        # Multi-trial distance: MAE = (20+80)/2 = 50.0, RMSE = sqrt((400+6400)/2) = sqrt(3400) = 58.309519
        #                       bias = (20-80)/2 = -30.0, MAPE = (2.0+4.0)/2 = 3.0% (< 5.0% PASS_TARGET)
        suite = {
            "trials": [
                {
                    "trial_id": "walk-track-01",
                    "activity_mode": "walking",
                    "route_reference_method": "measured_athletics_track",
                    "reference_distance_m": 1000.0,
                    "reference_steps": 1250,
                    "reference_duration_sec": 600.0,
                    "step_interval_duration_sec": 600.0,
                    "step_interval_matches_full_route": True,
                    "device_evidence_ids": ["R01-track-01"],
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 1020.0,
                            "steps": 1225,
                            "elapsed_duration_sec": 600.0,
                            "avg_speed_kmh": 6.12,
                            "avg_pace_sec_per_km": 588.235294,
                            "cadence_spm": 122.5,
                            "cadence_interval_matches_reference": True,
                        },
                    },
                },
                {
                    "trial_id": "walk-track-02",
                    "activity_mode": "walking",
                    "route_reference_method": "measured_athletics_track",
                    "reference_distance_m": 2000.0,
                    "reference_steps": 2500,
                    "reference_duration_sec": 1200.0,
                    "step_interval_duration_sec": 1200.0,
                    "step_interval_matches_full_route": True,
                    "device_evidence_ids": ["R01-track-02"],
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 1920.0,
                            "steps": 2550,
                            "elapsed_duration_sec": 1202.0,
                            "avg_speed_kmh": 5.750416,
                            "avg_pace_sec_per_km": 626.041667,
                            "cadence_spm": 127.5,
                            "cadence_interval_matches_reference": True,
                        },
                    },
                },
            ]
        }

        report = ave.evaluate_suite(suite)
        self.assertIsNone(report["composite_application_score"])

        dist_agg = report["aggregates"]["distance"]
        self.assertEqual(dist_agg["n_evaluated"], 2)
        self.assertEqual(dist_agg["mae"], 50.0)
        self.assertAlmostEqual(dist_agg["rmse"], math.sqrt(3400.0), places=5)
        self.assertEqual(dist_agg["signed_bias"], -30.0)
        self.assertEqual(dist_agg["mape_pct"], 3.0)
        self.assertFalse(dist_agg["single_trial_ape_only"])
        self.assertEqual(dist_agg["verdict"], "PASS_TARGET")

        step_agg = report["aggregates"]["steps_walking_controlled"]
        self.assertEqual(step_agg["mae"], 37.5)
        self.assertEqual(step_agg["mape_pct"], 2.0)
        self.assertEqual(step_agg["verdict"], "PASS_TARGET")

        t1 = report["trials"][0]
        self.assertEqual(t1["derived_correlated_metrics"]["avg_speed"]["metric_class"], "derived_correlated")
        self.assertEqual(t1["derived_correlated_metrics"]["avg_speed"]["reference"], 6.0)
        self.assertEqual(t1["derived_correlated_metrics"]["avg_pace"]["reference"], 600.0)
        self.assertEqual(t1["derived_correlated_metrics"]["cadence"]["reference"], 125.0)
        self.assertEqual(t1["derived_correlated_metrics"]["cadence"]["absolute_error"], 2.5)
        self.assertEqual(t1["derived_correlated_metrics"]["mean_step_length"]["reference"], 80.0)
        self.assertAlmostEqual(t1["derived_correlated_metrics"]["mean_step_length"]["estimated"], 83.265306, places=5)

    def test_zero_reference_omits_percentage_error(self):
        """Percentage error MUST be null with reason 'reference_zero' when reference == 0."""
        trial = {
            "trial_id": "stationary-01",
            "activity_mode": "walking",
            "route_reference_method": "independent_stopwatch",
            "reference_distance_m": 0.0,
            "reference_steps": 0,
            "reference_duration_sec": 120.0,
            "stationary_interval": {
                "duration_sec": 120.0,
                "aetron_distance_m": 3.5,
                "aetron_steps": 4,
            },
            "aetron_source": {
                "kind": "inline",
                "outputs": {"distance_m": 3.5, "steps": 4, "elapsed_duration_sec": 120.0},
            },
        }
        res = ave.evaluate_trial(trial)
        self.assertEqual(res["independent_metrics"]["distance"]["absolute_error"], 3.5)
        self.assertIsNone(res["independent_metrics"]["distance"]["absolute_percentage_error_pct"])
        self.assertEqual(res["independent_metrics"]["distance"]["ape_omitted_reason"], "reference_zero")
        self.assertIsNone(res["independent_metrics"]["steps"]["absolute_percentage_error_pct"])
        self.assertEqual(res["independent_metrics"]["stationary"]["false_distance_m"], 3.5)
        self.assertEqual(res["independent_metrics"]["stationary"]["false_steps_count"], 4)
        self.assertEqual(res["independent_metrics"]["stationary"]["false_steps_per_min"], 2.0)
        self.assertIsNone(res["independent_metrics"]["stationary"]["percentage_error_pct"])

    def test_missing_values_stay_unavailable_not_zero(self):
        """Unavailable values MUST NOT be coerced to zero; elapsed time MUST NOT replace moving time."""
        trial = {
            "trial_id": "unobserved-01",
            "activity_mode": "running",
            "route_reference_method": "google_maps_mapped_route",
            "reference_distance_m": 1500.0,
            "reference_steps": None,
            "reference_duration_sec": 450.0,
            "reference_moving_duration_sec": None,
            "aetron_source": {"kind": "inline", "outputs": {}},
        }
        res = ave.evaluate_trial(trial)
        self.assertTrue(res["is_mapped_reference"])
        self.assertEqual(res["independent_metrics"]["distance"]["status"], "UNAVAILABLE_AETRON")
        self.assertIsNone(res["independent_metrics"]["distance"]["estimated"])
        self.assertEqual(res["independent_metrics"]["steps"]["status"], "NOT_TESTED")
        self.assertEqual(res["independent_metrics"]["moving_duration"]["status"], "NOT_TESTED")
        self.assertIn("NOT substituted", res["independent_metrics"]["moving_duration"]["guard_note"])
        self.assertTrue(any("Xu" in note for note in res["restrictions"]))

    def test_incompatible_intervals_and_clock_domains_blocked(self):
        """Incompatible step/time intervals and mismatched clock domains MUST NOT produce bogus errors."""
        trial = {
            "trial_id": "incompatible-01",
            "activity_mode": "walking",
            "route_reference_method": "google_maps_mapped_route",
            "reference_distance_m": 1000.0,
            "reference_steps": 100,  # Only 100-step sub-bout counted, NOT the full 1000 m route!
            "reference_duration_sec": 600.0,
            "step_interval_duration_sec": None,
            "step_interval_matches_full_route": False,
            "stop_resume_events": [
                {
                    "event_type": "stop",
                    "reference_ts_ms": 10000,
                    "aetron_ts_ms": 13000,
                    "reference_clock_domain": "operator_wall",
                    "aetron_clock_domain": "session_monotonic",
                },
                {
                    "event_type": "resume",
                    "reference_ts_ms": 20000,
                    "aetron_ts_ms": 22500,
                    "clock_domain": "device_utc_wall",
                },
            ],
            "aetron_source": {
                "kind": "inline",
                "outputs": {"distance_m": 1010.0, "steps": 1200, "cadence_spm": 118.0},
            },
        }
        res = ave.evaluate_trial(trial)
        self.assertEqual(res["derived_correlated_metrics"]["cadence"]["status"], "INCOMPATIBLE_INTERVAL")
        self.assertIsNone(res["derived_correlated_metrics"]["cadence"]["absolute_error"])
        self.assertEqual(res["derived_correlated_metrics"]["mean_step_length"]["status"], "INCOMPATIBLE_INTERVAL")
        self.assertIsNone(res["derived_correlated_metrics"]["mean_step_length"]["absolute_error"])

        sr = res["independent_metrics"]["stop_resume"]
        self.assertEqual(sr["incompatible_clock_count"], 1)
        self.assertEqual(sr["matched_count"], 1)
        self.assertEqual(sr["mean_delay_sec"], 2.5)

    def test_invalid_inputs_rejected(self):
        with self.assertRaises(ValueError):
            ave.evaluate_trial({"activity_mode": "swimming"})
        with self.assertRaises(ValueError):
            ave.evaluate_trial({"activity_mode": "walking", "reference_distance_m": -5.0})
        with self.assertRaises(ValueError):
            ave.evaluate_trial({"activity_mode": "walking", "reference_distance_m": float("nan")})
        with self.assertRaises(ValueError):
            ave.evaluate_trial({"activity_mode": "walking", "reference_steps": True})

    def test_p8_private_dir_integration_and_integrity_preservation(self):
        """Verify direct extraction via authorized tooling/verification/p8/p8_evidence.py."""
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            local_payload = {
                "row_found": True,
                "distance_km": 1.04,
                "duration_sec": 600,
                "moving_time_sec": 580,
                "steps": 1240,
                "avg_speed_kmh": 6.24,
                "calories_kcal": 65.0,
                "synced": True,
                "raw_gps_rows": 600,
                "raw_step_rows": 60,
                "unsynced_gps_rows": 0,
                "unsynced_step_rows": 0,
                "route_match_metrics_json": {
                    "gps_live_distance_m": 1040.0,
                    "step_distance_m": 0.0,
                    "coverage": {
                        "elapsed_active_ms": 600000,
                        "manual_paused_ms": 0,
                        "supported_moving_ms": 580000,
                        "confirmed_stationary_ms": 20000,
                        "unknown_active_ms": 0,
                    },
                },
            }
            (folder / "R01-local.json").write_text(json.dumps(local_payload), encoding="utf-8")
            (folder / "R01-live.json").write_text(
                json.dumps({
                    "distance_km": 1.04,
                    "duration_sec": 600,
                    "moving_time_sec": 580,
                    "steps": 1240,
                    "avg_speed_kmh": 6.24,
                    "calories_kcal": 65.0,
                    "cadence_spm": 124.0,
                    "pace_sec_per_km": 576.923077,
                }),
                encoding="utf-8",
            )

            suite = {
                "trials": [
                    {
                        "trial_id": "R01-p8-fixture",
                        "activity_mode": "walking",
                        "route_reference_method": "measured_athletics_track",
                        "reference_distance_m": 1000.0,
                        "reference_steps": 1250,
                        "reference_duration_sec": 600.0,
                        "aetron_source": {
                            "kind": "p8_private_dir",
                            "private_dir": str(folder),
                            "record_id": "R01",
                        },
                    }
                ]
            }
            report = ave.evaluate_suite(suite)
            t = report["trials"][0]
            self.assertEqual(t["extraction_source"], "p8_evidence.compare")
            self.assertEqual(t["independent_metrics"]["distance"]["estimated"], 1040.0)
            self.assertEqual(t["independent_metrics"]["distance"]["absolute_percentage_error_pct"], 4.0)
            self.assertEqual(t["data_integrity"]["status"], "PASS")
            self.assertTrue(report["aggregates"]["distance"]["single_trial_ape_only"])
            self.assertIsNone(report["aggregates"]["distance"]["mape_pct"])
            self.assertEqual(report["aggregates"]["distance"]["single_trial_ape_pct"], 4.0)
            self.assertEqual(report["aggregates"]["distance"]["verdict"], "SINGLE_TRIAL_APE_ONLY")

    def test_failure_preservation_above_target(self):
        """Multi-trial failures (MAPE >= 5%) and integrity/cycling failures MUST be preserved, never hidden."""
        suite = {
            "trials": [
                {
                    "trial_id": "fail-case-01",
                    "activity_mode": "cycling",
                    "route_reference_method": "google_maps_mapped_route",
                    "reference_distance_m": 5000.0,
                    "reference_duration_sec": 900.0,
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 5350.0,  # 7.0% APE
                            "elapsed_duration_sec": 900.0,
                            "step_distance_m": 12.0,  # Cycling pedestrian guard -> FAIL
                            "integrity_checks": {
                                "saved_distance_matches_summary": {"expected": 5350.0, "observed": 5300.0}
                            },
                        },
                    },
                },
                {
                    "trial_id": "fail-case-02",
                    "activity_mode": "cycling",
                    "route_reference_method": "google_maps_mapped_route",
                    "reference_distance_m": 5000.0,
                    "reference_duration_sec": 900.0,
                    "aetron_source": {
                        "kind": "inline",
                        "outputs": {
                            "distance_m": 5300.0,  # 6.0% APE -> multi-trial MAPE 6.5% -> FAIL_TARGET
                            "elapsed_duration_sec": 900.0,
                            "step_distance_m": 0.0,
                        },
                    },
                },
            ]
        }
        report = ave.evaluate_suite(suite)
        self.assertEqual(report["aggregates"]["distance"]["mape_pct"], 6.5)
        self.assertEqual(report["aggregates"]["distance"]["verdict"], "FAIL_TARGET")
        self.assertEqual(report["trials"][0]["independent_metrics"]["cycling_pedestrian_guard"]["status"], "FAIL")
        self.assertEqual(report["trials"][0]["data_integrity"]["status"], "FAIL")
        self.assertEqual(report["integrity_failures"], ["fail-case-01"])


if __name__ == "__main__":
    unittest.main()
