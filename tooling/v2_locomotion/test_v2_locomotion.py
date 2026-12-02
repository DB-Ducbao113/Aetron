"""Deterministic unit & integrated smoke tests for AETRON Research V2.

SYNTHETIC ENGINEERING CHECKS ONLY — NOT EMPIRICAL HUMAN-MOTION EVIDENCE.
Run with: python -m unittest tooling/v2_locomotion/test_v2_locomotion.py -v
"""

from __future__ import annotations

import math
import unittest
from pathlib import Path

from tooling.v2_locomotion.measurement_authorization import (
    MotionEvidenceState,
    StepCandidateEvent,
    authorize_step_candidate,
)
from tooling.v2_locomotion.p17_casado_walking import extract_window_features
from tooling.v2_locomotion.p18_rodriguez_step_gate import P18BayesianWalkingFilter
from tooling.v2_locomotion.p19_kang_gyro_walking import (
    classify_kang_windows,
    rfft_magnitudes,
)
from tooling.v2_locomotion.s01_s14_smoke_harness import (
    build_s01_to_s14_scenarios,
    run_all_smoke_scenarios,
    simulate_pipeline,
)


class TestP19KangReproduction(unittest.TestCase):
    def test_radix2_rfft_matches_exact_sine_peak(self) -> None:
        # 64 samples at 20 Hz, 1.25 Hz pure sine -> bin k = 4, magnitude = N/2 = 32
        sig = [math.sin(2.0 * math.pi * 1.25 * (i / 20.0)) for i in range(64)]
        mags = rfft_magnitudes(sig)
        self.assertEqual(len(mags), 33)
        self.assertAlmostEqual(mags[4], 32.0, places=9)
        self.assertLess(mags[0], 1e-9)

    def test_walking_vs_stationary_and_gap_guard(self) -> None:
        # Genuine 1.5 Hz walking gyro (amp 1.8 rad/s -> gait peak ~57, mean > 10)
        ts = [i / 20.0 for i in range(120)]
        walk_g = [(1.8 * math.sin(2 * math.pi * 1.5 * t), 0.2, 0.1) for t in ts]
        res_w = classify_kang_windows(ts, walk_g)
        self.assertGreater(len(res_w), 0)
        self.assertTrue(all(w.is_walking for w in res_w))

        # Stationary quiet gyro
        stat_g = [(0.01, -0.01, 0.0) for _ in ts]
        res_s = classify_kang_windows(ts, stat_g)
        self.assertGreater(len(res_s), 0)
        self.assertTrue(all(not w.is_walking for w in res_s))

        # Gap >= 3.2 s must not synthesize a window across the gap
        gapped_t = [i / 20.0 for i in range(40)] + [10.0 + i / 20.0 for i in range(40)]
        gapped_g = [(1.8 * math.sin(2 * math.pi * 1.5 * t), 0.0, 0.0) for t in gapped_t]
        self.assertEqual(classify_kang_windows(gapped_t, gapped_g), [])


class TestP17AndP18Scaffolds(unittest.TestCase):
    def test_p17_feature_extraction_window(self) -> None:
        n = 250
        acc = [(0.0, 0.0, 9.81 + 2.0 * math.sin(2 * math.pi * 1.8 * (i / 100.0))) for i in range(n)]
        gyro = [(1.5 * math.sin(2 * math.pi * 1.8 * (i / 100.0)), 0.0, 0.0) for i in range(n)]
        fv = extract_window_features(acc, gyro, sample_hz=100.0)
        self.assertAlmostEqual(fv.features["acc_dom_freq_hz"], 1.8, delta=0.45)
        self.assertGreater(fv.features["acc_walk_band_ratio"], 0.7)
        self.assertEqual(fv.features["gyro_available"], 1.0)

    def test_p18_bayesian_filter_transitions(self) -> None:
        bf = P18BayesianWalkingFilter()
        quiet = [9.81] * 100
        s0 = bf.update(quiet)
        self.assertFalse(s0.is_walking)
        walk = [9.81 + 2.5 * math.sin(2 * math.pi * 1.8 * (i / 50.0)) for i in range(100)]
        s1 = bf.update(walk)
        s2 = bf.update(walk)
        self.assertTrue(s2.is_walking)
        self.assertGreater(s2.posterior_walk, s1.posterior_walk)


