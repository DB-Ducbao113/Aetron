"""Stage 4: Deterministic Integrated Smoke Test Harness (S01-S14).

SYNTHETIC ENGINEERING CHECKS ONLY — NOT EMPIRICAL HUMAN-MOTION EVIDENCE.

Mirrors AETRON V1's audited causal paths (record_providers.dart,
workout_tracking_engine.dart, workout_motion_accounting.dart,
workout_session_finalizer.dart, deterministic-finalize-worker/index.ts)
to compare:
  - B0: Frozen AETRON V1 baseline (no locomotion recognition, no StepMotionGate)
  - B1: V1 + existing StepMotionGate comparator (5-step bout rule)
  - C3: Kang (2018) P19 gyroscope FFT + Measurement Authorization
  - C5_PROTO: Causal Accel+Gyro spectral recognizer + Measurement Authorization

Outputs machine-readable JSON to:
  docs/research/v2_locomotion/deterministic_smoke_results_20261202.json
"""

from __future__ import annotations

import json
import math
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

from .measurement_authorization import (
    GpsFixEvent,
    MetricAvailability,
    MotionEvidenceState,
    PipelineMetricsSummary,
    StepCandidateEvent,
    authorize_step_candidate,
    classify_motion_state_c3_kang,
    classify_motion_state_c5_spectral_proto,
)

SAMPLE_HZ = 50.0
STRIDE_LENGTH_WALK_M = 0.72
STRIDE_LENGTH_RUN_M = 1.05
WEIGHT_KG = 70.0


@dataclass(frozen=True)
class SyntheticScenario:
    scenario_id: str
    name: str
    activity_type: str  # "walking" | "running" | "cycling"
    requires_gps: bool
    duration_sec: float
    ground_truth_steps: int
    times_sec: List[float]
    acc_xyz: Optional[List[Tuple[float, float, float]]]
    gyro_xyz: Optional[List[Tuple[float, float, float]]]
    raw_step_events: List[StepCandidateEvent]
    gps_fixes: List[GpsFixEvent]
    manual_pause_windows: List[Tuple[float, float]]


def _sin_signal(
    duration_sec: float,
    freq_hz: float,
    acc_amp: float,
    gyro_amp: float,
    *,
    gyro_freq_hz: Optional[float] = None,
    noise_amp: float = 0.0,
    start_sec: float = 0.0,
) -> Tuple[List[float], List[Tuple[float, float, float]], List[Tuple[float, float, float]]]:
    n = int(round(duration_sec * SAMPLE_HZ))
    gf = gyro_freq_hz if gyro_freq_hz is not None else freq_hz
    ts: List[float] = []
    acc: List[Tuple[float, float, float]] = []
    gyro: List[Tuple[float, float, float]] = []
    for i in range(n):
        t = start_sec + i / SAMPLE_HZ
        # Deterministic pseudo-broadband perturbation via sum of incommensurate sines
        n_a = noise_amp * (
            0.5 * math.sin(2 * math.pi * 6.3 * t)
            + 0.3 * math.sin(2 * math.pi * 9.7 * t)
            + 0.2 * math.sin(2 * math.pi * 13.1 * t)
        )
        n_g = noise_amp * 0.4 * (
            0.5 * math.sin(2 * math.pi * 7.1 * t)
            + 0.5 * math.sin(2 * math.pi * 11.3 * t)
        )
        az = 9.81 + acc_amp * math.sin(2 * math.pi * freq_hz * t) + n_a
        ax = 0.25 * acc_amp * math.cos(2 * math.pi * freq_hz * t) + 0.5 * n_a
        ay = 0.15 * acc_amp * math.sin(2 * math.pi * (freq_hz * 0.5) * t)
        gx = gyro_amp * math.sin(2 * math.pi * gf * t) + n_g
        gy = 0.35 * gyro_amp * math.cos(2 * math.pi * gf * t)
        gz = 0.2 * gyro_amp * math.sin(2 * math.pi * (gf * 0.5) * t)
        ts.append(t)
        acc.append((ax, ay, az))
        gyro.append((gx, gy, gz))
    return ts, acc, gyro


def _step_events_at_rate(
    start_sec: float,
    end_sec: float,
    rate_hz: float,
    source: str,
    interval_ms: int = 0,
) -> List[StepCandidateEvent]:
    events: List[StepCandidateEvent] = []
    if rate_hz <= 0:
        return events
    t = start_sec + 1.0 / rate_hz
    while t <= end_sec + 1e-9:
        events.append(StepCandidateEvent(t, 1, source, interval_ms))
        t += 1.0 / rate_hz
    return events


