#!/usr/bin/env python3
"""AETRON Workstream D — Automatic Reference-vs-AETRON Evaluation Tool (v2).

Test-only evaluation harness comparing AETRON final workout outputs against
owner-supplied reference measurements, integrating authorized P8 extraction
artifacts (tooling/verification/p8/p8_evidence.py).

Enforces AV-01 through AV-04 scientific invariants:
- AV-01: Explicit matched step-count intervals (never compare sub-bout reference
  steps against full-workout AETRON step totals).
- AV-02: Affirmative interval/basis compatibility, exact-ms coverage preference,
  strict elapsed vs moving speed/pace separation, live UI vs persisted guard,
  metric_availability preservation, and derived step-length vs estimator separation.
- AV-03: Duplicate trial_id rejection, mode/reference/protocol/support grouping,
  descriptive-only pooled summaries (no cross-mode masking), controlled-Walking-only
  step target, and full offered/evaluated/excluded/incompatible/unavailable denominators.
- AV-04: Partial vs complete integrity separation (missing evidence != PASS),
  custody vs authorized reconciliation policy separation, verified artifact/session/
  worker provenance (never trust bare boolean), and EC-P6-03 active failure preservation.
"""

from __future__ import annotations

import argparse
from decimal import Decimal
import json
import math
from pathlib import Path
import sys
from typing import Any

_P8_DIR = Path(__file__).resolve().parent.parent / "p8"
if str(_P8_DIR) not in sys.path:
    sys.path.insert(0, str(_P8_DIR))

import p8_evidence as p8  # noqa: E402

SCHEMA_VERSION = "aetron.app_validation.v2"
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
VALID_AVAILABILITY_STATES = {
    "available",
    "partial_estimate",
    "unavailable",
    "not_applicable",
    "legacy_unspecified",
}

# Project-specific targets (NOT universal scientific standards).
PROJECT_DISTANCE_MAPE_TARGET_PCT = 5.0
PROJECT_CONTROLLED_WALKING_STEP_MAPE_TARGET_PCT = 5.0
CONTROLLED_WALKING_PROTOCOL_ID = "controlled_walking"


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
    availability_state: str | None = None,
    measurement_basis: str | None = None,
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
        "availability_state": availability_state,
        "measurement_basis": measurement_basis,
        "status": "UNAVAILABLE",
    }
    if derived_from:
        result["derived_from"] = derived_from
        result["correlated_note"] = (
            "Derived metric mathematically coupled to its parent measurements; "
            "do not treat as an independent validation dimension."
        )

    # AV-02: Preserve unavailable / not_applicable states even if storage sentinel (e.g. 0.0) exists.
    if availability_state in {"unavailable", "not_applicable"}:
        result["estimated"] = None
        result["status"] = "UNAVAILABLE_AETRON"
        result["guard_note"] = f"AETRON metric_availability is '{availability_state}'; sentinel value not scored."
        return result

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


def _verify_p8_provenance(folder: Path, record: str, expected_session_id: str | None) -> dict[str, Any]:
    """AV-04: Independently verify build, artifact, session, and worker provenance.

    Never trusts a bare caller-supplied boolean (e.g. approved_worker=True).
    """
    build = p8.read_json(folder / "build.json")
    ev = p8.read_json(folder / "evidence.json")
    reasons: list[str] = []

    build_verified = False
    if not build:
        reasons.append("missing_build_json")
    else:
        commit_ok = isinstance(build.get("source_commit"), str) and len(build["source_commit"]) >= 7
        runtime_ok = build.get("source_matches_runtime_outside_docs") is True
        clean_ok = build.get("source_clean_at_fingerprint") is True
        sig_ok = build.get("codesign_verified_on_host") is not False
        build_verified = bool(commit_ok and runtime_ok and clean_ok and sig_ok)
        if not build_verified:
            reasons.append("build_fingerprint_unverified_or_dirty")

    session_verified = False
    local = p8.read_json(folder / f"{record}-local.json")
    if expected_session_id is not None:
        observed_sid = local.get("workout_id") or local.get("session_id") or local.get("record")
        session_verified = observed_sid == expected_session_id
        if not session_verified:
            reasons.append("session_identity_mismatch_or_missing")
    else:
        session_verified = local.get("row_found") is True

    worker_provenance_verified = False
    if not ev:
        reasons.append("missing_evidence_json")
    else:
        preflight = ev.get("preflight") or {}
        rec_block = (ev.get("records") or {}).get(record) or {}
        worker_ref = rec_block.get("worker_readback_evidence")
        artifacts_map = ev.get("artifacts") or {}
        artifact_ok = False
        if worker_ref and worker_ref in artifacts_map:
            try:
                hashes = p8.artifact_hashes(folder, {worker_ref: artifacts_map[worker_ref]})
                artifact_ok = worker_ref in hashes
            except ValueError:
                artifact_ok = False
        env_ok = ev.get("environment") == "physical_iphone"
        backend_ok = bool(preflight.get("backend_alias") and preflight.get("worker_schema"))
        install_ok = bool(
            preflight.get("installed_build")
            and build
            and build.get("build") == preflight.get("installed_build")
        )
        worker_provenance_verified = bool(build_verified and env_ok and backend_ok and install_ok and artifact_ok)
        if not worker_provenance_verified:
            reasons.append("worker_provenance_prerequisites_unmet")

    return {
        "build_artifact_verified": build_verified,
        "session_identity_verified": session_verified,
        "worker_provenance_verified": worker_provenance_verified,
        "provenance_gaps": reasons,
    }


