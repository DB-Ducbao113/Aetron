#!/usr/bin/env python3
"""AETRON Workstream D — Automatic Reference-vs-AETRON Evaluation Tool.

Test-only evaluation harness that ingests minimal owner reference inputs alongside
existing authorized AETRON exports or P8 copied-Isar extraction artifacts
(via tooling/verification/p8/p8_evidence.py), computes application-level error
metrics with strict statistical guards, and emits machine-readable JSON reports.

No production runtime code is modified. Unobserved/unavailable fields remain
explicitly unavailable (never coerced to zero). Percentage errors are never
computed when reference == 0. Elapsed time is never substituted for moving time.
"""

from __future__ import annotations

import argparse
from decimal import Decimal
import json
import math
from pathlib import Path
import sys
from typing import Any

# Allow importing authorized P8 evidence extraction module without modifying it.
_P8_DIR = Path(__file__).resolve().parent.parent / "p8"
if str(_P8_DIR) not in sys.path:
    sys.path.insert(0, str(_P8_DIR))

import p8_evidence as p8  # noqa: E402

VALID_MODES = {"walking", "running", "cycling"}
VALID_REFERENCE_METHODS = {
    "measured_athletics_track",
    "surveyed_wheel",
    "rtk_gnss",
    "google_maps_mapped_route",
    "manual_step_count",
    "video_annotated_steps",
    "independent_stopwatch",
    "compendium_reference",
    "other",
}
MAPPED_REFERENCE_METHODS = {"google_maps_mapped_route"}

# Project-specific targets (NOT universal scientific standards).
PROJECT_DISTANCE_MAPE_TARGET_PCT = 5.0
PROJECT_CONTROLLED_STEP_MAPE_TARGET_PCT = 5.0


def _is_valid_number(value: Any, *, allow_zero: bool = True) -> bool:
    if value is None or isinstance(value, bool):
        return False
    if not isinstance(value, (int, float)):
        return False
    if not math.isfinite(value):
        return False
    return value >= 0 if allow_zero else value > 0


def _validate_nonneg_float(value: Any, field: str) -> float | None:
    if value is None:
        return None
    if not _is_valid_number(value, allow_zero=True):
        raise ValueError(f"Invalid numeric value for '{field}': {value!r} (expected finite number >= 0 or null)")
    return float(value)


def _validate_nonneg_int(value: Any, field: str) -> int | None:
    if value is None:
        return None
    if isinstance(value, bool) or not isinstance(value, int) or value < 0:
        raise ValueError(f"Invalid integer value for '{field}': {value!r} (expected int >= 0 or null)")
    return value


def _compute_scalar_error(
    estimated: float | None,
    reference: float | None,
    *,
    unit: str,
    metric_class: str = "independent_measured",
    derived_from: list[str] | None = None,
) -> dict[str, Any]:
    """Compute AE, APE (when reference > 0), and signed bias with strict guards."""
    result: dict[str, Any] = {
        "metric_class": metric_class,
        "unit": unit,
        "reference": reference,
        "estimated": estimated,
        "absolute_error": None,
        "signed_bias": None,
        "absolute_percentage_error_pct": None,
        "ape_omitted_reason": None,
        "status": "UNAVAILABLE",
    }
    if derived_from:
        result["derived_from"] = derived_from
        result["correlated_note"] = (
            "Derived metric mathematically coupled to its parent measurements; "
            "do not treat as an independent validation dimension."
        )

    if reference is None and estimated is None:
        result["status"] = "NOT_TESTED"
        return result
    if reference is None:
        result["status"] = "UNAVAILABLE_REFERENCE"
        return result
    if estimated is None:
        result["status"] = "UNAVAILABLE_AETRON"
        return result

    bias = estimated - reference
    ae = abs(bias)
    result["signed_bias"] = round(bias, 6)
    result["absolute_error"] = round(ae, 6)

    if reference == 0:
        result["absolute_percentage_error_pct"] = None
        result["ape_omitted_reason"] = "reference_zero"
    else:
        result["absolute_percentage_error_pct"] = round(100.0 * ae / reference, 6)

    result["status"] = "EVALUATED"
    return result


