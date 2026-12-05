#!/usr/bin/env python3
"""Read-only, fail-closed handoff audit for the *future* AETRON System Benchmark.

This is NOT a scoring tool. It reads only the tracked scientific dataset
registry, never opens an archive, runs an engine, selects parameters, or
manufactures an independently measured reference.

The current registry contains historical, already-exposed cohorts. A source may
be READY_SCOPED_EXPOSED for one component's observed channel/reference pair
without being usable as a complete-app replay or a protected independent test.
The owner authorized the nine verified groups for scoped System Benchmark
execution on 2026-12-05. Independent custody remains a separate evidence claim,
not a prerequisite for scoped execution. Freeze the engine before scoring.

Usage:
    python3 tooling/verification/system_benchmark_readiness.py
    python3 tooling/verification/system_benchmark_readiness.py --output /tmp/readiness.json
    python3 tooling/verification/system_benchmark_readiness.py --require-official-ready

Exit 0: a valid preparation report was produced (even when the benchmark is
on HOLD); exit 2: invalid scientific registry or --require-official-ready with
unmet gates.
"""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "docs/research/SYSTEM_DATASET_PREPARATION.json"
STATUSES = {
    "READY_SCOPED_EXPOSED",
    "SCHEMA_VERIFIED_RIGHTS_PENDING",
    "PRESENT_UNVERIFIED",
    "NOT_LOCATED",
    "BLOCKED_VERIFICATION",
}

# Every metric is an *actual limited* reference endpoint. Never infer platform
# native input, physical transition times or full Record behavior from labels.
# Each source listed here is historical/exposed by construction.
SCOPED_ENDPOINTS = {
    "walking_distance_wheel_or_rtk": {
        "Caramaschi": ("walking_distance_mae", "walking_distance_mape"),
        "TU Wien Walking": ("walking_distance_mae", "walking_distance_mape"),
    },
    "cycling_distance_rtk": {
        "TU Wien Cycling": ("cycling_distance_mae", "cycling_distance_mape"),
    },
    "walking_reference_device_steps": {
        "Oxford WPD": ("walking_step_count_error_against_reference_device",),
    },
    "running_environment_context": {
        "SHL": ("environment_accuracy", "macro_f1"),
    },
    "environment_scene_classification": {
        "CIOD": ("environment_accuracy", "macro_f1"),
        "HAR-PMD": ("environment_accuracy", "macro_f1"),
        "ADVIO": ("environment_accuracy", "macro_f1"),
    },
    "stationary_gps_false_distance": {
        "Hervanta": ("stationary_false_gps_distance_m",),
    },
    # Deliberately no source: the registry has no defensible evidence for these.
    "running_independent_distance": {},
    "ios_native_pedometer_distance_accuracy": {},
    "android_native_steps_and_independent_distance": {},
    "physically_timed_indoor_outdoor_handover": {},
    "complete_record_isar_cloud_worker_replay": {},
}


def validate_registry(registry):
    """Validate current exposure/ground-truth boundaries, not raw file integrity.

    Archive hashes and file schema are checked separately by
    audit_system_datasets.py. A historical source must never be promoted to an
    independent holdout by changing a registry label.
    """
    entries = registry.get("historical_sources")
    if not isinstance(entries, list) or not entries:
        raise ValueError("Historical registry is missing or empty")
    known = set()
    for entry in entries:
        name = entry.get("dataset")
        if not isinstance(name, str) or not name or name in known:
            raise ValueError("Historical source names must be unique and nonempty")
        known.add(name)
        if entry.get("independent_eligibility") != "not_approved":
            raise ValueError(f"{name}: historical exposure cannot be approved as independent")
        if entry.get("role") != "historical_development_or_scoped_evidence":
            raise ValueError(f"{name}: historical exposure role changed")
        local = entry.get("local_audit")
        if not isinstance(local, dict) or local.get("status") not in STATUSES:
            raise ValueError(f"{name}: unverified or unknown local audit state")
        if local.get("independent_eligible") is not False:
            raise ValueError(f"{name}: historical data gained independent eligibility")
        if local.get("split") != "historical_exposed_development":
            raise ValueError(f"{name}: non-development split claimed for exposed data")
        count = local.get("valid_units")
        if type(count) is not int or count < 0:
            raise ValueError(f"{name}: invalid independently countable units")
        if local["status"] == "READY_SCOPED_EXPOSED":
            if local.get("redistribution_approved") is False:
                raise ValueError(f"{name}: unapproved rights cannot be promoted to READY")
            if count == 0 or not local.get("unit") or not local.get("reference"):
                raise ValueError(f"{name}: READY without measured/labeled reference evidence")
            if not isinstance(local.get("eligible_metrics"), list) or not local["eligible_metrics"]:
                raise ValueError(f"{name}: READY without permitted metrics")
        elif local["status"] in {"NOT_LOCATED", "PRESENT_UNVERIFIED", "BLOCKED_VERIFICATION"}:
            if count != 0:
                raise ValueError(f"{name}: unverified payload cannot claim validated units")
        elif local["status"] == "SCHEMA_VERIFIED_RIGHTS_PENDING":
            if local.get("redistribution_approved") is not False:
                raise ValueError(f"{name}: ambiguous rights were promoted")
    for group in SCOPED_ENDPOINTS.values():
        if not set(group) <= known:
            raise ValueError("Endpoint source is missing from the historical registry")
    return entries