def _evaluate_p8_integrity(
    compared: dict[str, Any],
    provenance: dict[str, Any],
    *,
    expected_canonical: dict[str, Any] | None = None,
    caller_claimed_approved_worker: bool = False,
) -> dict[str, Any]:
    """AV-04: Separate partial vs complete integrity, custody vs reconciliation policy, and EC-P6-03."""
    custody_checks: dict[str, Any] = {}
    reconciliation_checks: dict[str, Any] = {}
    missing_stages: list[str] = []
    any_failed = False
    any_checked = False

    stages = compared.get("stages", {})
    for required_stage in ("local_isar_snapshot", "remote_archived_client_claim", "remote_row"):
        if stages.get(required_stage) is None:
            missing_stages.append(required_stage)

    local = stages.get("local_isar_snapshot")
    if local is not None and local.get("active_partition_delta_ms") is not None:
        any_checked = True
        passed = local["active_partition_delta_ms"] == 0
        custody_checks["local_active_partition_delta_ms_zero"] = {
            "passed": passed,
            "observed": local["active_partition_delta_ms"],
            "expected": 0,
        }
        any_failed = any_failed or (not passed)

    # Exact custody deltas (local_minus_live, archive_minus_local).
    for label in ("local_minus_live", "archive_minus_local"):
        delta_map = compared.get("deltas", {}).get(label)
        if delta_map is None:
            continue
        non_null = {k: v for k, v in delta_map.items() if v is not None}
        if not non_null:
            continue
        any_checked = True
        mismatches = {k: v for k, v in non_null.items() if Decimal(v) != Decimal("0")}
        passed = len(mismatches) == 0
        custody_checks[f"{label}_exact_zero"] = {"passed": passed, "mismatches": mismatches}
        any_failed = any_failed or (not passed)

    custody = compared.get("local_custody", {})
    if custody.get("synced") is True:
        unsynced_gps = custody.get("unsynced_gps_rows")
        unsynced_steps = custody.get("unsynced_step_rows")
        if unsynced_gps is not None or unsynced_steps is not None:
            any_checked = True
            passed = (unsynced_gps in (0, None)) and (unsynced_steps in (0, None))
            custody_checks["synced_has_zero_unsynced_rows"] = {
                "passed": passed,
                "unsynced_gps_rows": unsynced_gps,
                "unsynced_step_rows": unsynced_steps,
            }
            any_failed = any_failed or (not passed)

    # Canonical worker reconciliation: do NOT force remote_minus_archive == 0 when an authorized
    # reconciliation policy legitimately alters canonical metrics.
    remote_delta = compared.get("deltas", {}).get("remote_minus_archive")
    worker_sel = compared.get("reported_worker_selection") or {}
    policy_name = worker_sel.get("policy")
    if remote_delta is not None:
        non_null_remote = {k: v for k, v in remote_delta.items() if v is not None}
        nonzero_remote = {k: v for k, v in non_null_remote.items() if Decimal(v) != Decimal("0")}
        reconciliation_checks["remote_vs_archive_policy_delta"] = {
            "policy": policy_name,
            "reason": worker_sel.get("reason"),
            "selected": worker_sel.get("selected"),
            "exact_replay": worker_sel.get("exact_replay"),
            "nonzero_deltas": nonzero_remote,
            "note": (
                "Nonzero canonical worker delta under a documented reconciliation policy is NOT "
                "automatically a custody failure; verify against expected_canonical_outputs separately."
            ),
        }
        any_checked = True

    if expected_canonical and stages.get("remote_row") is not None:
        remote_row = stages["remote_row"]
        for field, exp_val in expected_canonical.items():
            any_checked = True
            obs_val = remote_row.get(field)
            passed = obs_val == exp_val
            reconciliation_checks[f"expected_canonical_{field}"] = {
                "passed": passed,
                "expected": exp_val,
                "observed": obs_val,
            }
            any_failed = any_failed or (not passed)

    provenance_complete = (
        provenance["build_artifact_verified"]
        and provenance["session_identity_verified"]
        and provenance["worker_provenance_verified"]
        and len(missing_stages) == 0
    )

    if any_failed:
        status = "FAIL"
    elif not any_checked:
        status = "NOT_AVAILABLE"
    elif provenance_complete:
        status = "COMPLETE_VERIFIED"
    else:
        # AV-04: Missing evidence or unverified provenance NEVER becomes PASS / COMPLETE_VERIFIED.
        status = "PARTIAL_OBSERVED"

    notes = []
    if caller_claimed_approved_worker and not provenance["worker_provenance_verified"]:
        notes.append(
            "Caller supplied approved_worker=true, but independent build/artifact/evidence provenance "
            "verification failed; boolean claim was NOT trusted."
        )

    return {
        "criterion": "exact_custody_and_verified_provenance",
        "status": status,
        "complete_verification": status == "COMPLETE_VERIFIED",
        "missing_stages": missing_stages,
        "provenance": provenance,
        "custody_checks": custody_checks,
        "reconciliation_checks": reconciliation_checks,
        "ec_p6_03_active_defect": "FAIL",
        "ec_p6_03_note": (
            "Active EC-P6-03 exact-key first-write raw GPS provenance defect (6/7) remains FAIL "
            "on frozen runtime 6579d87; scalar custody checks do not clear raw contradiction custody."
        ),
        "notes": notes,
    }


