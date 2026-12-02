"""Stage 2: Causal Measurement Authorization & Timestamp Semantics (V2-05).

Test-only / research-only implementation. Zero production files modified.

Enforces Supervisor Directives V2-05:
  1. Candidate-to-activity routing: walking-only candidates (C1, C2, C3)
     CANNOT authorize Running workouts by themselves.
  2. Explicit policy for genuine walking intervals inside Running workouts
     (only permitted when the candidate explicitly supports Running/dual mode).
  3. Independent timestamp verification for accelerometer and gyroscope:
     never align asynchronous channels by array index; reject invalid, NaN,
     duplicate, or reversed timestamps.
  4. Classification TTL / staleness expiry (max_classification_age_sec):
     stale classifications expire to UNKNOWN and never retain authority
     indefinitely.
  5. Strict causality: window decisions at t_end use ONLY samples t <= t_end.
  6. Oak batch historical sub-interval authorization: each historical step
     or sub-interval is authorized against the causal motion state valid at
     THAT step's timestamp (never authorizing an entire 10s historical bout
     from the latest motion state alone).
  7. Explicit MetricAvailability semantics: unavailable calories are NEVER
     reinterpreted as confirmed physiological zero.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from enum import Enum
from typing import Dict, List, Optional, Sequence, Tuple

from .p17_casado_walking import extract_window_features
from .p19_kang_gyro_walking import classify_kang_windows


class MotionEvidenceState(str, Enum):
    WALKING = "WALKING"
    RUNNING = "RUNNING"
    NON_LOCOMOTION = "NON_LOCOMOTION"
    UNKNOWN = "UNKNOWN"


class MetricAvailability(str, Enum):
    AVAILABLE = "available"
    PARTIAL_ESTIMATE = "partial_estimate"
    UNAVAILABLE = "unavailable"


CANDIDATE_SUPPORTED_ACTIVITIES: Dict[str, Tuple[str, ...]] = {
    "C1": ("walking",),
    "C2": ("walking",),
    "C3": ("walking",),
    "C5_PROTO": ("walking", "running"),
}


@dataclass(frozen=True)
class StepCandidateEvent:
    timestamp_sec: float
    raw_delta: int
    source: str  # "forest_oak" | "xu_running" | "os_pedometer"
    detector_interval_ms: int = 0
    is_genuine_locomotion: bool = False  # Ground-truth interval label for V2-01 attribution


@dataclass(frozen=True)
class GpsFixEvent:
    timestamp_sec: float
    delta_meters: float
    accuracy_m: float
    speed_mps: float
    speed_accuracy_mps: float
    is_stationary_by_gps: bool


@dataclass(frozen=True)
class MotionAuthorizationDecision:
    timestamp_sec: float
    raw_delta: int
    motion_state: MotionEvidenceState
    authorized_delta: int
    distance_authorized: bool
    moving_time_authorized: bool
    cadence_authorized: bool
    classification_age_sec: Optional[float]
    reason: str


def sanitize_sensor_stream(
    times_sec: Sequence[float],
    xyz: Optional[Sequence[Tuple[float, float, float]]],
) -> Tuple[List[float], List[Tuple[float, float, float]], int]:
    """Validate timestamps independently; reject NaN/inf, duplicate, and reversed samples.

    Returns (clean_times, clean_xyz, rejected_count).
    """
    if xyz is None or len(times_sec) == 0 or len(xyz) == 0:
        return [], [], 0
    n = min(len(times_sec), len(xyz))
    clean_t: List[float] = []
    clean_v: List[Tuple[float, float, float]] = []
    rejected = 0
    last_t: Optional[float] = None
    for i in range(n):
        t = times_sec[i]
        x, y, z = xyz[i]
        if not (
            math.isfinite(t)
            and math.isfinite(x)
            and math.isfinite(y)
            and math.isfinite(z)
        ):
            rejected += 1
            continue
        if last_t is not None and t <= last_t:
            # Reject duplicate or reversed timestamp
            rejected += 1
            continue
        clean_t.append(t)
        clean_v.append((x, y, z))
        last_t = t
    return clean_t, clean_v, rejected


def resolve_causal_state_with_ttl(
    timeline: Sequence[Tuple[float, MotionEvidenceState]],
    query_time_sec: float,
    *,
    max_classification_age_sec: float = 3.0,
) -> Tuple[MotionEvidenceState, Optional[float]]:
    """Return latest causal state at t <= query_time_sec, expiring stale states to UNKNOWN."""
    latest_t: Optional[float] = None
    latest_state = MotionEvidenceState.UNKNOWN
    for ts, st in timeline:
        if ts <= query_time_sec + 1e-9:
            latest_t = ts
            latest_state = st
        else:
            break
    if latest_t is None:
        return MotionEvidenceState.UNKNOWN, None
    age = query_time_sec - latest_t
    if age > max_classification_age_sec:
        return MotionEvidenceState.UNKNOWN, age
    return latest_state, age


def authorize_step_candidate(
    *,
    activity_type: str,
    candidate_id: str,
    event: StepCandidateEvent,
    motion_state: MotionEvidenceState,
    is_manually_paused: bool,
    has_fresh_stationary_gps_lock: bool,
    classification_age_sec: Optional[float] = 0.0,
    max_classification_age_sec: float = 3.0,
    allow_walking_intervals_in_running: bool = True,
) -> MotionAuthorizationDecision:
    """Pure, deterministic measurement authorization decision enforcing V2-05."""
    act = activity_type.lower()

    # Invariant: Cycling is 100% independent of pedestrian step authorization
    if act == "cycling":
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="cycling_pedestrian_isolated",
        )

    # Invariant: Manual pause blocks all step authority
    if is_manually_paused:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="manual_pause_active",
        )

    if event.raw_delta <= 0:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=0,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="zero_raw_delta",
        )

    # V2-05: Candidate-to-activity routing guard
    # Walking-only C1, C2, C3 MUST NOT authorize Running measurement by themselves
    supported = CANDIDATE_SUPPORTED_ACTIVITIES.get(candidate_id)
    if supported is not None and act not in supported:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=MotionEvidenceState.UNKNOWN,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="candidate_activity_scope_unsupported",
        )

    # V2-05: Stale classification expiry
    if (
        classification_age_sec is None
        or classification_age_sec < 0.0
        or classification_age_sec > max_classification_age_sec
    ):
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=MotionEvidenceState.UNKNOWN,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="classification_stale_expired_to_unknown",
        )

    if motion_state == MotionEvidenceState.UNKNOWN:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="motion_evidence_unknown_abstain",
        )

    if motion_state == MotionEvidenceState.NON_LOCOMOTION:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="non_locomotion_rejected",
        )

    # Matched locomotion state check (with explicit walk-break policy in Running)
    if act == "walking":
        matched = motion_state == MotionEvidenceState.WALKING
    elif act == "running":
        matched = motion_state == MotionEvidenceState.RUNNING or (
            allow_walking_intervals_in_running and motion_state == MotionEvidenceState.WALKING
        )
    else:
        matched = False

    if not matched:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            classification_age_sec=classification_age_sec,
            reason="activity_motion_state_mismatch",
        )

    dist_ok = not has_fresh_stationary_gps_lock
    move_ok = not has_fresh_stationary_gps_lock
    return MotionAuthorizationDecision(
        timestamp_sec=event.timestamp_sec,
        raw_delta=event.raw_delta,
        motion_state=motion_state,
        authorized_delta=event.raw_delta,
        distance_authorized=dist_ok,
        moving_time_authorized=move_ok,
        cadence_authorized=True,
        classification_age_sec=classification_age_sec,
        reason="authorized_matched_locomotion" if dist_ok else "authorized_steps_gps_stationary_locked",
    )


def authorize_oak_batch_by_subintervals(
    *,
    activity_type: str,
    candidate_id: str,
    sub_events: Sequence[StepCandidateEvent],
    state_timeline: Sequence[Tuple[float, MotionEvidenceState]],
    is_manually_paused_fn,
    has_fresh_stationary_gps_lock_fn,
    max_classification_age_sec: float = 3.0,
) -> List[MotionAuthorizationDecision]:
    """V2-05: Authorize each historical Oak bout sub-interval against the state at THAT timestamp."""
    decisions: List[MotionAuthorizationDecision] = []
    for ev in sub_events:
        st, age = resolve_causal_state_with_ttl(
            state_timeline,
            ev.timestamp_sec,
            max_classification_age_sec=max_classification_age_sec,
        )
        decisions.append(
            authorize_step_candidate(
                activity_type=activity_type,
                candidate_id=candidate_id,
                event=ev,
                motion_state=st,
                is_manually_paused=is_manually_paused_fn(ev.timestamp_sec),
                has_fresh_stationary_gps_lock=has_fresh_stationary_gps_lock_fn(ev.timestamp_sec),
                classification_age_sec=age,
                max_classification_age_sec=max_classification_age_sec,
            )
        )
    return decisions


def classify_motion_state_c3_kang(
    gyro_times_sec: Sequence[float],
    gyro_xyz: Optional[Sequence[Tuple[float, float, float]]],
) -> List[Tuple[float, MotionEvidenceState]]:
    """Candidate C3: Faithful Kang (2018) P19 gyroscope FFT -> MotionEvidenceState.

    Independently sanitizes gyroscope timestamps (rejects NaN, duplicate, reversed).
    """
    clean_t, clean_g, _ = sanitize_sensor_stream(gyro_times_sec, gyro_xyz)
    if len(clean_t) < 2:
        return []
    windows = classify_kang_windows(clean_t, clean_g)
    return [
        (
            w.window_end_sec,
            MotionEvidenceState.WALKING if w.is_walking else MotionEvidenceState.NON_LOCOMOTION,
        )
        for w in windows
    ]


def _resample_channel_causal(
    times: Sequence[float],
    xyz: Sequence[Tuple[float, float, float]],
    grid: Sequence[float],
    max_gap_sec: float = 0.5,
) -> Optional[List[Tuple[float, float, float]]]:
    """Interpolate a sanitized channel onto a common causal timestamp grid.

    Returns None if any gap > max_gap_sec or grid lies outside [times[0], times[-1]].
    """
    if not times or not grid:
        return None
    if grid[0] < times[0] - 1e-9 or grid[-1] > times[-1] + 1e-9:
        return None
    out: List[Tuple[float, float, float]] = []
    j = 0
    n = len(times)
    for g in grid:
        while j + 1 < n and times[j + 1] < g:
            j += 1
        if j + 1 < n and (times[j + 1] - times[j]) > max_gap_sec:
            return None
        if j + 1 >= n or times[j + 1] == times[j]:
            out.append(xyz[j])
        else:
            frac = (g - times[j]) / (times[j + 1] - times[j])
            a, b = xyz[j], xyz[j + 1]
            out.append(
                (
                    a[0] + frac * (b[0] - a[0]),
                    a[1] + frac * (b[1] - a[1]),
                    a[2] + frac * (b[2] - a[2]),
                )
            )
    return out


def classify_motion_state_c5_spectral_proto(
    acc_times_sec: Sequence[float],
    acc_xyz: Optional[Sequence[Tuple[float, float, float]]],
    gyro_times_sec: Sequence[float],
    gyro_xyz: Optional[Sequence[Tuple[float, float, float]]],
    *,
    sample_hz: float = 50.0,
    window_sec: float = 2.5,
    hop_sec: float = 1.0,
) -> List[Tuple[float, MotionEvidenceState]]:
    """Candidate C5_PROTO: Causal Accel+Gyro spectral gait recognizer with independent timestamps.

    Never aligns asynchronous accel/gyro by array index: both channels are independently
    sanitized and interpolated onto each causal window's shared timestamp grid.
    """
    a_t, a_v, _ = sanitize_sensor_stream(acc_times_sec, acc_xyz)
    g_t, g_v, _ = sanitize_sensor_stream(gyro_times_sec, gyro_xyz)
    if len(a_t) < 2 or len(g_t) < 2:
        return []

    t_start = max(a_t[0], g_t[0])
    t_end = min(a_t[-1], g_t[-1])
    if t_end - t_start < window_sec:
        return []

    win_n = max(16, int(round(window_sec * sample_hz)))
    dt = 1.0 / sample_hz
    states: List[Tuple[float, MotionEvidenceState]] = []

    cur_start = t_start
    while cur_start + window_sec <= t_end + 1e-9:
        grid = [cur_start + k * dt for k in range(win_n)]
        a_win = _resample_channel_causal(a_t, a_v, grid, max_gap_sec=0.5)
        g_win = _resample_channel_causal(g_t, g_v, grid, max_gap_sec=0.5)
        w_end = grid[-1]
        if a_win is None or g_win is None:
            states.append((w_end, MotionEvidenceState.UNKNOWN))
            cur_start += hop_sec
            continue

        fv = extract_window_features(
            a_win, g_win, sample_hz=sample_hz, window_start_sec=cur_start
        ).features

        acc_std = fv["acc_mag_std"]
        gyro_std = fv["gyro_mag_std"]
        dom_f_a = fv["acc_dom_freq_hz"]
        dom_f_g = fv["gyro_dom_freq_hz"]
        high_ratio_a = fv["acc_high_band_ratio"]
        entropy_a = fv["acc_spectral_entropy"]
        walk_ratio_a = fv["acc_walk_band_ratio"]
        run_ratio_a = fv["acc_run_band_ratio"]

        if acc_std < 0.35 and gyro_std < 0.15:
            states.append((w_end, MotionEvidenceState.NON_LOCOMOTION))
        elif high_ratio_a > 0.45 or entropy_a > 0.72:
            states.append((w_end, MotionEvidenceState.NON_LOCOMOTION))
        elif gyro_std > 4.5 and dom_f_a < 2.2:
            states.append((w_end, MotionEvidenceState.NON_LOCOMOTION))
        elif (
            2.2 <= dom_f_a <= 3.8
            and acc_std >= 2.2
            and run_ratio_a >= 0.45
            and (abs(dom_f_g - dom_f_a) <= 1.2 or abs(dom_f_g - dom_f_a / 2.0) <= 0.6)
        ):
            states.append((w_end, MotionEvidenceState.RUNNING))
        elif (
            0.65 <= dom_f_a <= 2.25
            and 0.45 <= acc_std <= 4.5
            and walk_ratio_a >= 0.40
            and gyro_std <= 3.5
        ):
            states.append((w_end, MotionEvidenceState.WALKING))
        else:
            states.append((w_end, MotionEvidenceState.NON_LOCOMOTION))

        cur_start += hop_sec

    return states


@dataclass
class PipelineMetricsSummary:
    scenario_id: str
    candidate_id: str
    activity_type: str
    raw_detected_steps: int
    authoritative_steps: int
    ground_truth_steps: int
    # V2-01 per-event / matched-interval attribution (NEVER net-offset!)
    true_positive_steps: int
    false_positive_steps: int
    missed_genuine_steps: int
    step_count_mae: int
    non_locomotion_duration_sec: float
    non_locomotion_false_step_rate_per_min: Optional[float]
    startup_latency_sec: Optional[float]
    transition_out_spillover_steps: int
    recovery_latency_sec: Optional[float]
    # Integrated pipeline metrics
    step_derived_meters: float
    gnss_derived_meters: float
    supported_moving_ms: int
    unknown_active_ms: int
    cadence_availability: str
    met_code_availability: str
    calories_availability: str
    estimated_workout_calories_kcal: Optional[float]  # None when unavailable (never 0.0 physiological claim)
    aligned_gps_edges: bool
    gps_fallback_activated: bool
    final_saved_distance_km: float
    final_saved_steps: int
    final_worker_calories_kcal: Optional[float]
    worker_validity_status: str
    motion_states_observed: List[str] = field(default_factory=list)