def extract_aetron_outputs(source_spec: dict[str, Any]) -> dict[str, Any]:
    """Extract AETRON workout outputs from authorized P8 folders or export JSONs."""
    if not isinstance(source_spec, dict):
        raise ValueError("aetron_source must be a JSON object")

    kind = source_spec.get("kind", "inline")
    if kind == "p8_private_dir":
        folder = Path(source_spec["private_dir"])
        record = source_spec["record_id"]
        if record not in p8.RECORDS:
            raise ValueError(f"Unknown P8 record_id: {record!r} (expected one of {sorted(p8.RECORDS)})")
        approved_worker = bool(source_spec.get("approved_worker", False))
        compared = p8.compare(folder, record, approved_worker=approved_worker)
        stages = compared["stages"]
        # Prefer local Isar snapshot for persisted app output; fall back to live/summary if absent.
        primary_stage_name = None
        primary_stage = None
        for candidate in ("local_isar_snapshot", "owner_recorded_live_or_summary", "remote_archived_client_claim"):
            if stages.get(candidate) is not None:
                primary_stage_name = candidate
                primary_stage = stages[candidate]
                break
        if primary_stage is None:
            return {
                "extraction_source": "p8_evidence.compare",
                "primary_stage": None,
                "p8_comparison": compared,
                "outputs": {},
                "integrity": _evaluate_p8_integrity(compared),
            }

        dist_km = primary_stage.get("distance_km")
        dist_m = float(Decimal(str(dist_km)) * Decimal("1000")) if dist_km is not None else None
        live_stage = stages.get("owner_recorded_live_or_summary") or {}
        outputs = {
            "distance_m": dist_m,
            "steps": primary_stage.get("steps"),
            "elapsed_duration_sec": primary_stage.get("duration_sec"),
            "moving_duration_sec": primary_stage.get("moving_time_sec"),
            "avg_speed_kmh": primary_stage.get("avg_speed_kmh"),
            "avg_pace_sec_per_km": live_stage.get("pace_sec_per_km"),
            "cadence_spm": live_stage.get("cadence_spm"),
            "cadence_interval_matches_reference": bool(source_spec.get("cadence_interval_matches_reference", False)),
            "calories_kcal": primary_stage.get("calories_kcal"),
            "step_distance_m": primary_stage.get("step_distance_m"),
            "gps_live_distance_m": primary_stage.get("gps_live_distance_m"),
            "metric_availability": primary_stage.get("metric_availability"),
            "distance_time_alignment": primary_stage.get("distance_time_alignment"),
            "moving_availability": primary_stage.get("moving_availability"),
        }
        return {
            "extraction_source": "p8_evidence.compare",
            "primary_stage": primary_stage_name,
            "p8_comparison": compared,
            "outputs": outputs,
            "integrity": _evaluate_p8_integrity(compared),
        }

    if kind == "export_json":
        export_path = Path(source_spec["path"])
        raw = json.loads(export_path.read_text(encoding="utf-8"))
        if not isinstance(raw, dict):
            raise ValueError(f"Expected JSON object in export file: {export_path}")
        return _normalize_direct_outputs(raw, extraction_source=f"export_json:{export_path.name}")

    if kind == "inline":
        raw = source_spec.get("outputs") or {}
        if not isinstance(raw, dict):
            raise ValueError("inline aetron_source.outputs must be a JSON object")
        return _normalize_direct_outputs(raw, extraction_source="inline")

    raise ValueError(f"Unsupported aetron_source.kind: {kind!r}")