def _evaluate_direct_integrity(integrity_spec: Any) -> dict[str, Any]:
    if not isinstance(integrity_spec, dict) or not integrity_spec:
        return {
            "criterion": "exact_custody_and_verified_provenance",
            "status": "NOT_AVAILABLE",
            "complete_verification": False,
            "custody_checks": {},
            "reconciliation_checks": {},
            "ec_p6_03_active_defect": "FAIL",
        }
    checks: dict[str, Any] = {}
    all_pass = True
    for name, pair in integrity_spec.items():
        if not isinstance(pair, dict) or "expected" not in pair or "observed" not in pair:
            raise ValueError(f"Integrity check '{name}' requires 'expected' and 'observed'")
        passed = pair["expected"] == pair["observed"]
        checks[name] = {"passed": passed, "expected": pair["expected"], "observed": pair["observed"]}
        all_pass = all_pass and passed
    return {
        "criterion": "exact_custody_and_verified_provenance",
        "status": "PARTIAL_OBSERVED" if all_pass else "FAIL",
        "complete_verification": False,
        "missing_stages": ["inline_direct_export_only"],
        "custody_checks": checks,
        "reconciliation_checks": {},
        "ec_p6_03_active_defect": "FAIL",
    }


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

        caller_claimed_approved = bool(source_spec.get("approved_worker", False))
        provenance = _verify_p8_provenance(folder, record, source_spec.get("expected_session_id"))
        # Only pass approved_worker=True to p8.compare when independently verified!
        compared = p8.compare(folder, record, approved_worker=provenance["worker_provenance_verified"])
        stages = compared["stages"]

        primary_stage_name = None
        primary_stage = None
        for candidate in ("local_isar_snapshot", "owner_recorded_live_or_summary", "remote_archived_client_claim"):
            if stages.get(candidate) is not None:
                primary_stage_name = candidate
                primary_stage = stages[candidate]
                break

        integrity = _evaluate_p8_integrity(
            compared,
            provenance,
            expected_canonical=source_spec.get("expected_canonical_outputs"),
            caller_claimed_approved_worker=caller_claimed_approved,
        )

        if primary_stage is None:
            return {
                "extraction_source": "p8_evidence.compare",
                "primary_stage": None,
                "p8_comparison": compared,
                "outputs": {},
                "integrity": integrity,
            }

        dist_km = primary_stage.get("distance_km")
        dist_m = float(Decimal(str(dist_km)) * Decimal("1000")) if dist_km is not None else None
        live_stage = stages.get("owner_recorded_live_or_summary") or {}

        # AV-02: Prefer exact milliseconds from measurement coverage contract over compatibility seconds.
        elapsed_ms = primary_stage.get("elapsed_active_ms")
        moving_ms = primary_stage.get("supported_moving_ms")
        if elapsed_ms is not None:
            elapsed_sec = round(elapsed_ms / 1000.0, 6)
            elapsed_time_basis = "exact_coverage_ms"
        else:
            elapsed_sec = primary_stage.get("duration_sec")
            elapsed_time_basis = "compatibility_seconds" if elapsed_sec is not None else None

        if moving_ms is not None:
            moving_sec = round(moving_ms / 1000.0, 6)
            moving_time_basis = "exact_coverage_ms"
        else:
            moving_sec = primary_stage.get("moving_time_sec")
            moving_time_basis = "compatibility_seconds" if moving_sec is not None else None

        outputs = {
            "distance_m": dist_m,
            "full_workout_steps": primary_stage.get("steps"),
            "step_intervals": source_spec.get("aetron_step_intervals") or [],
            "elapsed_duration_sec": elapsed_sec,
            "elapsed_time_basis": elapsed_time_basis,
            "moving_duration_sec": moving_sec,
            "moving_time_basis": moving_time_basis,
            "avg_speed_kmh": primary_stage.get("avg_speed_kmh"),
            "avg_speed_basis": source_spec.get("avg_speed_basis", "elapsed"),
            "avg_pace_sec_per_km": live_stage.get("pace_sec_per_km"),
            "avg_pace_from_live_ui": live_stage.get("pace_sec_per_km") is not None,
            "avg_pace_basis": source_spec.get("avg_pace_basis", "elapsed"),
            "cadence_spm": live_stage.get("cadence_spm"),
            "cadence_from_live_ui": live_stage.get("cadence_spm") is not None,
            "live_ui_support_matched": bool(source_spec.get("live_ui_support_matched", False)),
            "cadence_interval_compatible": bool(source_spec.get("cadence_interval_compatible", False)),
            "calories_kcal": primary_stage.get("calories_kcal"),
            "step_distance_m": primary_stage.get("step_distance_m"),
            "gps_live_distance_m": primary_stage.get("gps_live_distance_m"),
            "metric_availability": primary_stage.get("metric_availability") or {},
            "distance_time_alignment": primary_stage.get("distance_time_alignment"),
            "moving_availability": primary_stage.get("moving_availability"),
        }
        return {
            "extraction_source": "p8_evidence.compare",
            "primary_stage": primary_stage_name,
            "p8_comparison": compared,
            "outputs": outputs,
            "integrity": integrity,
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

    # AV-02: Prefer exact_coverage_ms when present.
    cov = raw.get("coverage") or {}
    elapsed_ms = _validate_nonneg_int(cov.get("elapsed_active_ms"), "aetron.coverage.elapsed_active_ms")
    moving_ms = _validate_nonneg_int(cov.get("supported_moving_ms"), "aetron.coverage.supported_moving_ms")

    if elapsed_ms is not None:
        elapsed_sec = round(elapsed_ms / 1000.0, 6)
        elapsed_basis = "exact_coverage_ms"
    else:
        elapsed_sec = _validate_nonneg_float(
            raw.get("elapsed_duration_sec", raw.get("duration_sec")), "aetron.elapsed_duration_sec"
        )
        elapsed_basis = "compatibility_seconds" if elapsed_sec is not None else None

    if moving_ms is not None:
        moving_sec = round(moving_ms / 1000.0, 6)
        moving_basis = "exact_coverage_ms"
    else:
        moving_sec = _validate_nonneg_float(
            raw.get("moving_duration_sec", raw.get("moving_time_sec")), "aetron.moving_duration_sec"
        )
        moving_basis = "compatibility_seconds" if moving_sec is not None else None

    avail = raw.get("metric_availability") or {}
    if not isinstance(avail, dict):
        raise ValueError("aetron.metric_availability must be an object")

    outputs = {
        "distance_m": dist_m,
        "full_workout_steps": _validate_nonneg_int(
            raw.get("full_workout_steps", raw.get("steps")), "aetron.full_workout_steps"
        ),
        "step_intervals": raw.get("step_intervals") or [],
        "elapsed_duration_sec": elapsed_sec,
        "elapsed_time_basis": elapsed_basis,
        "moving_duration_sec": moving_sec,
        "moving_time_basis": moving_basis,
        "avg_speed_kmh": _validate_nonneg_float(raw.get("avg_speed_kmh"), "aetron.avg_speed_kmh"),
        "avg_speed_basis": raw.get("avg_speed_basis"),  # Must be explicitly "elapsed" or "moving"
        "avg_pace_sec_per_km": _validate_nonneg_float(
            raw.get("avg_pace_sec_per_km", raw.get("pace_sec_per_km")), "aetron.avg_pace_sec_per_km"
        ),
        "avg_pace_basis": raw.get("avg_pace_basis"),
        "avg_pace_from_live_ui": bool(raw.get("avg_pace_from_live_ui", False)),
        "cadence_spm": _validate_nonneg_float(raw.get("cadence_spm"), "aetron.cadence_spm"),
        "cadence_from_live_ui": bool(raw.get("cadence_from_live_ui", False)),
        "live_ui_support_matched": bool(raw.get("live_ui_support_matched", False)),
        "cadence_interval_compatible": bool(
            raw.get("cadence_interval_compatible", raw.get("cadence_interval_matches_reference", False))
        ),
        "derived_full_route_mean_step_length_cm": _validate_nonneg_float(
            raw.get("derived_full_route_mean_step_length_cm", raw.get("mean_step_length_cm")),
            "aetron.derived_full_route_mean_step_length_cm",
        ),
        "estimator_step_length_cm": _validate_nonneg_float(
            raw.get("estimator_step_length_cm"), "aetron.estimator_step_length_cm"
        ),
        "calories_kcal": _validate_nonneg_float(raw.get("calories_kcal"), "aetron.calories_kcal"),
        "step_distance_m": _validate_nonneg_float(raw.get("step_distance_m"), "aetron.step_distance_m"),
        "gps_live_distance_m": _validate_nonneg_float(raw.get("gps_live_distance_m"), "aetron.gps_live_distance_m"),
        "metric_availability": avail,
    }
    return {
        "extraction_source": extraction_source,
        "primary_stage": raw.get("stage", "direct_export"),
        "p8_comparison": None,
        "outputs": outputs,
        "integrity": _evaluate_direct_integrity(raw.get("integrity_checks")),
    }


def _evaluate_steps_av01(trial: dict[str, Any], aet: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    """AV-01: Strictly match reference step intervals against AETRON step intervals.

    Returns (steps_eval, matched_interval_meta) where matched_interval_meta carries
    verified interval duration/distance for downstream cadence/step-length checks.
    """
    ref_int = trial.get("reference_step_interval")
    full_workout_aet_steps = aet.get("full_workout_steps")
    aet_intervals = aet.get("step_intervals") or []

    # Backward-compatible field normalization, but NEVER silently match sub-bout against full workout.
    if ref_int is None:
        ref_steps_legacy = _validate_nonneg_int(trial.get("reference_steps"), "reference_steps")
        if ref_steps_legacy is None:
            return (
                _compute_scalar_error(None, None, unit="steps"),
                {"matched": False, "interval_type": None, "duration_sec": None, "distance_m": None},
            )
        interval_type = trial.get("step_interval_type")  # Must be explicitly "full_workout" or "sub_bout"
        if interval_type is None:
            if trial.get("step_interval_matches_full_route") is True:
                interval_type = "full_workout"
            else:
                interval_type = "unspecified"
        ref_int = {
            "interval_id": trial.get("step_interval_id") or "legacy-interval",
            "interval_type": interval_type,
            "start_ms": None,
            "end_ms": None,
            "reference_steps": ref_steps_legacy,
            "duration_sec": _validate_nonneg_float(
                trial.get("step_interval_duration_sec"), "step_interval_duration_sec"
            ),
            "distance_m": _validate_nonneg_float(
                trial.get("step_interval_distance_m"), "step_interval_distance_m"
            ),
        }
    else:
        if not isinstance(ref_int, dict):
            raise ValueError("reference_step_interval must be an object")

    ref_id = str(ref_int.get("interval_id") or "")
    ref_type = str(ref_int.get("interval_type") or "unspecified")
    ref_steps = _validate_nonneg_int(ref_int.get("reference_steps"), "reference_step_interval.reference_steps")
    ref_start = _validate_nonneg_int(ref_int.get("start_ms"), "reference_step_interval.start_ms")
    ref_end = _validate_nonneg_int(ref_int.get("end_ms"), "reference_step_interval.end_ms")
    ref_dur = _validate_nonneg_float(ref_int.get("duration_sec"), "reference_step_interval.duration_sec")
    ref_dist = _validate_nonneg_float(ref_int.get("distance_m"), "reference_step_interval.distance_m")

    if ref_steps is None:
        return (
            _compute_scalar_error(None, None, unit="steps"),
            {"matched": False, "interval_type": ref_type, "duration_sec": None, "distance_m": None},
        )

    # Search for an explicit matching AETRON interval (by interval_id + boundary check).
    matched_aet = None
    for cand in aet_intervals:
        if not isinstance(cand, dict):
            continue
        if ref_id and cand.get("interval_id") == ref_id:
            c_start = _validate_nonneg_int(cand.get("start_ms"), "aetron.step_intervals.start_ms")
            c_end = _validate_nonneg_int(cand.get("end_ms"), "aetron.step_intervals.end_ms")
            if (ref_start is not None and c_start is not None and ref_start != c_start) or (
                ref_end is not None and c_end is not None and ref_end != c_end
            ):
                continue
            matched_aet = cand
            break

    if matched_aet is not None:
        aet_steps = _validate_nonneg_int(matched_aet.get("aetron_steps"), "aetron.step_intervals.aetron_steps")
        ev = _compute_scalar_error(
            float(aet_steps) if aet_steps is not None else None,
            float(ref_steps),
            unit="steps",
            measurement_basis=f"matched_{ref_type}_interval",
        )
        ev["interval_id"] = ref_id
        ev["interval_type"] = ref_type
        ev["full_workout_aetron_steps"] = full_workout_aet_steps
        return ev, {
            "matched": aet_steps is not None,
            "interval_id": ref_id,
            "interval_type": ref_type,
            "reference_steps": ref_steps,
            "aetron_steps": aet_steps,
            "duration_sec": ref_dur,
            "distance_m": ref_dist,
        }

    # Sub-bout or unspecified reference interval WITHOUT matching AETRON sub-bout -> INCOMPATIBLE_INTERVAL!
    if ref_type != "full_workout":
        return (
            {
                "metric_class": "independent_measured",
                "unit": "steps",
                "reference": float(ref_steps),
                "estimated": None,
                "full_workout_aetron_steps": full_workout_aet_steps,
                "interval_id": ref_id or None,
                "interval_type": ref_type,
                "absolute_error": None,
                "signed_bias": None,
                "absolute_percentage_error_pct": None,
                "ape_omitted_reason": "incompatible_step_interval",
                "status": "INCOMPATIBLE_INTERVAL",
                "guard_note": (
                    "Reference step count is a sub-bout or unspecified interval without a matching "
                    "AETRON interval record; full-workout AETRON steps cannot be substituted."
                ),
            },
            {"matched": False, "interval_type": ref_type, "duration_sec": ref_dur, "distance_m": ref_dist},
        )

    # Full-workout reference requires affirmative compatibility with full-workout AETRON steps.
    if trial.get("step_interval_matches_full_route") is not True:
        return (
            {
                "metric_class": "independent_measured",
                "unit": "steps",
                "reference": float(ref_steps),
                "estimated": None,
                "full_workout_aetron_steps": full_workout_aet_steps,
                "interval_type": "full_workout",
                "absolute_error": None,
                "signed_bias": None,
                "absolute_percentage_error_pct": None,
                "ape_omitted_reason": "unconfirmed_full_workout_compatibility",
                "status": "INCOMPATIBLE_INTERVAL",
                "guard_note": "Full-workout step comparison requires affirmative step_interval_matches_full_route=true.",
            },
            {"matched": False, "interval_type": "full_workout", "duration_sec": ref_dur, "distance_m": ref_dist},
        )

    ev = _compute_scalar_error(
        float(full_workout_aet_steps) if full_workout_aet_steps is not None else None,
        float(ref_steps),
        unit="steps",
        measurement_basis="full_workout",
    )
    ev["interval_type"] = "full_workout"
    ev["full_workout_aetron_steps"] = full_workout_aet_steps
    return ev, {
        "matched": full_workout_aet_steps is not None,
        "interval_type": "full_workout",
        "reference_steps": ref_steps,
        "aetron_steps": full_workout_aet_steps,
        "duration_sec": ref_dur,
        "distance_m": ref_dist,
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
    """Evaluate a single reference-vs-AETRON trial enforcing AV-01 through AV-04."""
    if not isinstance(trial, dict):
        raise ValueError("Trial input must be a JSON object")

    trial_id = str(trial.get("trial_id") or "").strip()
    if not trial_id:
        raise ValueError("Every trial must specify a non-empty 'trial_id'")

    mode = str(trial.get("activity_mode", "")).strip().lower()
    if mode not in VALID_MODES:
        raise ValueError(f"Invalid activity_mode: {mode!r} (expected one of {sorted(VALID_MODES)})")

    ref_method = str(trial.get("route_reference_method") or "other").strip().lower()
    if ref_method not in VALID_REFERENCE_METHODS:
        raise ValueError(f"Invalid route_reference_method: {ref_method!r}")

    protocol_identity = str(trial.get("protocol_identity") or "unspecified").strip()
    measurement_support = str(trial.get("measurement_support") or "unspecified").strip()

    ref_dist_m = _validate_nonneg_float(trial.get("reference_distance_m"), "reference_distance_m")
    ref_elapsed_sec = _validate_nonneg_float(trial.get("reference_duration_sec"), "reference_duration_sec")
    ref_moving_sec = _validate_nonneg_float(trial.get("reference_moving_duration_sec"), "reference_moving_duration_sec")

    extracted = extract_aetron_outputs(trial.get("aetron_source") or {"kind": "inline", "outputs": {}})
    aet = extracted["outputs"]
    avail = aet.get("metric_availability") or {}

    # 1. Independent measured metrics
    distance_eval = _compute_scalar_error(
        aet.get("distance_m"),
        ref_dist_m,
        unit="m",
        availability_state=avail.get("distance"),
        measurement_basis="route_total_distance",
    )
    steps_eval, matched_step_meta = _evaluate_steps_av01(trial, aet)

    elapsed_duration_eval = _compute_scalar_error(
        aet.get("elapsed_duration_sec"),
        ref_elapsed_sec,
        unit="s",
        measurement_basis=aet.get("elapsed_time_basis"),
    )
    moving_duration_eval = _compute_scalar_error(
        aet.get("moving_duration_sec"),
        ref_moving_sec,
        unit="s",
        availability_state=aet.get("moving_availability"),
        measurement_basis=aet.get("moving_time_basis"),
    )
    if ref_moving_sec is None and ref_elapsed_sec is not None:
        moving_duration_eval["guard_note"] = (
            "Elapsed reference duration was NOT substituted for supported moving time."
        )

    # 2. Derived & correlated metrics with strict AV-02 basis matching
    ref_elapsed_speed_kmh = (
        round((ref_dist_m / ref_elapsed_sec) * 3.6, 6)
        if (ref_dist_m is not None and ref_elapsed_sec is not None and ref_elapsed_sec > 0)
        else None
    )
    ref_moving_speed_kmh = (
        round((ref_dist_m / ref_moving_sec) * 3.6, 6)
        if (ref_dist_m is not None and ref_moving_sec is not None and ref_moving_sec > 0)
        else None
    )
    ref_elapsed_pace = (
        round(ref_elapsed_sec / (ref_dist_m / 1000.0), 6)
        if (ref_dist_m is not None and ref_dist_m > 0 and ref_elapsed_sec is not None)
        else None
    )
    ref_moving_pace = (
        round(ref_moving_sec / (ref_dist_m / 1000.0), 6)
        if (ref_dist_m is not None and ref_dist_m > 0 and ref_moving_sec is not None)
        else None
    )

    # AV-02: Do NOT compare elapsed-reference speed against moving-speed output.
    speed_basis = aet.get("avg_speed_basis")
    if aet.get("avg_speed_kmh") is None and ref_elapsed_speed_kmh is None and ref_moving_speed_kmh is None:
        avg_speed_eval = _compute_scalar_error(None, None, unit="km/h", metric_class="derived_correlated")
    elif speed_basis == "moving":
        if ref_moving_speed_kmh is None:
            avg_speed_eval = {
                "metric_class": "derived_correlated",
                "unit": "km/h",
                "reference": None,
                "estimated": aet.get("avg_speed_kmh"),
                "measurement_basis": "moving_speed_vs_missing_moving_ref",
                "absolute_error": None,
                "signed_bias": None,
                "absolute_percentage_error_pct": None,
                "status": "INCOMPATIBLE_BASIS",
                "guard_note": "Elapsed reference speed MUST NOT be compared against AETRON moving-speed output.",
            }
        else:
            avg_speed_eval = _compute_scalar_error(
                aet.get("avg_speed_kmh"),
                ref_moving_speed_kmh,
                unit="km/h",
                metric_class="derived_correlated",
                derived_from=["distance_m", "moving_duration_sec"],
                availability_state=avail.get("moving_speed"),
                measurement_basis="moving",
            )
    elif speed_basis == "elapsed":
        avg_speed_eval = _compute_scalar_error(
            aet.get("avg_speed_kmh"),
            ref_elapsed_speed_kmh,
            unit="km/h",
            metric_class="derived_correlated",
            derived_from=["distance_m", "elapsed_duration_sec"],
            availability_state=avail.get("avg_speed"),
            measurement_basis="elapsed",
        )
    else:
        avg_speed_eval = {
            "metric_class": "derived_correlated",
            "unit": "km/h",
            "reference": ref_elapsed_speed_kmh,
            "estimated": aet.get("avg_speed_kmh"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_BASIS" if aet.get("avg_speed_kmh") is not None else "UNAVAILABLE_AETRON",
            "guard_note": "Affirmative avg_speed_basis ('elapsed' or 'moving') is required before scoring speed.",
        }

    # AV-02: Pace basis + live UI guard
    pace_basis = aet.get("avg_pace_basis")
    if aet.get("avg_pace_from_live_ui") and not aet.get("live_ui_support_matched"):
        avg_pace_eval = {
            "metric_class": "derived_correlated",
            "unit": "s/km",
            "reference": ref_elapsed_pace,
            "estimated": aet.get("avg_pace_sec_per_km"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_LIVE_UI_SUPPORT",
            "guard_note": "Live UI pace MUST NOT be mixed with persisted outputs unless live_ui_support_matched=true.",
        }
    elif pace_basis == "moving":
        if ref_moving_pace is None:
            avg_pace_eval = {
                "metric_class": "derived_correlated",
                "unit": "s/km",
                "reference": None,
                "estimated": aet.get("avg_pace_sec_per_km"),
                "absolute_error": None,
                "signed_bias": None,
                "absolute_percentage_error_pct": None,
                "status": "INCOMPATIBLE_BASIS",
                "guard_note": "Elapsed reference pace MUST NOT be compared against moving-pace output.",
            }
        else:
            avg_pace_eval = _compute_scalar_error(
                aet.get("avg_pace_sec_per_km"),
                ref_moving_pace,
                unit="s/km",
                metric_class="derived_correlated",
                derived_from=["moving_duration_sec", "distance_m"],
                availability_state=avail.get("moving_pace"),
                measurement_basis="moving",
            )
    elif pace_basis == "elapsed":
        avg_pace_eval = _compute_scalar_error(
            aet.get("avg_pace_sec_per_km"),
            ref_elapsed_pace,
            unit="s/km",
            metric_class="derived_correlated",
            derived_from=["elapsed_duration_sec", "distance_m"],
            availability_state=avail.get("avg_pace"),
            measurement_basis="elapsed",
        )
    else:
        avg_pace_eval = {
            "metric_class": "derived_correlated",
            "unit": "s/km",
            "reference": ref_elapsed_pace,
            "estimated": aet.get("avg_pace_sec_per_km"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_BASIS" if aet.get("avg_pace_sec_per_km") is not None else "UNAVAILABLE_AETRON",
            "guard_note": "Affirmative avg_pace_basis ('elapsed' or 'moving') is required before scoring pace.",
        }

    # AV-02: Cadence requires matched step interval duration > 0 AND affirmative compatibility AND live-UI guard
    step_dur = matched_step_meta.get("duration_sec")
    ref_steps_for_cad = matched_step_meta.get("reference_steps")
    if aet.get("cadence_from_live_ui") and not aet.get("live_ui_support_matched"):
        cadence_eval = {
            "metric_class": "derived_correlated",
            "unit": "spm",
            "reference": round(60.0 * ref_steps_for_cad / step_dur, 6) if (ref_steps_for_cad is not None and step_dur) else None,
            "estimated": aet.get("cadence_spm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_LIVE_UI_SUPPORT",
            "guard_note": "Live UI cadence MUST NOT be mixed with persisted outputs unless live_ui_support_matched=true.",
        }
    elif ref_steps_for_cad is None or step_dur is None:
        cadence_eval = {
            "metric_class": "derived_correlated",
            "unit": "spm",
            "reference": None,
            "estimated": aet.get("cadence_spm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_INTERVAL" if (ref_steps_for_cad is not None or trial.get("reference_steps") is not None) else "UNAVAILABLE",
            "guard_note": "Matched step interval duration is required before evaluating cadence.",
        }
    elif step_dur == 0:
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
    elif aet.get("cadence_interval_compatible") is not True:
        cadence_eval = {
            "metric_class": "derived_correlated",
            "unit": "spm",
            "reference": round(60.0 * ref_steps_for_cad / step_dur, 6),
            "estimated": aet.get("cadence_spm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_INTERVAL",
            "guard_note": "Affirmative cadence_interval_compatible=true is required; missing compatibility does not authorize scoring.",
        }
    else:
        cadence_eval = _compute_scalar_error(
            aet.get("cadence_spm"),
            round(60.0 * ref_steps_for_cad / step_dur, 6),
            unit="spm",
            metric_class="derived_correlated",
            derived_from=["matched_reference_steps", "matched_interval_duration_sec"],
            availability_state=avail.get("cadence"),
            measurement_basis="matched_step_interval",
        )

    # AV-02: Distinguish derived full-route mean step length from production step-length estimator.
    matched_dist = matched_step_meta.get("distance_m")
    if matched_dist is None and matched_step_meta.get("interval_type") == "full_workout" and trial.get("step_interval_matches_full_route") is True:
        matched_dist = ref_dist_m

    if ref_steps_for_cad is None or matched_dist is None:
        mean_step_len_eval = {
            "metric_class": "derived_correlated",
            "estimator_kind": "derived_full_route_mean_step_length",
            "unit": "cm",
            "reference": None,
            "estimated": aet.get("derived_full_route_mean_step_length_cm"),
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "INCOMPATIBLE_INTERVAL" if (ref_steps_for_cad is not None and ref_dist_m is not None) else "UNAVAILABLE",
            "guard_note": (
                "Derived full-route mean step length (distance / steps) is distinct from the production "
                "step-length estimator and requires matched distance and step intervals."
            ),
        }
    elif ref_steps_for_cad == 0:
        mean_step_len_eval = {
            "metric_class": "derived_correlated",
            "estimator_kind": "derived_full_route_mean_step_length",
            "unit": "cm",
            "reference": None,
            "estimated": None,
            "absolute_error": None,
            "signed_bias": None,
            "absolute_percentage_error_pct": None,
            "status": "OMITTED_ZERO_STEPS",
        }
    else:
        ref_step_len_cm = round(100.0 * matched_dist / ref_steps_for_cad, 6)
        aet_step_len_cm = aet.get("derived_full_route_mean_step_length_cm")
        if (
            aet_step_len_cm is None
            and matched_step_meta.get("interval_type") == "full_workout"
            and trial.get("step_interval_matches_full_route") is True
            and aet.get("distance_m") is not None
            and matched_step_meta.get("aetron_steps")
        ):
            aet_step_len_cm = round(100.0 * aet["distance_m"] / matched_step_meta["aetron_steps"], 6)
        mean_step_len_eval = _compute_scalar_error(
            aet_step_len_cm,
            ref_step_len_cm,
            unit="cm",
            metric_class="derived_correlated",
            derived_from=["matched_distance_m", "matched_reference_steps"],
            measurement_basis="derived_distance_over_steps_not_estimator",
        )
        mean_step_len_eval["estimator_kind"] = "derived_full_route_mean_step_length"

    # Cycling zero pedestrian contribution invariant
    cycling_guard = None
    if mode == "cycling":
        step_dist = aet.get("step_distance_m")
        cycling_guard = {
            "criterion": "zero_pedestrian_distance_contribution",
            "observed_step_distance_m": step_dist,
            "status": ("PASS" if step_dist == 0 else "FAIL") if step_dist is not None else "NOT_AVAILABLE",
        }

    restrictions = []
    if ref_method in MAPPED_REFERENCE_METHODS:
        restrictions.append(
            "Google Maps distance is a mapped reference, not surveyed ground truth; "
            "measurement resolution is distinct from actual route uncertainty."
        )
    if mode == "running":
        restrictions.append(
            "Running retains known shipping Xu stationary false-step defect and RUN-01/RUN-02 owner eligibility restrictions."
        )
    for m_name, m_state in avail.items():
        if m_state == "partial_estimate":
            restrictions.append(f"Metric '{m_name}' is flagged 'partial_estimate' in coverage metadata.")

    return {
        "trial_id": trial_id,
        "activity_mode": mode,
        "route_reference_method": ref_method,
        "protocol_identity": protocol_identity,
        "measurement_support": measurement_support,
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
            "derived_full_route_mean_step_length": mean_step_len_eval,
        },
        "data_integrity": extracted["integrity"],
        "restrictions": restrictions,
    }


def _aggregate_metric(
    trial_results: list[dict[str, Any]],
    group: str,
    key: str,
    *,
    target_mape_pct: float | None = None,
    descriptive_only: bool = False,
) -> dict[str, Any]:
    aes = []
    biases = []
    sq_errs = []
    apes = []
    excluded_zero = 0
    n_incompatible = 0
    n_unavailable = 0

    for res in trial_results:
        item = res[group][key]
        st = item.get("status", "UNAVAILABLE")
        if st == "EVALUATED":
            ae = item["absolute_error"]
            bias = item["signed_bias"]
            aes.append(ae)
            biases.append(bias)
            sq_errs.append(bias * bias)
            if item.get("absolute_percentage_error_pct") is not None:
                apes.append(item["absolute_percentage_error_pct"])
            elif item.get("ape_omitted_reason") == "reference_zero":
                excluded_zero += 1
        elif st in {"INCOMPATIBLE_INTERVAL", "INCOMPATIBLE_BASIS", "INCOMPATIBLE_LIVE_UI_SUPPORT"}:
            n_incompatible += 1
        else:
            n_unavailable += 1

    n_offered = len(trial_results)
    n_eval = len(aes)
    if n_eval == 0:
        return {
            "n_offered": n_offered,
            "n_evaluated": 0,
            "n_ape_eligible": 0,
            "n_excluded_zero_reference": excluded_zero,
            "n_incompatible": n_incompatible,
            "n_unavailable": n_unavailable,
            "mae": None,
            "rmse": None,
            "signed_bias": None,
            "mape_pct": None,
            "single_trial_ape_pct": None,
            "single_trial_ape_only": False,
            "criterion_type": "descriptive_pooled" if descriptive_only else ("project_specific_target" if target_mape_pct is not None else "descriptive"),
            "target_mape_pct": None if descriptive_only else target_mape_pct,
            "verdict": "NOT_TESTED",
        }

    mae = round(sum(aes) / n_eval, 6)
    rmse = round(math.sqrt(sum(sq_errs) / n_eval), 6)
    mean_bias = round(sum(biases) / n_eval, 6)
    single_trial = len(apes) == 1
    single_trial_ape = round(apes[0], 6) if single_trial else None
    mape = round(sum(apes) / len(apes), 6) if len(apes) >= 2 else None

    if descriptive_only:
        verdict = "DESCRIPTIVE_POOLED_ONLY"
    elif single_trial:
        verdict = "SINGLE_TRIAL_APE_ONLY"
    elif target_mape_pct is not None and mape is not None:
        verdict = "PASS_TARGET" if mape < target_mape_pct else "FAIL_TARGET"
    else:
        verdict = "DESCRIPTIVE"

    return {
        "n_offered": n_offered,
        "n_evaluated": n_eval,
        "n_ape_eligible": len(apes),
        "n_excluded_zero_reference": excluded_zero,
        "n_incompatible": n_incompatible,
        "n_unavailable": n_unavailable,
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
        "criterion_type": "descriptive_pooled" if descriptive_only else ("project_specific_target" if target_mape_pct is not None else "descriptive"),
        "target_mape_pct": None if descriptive_only else target_mape_pct,
        "verdict": verdict,
    }


def evaluate_suite(payload: dict[str, Any], *, descriptive_only: bool = False) -> dict[str, Any]:
    """AV-03: Evaluate trials grouped by mode/reference/protocol/support with zero cross-mode masking."""
    if not isinstance(payload, dict) or not isinstance(payload.get("trials"), list):
        raise ValueError("Suite payload must be a JSON object with a 'trials' list")

    declared_runtime = "runtime_commit" in payload
    runtime_commit = payload.get("runtime_commit", p8.RUNTIME)
    if runtime_commit is not None and (
        not isinstance(runtime_commit, str)
        or len(runtime_commit) != 40
        or any(c not in "0123456789abcdef" for c in runtime_commit)
    ):
        raise ValueError("runtime_commit must be a full lowercase Git SHA or null")

    # AV-03: Reject duplicate trial IDs.
    seen_ids: set[str] = set()
    for raw_t in payload["trials"]:
        if not isinstance(raw_t, dict):
            raise ValueError("Each trial must be a JSON object")
        if (
            runtime_commit != p8.RUNTIME
            and isinstance(raw_t.get("aetron_source"), dict)
            and raw_t["aetron_source"].get("kind") == "p8_private_dir"
        ):
            raise ValueError("p8_private_dir extraction verifies only the historical P8 runtime; use matched export_json for other builds")
        tid = str(raw_t.get("trial_id") or "").strip()
        if not tid:
            raise ValueError("Every trial must specify a non-empty 'trial_id'")
        if tid in seen_ids:
            raise ValueError(f"Duplicate trial_id detected: {tid!r}")
        seen_ids.add(tid)

    trials = [evaluate_trial(t) for t in payload["trials"]]
    distance_target = None if descriptive_only else PROJECT_DISTANCE_MAPE_TARGET_PCT
    step_target = None if descriptive_only else PROJECT_CONTROLLED_WALKING_STEP_MAPE_TARGET_PCT
    if runtime_commit != p8.RUNTIME:
        for trial in trials:
            # The historical defect annotation belongs only to that build.
            # Preserve all observed custody/reconciliation failures verbatim.
            trial["data_integrity"]["ec_p6_03_active_defect"] = "NOT_REASSESSED"

    # Mode-specific aggregates (Walking, Running, Cycling never mask each other).
    by_mode: dict[str, Any] = {}
    any_mode_failed = False
    for mode in ("walking", "running", "cycling"):
        m_trials = [t for t in trials if t["activity_mode"] == mode]
        controlled_walk_trials = [
            t for t in m_trials
            if mode == "walking" and t["protocol_identity"] == CONTROLLED_WALKING_PROTOCOL_ID
        ]
        dist_agg = _aggregate_metric(
            m_trials, "independent_metrics", "distance", target_mape_pct=distance_target
        )
        # Also flag single-trial distance APE >= target as mode warning (never hidden).
        single_over_target = (
            distance_target is not None and dist_agg["single_trial_ape_pct"] is not None
            and dist_agg["single_trial_ape_pct"] >= distance_target
        )
        if dist_agg["verdict"] == "FAIL_TARGET" or single_over_target:
            any_mode_failed = True
        steps_controlled_agg = (
            _aggregate_metric(
                controlled_walk_trials,
                "independent_metrics",
                "steps",
                target_mape_pct=step_target,
            )
            if mode == "walking"
            else None
        )
        if steps_controlled_agg and steps_controlled_agg["verdict"] == "FAIL_TARGET":
            any_mode_failed = True

        by_mode[mode] = {
            "n_trials": len(m_trials),
            "distance": dist_agg,
            "distance_single_trial_exceeds_target": None if descriptive_only else single_over_target,
            "steps_controlled_walking": steps_controlled_agg,
            "steps_descriptive": _aggregate_metric(m_trials, "independent_metrics", "steps"),
            "elapsed_duration": _aggregate_metric(m_trials, "independent_metrics", "elapsed_duration"),
            "moving_duration": _aggregate_metric(m_trials, "independent_metrics", "moving_duration"),
            "avg_speed_derived": _aggregate_metric(m_trials, "derived_correlated_metrics", "avg_speed"),
            "avg_pace_derived": _aggregate_metric(m_trials, "derived_correlated_metrics", "avg_pace"),
            "cadence_derived": _aggregate_metric(m_trials, "derived_correlated_metrics", "cadence"),
            "derived_full_route_mean_step_length": _aggregate_metric(
                m_trials, "derived_correlated_metrics", "derived_full_route_mean_step_length"
            ),
        }

    # Exact stratified groups: (activity_mode, route_reference_method, protocol_identity, measurement_support)
    groups_map: dict[tuple[str, str, str, str], list[dict[str, Any]]] = {}
    for t in trials:
        key = (
            t["activity_mode"],
            t["route_reference_method"],
            t["protocol_identity"],
            t["measurement_support"],
        )
        groups_map.setdefault(key, []).append(t)

    grouped_aggregates = []
    for (mode, ref_method, proto, support), g_trials in sorted(groups_map.items()):
        is_ctrl_walk = mode == "walking" and proto == CONTROLLED_WALKING_PROTOCOL_ID
        grouped_aggregates.append({
            "group_key": {
                "activity_mode": mode,
                "route_reference_method": ref_method,
                "protocol_identity": proto,
                "measurement_support": support,
            },
            "n_trials": len(g_trials),
            "distance": _aggregate_metric(
                g_trials, "independent_metrics", "distance", target_mape_pct=distance_target
            ),
            "steps": _aggregate_metric(
                g_trials,
                "independent_metrics",
                "steps",
                target_mape_pct=step_target if is_ctrl_walk else None,
            ),
        })

    # Pooled descriptive aggregates ONLY (NEVER produce a global application PASS).
    pooled_descriptive = {
        "distance": _aggregate_metric(trials, "independent_metrics", "distance", descriptive_only=True),
        "steps": _aggregate_metric(trials, "independent_metrics", "steps", descriptive_only=True),
        "elapsed_duration": _aggregate_metric(trials, "independent_metrics", "elapsed_duration", descriptive_only=True),
        "moving_duration": _aggregate_metric(trials, "independent_metrics", "moving_duration", descriptive_only=True),
        "avg_speed_derived": _aggregate_metric(trials, "derived_correlated_metrics", "avg_speed", descriptive_only=True),
        "avg_pace_derived": _aggregate_metric(trials, "derived_correlated_metrics", "avg_pace", descriptive_only=True),
        "cadence_derived": _aggregate_metric(trials, "derived_correlated_metrics", "cadence", descriptive_only=True),
        "derived_full_route_mean_step_length": _aggregate_metric(
            trials, "derived_correlated_metrics", "derived_full_route_mean_step_length", descriptive_only=True
        ),
    }

    integrity_failures = [t["trial_id"] for t in trials if t["data_integrity"]["status"] == "FAIL"]
    integrity_partial = [t["trial_id"] for t in trials if t["data_integrity"]["status"] == "PARTIAL_OBSERVED"]

    return {
        "schema_version": SCHEMA_VERSION,
        "frozen_runtime_commit": runtime_commit,
        "runtime_identity_basis": "declared_input_unverified" if declared_runtime else "legacy_p8_frozen_default",
        "composite_application_score": None,
        "global_application_pass": False,
        "global_acceptance_policy": (
            "Pooled aggregates are descriptive only and NEVER produce a global application PASS. "
            "Each activity mode, reference method, protocol, and metric retains its own verdict."
        ),
        "any_mode_failed_or_exceeded_target": None if descriptive_only else any_mode_failed,
        "performance_policy": "descriptive_no_universal_targets" if descriptive_only else "legacy_project_targets",
        "n_trials": len(trials),
        "integrity_failures": integrity_failures,
        "integrity_partial_only": integrity_partial,
        "ec_p6_03_active_defect": "FAIL" if runtime_commit == p8.RUNTIME else "NOT_REASSESSED",
        "by_mode": by_mode,
        "grouped_aggregates": grouped_aggregates,
        "pooled_descriptive": pooled_descriptive,
        "trials": trials,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Evaluate AETRON application outputs against reference measurements.")
    parser.add_argument("input_json", type=Path, help="Path to suite JSON containing owner reference inputs and AETRON sources.")
    parser.add_argument("--output", "-o", type=Path, default=None, help="Optional output JSON file path.")
    parser.add_argument("--descriptive", action="store_true", help="Report errors/coverage without historical universal 5-percent targets.")
    args = parser.parse_args(argv)
    try:
        payload = json.loads(args.input_json.read_text(encoding="utf-8"))
        report = evaluate_suite(payload, descriptive_only=args.descriptive)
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
