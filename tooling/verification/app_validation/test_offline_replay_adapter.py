#!/usr/bin/env python3
"""Deterministic synthetic smoke tests for AV-07 offline replay adapters.

Uses purely synthetic fixtures — executes ZERO empirical scoring on real datasets.
"""

from __future__ import annotations

from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import app_validation_eval as ave  # noqa: E402
import offline_replay_adapter as ora  # noqa: E402


class OfflineReplayAdapterSyntheticSmokeTest(unittest.TestCase):
    def test_tu_wien_walking_and_cycling_synthetic_smoke(self):
        walk_suite = ora.adapt_tu_wien_gnss_replay(
            [
                {"route_id": "synth_walk_01", "reference_distance_m": 1000.0, "aetron_recorded_distance_m": 1015.0, "worker_distance_m": 1015.0},
                {"route_id": "synth_walk_02", "reference_distance_m": 1000.0, "aetron_recorded_distance_m": 990.0, "worker_distance_m": 990.0},
            ],
            activity_mode="walking",
            protocol_id="APP-EMP-20261202-02:TU_WIEN_WALK_SYNTH",
        )
        rep = ave.evaluate_suite(walk_suite)
        self.assertEqual(rep["by_mode"]["walking"]["distance"]["mape_pct"], 1.25)
        self.assertEqual(rep["trials"][0]["measurement_support"], "gnss_only_partial_input")
        self.assertEqual(rep["trials"][0]["independent_metrics"]["steps"]["status"], "NOT_TESTED")
        self.assertEqual(rep["trials"][0]["data_integrity"]["status"], "PARTIAL_OBSERVED")

        cycle_suite = ora.adapt_tu_wien_gnss_replay(
            [{"route_id": "synth_cycle_01", "reference_distance_m": 5000.0, "aetron_recorded_distance_m": 5050.0, "worker_distance_m": 5050.0}],
            activity_mode="cycling",
            protocol_id="APP-EMP-20261202-02:TU_WIEN_CYCLE_SYNTH",
        )
        rep_c = ave.evaluate_suite(cycle_suite)
        self.assertEqual(rep_c["trials"][0]["independent_metrics"]["cycling_pedestrian_guard"]["status"], "NOT_AVAILABLE")

        for observed, expected in [(0.0, "PASS"), (2.0, "FAIL")]:
            with self.subTest(observed=observed):
                observed_suite = ora.adapt_tu_wien_gnss_replay(
                    [{"route_id": "synth_cycle_observed", "reference_distance_m": 5000.0,
                      "aetron_recorded_distance_m": 5050.0,
                      "aetron_step_distance_m": observed}],
                    activity_mode="cycling", protocol_id="cycling_observed",
                )
                observed_report = ave.evaluate_suite(observed_suite)
                self.assertEqual(observed_report["trials"][0]["independent_metrics"]["cycling_pedestrian_guard"]["status"], expected)

    def test_oxford_imu_synthetic_smoke(self):
        suite = ora.adapt_oxford_step_replay(
            [
                {"trace_id": "synth_ox_01", "reference_steps": 200, "aetron_steps": 204, "duration_sec": 120.0},
                {"trace_id": "synth_ox_02", "reference_steps": 200, "aetron_steps": 196, "duration_sec": 120.0},
            ],
            protocol_id="controlled_walking",
        )
        rep = ave.evaluate_suite(suite)
        self.assertEqual(rep["by_mode"]["walking"]["steps_controlled_walking"]["mape_pct"], 2.0)
        self.assertEqual(rep["trials"][0]["independent_metrics"]["distance"]["status"], "UNAVAILABLE_AETRON")

    def test_shakeunlock_stationary_synthetic_smoke(self):
        suite = ora.adapt_shakeunlock_stationary_replay(
            [{"trial_id": "synth_shake_01", "duration_sec": 30.0, "aetron_false_steps": 15}],
            activity_mode="walking",
            protocol_id="APP-EMP-20261202-02:SHAKE_SYNTH",
        )
        rep = ave.evaluate_suite(suite)
        st = rep["trials"][0]["independent_metrics"]["stationary"]
        self.assertEqual(st["false_steps_count"], 15)
        self.assertEqual(st["false_steps_per_min"], 30.0)
        self.assertIsNone(st["percentage_error_pct"])
        self.assertEqual(st["ape_omitted_reason"], "reference_zero")


if __name__ == "__main__":
    unittest.main()