class TestMeasurementAuthorizationInvariants(unittest.TestCase):
    def test_unknown_abstains_without_fabricating_distance(self) -> None:
        ev = StepCandidateEvent(5.0, 4, "forest_oak", 1000)
        dec = authorize_step_candidate(
            activity_type="walking",
            event=ev,
            motion_state=MotionEvidenceState.UNKNOWN,
            is_manually_paused=False,
            has_fresh_stationary_gps_lock=False,
        )
        self.assertEqual(dec.raw_delta, 4)
        self.assertEqual(dec.authorized_delta, 0)
        self.assertFalse(dec.distance_authorized)
        self.assertFalse(dec.moving_time_authorized)
        self.assertEqual(dec.motion_state, MotionEvidenceState.UNKNOWN)

    def test_cycling_isolated_and_manual_pause_blocked(self) -> None:
        ev = StepCandidateEvent(5.0, 3, "forest_oak", 1000)
        cyc = authorize_step_candidate(
            activity_type="cycling",
            event=ev,
            motion_state=MotionEvidenceState.WALKING,
            is_manually_paused=False,
            has_fresh_stationary_gps_lock=False,
        )
        self.assertEqual(cyc.authorized_delta, 0)
        self.assertFalse(cyc.distance_authorized)

        paused = authorize_step_candidate(
            activity_type="walking",
            event=ev,
            motion_state=MotionEvidenceState.WALKING,
            is_manually_paused=True,
            has_fresh_stationary_gps_lock=False,
        )
        self.assertEqual(paused.authorized_delta, 0)
        self.assertFalse(paused.moving_time_authorized)