def _normalize_direct_outputs(raw: dict[str, Any], *, extraction_source: str) -> dict[str, Any]:
    dist_m = raw.get("distance_m")
    if dist_m is None and raw.get("distance_km") is not None:
        dist_km = _validate_nonneg_float(raw.get("distance_km"), "aetron.distance_km")
        dist_m = float(Decimal(str(dist_km)) * Decimal("1000")) if dist_km is not None else None
    else:
        dist_m = _validate_nonneg_float(dist_m, "aetron.distance_m")

    outputs = {
        "distance_m": dist_m,
        "steps": _validate_nonneg_int(raw.get("steps"), "aetron.steps"),
        "elapsed_duration_sec": _validate_nonneg_float(
            raw.get("elapsed_duration_sec", raw.get("duration_sec")), "aetron.elapsed_duration_sec"
        ),
        "moving_duration_sec": _validate_nonneg_float(
            raw.get("moving_duration_sec", raw.get("moving_time_sec")), "aetron.moving_duration_sec"
        ),
        "avg_speed_kmh": _validate_nonneg_float(raw.get("avg_speed_kmh"), "aetron.avg_speed_kmh"),
        "avg_pace_sec_per_km": _validate_nonneg_float(
            raw.get("avg_pace_sec_per_km", raw.get("pace_sec_per_km")), "aetron.avg_pace_sec_per_km"
        ),
        "cadence_spm": _validate_nonneg_float(raw.get("cadence_spm"), "aetron.cadence_spm"),
        "cadence_interval_matches_reference": raw.get("cadence_interval_matches_reference"),
        "mean_step_length_cm": _validate_nonneg_float(raw.get("mean_step_length_cm"), "aetron.mean_step_length_cm"),
        "calories_kcal": _validate_nonneg_float(raw.get("calories_kcal"), "aetron.calories_kcal"),
        "step_distance_m": _validate_nonneg_float(raw.get("step_distance_m"), "aetron.step_distance_m"),
        "gps_live_distance_m": _validate_nonneg_float(raw.get("gps_live_distance_m"), "aetron.gps_live_distance_m"),
    }
    return {
        "extraction_source": extraction_source,
        "primary_stage": raw.get("stage", "direct_export"),
        "p8_comparison": None,
        "outputs": outputs,
        "integrity": _evaluate_direct_integrity(raw.get("integrity_checks")),
    }


def _evaluate_p8_integrity(compared: dict[str, Any]) -> dict[str, Any]:
    checks: dict[str, Any] = {}
    all_checked_pass = True
    any_checked = False

    stages = compared.get("stages", {})
    local = stages.get("local_isar_snapshot")
    if local is not None and local.get("active_partition_delta_ms") is not None:
        any_checked = True
        passed = local["active_partition_delta_ms"] == 0
        checks["local_active_partition_delta_ms_zero"] = {
            "passed": passed,
            "observed": local["active_partition_delta_ms"],
            "expected": 0,
        }
        all_checked_pass = all_checked_pass and passed

    for label in ("local_minus_live", "archive_minus_local", "remote_minus_archive"):
        delta_map = compared.get("deltas", {}).get(label)
        if delta_map is None:
            continue
        non_null = {k: v for k, v in delta_map.items() if v is not None}
        if not non_null:
            continue
        any_checked = True
        mismatches = {k: v for k, v in non_null.items() if Decimal(v) != Decimal("0")}
        passed = len(mismatches) == 0
        checks[f"{label}_exact_zero"] = {
            "passed": passed,
            "mismatches": mismatches,
        }
        all_checked_pass = all_checked_pass and passed

    custody = compared.get("local_custody", {})
    if custody.get("synced") is True:
        unsynced_gps = custody.get("unsynced_gps_rows")
        unsynced_steps = custody.get("unsynced_step_rows")
        if unsynced_gps is not None or unsynced_steps is not None:
            any_checked = True
            passed = (unsynced_gps in (0, None)) and (unsynced_steps in (0, None))
            checks["synced_has_zero_unsynced_rows"] = {
                "passed": passed,
                "unsynced_gps_rows": unsynced_gps,
                "unsynced_step_rows": unsynced_steps,
            }
            all_checked_pass = all_checked_pass and passed

    return {
        "criterion": "exact_deterministic_invariant",
        "status": ("PASS" if all_checked_pass else "FAIL") if any_checked else "NOT_AVAILABLE",
        "checks": checks,
    }


