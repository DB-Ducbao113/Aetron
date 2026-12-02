#!/usr/bin/env python3
"""AV-07 Test-Only Offline Replay Adapters (Synthetic-Tested, Zero Production Changes).

Maps outputs from existing AETRON test-only Dart/Deno replay runners (TU Wien GNSS,
Oxford WPD IMU, ShakeUnlock stationary nuisance) into `aetron.app_validation.v2`
input suites without fabricating unavailable sensor channels, without injecting
ground truth into production algorithms, and without executing new empirical scoring.
"""

from __future__ import annotations

from typing import Any


def adapt_tu_wien_gnss_replay(records: list[dict[str, Any]], *, activity_mode: str, protocol_id: str) -> dict[str, Any]:
    """Adapt TU Wien GNSS-only Z2 replay JSON rows into an app_validation_eval v2 suite.

    Explicitly leaves IMU/steps/cadence/IOD unavailable (partial-input replay).
    """
    if activity_mode not in {"walking", "cycling"}:
        raise ValueError(f"TU Wien GNSS adapter supports only 'walking' or 'cycling', got {activity_mode!r}")

    trials = []
    for rec in records:
        route_id = str(rec["route_id"])
        ref_dist_m = float(rec["reference_distance_m"])
        aet_dist_m = float(rec["aetron_recorded_distance_m"])
        ref_dur_s = rec.get("reference_duration_sec")
        aet_dur_s = rec.get("aetron_elapsed_duration_sec")
        worker_preserved = rec.get("worker_distance_m")
        integrity_checks = {}
        if worker_preserved is not None:
            integrity_checks["worker_preserves_client_recorded_distance_m"] = {
                "expected": aet_dist_m,
                "observed": float(worker_preserved),
            }

        trials.append({
            "trial_id": f"{protocol_id}:{route_id}",
            "activity_mode": activity_mode,
            "route_reference_method": "rtk_gnss",
            "protocol_identity": protocol_id,
            "measurement_support": "gnss_only_partial_input",
            "reference_distance_m": ref_dist_m,
            "reference_duration_sec": float(ref_dur_s) if ref_dur_s is not None else None,
            "reference_moving_duration_sec": None,
            "device_evidence_ids": [route_id],
            "aetron_source": {
                "kind": "inline",
                "outputs": {
                    "distance_m": aet_dist_m,
                    "elapsed_duration_sec": float(aet_dur_s) if aet_dur_s is not None else None,
                    "step_distance_m": 0.0 if activity_mode == "cycling" else None,
                    "metric_availability": {
                        "distance": "available",
                        "cadence": "unavailable",
                        "calories": "unavailable",
                    },
                    "integrity_checks": integrity_checks or None,
                },
            },
        })
    return {"schema_version": "aetron.app_validation.input.v2", "trials": trials}


def adapt_oxford_step_replay(records: list[dict[str, Any]], *, protocol_id: str) -> dict[str, Any]:
    """Adapt Oxford WPD IMU-only step replay rows into an app_validation_eval v2 suite.

    Explicitly leaves GNSS distance unavailable (partial-input IMU replay).
    """
    trials = []
    for rec in records:
        trace_id = str(rec["trace_id"])
        ref_steps = int(rec["reference_steps"])
        aet_steps = int(rec["aetron_steps"])
        dur_s = rec.get("duration_sec")
        trials.append({
            "trial_id": f"{protocol_id}:{trace_id}",
            "activity_mode": "walking",
            "route_reference_method": "manual_step_count",
            "protocol_identity": protocol_id,
            "measurement_support": "imu_only_partial_input",
            "reference_distance_m": None,
            "step_interval_matches_full_route": True,
            "reference_step_interval": {
                "interval_id": f"{trace_id}:full",
                "interval_type": "full_workout",
                "reference_steps": ref_steps,
                "duration_sec": float(dur_s) if dur_s is not None else None,
            },
            "device_evidence_ids": [trace_id],
            "aetron_source": {
                "kind": "inline",
                "outputs": {
                    "full_workout_steps": aet_steps,
                    "step_intervals": [
                        {
                            "interval_id": f"{trace_id}:full",
                            "interval_type": "full_workout",
                            "aetron_steps": aet_steps,
                        }
                    ],
                    "metric_availability": {"distance": "unavailable"},
                },
            },
        })
    return {"schema_version": "aetron.app_validation.input.v2", "trials": trials}


def adapt_shakeunlock_stationary_replay(records: list[dict[str, Any]], *, activity_mode: str, protocol_id: str) -> dict[str, Any]:
    """Adapt ShakeUnlock stationary non-locomotion replay rows (reference_steps == 0; APE omitted)."""
    trials = []
    for rec in records:
        tid = str(rec["trial_id"])
        dur_s = float(rec["duration_sec"])
        false_steps = int(rec["aetron_false_steps"])
        trials.append({
            "trial_id": f"{protocol_id}:{tid}",
            "activity_mode": activity_mode,
            "route_reference_method": "manual_step_count",
            "protocol_identity": protocol_id,
            "measurement_support": "imu_only_stationary_negative_control",
            "reference_distance_m": None,
            "stationary_interval": {
                "duration_sec": dur_s,
                "aetron_distance_m": None,
                "aetron_steps": false_steps,
            },
            "device_evidence_ids": [tid],
            "aetron_source": {"kind": "inline", "outputs": {}},
        })
    return {"schema_version": "aetron.app_validation.input.v2", "trials": trials}
