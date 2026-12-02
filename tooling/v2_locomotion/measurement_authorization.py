"""Stage 2: Measurement Authorization & Motion Evidence State Machine (Test-Only).

Implements strict separation between raw step detection and authoritative
measurement in AETRON Research V2 without modifying production runtime files.

Proposed engineering motion states (Section 9 & Section 10):
  - WALKING
  - RUNNING
  - NON_LOCOMOTION
  - UNKNOWN

Key invariants enforced:
  1. Raw step candidates are ALWAYS preserved for auditing; never silently discarded.
  2. Raw step candidates NEVER automatically grant authority to step-derived
     distance, cadence, supported moving time, Auto-Pause recovery, or MET/calories.
  3. Missing or delayed sensor channels preserve UNKNOWN (never fabricate
     NON_LOCOMOTION / stationary, never fabricate distance or calories).
  4. Eligible GNSS distance is preserved independently from pedestrian step
     recognition.
  5. Indoor Walking and Running do NOT require GNSS as a mandatory condition.
  6. Cycling remains 100% independent of pedestrian step authorization.
  7. Manual pause strictly blocks metric accumulation and never retrospectively
     invents unsupported movement intervals.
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


@dataclass(frozen=True)
class StepCandidateEvent:
    timestamp_sec: float
    raw_delta: int
    source: str  # "forest_oak" | "xu_running" | "os_pedometer"
    detector_interval_ms: int = 0  # Oak emits bout moving intervals; Xu emits 0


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
    reason: str


def authorize_step_candidate(
    *,
    activity_type: str,
    event: StepCandidateEvent,
    motion_state: MotionEvidenceState,
    is_manually_paused: bool,
    has_fresh_stationary_gps_lock: bool,
) -> MotionAuthorizationDecision:
    """Pure, deterministic measurement authorization decision for one step event."""
    act = activity_type.lower()

    # Invariant 6: Cycling is 100% independent of pedestrian step authorization
    if act == "cycling":
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            reason="cycling_pedestrian_isolated",
        )

    # Invariant 7: Manual pause blocks all step authority
    if is_manually_paused:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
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
            reason="zero_raw_delta",
        )

    # Invariant 3: UNKNOWN preserves abstention (never fabricates stationary or distance)
    if motion_state == MotionEvidenceState.UNKNOWN:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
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
            reason="non_locomotion_rejected",
        )

    # Matched locomotion state check (never silently apply walking-only classifier to running)
    matched = (
        (act == "walking" and motion_state == MotionEvidenceState.WALKING)
        or (act == "running" and motion_state in (MotionEvidenceState.RUNNING, MotionEvidenceState.WALKING))
    )
    if not matched:
        return MotionAuthorizationDecision(
            timestamp_sec=event.timestamp_sec,
            raw_delta=event.raw_delta,
            motion_state=motion_state,
            authorized_delta=0,
            distance_authorized=False,
            moving_time_authorized=False,
            cadence_authorized=False,
            reason="activity_motion_state_mismatch",
        )

    # Fresh stationary GPS lock blocks pedestrian distance & moving-time authority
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
        reason="authorized_matched_locomotion" if dist_ok else "authorized_steps_gps_stationary_locked",
    )


def classify_motion_state_c3_kang(
    times_sec: Sequence[float],
    gyro_xyz: Optional[Sequence[Tuple[float, float, float]]],
) -> List[Tuple[float, MotionEvidenceState]]:
    """Candidate C3: Faithful Kang (2018) P19 gyroscope FFT -> MotionEvidenceState.

    Note: Kang (2018) is a Walking/Non-walking classifier (0.6-2.0 Hz).
    Missing gyro yields UNKNOWN (never fabricates NON_LOCOMOTION).
    """
    if gyro_xyz is None or len(gyro_xyz) == 0 or len(times_sec) == 0:
        return [(0.0, MotionEvidenceState.UNKNOWN)]
    windows = classify_kang_windows(times_sec, gyro_xyz)
    if not windows:
        return [(times_sec[-1], MotionEvidenceState.UNKNOWN)]
    return [
        (
            w.window_end_sec,
            MotionEvidenceState.WALKING if w.is_walking else MotionEvidenceState.NON_LOCOMOTION,
        )
        for w in windows
    ]


def classify_motion_state_c5_spectral_proto(
    times_sec: Sequence[float],
    acc_xyz: Optional[Sequence[Tuple[float, float, float]]],
    gyro_xyz: Optional[Sequence[Tuple[float, float, float]]],
    *,
    sample_hz: float = 50.0,
    window_sec: float = 2.5,
    hop_sec: float = 1.0,
) -> List[Tuple[float, MotionEvidenceState]]:
    """Candidate C5 (Experimental Prototype): Causal Accel + Gyro spectral gait recognizer.

    Distinguishes WALKING (0.6-2.2 Hz narrowband), RUNNING (2.2-3.8 Hz narrowband),
    NON_LOCOMOTION (stationary OR high-frequency/wideband shaking), and UNKNOWN
    (missing/delayed accelerometer or gyroscope channels).
    """
    if acc_xyz is None or gyro_xyz is None or len(acc_xyz) == 0 or len(gyro_xyz) == 0:
        return [(0.0, MotionEvidenceState.UNKNOWN)]
    n = min(len(times_sec), len(acc_xyz), len(gyro_xyz))
    win_n = max(16, int(round(window_sec * sample_hz)))
    hop_n = max(8, int(round(hop_sec * sample_hz)))
    if n < win_n:
        return [(times_sec[n - 1], MotionEvidenceState.UNKNOWN)]

    states: List[Tuple[float, MotionEvidenceState]] = []
    for start in range(0, n - win_n + 1, hop_n):
        end = start + win_n
        # Detect channel dropout / large timestamp gap inside window
        max_dt = max(times_sec[i] - times_sec[i - 1] for i in range(start + 1, end))
        if max_dt > 0.5:
            states.append((times_sec[end - 1], MotionEvidenceState.UNKNOWN))
            continue

        fv = extract_window_features(
            acc_xyz[start:end],
            gyro_xyz[start:end],
            sample_hz=sample_hz,
            window_start_sec=times_sec[start],
        ).features

        acc_std = fv["acc_mag_std"]
        gyro_std = fv["gyro_mag_std"]
        dom_f_a = fv["acc_dom_freq_hz"]
        dom_f_g = fv["gyro_dom_freq_hz"]
        high_ratio_a = fv["acc_high_band_ratio"]
        entropy_a = fv["acc_spectral_entropy"]
        walk_ratio_a = fv["acc_walk_band_ratio"]
        run_ratio_a = fv["acc_run_band_ratio"]

        # 1. Stationary / quiet sensor
        if acc_std < 0.35 and gyro_std < 0.15:
            states.append((times_sec[end - 1], MotionEvidenceState.NON_LOCOMOTION))
            continue

        # 2. High-frequency or wideband chaotic shaking rejection:
        #    Genuine gait has concentrated narrowband energy (entropy < 0.72)
        #    and does not concentrate > 45% power above 4.0 Hz, nor erratic
        #    extreme gyroscope angular velocity (> 4.5 rad/s std) at low walk freq.
        if high_ratio_a > 0.45 or entropy_a > 0.72:
            states.append((times_sec[end - 1], MotionEvidenceState.NON_LOCOMOTION))
            continue

        if gyro_std > 4.5 and dom_f_a < 2.2:
            # Vigorous hand-shaking produces excessive angular velocity relative to walk cadence
            states.append((times_sec[end - 1], MotionEvidenceState.NON_LOCOMOTION))
            continue

        # 3. Running band: 2.2 - 3.8 Hz with strong accel amplitude (std >= 2.2 m/s^2)
        #    and coherent accel/gyro periodicity
        if 2.2 <= dom_f_a <= 3.8 and acc_std >= 2.2 and run_ratio_a >= 0.45:
            if abs(dom_f_g - dom_f_a) <= 1.2 or abs(dom_f_g - dom_f_a / 2.0) <= 0.6:
                states.append((times_sec[end - 1], MotionEvidenceState.RUNNING))
                continue

        # 4. Walking band: 0.65 - 2.25 Hz (includes slow walking down to ~40-80 spm)
        #    with moderate accel (0.45 <= std <= 4.5) and coherent gyro (< 3.5 rad/s std)
        if 0.65 <= dom_f_a <= 2.25 and 0.45 <= acc_std <= 4.5 and walk_ratio_a >= 0.40:
            if gyro_std <= 3.5:
                states.append((times_sec[end - 1], MotionEvidenceState.WALKING))
                continue

        states.append((times_sec[end - 1], MotionEvidenceState.NON_LOCOMOTION))

    return states


@dataclass
class PipelineMetricsSummary:
    scenario_id: str
    candidate_id: str
    activity_type: str
    raw_detected_steps: int
    authoritative_steps: int
    false_step_count: int
    step_derived_meters: float
    gnss_derived_meters: float
    supported_moving_ms: int
    unknown_active_ms: int
    cadence_availability: str
    met_code_availability: str
    estimated_workout_calories_kcal: float
    aligned_gps_edges: bool
    gps_fallback_activated: bool
    final_saved_distance_km: float
    final_saved_steps: int
    final_worker_calories_kcal: float
    worker_validity_status: str
    motion_states_observed: List[str] = field(default_factory=list)