def _evaluate_direct_integrity(integrity_spec: Any) -> dict[str, Any]:
    if not isinstance(integrity_spec, dict) or not integrity_spec:
        return {"criterion": "exact_deterministic_invariant", "status": "NOT_AVAILABLE", "checks": {}}
    checks: dict[str, Any] = {}
    all_pass = True
    for name, pair in integrity_spec.items():
        if not isinstance(pair, dict) or "expected" not in pair or "observed" not in pair:
            raise ValueError(f"Integrity check '{name}' requires 'expected' and 'observed'")
        passed = pair["expected"] == pair["observed"]
        checks[name] = {"passed": passed, "expected": pair["expected"], "observed": pair["observed"]}
        all_pass = all_pass and passed
    return {
        "criterion": "exact_deterministic_invariant",
        "status": "PASS" if all_pass else "FAIL",
        "checks": checks,
    }


def _evaluate_stationary(stationary_spec: dict[str, Any] | None) -> dict[str, Any]:
    if not stationary_spec:
        return {"status": "NOT_TESTED"}
    duration_sec = _validate_nonneg_float(stationary_spec.get("duration_sec"), "stationary_interval.duration_sec")
    aetron_dist_m = _validate_nonneg_float(
        stationary_spec.get("aetron_distance_m"), "stationary_interval.aetron_distance_m"
    )
    aetron_steps = _validate_nonneg_int(stationary_spec.get("aetron_steps"), "stationary_interval.aetron_steps")

    false_steps_per_min = None
    if aetron_steps is not None and duration_sec is not None and duration_sec > 0:
        false_steps_per_min = round(aetron_steps / (duration_sec / 60.0), 6)

    return {
        "status": "EVALUATED" if (aetron_dist_m is not None or aetron_steps is not None) else "NOT_TESTED",
        "duration_sec": duration_sec,
        "false_distance_m": aetron_dist_m,
        "false_steps_count": aetron_steps,
        "false_steps_per_min": false_steps_per_min,
        "percentage_error_pct": None,
        "ape_omitted_reason": "reference_zero",
    }


def _evaluate_stop_resume(events: list[dict[str, Any]] | None) -> dict[str, Any]:
    if not events:
        return {"status": "NOT_TESTED", "events": []}
    evaluated = []
    delays_sec = []
    missed = 0
    incompatible_clock = 0
    for idx, ev in enumerate(events):
        ev_type = ev.get("event_type")
        if ev_type not in {"stop", "resume"}:
            raise ValueError(f"stop_resume_events[{idx}].event_type must be 'stop' or 'resume'")
        ref_clock = ev.get("reference_clock_domain", ev.get("clock_domain"))
        aet_clock = ev.get("aetron_clock_domain", ev.get("clock_domain"))
        ref_ms = ev.get("reference_ts_ms")
        aet_ms = ev.get("aetron_ts_ms")
        if ref_ms is None or isinstance(ref_ms, bool) or not isinstance(ref_ms, int):
            raise ValueError(f"stop_resume_events[{idx}].reference_ts_ms must be integer ms")
        if aet_ms is None:
            missed += 1
            evaluated.append({"event_type": ev_type, "delay_sec": None, "status": "MISSED"})
            continue
        if isinstance(aet_ms, bool) or not isinstance(aet_ms, int):
            raise ValueError(f"stop_resume_events[{idx}].aetron_ts_ms must be integer ms or null")
        if not ref_clock or not aet_clock or ref_clock == "unknown" or aet_clock == "unknown" or ref_clock != aet_clock:
            incompatible_clock += 1
            evaluated.append({
                "event_type": ev_type,
                "delay_sec": None,
                "status": "INCOMPATIBLE_CLOCK_DOMAIN",
                "reference_clock_domain": ref_clock,
                "aetron_clock_domain": aet_clock,
            })
            continue
        delay_sec = round((aet_ms - ref_ms) / 1000.0, 6)
        delays_sec.append(delay_sec)
        evaluated.append({
            "event_type": ev_type,
            "clock_domain": ref_clock,
            "delay_sec": delay_sec,
            "status": "EVALUATED",
        })

    mean_delay = round(sum(delays_sec) / len(delays_sec), 6) if delays_sec else None
    max_abs_delay = round(max(abs(d) for d in delays_sec), 6) if delays_sec else None
    return {
        "status": "EVALUATED" if delays_sec else ("INCOMPATIBLE_CLOCK_DOMAIN" if incompatible_clock else "NO_MATCHED_EVENTS"),
        "matched_count": len(delays_sec),
        "missed_count": missed,
        "incompatible_clock_count": incompatible_clock,
        "mean_delay_sec": mean_delay,
        "max_abs_delay_sec": max_abs_delay,
        "events": evaluated,
    }