def build_s01_to_s14_scenarios() -> List[SyntheticScenario]:
    scenarios: List[SyntheticScenario] = []

    # S01: Stationary, no phone movement (indoor/GPS-absent, 20 s)
    ts, acc, gyro = _sin_signal(20.0, 0.0, 0.0, 0.0, noise_amp=0.02)
    scenarios.append(
        SyntheticScenario(
            "S01", "Stationary, no phone movement", "running", True, 20.0, 0,
            ts, acc, gyro,
            # Mirrors V1 shipping Xu stationary false steps on quiet noise
            _step_events_at_rate(0.5, 20.0, 1.5, "xu_running", 0),
            [], [],
        )
    )

    # S02: Stationary, handheld shaking (standing, 20 s, 5.2 Hz vigorous shake)
    ts, acc, gyro = _sin_signal(20.0, 5.2, 4.5, 5.8, noise_amp=1.8)
    scenarios.append(
        SyntheticScenario(
            "S02", "Stationary, handheld shaking", "walking", True, 20.0, 0,
            ts, acc, gyro,
            _step_events_at_rate(1.0, 19.5, 1.8, "forest_oak", 550),
            [], [],
        )
    )

    # S03: Sitting, handheld shaking (20 s, 4.8 Hz erratic wrist shake)
    ts, acc, gyro = _sin_signal(20.0, 4.8, 3.8, 5.2, noise_amp=2.1)
    scenarios.append(
        SyntheticScenario(
            "S03", "Sitting, handheld shaking", "running", True, 20.0, 0,
            ts, acc, gyro,
            _step_events_at_rate(1.0, 19.5, 1.2, "xu_running", 0),
            [], [],
        )
    )

    # S04: Stationary with GPS drift (20 s, GPS reports 0.4 m/s drift fixes, no steps)
    ts, acc, gyro = _sin_signal(20.0, 0.0, 0.0, 0.0, noise_amp=0.02)
    gps_drift = [
        GpsFixEvent(float(s), 0.45, 12.0, 0.45, 0.8, False)
        for s in range(1, 21)
    ]
    scenarios.append(
        SyntheticScenario(
            "S04", "Stationary with GPS drift", "walking", True, 20.0, 0,
            ts, acc, gyro,
            [], gps_drift, [],
        )
    )

    # S05: Genuine slow Walking (20 s, 1.1 Hz = 66 spm, indoor/no GPS)
    ts, acc, gyro = _sin_signal(20.0, 1.1, 1.1, 1.1, noise_amp=0.05)
    ev = _step_events_at_rate(1.0, 19.5, 1.1, "forest_oak", 909)
    scenarios.append(
        SyntheticScenario(
            "S05", "Genuine slow Walking", "walking", False, 20.0, len(ev),
            ts, acc, gyro, ev, [], [],
        )
    )

    # S06: Genuine normal Walking (20 s, 1.8 Hz = 108 spm, outdoor GPS)
    ts, acc, gyro = _sin_signal(20.0, 1.8, 2.2, 1.8, noise_amp=0.08)
    ev = _step_events_at_rate(0.5, 19.5, 1.8, "forest_oak", 555)
    gps_walk = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 21)]
    scenarios.append(
        SyntheticScenario(
            "S06", "Genuine normal Walking", "walking", True, 20.0, len(ev),
            ts, acc, gyro, ev, gps_walk, [],
        )
    )

    # S07: Genuine Running (20 s, 2.8 Hz = 168 spm, outdoor GPS)
    ts, acc, gyro = _sin_signal(20.0, 2.8, 4.8, 2.4, noise_amp=0.12)
    ev = _step_events_at_rate(0.5, 19.5, 2.8, "xu_running", 0)
    gps_run = [GpsFixEvent(float(s), 3.0, 5.0, 3.0, 0.3, False) for s in range(1, 21)]
    scenarios.append(
        SyntheticScenario(
            "S07", "Genuine Running", "running", True, 20.0, len(ev),
            ts, acc, gyro, ev, gps_run, [],
        )
    )

    # S08: Shake (0-10 s) followed by genuine Walking (10-25 s)
    t1, a1, g1 = _sin_signal(10.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=0.0)
    t2, a2, g2 = _sin_signal(15.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=10.0)
    ev_shake = _step_events_at_rate(1.0, 9.5, 1.8, "forest_oak", 550)
    ev_walk = _step_events_at_rate(10.5, 24.5, 1.8, "forest_oak", 555)
    scenarios.append(
        SyntheticScenario(
            "S08", "Shake followed by Walking", "walking", False, 25.0, len(ev_walk),
            t1 + t2, a1 + a2, g1 + g2, ev_shake + ev_walk, [], [],
        )
    )

    # S09: Genuine Walking (0-12 s) followed by stationary shaking (12-25 s)
    t1, a1, g1 = _sin_signal(12.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=0.0)
    t2, a2, g2 = _sin_signal(13.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=12.0)
    ev_walk = _step_events_at_rate(0.5, 11.5, 1.8, "forest_oak", 555)
    ev_shake = _step_events_at_rate(12.5, 24.5, 1.8, "forest_oak", 550)
    scenarios.append(
        SyntheticScenario(
            "S09", "Walking followed by stationary shaking", "walking", False, 25.0, len(ev_walk),
            t1 + t2, a1 + a2, g1 + g2, ev_walk + ev_shake, [], [],
        )
    )

    # S10: Indoor Walking without GNSS (20 s, 1.7 Hz)
    ts, acc, gyro = _sin_signal(20.0, 1.7, 2.0, 1.7, noise_amp=0.06)
    ev = _step_events_at_rate(0.5, 19.5, 1.7, "forest_oak", 588)
    scenarios.append(
        SyntheticScenario(
            "S10", "Indoor Walking without GNSS", "walking", False, 20.0, len(ev),
            ts, acc, gyro, ev, [], [],
        )
    )

    # S11: GNSS outage (10-26 s) and recovery (26-35 s) during stationary shaking
    #      vs genuine outdoor walking before outage (0-10 s)
    t1, a1, g1 = _sin_signal(10.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=0.0)
    t2, a2, g2 = _sin_signal(16.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=10.0)
    t3, a3, g3 = _sin_signal(9.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=26.0)
    ev1 = _step_events_at_rate(0.5, 9.5, 1.8, "forest_oak", 555)
    ev2 = _step_events_at_rate(11.0, 25.5, 1.8, "forest_oak", 550)  # shake during GPS outage!
    ev3 = _step_events_at_rate(26.5, 34.5, 1.8, "forest_oak", 555)
    gps1 = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 11)]
    gps3 = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(27, 36)]
    scenarios.append(
        SyntheticScenario(
            "S11", "GNSS outage (shake) and recovery", "walking", True, 35.0, len(ev1) + len(ev3),
            t1 + t2 + t3, a1 + a2 + a3, g1 + g2 + g3, ev1 + ev2 + ev3, gps1 + gps3, [],
        )
    )

    # S12: Cycling with phone vibration (20 s, GPS 6.0 m/s, handlebar vibration + false step events)
    ts, acc, gyro = _sin_signal(20.0, 4.5, 2.5, 1.2, noise_amp=1.5)
    gps_cyc = [GpsFixEvent(float(s), 6.0, 5.0, 6.0, 0.3, False) for s in range(1, 21)]
    ev_cyc = _step_events_at_rate(1.0, 19.0, 1.5, "forest_oak", 666)
    scenarios.append(
        SyntheticScenario(
            "S12", "Cycling with phone vibration", "cycling", True, 20.0, 0,
            ts, acc, gyro, ev_cyc, gps_cyc, [],
        )
    )

    # S13: Manual Pause (8-16 s) and Resume during Walking (24 s total)
    ts, acc, gyro = _sin_signal(24.0, 1.8, 2.2, 1.8, noise_amp=0.08)
    ev_all = _step_events_at_rate(0.5, 23.5, 1.8, "forest_oak", 555)
    gt_active = [e for e in ev_all if not (8.0 <= e.timestamp_sec <= 16.0)]
    gps_all = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 25)]
    scenarios.append(
        SyntheticScenario(
            "S13", "Manual Pause and Resume", "walking", True, 24.0, len(gt_active),
            ts, acc, gyro, ev_all, gps_all, [(8.0, 16.0)],
        )
    )

    # S14: Missing or delayed gyroscope channel (20 s, accel present, gyro=None)
    ts, acc, _ = _sin_signal(20.0, 1.8, 2.2, 0.0, noise_amp=0.08)
    ev = _step_events_at_rate(0.5, 19.5, 1.8, "forest_oak", 555)
    scenarios.append(
        SyntheticScenario(
            "S14", "Missing gyroscope channel", "walking", False, 20.0, 0,
            ts, acc, None, ev, [], [],
        )
    )

    return scenarios