def assess(registry, *, registry_sha256):
    entries = validate_registry(registry)
    by_name = {entry["dataset"]: entry["local_audit"] for entry in entries}
    endpoints = {}
    for endpoint, sources in SCOPED_ENDPOINTS.items():
        admitted = []
        for name, metrics in sources.items():
            local = by_name[name]
            if local["status"] != "READY_SCOPED_EXPOSED":
                continue
            if not set(metrics) <= set(local.get("eligible_metrics", [])):
                continue
            admitted.append({
                "dataset": name,
                "valid_units": local["valid_units"],
                "unit": local["unit"],
                "split": local["split"],
                "limited_metrics": list(metrics),
            })
        endpoints[endpoint] = {
            "scoped_development_sources": admitted,
            "supported_for_scoped_development": bool(admitted),
            "independent_system_evidence": False,
        }
    statuses = dict(sorted(Counter(
        entry["local_audit"]["status"] for entry in entries
    ).items()))
    return {
        "schema_version": "1",
        "purpose": "system_benchmark_preparation_readiness_not_scoring",
        "registry_sha256": registry_sha256,
        "historical_dataset_groups": len(entries),
        "historical_status_counts": statuses,
        "scoped_development_endpoints": endpoints,
        "scoped_system_benchmark": {
            "decision": "AUTHORIZED",
            "authorized": True,
            "authorization": "Owner final dataset selection and benchmark policy, 2026-12-05",
            "approved_dataset_groups": sorted(
                name for name, local in by_name.items()
                if local["status"] == "READY_SCOPED_EXPOSED"),
            "engine_configuration_freeze_required_before_scoring": True,
            "independent_holdout_required": False,
            "algorithm_superiority_required": False,
            "complete_dataset_coverage_required": False,
            "unsupported_metric_status": "NOT_SUPPORTED",
            "remaining_screening": ["FITREC", "TAMPERE_NANTES_2024"],
            "screening_stops_after_remaining": True,
            "physical_calibration_blocks_unrelated_work": False,
            "primary_application_assessment": "Physical Field Evaluation",
        },
        "official_system_benchmark": {
            "decision": "HOLD",
            "authorized": False,
            "engine_frozen_and_reviewed": False,
            "independent_roster_approved": False,
            "whole_system_input_and_reference_pairs_verified": False,
            "blockers": [
                "No reviewed immutable engine/configuration freeze receipt for a unified replay",
                "No approved protected independent cohort; all historical sources remain exposed",
                "No verified whole-system phone-native/source-switch replay input/reference pairing",
                "Public sources do not prove running GPS reference distance or physical handover times",
            ],
        },
        "field_evaluation": {
            "decision": "NOT_TESTED",
            "physical_reference_collected_by_this_audit": False,
            "blockers": [
                "No independently measured device wheel/manual steps/transition times in this registry",
                "No real-device live/local/cloud provenance and synchronized observer evidence",
            ],
        },
        "verification_boundary": (
            "Registry and scoped admission metadata only. No scoring, no independent "
            "dataset admission, no runtime or physical accuracy claim."
        ),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--registry", type=Path, default=REGISTRY)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--require-official-ready", action="store_true")
    args = parser.parse_args(argv)
    try:
        raw = args.registry.read_bytes()
        report = assess(json.loads(raw), registry_sha256=hashlib.sha256(raw).hexdigest())
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError, TypeError) as error:
        print(f"Invalid preparation registry: {error}", file=sys.stderr)
        return 2
    payload = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(payload, encoding="utf-8")
    else:
        print(payload, end="")
    if args.require_official_ready and not report["official_system_benchmark"]["authorized"]:
        print("Official System Benchmark blocked: reviewed freeze and independent custody absent",
              file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
