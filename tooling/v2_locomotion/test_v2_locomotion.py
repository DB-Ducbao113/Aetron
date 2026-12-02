"""Deterministic unit, regression & S01-S14 smoke tests (V2-01 & V2-05).

SYNTHETIC ENGINEERING CHECKS ONLY — NOT EMPIRICAL HUMAN-MOTION EVIDENCE.
"""

from __future__ import annotations

import math
import unittest
from pathlib import Path

from tooling.v2_locomotion.measurement_authorization import (
    MotionEvidenceState,
    StepCandidateEvent,
    authorize_oak_batch_by_subintervals,
    authorize_step_candidate,
    resolve_causal_state_with_ttl,
    sanitize_sensor_stream,
)
from tooling.v2_locomotion.p17_casado_walking import extract_window_features
from tooling.v2_locomotion.p18_rodriguez_step_gate import P18BayesianWalkingFilter
from tooling.v2_locomotion.p19_kang_gyro_walking import (
    classify_kang_windows,
    rfft_magnitudes,
)
from tooling.v2_locomotion.s01_s14_smoke_harness import (
    SyntheticScenario,
    build_s01_to_s14_scenarios,
    run_all_smoke_scenarios,
    simulate_pipeline,
)


class TestV201FalseStepAttributionRegressions(unittest.TestCase):
    def test_missed_genuine_steps_never_cancel_nuisance_false_steps(self) -> None:
        """V2-01 regression: 10 missed genuine + 10 nuisance false MUST report FP=10, Missed=10."""
        # Build synthetic scenario: 10s genuine walk (0-10s) then 10s shake (10-20s)
        ts = [i / 50.0 for i in range(1000)]
        acc = [(0.0, 0.0, 9.81)] * 1000
        gyro = [(0.0, 0.0, 0.0)] * 1000
        # 20 genuine steps + 10 false steps; force B0 (authorizes all 30 -> TP=20, FP=10, Missed=0)
        genuine = [StepCandidateEvent(1.0 + i * 0.4, 1, "forest_oak", 400, True) for i in range(20)]
        false_ev = [StepCandidateEvent(11.0 + i * 0.4, 1, "forest_oak", 400, False) for i in range(10)]
        sc = SyntheticScenario(
            "REG_V201", "Cancellation Regression", "walking", False, 20.0, 20, 10.0,
            0.0, 10.0, None, ts, acc, ts, gyro, genuine + false_ev, [], [],
        )
        res_b0 = simulate_pipeline(sc, "B0")
        self.assertEqual(res_b0.true_positive_steps, 20)
        self.assertEqual(res_b0.false_positive_steps, 10)
        self.assertEqual(res_b0.missed_genuine_steps, 0)
        self.assertEqual(res_b0.transition_out_spillover_steps, 10)

        # Now verify S09 adverse finding is preserved (NEVER masked as 0!)
        scenarios = {s.scenario_id: s for s in build_s01_to_s14_scenarios()}
        s09_c3 = simulate_pipeline(scenarios["S09"], "C3")
        self.assertGreater(s09_c3.false_positive_steps, 0)
        self.assertGreater(s09_c3.transition_out_spillover_steps, 0)
        self.assertGreater(s09_c3.missed_genuine_steps, 0)

        s11_c3 = simulate_pipeline(scenarios["S11"], "C3")
        self.assertGreater(s11_c3.false_positive_steps, 0)
        self.assertGreater(s11_c3.transition_out_spillover_steps, 0)