def _state_at_time(
    timeline: Sequence[Tuple[float, MotionEvidenceState]], t: float
) -> MotionEvidenceState:
    cur = MotionEvidenceState.UNKNOWN
    for ts, st in timeline:
        if ts <= t + 1e-9:
            cur = st
        else:
            break
    return cur


def _is_paused(windows: Sequence[Tuple[float, float]], t: float) -> bool:
    return any(s <= t <= e for s, e in windows)


def simulate_pipeline(scenario: SyntheticScenario, candidate_id: str) -> PipelineMetricsSummary:
    """Replay scenario through audited V1 causal paths + selected candidate."""
    # Precompute causal motion-state timeline for C3 / C5_PROTO
    if candidate_id == "C3":
        state_timeline = classify_motion_state_c3_kang(scenario.times_sec, scenario.gyro_xyz)
    elif candidate_id == "C5_PROTO":
        state_timeline = classify_motion_state_c5_spectral_proto(
            scenario.times_sec, scenario.acc_xyz, scenario.gyro_xyz, sample_hz=SAMPLE_HZ
        )
    else:
        state_timeline = [(0.0, MotionEvidenceState.UNKNOWN)]

    stride_m = STRIDE_LENGTH_RUN_M if scenario.activity_type == "running" else STRIDE_LENGTH_WALK_M

    # StepMotionGate (B1) state mirroring step_motion_gate.dart (kMinBoutSteps=5, kMaxBoutBuildGap=2.2s)
    b1_pending = 0
    b1_active = False
    b1_last_step_t: Optional[float] = None

    raw_steps = 0
    auth_steps = 0
    step_meters = 0.0
    gnss_meters = 0.0
    gps_moving_ms = 0
    oak_moving_ms = 0
    unknown_active_ms = 0
    gps_fallback_active = False
    gps_fallback_ever_activated = False
    last_gps_t: Optional[float] = None
    last_gps_stationary = False
    observed_states: List[str] = []

    # Merge GPS fixes and step events chronologically
    timeline_events: List[Tuple[float, int, object]] = []
    for g in scenario.gps_fixes:
        timeline_events.append((g.timestamp_sec, 0, g))
    for s in scenario.raw_step_events:
        timeline_events.append((s.timestamp_sec, 1, s))
    timeline_events.sort(key=lambda x: (x[0], x[1]))

    for t, kind, obj in timeline_events:
        paused = _is_paused(scenario.manual_pause_windows, t)
        if kind == 0:
            g: GpsFixEvent = obj  # type: ignore[assignment]
            if paused:
                continue
            last_gps_t = t
            last_gps_stationary = (
                g.is_stationary_by_gps
                and g.accuracy_m > 0
                and g.speed_mps == 0.0
                and g.speed_accuracy_mps > 0
            )
            gnss_meters += g.delta_meters
            if g.delta_meters > 0:
                gps_moving_ms += 1000
            # GPS recovery clears fallback
            if gps_fallback_active and g.accuracy_m <= 15.0:
                gps_fallback_active = False
            continue

        ev: StepCandidateEvent = obj  # type: ignore[assignment]
        if scenario.activity_type == "cycling":
            # Audited V1 invariant: cycling never tracks steps
            continue
        if paused:
            continue

        raw_steps += ev.raw_delta
        fresh_stat_lock = (
            last_gps_t is not None and (t - last_gps_t) < 5.0 and last_gps_stationary
        )
        sec_since_gps = (t - last_gps_t) if last_gps_t is not None else 999.0

        if candidate_id == "B0":
            # Frozen V1: every raw step is authoritative
            acc_delta = ev.raw_delta
            dist_ok = not fresh_stat_lock
            move_ok = not fresh_stat_lock
            st = MotionEvidenceState.UNKNOWN
        elif candidate_id == "B1":
            # Existing StepMotionGate comparator (5-step bout rule)
            st = MotionEvidenceState.UNKNOWN
            if b1_last_step_t is not None and (t - b1_last_step_t) > 3.5:
                b1_active = False
                b1_pending = 0
            if b1_active:
                acc_delta = ev.raw_delta
            else:
                if b1_last_step_t is not None and (t - b1_last_step_t) > 2.2:
                    b1_pending = 0
                b1_pending += ev.raw_delta
                if b1_pending >= 5:
                    b1_active = True
                    acc_delta = b1_pending
                    b1_pending = 0
                else:
                    acc_delta = 0
            b1_last_step_t = t
            dist_ok = acc_delta > 0 and not fresh_stat_lock
            move_ok = acc_delta > 0 and not fresh_stat_lock
        else:
            st = _state_at_time(state_timeline, t)
            if st.value not in observed_states:
                observed_states.append(st.value)
            dec = authorize_step_candidate(
                activity_type=scenario.activity_type,
                event=ev,
                motion_state=st,
                is_manually_paused=paused,
                has_fresh_stationary_gps_lock=fresh_stat_lock,
            )
            acc_delta = dec.authorized_delta
            dist_ok = dec.distance_authorized
            move_ok = dec.moving_time_authorized
            if st == MotionEvidenceState.UNKNOWN and ev.raw_delta > 0:
                unknown_active_ms += max(500, ev.detector_interval_ms)

        auth_steps += acc_delta

        # Fallback activation (WorkoutTrackingEngine.evaluateStepUpdate: >=8 steps & >=12s since GPS)
        if (
            scenario.requires_gps
            and not gps_fallback_active
            and dist_ok
            and auth_steps >= 8
            and sec_since_gps >= 12.0
        ):
            gps_fallback_active = True
            gps_fallback_ever_activated = True

        # Step-derived distance (only if indoor OR gpsFallbackActive)
        in_step_lane = (not scenario.requires_gps) or gps_fallback_active
        if acc_delta > 0 and dist_ok and in_step_lane:
            step_meters += acc_delta * stride_m
            if move_ok and ev.source == "forest_oak" and ev.detector_interval_ms > 0:
                oak_moving_ms += ev.detector_interval_ms

    supported_moving_ms = gps_moving_ms + oak_moving_ms
    total_distance_km = (gnss_meters + step_meters) / 1000.0

    # Audited V1 versioned alignedGpsEdges guard (workout_session_finalizer.dart:239-274,
    # deterministic-finalize-worker/index.ts:1195-1220)
    aligned_gps_edges = (
        scenario.requires_gps
        and gnss_meters > 0.0
        and step_meters == 0.0
        and oak_moving_ms == 0
        and gps_moving_ms > 0
    )

    if aligned_gps_edges:
        speed_kmh = (gnss_meters / 1000.0) / (gps_moving_ms / 3_600_000.0)
        if scenario.activity_type == "cycling":
            met = 6.8 if speed_kmh >= 16.0 else 4.0
        elif scenario.activity_type == "running":
            met = 9.8 if speed_kmh >= 9.6 else 8.3
        else:
            met = 3.5 if speed_kmh >= 4.5 else 2.8
        calories = round(met * WEIGHT_KG * (gps_moving_ms / 3_600_000.0), 4)
        met_avail = MetricAvailability.AVAILABLE.value
        validity = "verified"
    else:
        calories = 0.0
        met_avail = MetricAvailability.UNAVAILABLE.value
        validity = "unverified"

    cadence_avail = (
        MetricAvailability.AVAILABLE.value if auth_steps > 0 else MetricAvailability.UNAVAILABLE.value
    )
    false_steps = max(0, auth_steps - scenario.ground_truth_steps)

    return PipelineMetricsSummary(
        scenario_id=scenario.scenario_id,
        candidate_id=candidate_id,
        activity_type=scenario.activity_type,
        raw_detected_steps=raw_steps,
        authoritative_steps=auth_steps,
        false_step_count=false_steps,
        step_derived_meters=round(step_meters, 3),
        gnss_derived_meters=round(gnss_meters, 3),
        supported_moving_ms=supported_moving_ms,
        unknown_active_ms=unknown_active_ms,
        cadence_availability=cadence_avail,
        met_code_availability=met_avail,
        estimated_workout_calories_kcal=calories,
        aligned_gps_edges=aligned_gps_edges,
        gps_fallback_activated=gps_fallback_ever_activated,
        final_saved_distance_km=round(total_distance_km, 5),
        final_saved_steps=0 if scenario.activity_type == "cycling" else auth_steps,
        final_worker_calories_kcal=calories,
        worker_validity_status=validity,
        motion_states_observed=observed_states,
    )


def run_all_smoke_scenarios(output_path: Optional[Path] = None) -> Dict[str, object]:
    scenarios = build_s01_to_s14_scenarios()
    candidates = ["B0", "B1", "C3", "C5_PROTO"]
    rows: List[Dict[str, object]] = []
    for sc in scenarios:
        for cand in candidates:
            res = simulate_pipeline(sc, cand)
            rows.append(asdict(res))

    payload: Dict[str, object] = {
        "evidence_class": "SYNTHETIC_ENGINEERING_CHECK",
        "empirical_human_motion_evidence": False,
        "candidates": candidates,
        "scenario_count": len(scenarios),
        "results": rows,
    }
    if output_path is not None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return payload


if __name__ == "__main__":
    out = Path("docs/research/v2_locomotion/deterministic_smoke_results_20261202.json")
    data = run_all_smoke_scenarios(out)
    print(f"Wrote {len(data['results'])} rows to {out}")