class TestS01ToS14DeterministicSmokeSuite(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.scenarios = {s.scenario_id: s for s in build_s01_to_s14_scenarios()}
        cls.out_path = Path("docs/research/v2_locomotion/deterministic_smoke_results_20261202.json")
        cls.payload = run_all_smoke_scenarios(cls.out_path)
        cls.by_key = {
            (r["scenario_id"], r["candidate_id"]): r for r in cls.payload["results"]
        }

    def test_s01_s02_s03_stationary_and_shake_rejected_by_c5_and_c3(self) -> None:
        # B0 (Frozen V1) exhibits false authoritative steps and step-derived distance
        self.assertGreater(self.by_key[("S01", "B0")]["authoritative_steps"], 0)
        self.assertGreater(self.by_key[("S01", "B0")]["step_derived_meters"], 0.0)
        self.assertGreater(self.by_key[("S02", "B0")]["step_derived_meters"], 0.0)
        self.assertGreater(self.by_key[("S03", "B0")]["step_derived_meters"], 0.0)

        # C3 & C5_PROTO achieve zero false authoritative steps, zero step distance, zero calories
        for sid in ("S01", "S02", "S03"):
            for cand in ("C3", "C5_PROTO"):
                r = self.by_key[(sid, cand)]
                self.assertEqual(r["authoritative_steps"], 0, f"{sid}/{cand}")
                self.assertEqual(r["step_derived_meters"], 0.0, f"{sid}/{cand}")
                self.assertEqual(r["supported_moving_ms"], 0, f"{sid}/{cand}")
                self.assertEqual(r["estimated_workout_calories_kcal"], 0.0, f"{sid}/{cand}")
                # Raw events remain preserved for auditing
                self.assertGreater(r["raw_detected_steps"], 0, f"{sid}/{cand}")

    def test_s04_gps_drift_separated_from_steps(self) -> None:
        for cand in ("B0", "C3", "C5_PROTO"):
            r = self.by_key[("S04", cand)]
            self.assertEqual(r["step_derived_meters"], 0.0)
            self.assertGreater(r["gnss_derived_meters"], 0.0)

    def test_s05_s06_s10_genuine_walking_and_indoor_preserved(self) -> None:
        for sid in ("S05", "S06", "S10"):
            for cand in ("C3", "C5_PROTO"):
                r = self.by_key[(sid, cand)]
                self.assertGreater(r["authoritative_steps"], 10, f"{sid}/{cand}")
        # S10 indoor walking without GNSS retains step-derived distance
        self.assertGreater(self.by_key[("S10", "C5_PROTO")]["step_derived_meters"], 10.0)
        # S06 outdoor walking preserves aligned GPS calories
        self.assertTrue(self.by_key[("S06", "C5_PROTO")]["aligned_gps_edges"])
        self.assertGreater(self.by_key[("S06", "C5_PROTO")]["estimated_workout_calories_kcal"], 0.0)

    def test_s07_running_preserved_by_c5_and_not_claimed_by_walking_only_c3(self) -> None:
        # C5_PROTO recognizes RUNNING and preserves authoritative running steps
        r5 = self.by_key[("S07", "C5_PROTO")]
        self.assertGreater(r5["authoritative_steps"], 40)
        self.assertIn("RUNNING", r5["motion_states_observed"])
        # C3 (walking-only 0.6-2.0 Hz Kang) does NOT falsely classify 2.8 Hz running as walking
        r3 = self.by_key[("S07", "C3")]
        self.assertEqual(r3["authoritative_steps"], 0)

    def test_s08_s09_transitions(self) -> None:
        # S08: Shake (0-10s) -> Walk (10-25s): C5 rejects shake and recovers walking
        r8 = self.by_key[("S08", "C5_PROTO")]
        self.assertGreater(r8["authoritative_steps"], 15)
        self.assertLess(r8["authoritative_steps"], r8["raw_detected_steps"])
        # S09: Walk (0-12s) -> Shake (12-25s): C5 ceases authority after walk ends
        r9 = self.by_key[("S09", "C5_PROTO")]
        self.assertGreater(r9["authoritative_steps"], 12)
        self.assertLess(r9["authoritative_steps"], r9["raw_detected_steps"])

    def test_s11_gnss_outage_shake_does_not_destroy_aligned_gps_calories(self) -> None:
        # In B0 (Frozen V1), shaking during a 16s GPS outage triggers gpsFallbackActive,
        # adds step_derived_meters > 0, and DESTROYS aligned_gps_edges -> collapses calories to 0!
        b0 = self.by_key[("S11", "B0")]
        self.assertTrue(b0["gps_fallback_activated"])
        self.assertGreater(b0["step_derived_meters"], 0.0)
        self.assertFalse(b0["aligned_gps_edges"])
        self.assertEqual(b0["estimated_workout_calories_kcal"], 0.0)

        # In C5_PROTO, shaking during GPS outage is rejected -> fallback NOT triggered,
        # step_derived_meters == 0, aligned_gps_edges preserved, valid GPS calories intact!
        c5 = self.by_key[("S11", "C5_PROTO")]
        self.assertFalse(c5["gps_fallback_activated"])
        self.assertEqual(c5["step_derived_meters"], 0.0)
        self.assertTrue(c5["aligned_gps_edges"])
        self.assertGreater(c5["estimated_workout_calories_kcal"], 0.0)

    def test_s12_cycling_independent_of_pedestrian_steps(self) -> None:
        for cand in ("B0", "C3", "C5_PROTO"):
            r = self.by_key[("S12", cand)]
            self.assertEqual(r["authoritative_steps"], 0)
            self.assertEqual(r["step_derived_meters"], 0.0)
            self.assertAlmostEqual(r["gnss_derived_meters"], 120.0, places=3)
            self.assertGreater(r["estimated_workout_calories_kcal"], 0.0)

    def test_s13_manual_pause_blocks_metrics(self) -> None:
        r = self.by_key[("S13", "C5_PROTO")]
        self.assertLess(r["authoritative_steps"], len(self.scenarios["S13"].raw_step_events))
        self.assertLess(r["gnss_derived_meters"], 24 * 1.35)

    def test_s14_missing_gyro_preserves_unknown_without_fabricating_distance(self) -> None:
        for cand in ("C3", "C5_PROTO"):
            r = self.by_key[("S14", cand)]
            self.assertEqual(r["authoritative_steps"], 0)
            self.assertEqual(r["step_derived_meters"], 0.0)
            self.assertGreater(r["unknown_active_ms"], 0)
            self.assertIn("UNKNOWN", r["motion_states_observed"])
            self.assertEqual(r["met_code_availability"], "unavailable")
            self.assertEqual(r["estimated_workout_calories_kcal"], 0.0)


if __name__ == "__main__":
    unittest.main()