class TestV205CausalAuthorizationAndTimestamps(unittest.TestCase):
    def test_walking_only_candidates_cannot_authorize_running(self) -> None:
        ev = StepCandidateEvent(5.0, 2, "xu_running", 0, True)
        for cand in ("C1", "C2", "C3"):
            dec = authorize_step_candidate(
                activity_type="running",
                candidate_id=cand,
                event=ev,
                motion_state=MotionEvidenceState.WALKING,
                is_manually_paused=False,
                has_fresh_stationary_gps_lock=False,
            )
            self.assertEqual(dec.authorized_delta, 0, cand)
            self.assertEqual(dec.motion_state, MotionEvidenceState.UNKNOWN, cand)
            self.assertEqual(dec.reason, "candidate_activity_scope_unsupported", cand)

    def test_stale_classification_expires_to_unknown(self) -> None:
        timeline = [(2.5, MotionEvidenceState.WALKING)]
        st_fresh, age_fresh = resolve_causal_state_with_ttl(timeline, 4.0, max_classification_age_sec=3.0)
        self.assertEqual(st_fresh, MotionEvidenceState.WALKING)
        self.assertAlmostEqual(age_fresh or 0.0, 1.5)

        st_stale, age_stale = resolve_causal_state_with_ttl(timeline, 8.0, max_classification_age_sec=3.0)
        self.assertEqual(st_stale, MotionEvidenceState.UNKNOWN)
        self.assertAlmostEqual(age_stale or 0.0, 5.5)

    def test_timestamp_sanitization_rejects_nan_duplicate_and_reversed(self) -> None:
        ts = [0.0, 0.02, 0.02, 0.01, float("nan"), 0.04]
        xyz = [(0.0, 0.0, 9.81)] * 6
        clean_t, clean_v, rej = sanitize_sensor_stream(ts, xyz)
        self.assertEqual(clean_t, [0.0, 0.02, 0.04])
        self.assertEqual(len(clean_v), 3)
        self.assertEqual(rej, 3)

    def test_oak_batch_authorizes_each_historical_subinterval_independently(self) -> None:
        # 0-5s NON_LOCOMOTION, 6-10s WALKING; latest state at t=10s is WALKING,
        # but historical steps at t=2s and t=4s MUST NOT be authorized!
        timeline = [
            (1.5, MotionEvidenceState.NON_LOCOMOTION),
            (6.0, MotionEvidenceState.WALKING),
            (8.5, MotionEvidenceState.WALKING),
        ]
        sub_events = [
            StepCandidateEvent(2.0, 2, "forest_oak", 1000, False),
            StepCandidateEvent(4.0, 2, "forest_oak", 1000, False),
            StepCandidateEvent(7.0, 2, "forest_oak", 1000, True),
            StepCandidateEvent(9.0, 2, "forest_oak", 1000, True),
        ]
        decs = authorize_oak_batch_by_subintervals(
            activity_type="walking",
            candidate_id="C3",
            sub_events=sub_events,
            state_timeline=timeline,
            is_manually_paused_fn=lambda _: False,
            has_fresh_stationary_gps_lock_fn=lambda _: False,
        )
        self.assertEqual([d.authorized_delta for d in decs], [0, 0, 2, 2])


class TestP19AndS01ToS14Smoke(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.out_path = Path("docs/research/v2_locomotion/deterministic_smoke_results_20261202.json")
        cls.payload = run_all_smoke_scenarios(cls.out_path)
        cls.by_key = {(r["scenario_id"], r["candidate_id"]): r for r in cls.payload["results"]}

    def test_radix2_rfft_and_p18_p17_units(self) -> None:
        sig = [math.sin(2.0 * math.pi * 1.25 * (i / 20.0)) for i in range(64)]
        self.assertAlmostEqual(rfft_magnitudes(sig)[4], 32.0, places=9)
        bf = P18BayesianWalkingFilter()
        self.assertFalse(bf.update([9.81] * 100).is_walking)
        fv = extract_window_features(
            [(0.0, 0.0, 9.81 + 2.0 * math.sin(2 * math.pi * 1.8 * (i / 100.0))) for i in range(250)],
            [(1.5 * math.sin(2 * math.pi * 1.8 * (i / 100.0)), 0.0, 0.0) for i in range(250)],
            sample_hz=100.0,
        )
        self.assertGreater(fv.features["acc_walk_band_ratio"], 0.7)

    def test_s01_s02_s03_s11_s12_s14_invariants(self) -> None:
        for sid in ("S01", "S02", "S03"):
            for cand in ("C3", "C5_PROTO"):
                r = self.by_key[(sid, cand)]
                self.assertEqual(r["false_positive_steps"], 0, f"{sid}/{cand}")
                self.assertEqual(r["step_derived_meters"], 0.0, f"{sid}/{cand}")
                self.assertEqual(r["calories_availability"], "unavailable")
                self.assertIsNone(r["estimated_workout_calories_kcal"])
        # S11 preserves aligned GPS calories under C3 & C5_PROTO, broken under B0
        self.assertFalse(self.by_key[("S11", "B0")]["aligned_gps_edges"])
        self.assertIsNone(self.by_key[("S11", "B0")]["estimated_workout_calories_kcal"])
        for cand in ("C3", "C5_PROTO"):
            self.assertTrue(self.by_key[("S11", cand)]["aligned_gps_edges"])
            self.assertGreater(self.by_key[("S11", cand)]["estimated_workout_calories_kcal"], 0.0)
        # S12 cycling isolated
        self.assertEqual(self.by_key[("S12", "C5_PROTO")]["step_derived_meters"], 0.0)
        self.assertAlmostEqual(self.by_key[("S12", "C5_PROTO")]["gnss_derived_meters"], 120.0)
        # S14 missing gyro -> UNKNOWN
        self.assertEqual(self.by_key[("S14", "C5_PROTO")]["authoritative_steps"], 0)
        self.assertGreater(self.by_key[("S14", "C5_PROTO")]["unknown_active_ms"], 0)


if __name__ == "__main__":
    unittest.main()
