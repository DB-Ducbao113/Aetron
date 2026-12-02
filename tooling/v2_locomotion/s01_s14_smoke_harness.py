"""Stage 4: Deterministic Integrated Smoke Test Harness (S01-S14) — V2-01 & V2-05 Corrected.

SYNTHETIC ENGINEERING CHECKS ONLY — NOT EMPIRICAL HUMAN-MOTION EVIDENCE.
NOT Z2 INTEGRATED PRODUCTION EVIDENCE (Dart production-seam tests cover Z2).

Enforces V2-01 per-event & matched-interval false-step attribution:
  - Explicitly distinguishes true_positive_steps, false_positive_steps,
    missed_genuine_steps, step_count_mae, non_locomotion_false_step_rate_per_min,
    startup_latency_sec, transition_out_spillover_steps, and recovery_latency_sec.
  - Preserves S09 and S11 adverse transition-out spillover findings.
  - Never uses net-total max(0, authorized - ground_truth) cancellation.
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
    resolve_causal_state_with_ttl,
)

SAMPLE_HZ = 50.0
STRIDE_LENGTH_WALK_M = 0.72
STRIDE_LENGTH_RUN_M = 1.05
WEIGHT_KG = 70.0


@dataclass(frozen=True)
class SyntheticScenario:
    scenario_id: str
    name: str
    activity_type: str
    requires_gps: bool
    duration_sec: float
    ground_truth_steps: int
    non_locomotion_duration_sec: float
    genuine_onset_sec: Optional[float]
    transition_out_sec: Optional[float]
    recovery_onset_sec: Optional[float]
    acc_times_sec: List[float]
    acc_xyz: Optional[List[Tuple[float, float, float]]]
    gyro_times_sec: List[float]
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
    *,
    interval_ms: int = 0,
    is_genuine: bool,
) -> List[StepCandidateEvent]:
    events: List[StepCandidateEvent] = []
    if rate_hz <= 0:
        return events
    t = start_sec + 1.0 / rate_hz
    while t <= end_sec + 1e-9:
        events.append(StepCandidateEvent(t, 1, source, interval_ms, is_genuine))
        t += 1.0 / rate_hz
    return events


def build_s01_to_s14_scenarios() -> List[SyntheticScenario]:
    scenarios: List[SyntheticScenario] = []

    # S01: Stationary, no phone movement (20 s)
    ts, acc, gyro = _sin_signal(20.0, 0.0, 0.0, 0.0, noise_amp=0.02)
    scenarios.append(
        SyntheticScenario(
            "S01", "Stationary, no phone movement", "running", True, 20.0, 0, 20.0,
            None, None, None, ts, acc, ts, gyro,
            _step_events_at_rate(0.5, 20.0, 1.5, "xu_running", interval_ms=0, is_genuine=False),
            [], [],
        )
    )

    # S02: Stationary, handheld shaking (standing, 20 s)
    ts, acc, gyro = _sin_signal(20.0, 5.2, 4.5, 5.8, noise_amp=1.8)
    scenarios.append(
        SyntheticScenario(
            "S02", "Stationary, handheld shaking", "walking", True, 20.0, 0, 20.0,
            None, None, None, ts, acc, ts, gyro,
            _step_events_at_rate(1.0, 19.5, 1.8, "forest_oak", interval_ms=550, is_genuine=False),
            [], [],
        )
    )

    # S03: Sitting, handheld shaking (20 s)
    ts, acc, gyro = _sin_signal(20.0, 4.8, 3.8, 5.2, noise_amp=2.1)
    scenarios.append(
        SyntheticScenario(
            "S03", "Sitting, handheld shaking", "running", True, 20.0, 0, 20.0,
            None, None, None, ts, acc, ts, gyro,
            _step_events_at_rate(1.0, 19.5, 1.2, "xu_running", interval_ms=0, is_genuine=False),
            [], [],
        )
    )

    # S04: Stationary with GPS drift (20 s)
    ts, acc, gyro = _sin_signal(20.0, 0.0, 0.0, 0.0, noise_amp=0.02)
    gps_drift = [GpsFixEvent(float(s), 0.45, 12.0, 0.45, 0.8, False) for s in range(1, 21)]
    scenarios.append(
        SyntheticScenario(
            "S04", "Stationary with GPS drift", "walking", True, 20.0, 0, 20.0,
            None, None, None, ts, acc, ts, gyro, [], gps_drift, [],
        )
    )

    # S05: Genuine slow Walking (20 s, 1.1 Hz = 66 spm, indoor)
    ts, acc, gyro = _sin_signal(20.0, 1.1, 1.1, 1.1, noise_amp=0.05)
    ev = _step_events_at_rate(1.0, 19.5, 1.1, "forest_oak", interval_ms=909, is_genuine=True)
    scenarios.append(
        SyntheticScenario(
            "S05", "Genuine slow Walking", "walking", False, 20.0, len(ev), 0.0,
            0.0, None, None, ts, acc, ts, gyro, ev, [], [],
        )
    )

    # S06: Genuine normal Walking (20 s, 1.8 Hz, outdoor GPS)
    ts, acc, gyro = _sin_signal(20.0, 1.8, 2.2, 1.8, noise_amp=0.08)
    ev = _step_events_at_rate(0.5, 19.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    gps_walk = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 21)]
    scenarios.append(
        SyntheticScenario(
            "S06", "Genuine normal Walking", "walking", True, 20.0, len(ev), 0.0,
            0.0, None, None, ts, acc, ts, gyro, ev, gps_walk, [],
        )
    )

    # S07: Genuine Running (20 s, 2.8 Hz, outdoor GPS)
    ts, acc, gyro = _sin_signal(20.0, 2.8, 4.8, 2.4, noise_amp=0.12)
    ev = _step_events_at_rate(0.5, 19.5, 2.8, "xu_running", interval_ms=0, is_genuine=True)
    gps_run = [GpsFixEvent(float(s), 3.0, 5.0, 3.0, 0.3, False) for s in range(1, 21)]
    scenarios.append(
        SyntheticScenario(
            "S07", "Genuine Running", "running", True, 20.0, len(ev), 0.0,
            0.0, None, None, ts, acc, ts, gyro, ev, gps_run, [],
        )
    )

    # S08: Shake (0-10 s) followed by genuine Walking (10-25 s)
    t1, a1, g1 = _sin_signal(10.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=0.0)
    t2, a2, g2 = _sin_signal(15.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=10.0)
    ev_shake = _step_events_at_rate(1.0, 9.5, 1.8, "forest_oak", interval_ms=550, is_genuine=False)
    ev_walk = _step_events_at_rate(10.5, 24.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    scenarios.append(
        SyntheticScenario(
            "S08", "Shake followed by Walking", "walking", False, 25.0, len(ev_walk), 10.0,
            10.0, None, 10.0, t1 + t2, a1 + a2, t1 + t2, g1 + g2, ev_shake + ev_walk, [], [],
        )
    )

    # S09: Genuine Walking (0-12 s) followed by stationary shaking (12-25 s)
    t1, a1, g1 = _sin_signal(12.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=0.0)
    t2, a2, g2 = _sin_signal(13.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=12.0)
    ev_walk = _step_events_at_rate(0.5, 11.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    ev_shake = _step_events_at_rate(12.5, 24.5, 1.8, "forest_oak", interval_ms=550, is_genuine=False)
    scenarios.append(
        SyntheticScenario(
            "S09", "Walking followed by stationary shaking", "walking", False, 25.0, len(ev_walk), 13.0,
            0.0, 12.0, None, t1 + t2, a1 + a2, t1 + t2, g1 + g2, ev_walk + ev_shake, [], [],
        )
    )

    # S10: Indoor Walking without GNSS (20 s, 1.7 Hz)
    ts, acc, gyro = _sin_signal(20.0, 1.7, 2.0, 1.7, noise_amp=0.06)
    ev = _step_events_at_rate(0.5, 19.5, 1.7, "forest_oak", interval_ms=588, is_genuine=True)
    scenarios.append(
        SyntheticScenario(
            "S10", "Indoor Walking without GNSS", "walking", False, 20.0, len(ev), 0.0,
            0.0, None, None, ts, acc, ts, gyro, ev, [], [],
        )
    )

    # S11: GNSS outage with shaking (10-26 s) + recovery (26-35 s)
    t1, a1, g1 = _sin_signal(10.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=0.0)
    t2, a2, g2 = _sin_signal(16.0, 5.2, 4.5, 5.8, noise_amp=1.8, start_sec=10.0)
    t3, a3, g3 = _sin_signal(9.0, 1.8, 2.2, 1.8, noise_amp=0.08, start_sec=26.0)
    ev1 = _step_events_at_rate(0.5, 9.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    ev2 = _step_events_at_rate(11.0, 25.5, 1.8, "forest_oak", interval_ms=550, is_genuine=False)
    ev3 = _step_events_at_rate(26.5, 34.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    gps1 = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 11)]
    gps3 = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(27, 36)]
    scenarios.append(
        SyntheticScenario(
            "S11", "GNSS outage (shake) and recovery", "walking", True, 35.0, len(ev1) + len(ev3), 16.0,
            0.0, 10.0, 26.0, t1 + t2 + t3, a1 + a2 + a3, t1 + t2 + t3, g1 + g2 + g3,
            ev1 + ev2 + ev3, gps1 + gps3, [],
        )
    )

    # S12: Cycling with phone vibration (20 s)
    ts, acc, gyro = _sin_signal(20.0, 4.5, 2.5, 1.2, noise_amp=1.5)
    gps_cyc = [GpsFixEvent(float(s), 6.0, 5.0, 6.0, 0.3, False) for s in range(1, 21)]
    ev_cyc = _step_events_at_rate(1.0, 19.0, 1.5, "forest_oak", interval_ms=666, is_genuine=False)
    scenarios.append(
        SyntheticScenario(
            "S12", "Cycling with phone vibration", "cycling", True, 20.0, 0, 20.0,
            None, None, None, ts, acc, ts, gyro, ev_cyc, gps_cyc, [],
        )
    )

    # S13: Manual Pause (8-16 s) and Resume during Walking (24 s)
    ts, acc, gyro = _sin_signal(24.0, 1.8, 2.2, 1.8, noise_amp=0.08)
    ev_all = [
        StepCandidateEvent(
            e.timestamp_sec,
            e.raw_delta,
            e.source,
            e.detector_interval_ms,
            is_genuine_locomotion=not (8.0 <= e.timestamp_sec <= 16.0),
        )
        for e in _step_events_at_rate(0.5, 23.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    ]
    gt_active = [e for e in ev_all if e.is_genuine_locomotion]
    gps_all = [GpsFixEvent(float(s), 1.35, 5.0, 1.35, 0.3, False) for s in range(1, 25)]
    scenarios.append(
        SyntheticScenario(
            "S13", "Manual Pause and Resume", "walking", True, 24.0, len(gt_active), 8.0,
            0.0, None, None, ts, acc, ts, gyro, ev_all, gps_all, [(8.0, 16.0)],
        )
    )

    # S14: Missing gyroscope channel (20 s)
    ts, acc, _ = _sin_signal(20.0, 1.8, 2.2, 0.0, noise_amp=0.08)
    ev = _step_events_at_rate(0.5, 19.5, 1.8, "forest_oak", interval_ms=555, is_genuine=True)
    scenarios.append(
        SyntheticScenario(
            "S14", "Missing gyroscope channel", "walking", False, 20.0, len(ev), 0.0,
            0.0, None, None, ts, acc, [], None, ev, [], [],
        )
    )

    return scenarios


def _is_paused(windows: Sequence[Tuple[float, float]], t: float) -> bool:
    return any(s <= t <= e for s, e in windows)


def simulate_pipeline(scenario: SyntheticScenario, candidate_id: str) -> PipelineMetricsSummary:
    if candidate_id == "C3":
        state_timeline = classify_motion_state_c3_kang(scenario.gyro_times_sec, scenario.gyro_xyz)
    elif candidate_id == "C5_PROTO":
        state_timeline = classify_motion_state_c5_spectral_proto(
            scenario.acc_times_sec, scenario.acc_xyz, scenario.gyro_times_sec, scenario.gyro_xyz,
            sample_hz=SAMPLE_HZ,
        )
    else:
        state_timeline = []

    stride_m = STRIDE_LENGTH_RUN_M if scenario.activity_type == "running" else STRIDE_LENGTH_WALK_M

    b1_pending = 0
    b1_active = False
    b1_last_step_t: Optional[float] = None

    raw_steps = 0
    auth_steps = 0
    tp_steps = 0
    fp_steps = 0
    missed_genuine_steps = 0
    spillover_steps = 0
    first_tp_time: Optional[float] = None
    first_recovery_tp_time: Optional[float] = None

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
            if gps_fallback_active and g.accuracy_m <= 15.0:
                gps_fallback_active = False
            continue

        ev: StepCandidateEvent = obj  # type: ignore[assignment]
        if scenario.activity_type == "cycling" or paused:
            continue

        raw_steps += ev.raw_delta
        fresh_stat_lock = (
            last_gps_t is not None and (t - last_gps_t) < 5.0 and last_gps_stationary
        )
        sec_since_gps = (t - last_gps_t) if last_gps_t is not None else 999.0

        if candidate_id == "B0":
            acc_delta = ev.raw_delta
            dist_ok = not fresh_stat_lock
            move_ok = not fresh_stat_lock
        elif candidate_id == "B1":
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
            st, age = resolve_causal_state_with_ttl(state_timeline, t, max_classification_age_sec=3.0)
            if st.value not in observed_states:
                observed_states.append(st.value)
            dec = authorize_step_candidate(
                activity_type=scenario.activity_type,
                candidate_id=candidate_id,
                event=ev,
                motion_state=st,
                is_manually_paused=paused,
                has_fresh_stationary_gps_lock=fresh_stat_lock,
                classification_age_sec=age,
                max_classification_age_sec=3.0,
            )
            acc_delta = dec.authorized_delta
            dist_ok = dec.distance_authorized
            move_ok = dec.moving_time_authorized
            if dec.motion_state == MotionEvidenceState.UNKNOWN and ev.raw_delta > 0:
                unknown_active_ms += max(500, ev.detector_interval_ms)

        auth_steps += acc_delta

        # V2-01 per-event attribution (NEVER net-offset!)
        if ev.is_genuine_locomotion:
            tp_steps += min(acc_delta, ev.raw_delta)
            missed_genuine_steps += max(0, ev.raw_delta - acc_delta)
            if acc_delta > 0:
                if first_tp_time is None:
                    first_tp_time = t
                if (
                    scenario.recovery_onset_sec is not None
                    and t >= scenario.recovery_onset_sec
                    and first_recovery_tp_time is None
                ):
                    first_recovery_tp_time = t
        else:
            fp_steps += acc_delta
            if (
                acc_delta > 0
                and scenario.transition_out_sec is not None
                and t >= scenario.transition_out_sec
            ):
                spillover_steps += acc_delta

        if (
            scenario.requires_gps
            and not gps_fallback_active
            and dist_ok
            and auth_steps >= 8
            and sec_since_gps >= 12.0
        ):
            gps_fallback_active = True
            gps_fallback_ever_activated = True

        in_step_lane = (not scenario.requires_gps) or gps_fallback_active
        if acc_delta > 0 and dist_ok and in_step_lane:
            step_meters += acc_delta * stride_m
            if move_ok and ev.source == "forest_oak" and ev.detector_interval_ms > 0:
                oak_moving_ms += ev.detector_interval_ms

    supported_moving_ms = gps_moving_ms + oak_moving_ms
    total_distance_km = (gnss_meters + step_meters) / 1000.0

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
        calories: Optional[float] = round(met * WEIGHT_KG * (gps_moving_ms / 3_600_000.0), 4)
        met_avail = MetricAvailability.AVAILABLE.value
        cal_avail = MetricAvailability.AVAILABLE.value
        validity = "verified"
    else:
        # V2-05: Never reinterpret unavailable calories as confirmed physiological 0.0
        calories = None
        met_avail = MetricAvailability.UNAVAILABLE.value
        cal_avail = MetricAvailability.UNAVAILABLE.value
        validity = "unverified"

    cadence_avail = (
        MetricAvailability.AVAILABLE.value if auth_steps > 0 else MetricAvailability.UNAVAILABLE.value
    )
    non_loco_rate = (
        round(fp_steps / (scenario.non_locomotion_duration_sec / 60.0), 2)
        if scenario.non_locomotion_duration_sec > 0
        else None
    )
    startup_lat = (
        round(first_tp_time - scenario.genuine_onset_sec, 3)
        if (first_tp_time is not None and scenario.genuine_onset_sec is not None)
        else None
    )
    recov_lat = (
        round(first_recovery_tp_time - scenario.recovery_onset_sec, 3)
        if (first_recovery_tp_time is not None and scenario.recovery_onset_sec is not None)
        else None
    )

    return PipelineMetricsSummary(
        scenario_id=scenario.scenario_id,
        candidate_id=candidate_id,
        activity_type=scenario.activity_type,
        raw_detected_steps=raw_steps,
        authoritative_steps=auth_steps,
        ground_truth_steps=scenario.ground_truth_steps,
        true_positive_steps=tp_steps,
        false_positive_steps=fp_steps,
        missed_genuine_steps=missed_genuine_steps,
        step_count_mae=abs(auth_steps - scenario.ground_truth_steps),
        non_locomotion_duration_sec=scenario.non_locomotion_duration_sec,
        non_locomotion_false_step_rate_per_min=non_loco_rate,
        startup_latency_sec=startup_lat,
        transition_out_spillover_steps=spillover_steps,
        recovery_latency_sec=recov_lat,
        step_derived_meters=round(step_meters, 3),
        gnss_derived_meters=round(gnss_meters, 3),
        supported_moving_ms=supported_moving_ms,
        unknown_active_ms=unknown_active_ms,
        cadence_availability=cadence_avail,
        met_code_availability=met_avail,
        calories_availability=cal_avail,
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
            rows.append(asdict(simulate_pipeline(sc, cand)))

    payload: Dict[str, object] = {
        "evidence_class": "SYNTHETIC_ENGINEERING_CHECK",
        "empirical_human_motion_evidence": False,
        "z2_production_evidence": False,
        "false_step_attribution_policy": "PER_EVENT_MATCHED_INTERVAL_NO_NET_CANCELLATION",
        "candidates": candidates,
        "scenario_count": len(scenarios),
        "results": rows,
    }
    if output_path is not None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    return payload