def evaluate_trial(trial: dict[str, Any]) -> dict[str, Any]:
    """Evaluate a single reference-vs-AETRON trial with strict statistical guards."""
    if not isinstance(trial, dict):
        raise ValueError("Trial input must be a JSON object")

    trial_id = str(trial.get("trial_id") or "trial-1")
    mode = str(trial.get("activity_mode", "")).strip().lower()
    if mode not in VALID_MODES:
        raise ValueError(f"Invalid activity_mode: {mode!r} (expected one of {sorted(VALID_MODES)})")

    ref_method = str(trial.get("route_reference_method") or "other").strip().lower()
    if ref_method not in VALID_REFERENCE_METHODS:
        raise ValueError(f"Invalid route_reference_method: {ref_method!r}")

    ref_dist_m = _validate_nonneg_float(trial.get("reference_distance_m"), "reference_distance_m")
    ref_steps = _validate_nonneg_int(trial.get("reference_steps"), "reference_steps")
    ref_elapsed_sec = _validate_nonneg_float(trial.get("reference_duration_sec"), "reference_duration_sec")
    ref_moving_sec = _validate_nonneg_float(trial.get("reference_moving_duration_sec"), "reference_moving_duration_sec")

    step_interval_sec = _validate_nonneg_float(trial.get("step_interval_duration_sec"), "step_interval_duration_sec")
    step_interval_dist_m = _validate_nonneg_float(trial.get("step_interval_distance_m"), "step_interval_distance_m")
    step_matches_full_route = bool(trial.get("step_interval_matches_full_route", False))

    extracted = extract_aetron_outputs(trial.get("aetron_source") or {"kind": "inline", "outputs": {}})
    aet = extracted["outputs"]

    # 1. Independent measured metrics
    distance_eval = _compute_scalar_error(aet.get("distance_m"), ref_dist_m, unit="m")
    steps_eval = _compute_scalar_error(
        float(aet["steps"]) if aet.get("steps") is not None else None,
        float(ref_steps) if ref_steps is not None else None,
        unit="steps",
    )
    elapsed_duration_eval = _compute_scalar_error(
        aet.get("elapsed_duration_sec"), ref_elapsed_sec, unit="s"
    )
    # Moving duration: NEVER substitute elapsed duration for moving duration.
    moving_duration_eval = _compute_scalar_error(
        aet.get("moving_duration_sec"), ref_moving_sec, unit="s"
    )
    if ref_moving_sec is None and ref_elapsed_sec is not None:
        moving_duration_eval["guard_note"] = (
            "Elapsed reference duration was NOT substituted for supported moving time."
        )

    # 2. Derived & correlated metrics (explicitly marked)
    # Reference elapsed average speed (km/h) & pace (s/km)
    ref_avg_speed_kmh = None
    ref_avg_pace_sec_per_km = None
    if ref_dist_m is not None and ref_elapsed_sec is not None and ref_elapsed_sec > 0:
        ref_avg_speed_kmh = round((ref_dist_m / ref_elapsed_sec) * 3.6, 6)
        if ref_dist_m > 0:
            ref_avg_pace_sec_per_km = round(ref_elapsed_sec / (ref_dist_m / 1000.0), 6)

    avg_speed_eval = _compute_scalar_error(
        aet.get("avg_speed_kmh"),
        ref_avg_speed_kmh,
        unit="km/h",
        metric_class="derived_correlated",
        derived_from=["distance_m", "elapsed_duration_sec"],
    )
    avg_pace_eval = _compute_scalar_error(
        aet.get("avg_pace_sec_per_km"),
        ref_avg_pace_sec_per_km,
        unit="s/km",
        metric_class="derived_correlated",
        derived_from=["elapsed_duration_sec", "distance_m"],
    )

    # Reference cadence: requires matched step_interval_duration_sec > 0
    cadence_eval: dict[str, Any]
    if ref_steps is None or step_interval_sec is None:
        cadence_eval = {
            "metric_class": "derived_correlated",
            "unit": "spm",
            "reference": None,
            "estimated": aet.get("cadence_spm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_INTERVAL" if (ref_steps is not None and ref_elapsed_sec is not None) else "UNAVAILABLE",
            "guard_note": (
                "Matched step_interval_duration_sec is required; aggregate elapsed duration "
                "cannot be used to infer cadence unless the step count covers that exact interval."
            ),
        }
    elif step_interval_sec == 0:
        cadence_eval = {
            "metric_class": "derived_correlated",
            "unit": "spm",
            "reference": None,
            "estimated": aet.get("cadence_spm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INVALID_ZERO_INTERVAL",
        }
    else:
        ref_cadence_spm = round(60.0 * ref_steps / step_interval_sec, 6)
        interval_ok = aet.get("cadence_interval_matches_reference")
        if interval_ok is False:
            cadence_eval = {
                "metric_class": "derived_correlated",
                "unit": "spm",
                "reference": ref_cadence_spm,
                "estimated": aet.get("cadence_spm"),
                "absolute_error": None,
                "signed_bias": None,
                "absolute_percentage_error_pct": None,
                "status": "INCOMPATIBLE_INTERVAL",
                "guard_note": "AETRON cadence interval does not match reference step-count interval.",
            }
        else:
            cadence_eval = _compute_scalar_error(
                aet.get("cadence_spm"),
                ref_cadence_spm,
                unit="spm",
                metric_class="derived_correlated",
                derived_from=["reference_steps", "step_interval_duration_sec"],
            )

    # Reference mean step length (cm): requires matched distance & steps > 0
    matched_dist_for_step = (
        step_interval_dist_m
        if step_interval_dist_m is not None
        else (ref_dist_m if step_matches_full_route else None)
    )
    if ref_steps is None or matched_dist_for_step is None:
        step_length_eval = {
            "metric_class": "derived_correlated",
            "unit": "cm",
            "reference": None,
            "estimated": aet.get("mean_step_length_cm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_INTERVAL" if (ref_steps is not None and ref_dist_m is not None) else "UNAVAILABLE",
            "guard_note": (
                "Mean step length requires independently measured distance and steps over the exact "
                "same interval (supply step_interval_distance_m or set step_interval_matches_full_route=true)."
            ),
        }
    elif ref_steps == 0:
        step_length_eval = {
            "metric_class": "derived_correlated",
            "unit": "cm",
            "reference": None,
            "estimated": aet.get("mean_step_length_cm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "OMITTED_ZERO_STEPS",
        }
    else:
        ref_step_len_cm = round(100.0 * matched_dist_for_step / ref_steps, 6)
        aet_step_len_cm = aet.get("mean_step_length_cm")
        if (
            aet_step_len_cm is None
            and step_matches_full_route
            and aet.get("distance_m") is not None
            and aet.get("steps") is not None
            and aet["steps"] > 0
        ):
            aet_step_len_cm = round(100.0 * aet["distance_m"] / aet["steps"], 6)
        step_length_eval = _compute_scalar_error(
            aet_step_len_cm,
            ref_step_len_cm,
            unit="cm",
            metric_class="derived_correlated",
            derived_from=["matched_distance_m", "reference_steps"],
        )

    # Cycling zero pedestrian contribution invariant
    cycling_guard = None
    if mode == "cycling":
        step_dist = aet.get("step_distance_m")
        cycling_guard = {
            "criterion": "zero_pedestrian_distance_contribution",
            "observed_step_distance_m": step_dist,
            "status": ("PASS" if step_dist == 0 else "FAIL") if step_dist is not None else "NOT_AVAILABLE",
        }

    # Mode-specific restrictions
    restrictions = []
    if ref_method in MAPPED_REFERENCE_METHODS:
        restrictions.append(
            "Google Maps distance is a mapped reference, not surveyed ground truth; "
            "interpret error within route-definition and path-deviation uncertainty."
        )
    if mode == "running":
        restrictions.append(
            "Running retains known shipping Xu stationary false-step defect and RUN-01/RUN-02 owner eligibility restrictions."
        )

    return {
        "trial_id": trial_id,
        "activity_mode": mode,
        "route_reference_method": ref_method,
        "is_mapped_reference": ref_method in MAPPED_REFERENCE_METHODS,
        "device_evidence_ids": list(trial.get("device_evidence_ids") or []),
        "extraction_source": extracted["extraction_source"],
        "primary_stage": extracted["primary_stage"],
        "independent_metrics": {
            "distance": distance_eval,
            "steps": steps_eval,
            "elapsed_duration": elapsed_duration_eval,
            "moving_duration": moving_duration_eval,
            "stationary": _evaluate_stationary(trial.get("stationary_interval")),
            "stop_resume": _evaluate_stop_resume(trial.get("stop_resume_events")),
            "cycling_pedestrian_guard": cycling_guard,
        },
        "derived_correlated_metrics": {
            "avg_speed": avg_speed_eval,
            "avg_pace": avg_pace_eval,
            "cadence": cadence_eval,
            "mean_step_length": step_length_eval,
        },
        "data_integrity": extracted["integrity"],
        "restrictions": restrictions,
    }


def _aggregate_metric(trial_results: list[dict[str, Any]], group: str, key: str, target_mape_pct: float | None = None) -> dict[str, Any]:
    aes = []
    biases = []
    sq_errs = []
    apes = []
    excluded_zero = 0

    for res in trial_results:
        item = res[group][key]
        if item.get("status") != "EVALUATED":
            continue
        ae = item["absolute_error"]
        bias = item["signed_bias"]
        aes.append(ae)
        biases.append(bias)
        sq_errs.append(bias * bias)
        if item.get("absolute_percentage_error_pct") is not None:
            apes.append(item["absolute_percentage_error_pct"])
        elif item.get("ape_omitted_reason") == "reference_zero":
            excluded_zero += 1

    n_eval = len(aes)
    if n_eval == 0:
        return {
            "n_evaluated": 0,
            "n_ape_eligible": 0,
            "n_excluded_zero_reference": excluded_zero,
            "mae": None,
            "rmse": None,
            "signed_bias": None,
            "mape_pct": None,
            "single_trial_ape_only": False,
            "criterion_type": "project_specific_target" if target_mape_pct is not None else "descriptive",
            "target_mape_pct": target_mape_pct,
            "verdict": "NOT_TESTED",
        }

    mae = round(sum(aes) / n_eval, 6)
    rmse = round(math.sqrt(sum(sq_errs) / n_eval), 6)
    mean_bias = round(sum(biases) / n_eval, 6)
    single_trial = len(apes) == 1
    single_trial_ape = round(apes[0], 6) if single_trial else None
    mape = round(sum(apes) / len(apes), 6) if len(apes) >= 2 else None

    if single_trial:
        verdict = "SINGLE_TRIAL_APE_ONLY"
    elif target_mape_pct is not None and mape is not None:
        verdict = "PASS_TARGET" if mape < target_mape_pct else "FAIL_TARGET"
    else:
        verdict = "DESCRIPTIVE"

    return {
        "n_evaluated": n_eval,
        "n_ape_eligible": len(apes),
        "n_excluded_zero_reference": excluded_zero,
        "mae": mae,
        "rmse": rmse,
        "signed_bias": mean_bias,
        "mape_pct": mape,
        "single_trial_ape_pct": single_trial_ape,
        "single_trial_ape_only": single_trial,
        "single_trial_note": (
            "Single-trial APE reported; multi-trial MAPE target requires >= 2 eligible trials."
            if single_trial
            else None
        ),
        "criterion_type": "project_specific_target" if target_mape_pct is not None else "descriptive",
        "target_mape_pct": target_mape_pct,
        "verdict": verdict,
    }


def evaluate_suite(payload: dict[str, Any]) -> dict[str, Any]:
    """Evaluate a suite of trials without producing an artificial composite app score."""
    if not isinstance(payload, dict) or not isinstance(payload.get("trials"), list):
        raise ValueError("Suite payload must be a JSON object with a 'trials' list")
    trials = [evaluate_trial(t) for t in payload["trials"]]
    walking_trials = [t for t in trials if t["activity_mode"] == "walking"]

    aggregates = {
        "distance": _aggregate_metric(
            trials, "independent_metrics", "distance", target_mape_pct=PROJECT_DISTANCE_MAPE_TARGET_PCT
        ),
        "steps_walking_controlled": _aggregate_metric(
            walking_trials, "independent_metrics", "steps", target_mape_pct=PROJECT_CONTROLLED_STEP_MAPE_TARGET_PCT
        ),
        "steps_all_modes_descriptive": _aggregate_metric(trials, "independent_metrics", "steps"),
        "elapsed_duration": _aggregate_metric(trials, "independent_metrics", "elapsed_duration"),
        "moving_duration": _aggregate_metric(trials, "independent_metrics", "moving_duration"),
        "avg_speed_derived": _aggregate_metric(trials, "derived_correlated_metrics", "avg_speed"),
        "avg_pace_derived": _aggregate_metric(trials, "derived_correlated_metrics", "avg_pace"),
        "cadence_derived": _aggregate_metric(trials, "derived_correlated_metrics", "cadence"),
        "mean_step_length_derived": _aggregate_metric(trials, "derived_correlated_metrics", "mean_step_length"),
    }

    integrity_failures = [
        t["trial_id"] for t in trials if t["data_integrity"]["status"] == "FAIL"
    ]

    return {
        "schema_version": "aetron.app_validation.v1",
        "frozen_runtime_commit": p8.RUNTIME,
        "composite_application_score": None,
        "composite_score_policy": (
            "No artificial aggregate application accuracy score is computed; "
            "each independent and derived metric retains its own verdict and failure record."
        ),
        "n_trials": len(trials),
        "integrity_failures": integrity_failures,
        "aggregates": aggregates,
        "trials": trials,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Evaluate AETRON application outputs against reference measurements.")
    parser.add_argument("input_json", type=Path, help="Path to suite JSON containing owner reference inputs and AETRON sources.")
    parser.add_argument("--output", "-o", type=Path, default=None, help="Optional output JSON file path.")
    args = parser.parse_args(argv)
    try:
        payload = json.loads(args.input_json.read_text(encoding="utf-8"))
        report = evaluate_suite(payload)
        encoded = json.dumps(report, indent=2) + "\n"
        if args.output is not None:
            args.output.write_text(encoded, encoding="utf-8")
        else:
            sys.stdout.write(encoded)
        return 0
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError) as exc:
        sys.stderr.write(f"ERROR: {exc}\n")
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
