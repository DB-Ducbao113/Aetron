"""Unified command-line runner for the real Aetron tracking engine.

Scientific datasets are never copied. The engine receives a restricted view
that cannot contain reference labels, trajectory or distance.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import traceback

from . import BENCHMARK_VERSION
from . import reporting

ROOT = Path(__file__).resolve().parents[4]
IB = Path(__file__).resolve().parents[1]
MODULES = ("outdoor", "indoor", "environment", "switching", "steps", "coverage", "stationary")
DATASET_MODULES = {
    "caramaschi": "outdoor",
    "tu-wien-walking": "outdoor",
    "tu-wien-cycling": "outdoor",
    "shl-running": "environment",
    "ciod": "environment",
    "har-pmd": "environment",
    "advio": "environment", "oxford-wpd": "steps", "hervanta": "stationary",
    "fitrec-raw-prefix": "coverage", "nantes-mixed": "coverage", "uliss-existing": "coverage",
}
METHOD = {
    "version": BENCHMARK_VERSION,
    "unit": "physical session/group; correlated reference tiers clustered",
    "mape_zero_truth": "excluded",
    "classification_uncertain": "included as incorrect prediction",
    "historical_split": "EXPOSED_DEVELOPMENT",
    "missing": "NOT_TESTED or UNAVAILABLE, never zero",
    "independent_transition_truth": "required for latency",
}
SCORING_SOURCE_FILES = (
    # Changing eligibility, field admission, grouping, or reporting can change
    # the result despite identical events and the same production engine.
    "__init__.py", "cli.py", "datasets.py", "engine.py",
    "engine_replay.dart.in", "engine_environment.dart.in", "engine_74b190.dart.in", "evaluation.py", "field_evaluation.py",
    "reporting.py", "selected_datasets.py",
)
SCORING_DEPENDENCY_FILES = (
    # These legacy adapters are imported by datasets.py during source replay.
    "tooling/verification/audit_system_datasets.py",
    "tooling/verification/integrated_benchmark/dataset.py",
    "tooling/verification/integrated_benchmark/multisport.py",
    "tooling/verification/adaptive_tracking/calibrate_temporal_default.py",
    "test/helpers/iod/prepare_public_iod_epochs.py",
)


def _scoring_code_hash() -> str:
    """Bind all result-affecting local Python and Dart sources to the run.

    This stricter v1.0.1 receipt differs from the historical v1.0.0 PRE run,
    which stays sealed. Both engines must be replayed with the same current
    scorer before they can be compared under the method-lock contract.
    """
    source = Path(__file__).resolve().parent
    files = {f"system_benchmark/{name}": _sha(source / name)
             for name in SCORING_SOURCE_FILES}
    files.update({name: _sha(ROOT / name) for name in SCORING_DEPENDENCY_FILES})
    return reporting.sha256_json(files)


def _default_data_root() -> Path:
    """Find the richest existing source store, not merely any data directory.

    Isolated research worktrees may contain ignored metadata/receipts under
    tooling/data while the seven original archives remain in the main checkout.
    Directory existence alone would choose the wrong root and falsely report
    every dataset MISSING. An explicit --data-root still takes precedence.
    """
    candidates = [ROOT / "tooling/data"]
    try:
        common = subprocess.run(
            ["git", "-C", str(ROOT), "rev-parse", "--path-format=absolute",
             "--git-common-dir"],
            capture_output=True, text=True, check=True, timeout=10,
        ).stdout.strip()
        shared_git_dir = Path(common)
        if shared_git_dir.name == ".git":
            candidates.append(shared_git_dir.parent / "tooling/data")
    except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
        pass
    candidates.append(ROOT.parent / "tooling/data")
    sources = _datasets()
    best = candidates[0]
    best_count = -1
    for candidate in dict.fromkeys(candidates):
        count = sum(sources._source_file(candidate, dataset_id).exists()
                    for dataset_id in sources.DATASET_IDS)
        if count > best_count:
            best = candidate
            best_count = count
    return best


def _sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _engine_view(session: dict) -> dict:
    """Allowlisted engine inputs: an event payload cannot carry an oracle."""
    safe_event_keys = {
        "type", "timestamp_ms", "sample_index", "time_basis", "latitude",
        "longitude", "horizontal_accuracy_m", "speed_mps", "heading_deg",
        "altitude_m", "speed_accuracy_mps", "heading_accuracy_deg",
        "acceleration_mps2", "linear_acceleration_mps2",
        "gyroscope_rad_s", "magnetometer", "magnetic_magnitude",
        "magnetic_variance", "pressure_hpa", "pressure_delta_10s_hpa",
        "ambient_lux", "acceleration_magnitude", "gps_horizontal_accuracy_m",
        "lte_rsrp_dbm", "lte_rsrq_db", "proximity_cm", "is_night_time",
        "native_step_count", "native_distance_m",
        "sensor_capture_timestamp_ms",
        "gps_fix_age_seconds", "daylight_context_observed",
    }
    safe_channel_keys = {
        "gps", "location", "gnss", "gps_accuracy", "native_steps",
        "native_step_count", "native_distance", "imu", "ambient_lux",
        "magnetic_magnitude", "magnetic_variance", "telephony_lte",
        "proximity", "pressure", "acceleration", "gyroscope",
    }
    raw_channels = session.get("channels") or {}
    if not isinstance(raw_channels, dict):
        raise ValueError("Native channel provenance must be a mapping")
    if any(("truth" in str(k).lower() or "reference" in str(k).lower()
            or "label" in str(k).lower()) for k in raw_channels):
        raise ValueError("Reference/ground-truth key leaked into channels")
    # The native engine only needs presence, not evidence IDs, observers,
    # references or arbitrary metadata. Keep original provenance in the
    # evaluator-side source session. Never forward a nested unrestricted map.
    observed_channels = {}
    for key in safe_channel_keys & raw_channels.keys():
        value = raw_channels[key]
        available = value.get("available") if isinstance(value, dict) else value
        if not isinstance(available, bool):
            raise ValueError(f"Native channel {key} must declare boolean availability")
        observed_channels[key] = available
    events = session.get("events", [])
    if not isinstance(events, list):
        raise ValueError("Normalized events must be a list")
    sanitized = []
    for event in events:
        if not isinstance(event, dict):
            raise ValueError("Normalized engine events must be mappings")
        if any(("truth" in k.lower() or "reference" in k.lower() or
                "label" in k.lower()) for k in event):
            raise ValueError("Reference/ground-truth key leaked into engine event")
        observed = {key: event[key] for key in safe_event_keys if key in event}
        # Do not allow reference-bearing nested structures behind an otherwise
        # safe outer key (e.g. event.magnetometer={"truth": ...}).
        for key, value in observed.items():
            if isinstance(value, dict) or (
                isinstance(value, (list, tuple)) and
                any(isinstance(part, (dict, list, tuple)) for part in value)
            ):
                raise ValueError(f"Nested/untrusted engine observation: {key}")
        observed["type"] = {
            "native_steps": "steps", "pedometer": "steps",
            "location": "gps", "gnss": "gps",
            "barometer": "pressure",
            "workout_pause": "pause", "workout_resume": "resume",
            "workout_start": "start", "workout_finish": "stop",
        }.get(observed.get("type"), observed.get("type"))
        sanitized.append(observed)
    # Some historical recording IDs include 'indoor' or 'outdoor'. The native
    # engine receives only a stable, opaque replay identifier, never such IDs.
    opaque_id = "recording-" + hashlib.sha256(
        ("aetron-system-benchmark/" + str(session["dataset_id"]) + "/" +
         str(session["session_id"])).encode("utf-8")).hexdigest()[:24]
    return {
        "session_id": opaque_id,
        "activity": "walking" if session["activity"] == "stationary" else session["activity"],
        "events": sanitized,
        "channels": observed_channels,
        "platform": session.get("platform"),
    }


def _status_row(session: dict, module: str, status: str, reason: str) -> dict:
    return {
        "dataset_id": session.get("dataset_id"),
        "session_id": session.get("session_id"),
        "recording_id": session.get("recording_id"),
        "participant_id": session.get("participant_id"),
        "device_id": session.get("device_id"),
        "group_id": session.get("group_id", session.get("session_id")),
        "reference_tier": session.get("reference_tier"),
        "reference_provenance": session.get("reference_provenance"),
        "designation": session.get("designation", "EXPOSED_DEVELOPMENT"),
        "activity": session.get("activity"),
        "module": module,
        "status": status,
        "reason": reason,
        "metrics": {},
        "observations": len(session.get("events", [])),
        "coverage": None,
        "diagnostics": [],
    }


def _channel_available(channels: dict, *names: str) -> bool:
    for name in names:
        value = channels.get(name)
        if isinstance(value, bool) and value:
            return True
        if isinstance(value, dict) and value.get("available") is True:
            return True
    return False


def _eligible(session: dict, module: str) -> tuple[bool, str]:
    truth = session.get("truth") or {}
    channels = session.get("channels") or {}
    if session.get("component_only") and module in ("indoor", "outdoor"):
        return False, "SCOPED_COMPONENT_ONLY_NOT_SUPPORTED: no measured exercise distance/captured native indoor reference"
    if module == "stationary":
        return (session.get("activity") == "stationary" and truth.get("distance_m") == 0 and
                _channel_available(channels, "gps"), "Author stationary zero-distance reference and GPS required")
    if module == "steps":
        return (_channel_available(channels, "native_steps", "native_step_count") and truth.get("steps") is not None,
                "Recorded native counter or independent step reference unavailable")
    if module == "coverage":
        return (bool(session.get("events")), "No recorded compatible observations")
    if module == "outdoor":
        if session.get("activity") not in ("walking", "running", "cycling"):
            return False, "Activity has no outdoor tracking contract"
        if truth.get("distance_m") is None:
            return False, "Independent measured route distance unavailable"
        if (session.get("evaluation_domain") == "field_evaluation" and
                not truth.get("outdoor_reference_verified")):
            return False, "Independent observer has not verified an outdoor distance course"
        if not (_channel_available(channels, "gps", "location", "gnss") or
                any(e.get("type") == "gps" for e in session.get("events", []))):
            return False, "Recorded GPS channel unavailable"
    elif module == "indoor":
        if not truth.get("indoor_reference_verified"):
            return False, "Independently measured indoor workout reference unavailable"
        if not _channel_available(channels, "native_steps", "native_step_count"):
            return False, "Native platform pedometer channel unavailable"
        if truth.get("steps") is None and truth.get("distance_m") is None:
            return False, "Independent indoor steps/distance reference unavailable"
    elif module == "environment":
        if session.get("activity") not in ("walking", "running"):
            return False, "Environment classifier scope is Walking/Running"
        if not truth.get("environment_labels"):
            return False, "Independent environment annotations unavailable"
        if not session.get("events"):
            return False, "Observed environment sensor input unavailable"
    elif module == "switching":
        if session.get("activity") not in ("walking", "running"):
            return False, "Source switching scope is Walking/Running"
        if not truth.get("transitions"):
            return False, "Independent physical transition timestamps unavailable"
    return True, ""


def _report_row(session: dict, module: str, evaluated: dict) -> dict:
    row = _status_row(session, module, evaluated.get("status", "UNAVAILABLE"),
                      evaluated.get("reason", ""))
    row.update({k: v for k, v in evaluated.items()
                if k not in ("session_id", "dataset_id", "truth", "events")})
    row["metrics"] = evaluated.get("metrics", {})
    return row


def _enforce_runtime_scope(evaluated: dict, module: str, output: dict | None) -> dict:
    """Do not score subsystems that the native Dart host bridge cannot exercise.

    A real recorded native step count can be scored against independently
    counted steps, but the host domain replay does not run Record's native
    indoor distance authority or its exclusive handover ledger. Treat those
    outputs as unavailable even if another GPS-only total happens to be zero.
    """
    if not isinstance(output, dict) or output.get("diagnostics", {}).get("scope") != "host_domain_services":
        return evaluated
    if module not in ("indoor", "switching"):
        return evaluated
    metrics = evaluated.get("metrics", {})
    unavailable = {"status": "UNAVAILABLE",
                   "reason": "NOT_EXERCISED_BY_NATIVE_DOMAIN_REPLAY"}
    if "distance" in metrics:
        metrics["distance"] = dict(unavailable)
    if "distance_mape_pct" in metrics:
        metrics["distance_mape_pct"] = {**unavailable, "value": None}
    if "mixed_route_distance_error_m" in metrics:
        metrics["mixed_route_distance_error_m"] = {**unavailable, "value": None}
    if module == "switching" and "switching" in metrics:
        metrics["switching"] = dict(unavailable)
    kept = ("steps",) if module == "indoor" else ("environment_transitions",)
    evaluated["status"] = (
        "EVALUATED" if any(metrics.get(k, {}).get("status") == "EVALUATED" for k in kept)
        else "UNAVAILABLE"
    )
    evaluated.setdefault("diagnostics", {})["native_runtime_scope_exclusion"] = (
        "Indoor native distance authority" if module == "indoor" else
        "Mixed-route GPS/motion exclusive source ledger"
    )
    return evaluated


def _print_table(rows: list[dict], headings: list[str]) -> None:
    widths = {key: max(len(key), *(len(str(row.get(key, ""))) for row in rows))
              for key in headings}
    print("  ".join(key.ljust(widths[key]) for key in headings))
    print("  ".join("-" * widths[key] for key in headings))
    for row in rows:
        print("  ".join(str(row.get(key, "")).ljust(widths[key]) for key in headings))


def _datasets():
    from . import datasets
    return datasets


def inventory_command(args) -> int:
    rows = _datasets().inventory(args.data_root)
    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        _print_table(rows, ["dataset_id", "units", "module", "status"])
        print("All historical groups are exposed/development. Units are not independent participants.")
    return 0


def _validation_rows(data_root: Path) -> list[dict]:
    return _datasets().validate(data_root)


def validate_command(args) -> int:
    rows = _validation_rows(args.data_root)
    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        _print_table(rows, ["dataset_id", "status", "units", "reason"])
    return 1 if any(r.get("status") in ("FAILED", "INVALID", "MISSING", "BLOCKED")
                    for r in rows) else 0


def _dataset_ids(selected: str | None) -> list[str]:
    available = list(_datasets().DATASET_IDS)
    if selected and selected not in available:
        raise ValueError(f"Unknown dataset {selected!r}; available: {', '.join(available)}")
    return [selected] if selected else available


def run_command(args) -> int:
    from . import engine, evaluation

    field_session = None
    if args.field is not None:
        if args.dataset:
            raise ValueError("--field and --dataset cannot be combined")
        from .field_evaluation import import_field
        field_session = import_field(args.field)
        requested = [field_session["dataset_id"]]
        audits = {requested[0]: {
            "dataset_id": requested[0], "status": "FIELD_IMPORT_SCHEMA_VALIDATED",
            "reason": "Physical reference evidence remains subject to independent verification",
            "evaluation_domain": "field_evaluation",
            "recording_id": field_session["recording_id"]}}
        manifest_hash = _sha(args.field)
        designation = "INDEPENDENT_FIELD"
    else:
        requested = _dataset_ids(args.dataset)
        # Fail closed on checked-in source integrity disagreement for selected data.
        audits = {r["dataset_id"]: r for r in _validation_rows(args.data_root)}
        for dataset_id in requested:
            audited = audits.get(dataset_id)
            if audited is None or audited.get("status") in ("FAILED", "INVALID", "MISSING", "BLOCKED"):
                raise ValueError(f"Dataset {dataset_id} failed admission: {audited}")
        manifest_hash = reporting.sha256_json({
            "historical": _sha(ROOT / "docs/research/SYSTEM_DATASET_PREPARATION.json"),
            "temporal_raw_sources": _sha(ROOT / "docs/research/adaptive_temporal_default_development_20261205.json"),
            "selected_additions": _sha(ROOT / "docs/research/FINAL_DATASET_SELECTION.json")})
        designation = "EXPOSED_DEVELOPMENT"

    info = engine.engine_info(args.engine, args.checkout)
    if not isinstance(info, dict) or not info.get("commit"):
        raise ValueError("Engine registration requires an actual Git source revision")
    config_hash = info.get("config_hash") or reporting.sha256_json(
        {"engine": args.engine, "revision": info["commit"],
         "configuration": info.get("configuration", {})})
    # Manifest hash covers the exact tracked registry, not machine-specific disk paths.
    invocation = {"modules": [args.module] if args.module else list(MODULES),
                  "datasets": requested, "limit": args.limit,
                  "field_import": args.field is not None}
    scoring_code_hash = _scoring_code_hash()
    methodology_hash = reporting.sha256_json({
        "protocol": METHOD, "scoring_source_sha256": scoring_code_hash,
    })
    docs: list[dict] = []
    processed = 0
    modules = [args.module] if args.module else list(MODULES)

    def score_batch(batch: list[dict]) -> None:
        if not batch:
            return
        native_sessions = []
        identifiers = {}
        for session in batch:
            if any(_eligible(session, module)[0] for module in modules):
                view = _engine_view(session)
                native_sessions.append(view)
                identifiers[view["session_id"]] = session["session_id"]
        outputs = {}
        failures = {}
        if native_sessions:
            try:
                native = engine.run_batch(args.engine, native_sessions, args.checkout)
                if len(native) != len(native_sessions):
                    raise RuntimeError("Native engine batch output count differs from input")
                for session, result in zip(native_sessions, native):
                    original_id = identifiers[session["session_id"]]
                    if result.get("error"):
                        failures[original_id] = str(result["error"])
                    else:
                        outputs[original_id] = result
            except Exception as error:
                reason = f"{type(error).__name__}: {error}"
                for session in native_sessions:
                    failures[identifiers[session["session_id"]]] = reason
        for session in batch:
            for module in modules:
                eligible, reason = _eligible(session, module)
                if not eligible:
                    docs.append(_status_row(session, module, "NOT_SUPPORTED", reason))
                elif session["session_id"] in failures:
                    docs.append(_status_row(session, module, "ENGINE_FAILURE",
                                            failures[session["session_id"]]))
                else:
                    try:
                        output = outputs.get(session["session_id"])
                        if (module == "environment" and
                                output is not None and
                                output.get("diagnostics", {}).get("environment_subsystem")
                                == "not_exercised"):
                            docs.append(_status_row(
                                session, module, "UNAVAILABLE",
                                "Historical PRE environment classifier not exercised by this replay harness"))
                        else:
                            evaluated = evaluation.evaluate(session, output, module)
                            evaluated = _enforce_runtime_scope(evaluated, module, output)
                            docs.append(_report_row(session, module, evaluated))
                    except Exception as error:
                        docs.append(_status_row(session, module, "UNAVAILABLE",
                                                f"Evaluator error: {type(error).__name__}: {error}"))

    for dataset_id in requested:
        # A batch compiles Flutter once. CIOD recordings can contain tens of
        # thousands of observations; keep source memory bounded independently.
        batch_size = 2 if dataset_id in ("ciod", "shl-running") else 12
        batch: list[dict] = []
        per_dataset = 0
        source = (iter([field_session]) if field_session is not None else
                  _datasets().iter_sessions(args.data_root, dataset_id))
        for session in source:
            if args.limit is not None and per_dataset >= args.limit:
                break
            if session.get("dataset_id") != dataset_id:
                raise ValueError("Adapter returned a session assigned to the wrong dataset")
            if session.get("designation") != designation:
                raise ValueError("Session evaluation split provenance was changed")
            per_dataset += 1
            processed += 1
            batch.append(session)
            if len(batch) >= batch_size:
                score_batch(batch)
                batch = []
                print(f"Processed {processed} recording/view units",
                      file=sys.stderr, flush=True)
        if batch:
            score_batch(batch)
        print(f"{dataset_id}: {per_dataset} source units", file=sys.stderr, flush=True)
    output = reporting.new_result_directory(args.results_root)
    document = {
        "benchmark_version": BENCHMARK_VERSION,
        "run_id": output.name,
        "created_at_utc": datetime.now(timezone.utc).isoformat(),
        "engine_id": args.engine,
        "engine_commit": info["commit"],
        "algorithm_version": info.get("algorithm_version", "UNVERIFIED"),
        "engine_registration": info,
        "configuration_hash": config_hash,
        "dataset_manifest_hash": manifest_hash,
        "dataset_audits": [audits[d] for d in requested],
        "methodology_hash": methodology_hash,
        "scoring_source_sha256": scoring_code_hash,
        "designation": designation,
        "intent": "field_import_diagnostic_only" if field_session is not None else "historical_diagnostic_only",
        "invocation": invocation,
        "results": docs,
    }
    reporting.publish_run(output, document)
    print(f"Run: {output.name}")
    print(f"Engine: {args.engine} {info['commit']}")
    print(f"Results: {output}")
    print(f"Evaluated: {sum(r['status']=='EVALUATED' for r in docs)}/{len(docs)} module units")
    return 0 if docs else 2


def _resolve_run(args, identifier: str) -> Path:
    path = Path(identifier).expanduser()
    if path.is_dir():
        return path
    result = args.results_root / identifier
    if result.is_dir():
        return result
    raise FileNotFoundError(f"Unknown run id: {identifier}")


def compare_command(args) -> int:
    baseline = reporting.read_run(_resolve_run(args, args.baseline))
    candidate = reporting.read_run(_resolve_run(args, args.candidate))
    comparison = reporting.compare_runs(baseline, candidate)
    directory = reporting.new_result_directory(args.results_root, "compare")
    reporting.publish_comparison(directory, comparison)
    print(f"Comparison: {directory / 'comparison.md'}")
    print(f"Common analysis units: {comparison['matched_units']}")
    return 0


def report_command(args) -> int:
    run_dir = _resolve_run(args, args.run)
    run = reporting.read_run(run_dir)
    for name in ("report.md", "metrics.csv", "coverage.csv", "sessions.csv",
                 "charts/distance-errors.svg", "charts/environment-confusion.svg"):
        path = run_dir / name
        if not path.is_file():
            raise FileNotFoundError(f"Immutable report artifact missing: {path}")
    print(f"Run: {run['run_id']}")
    print(f"Engine commit: {run['engine_commit']}")
    print(f"Report: {run_dir / 'report.md'}")
    print(f"Attempted module units: {len(run['results'])}")
    if args.baseline_doc is not None:
        text = reporting.baseline_markdown(run)
        args.baseline_doc.parent.mkdir(parents=True, exist_ok=True)
        args.baseline_doc.write_text(text, encoding="utf-8")
        print(f"Baseline document: {args.baseline_doc}")
    return 0


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="aetron-benchmark",
                                     description=__doc__)
    parser.add_argument("--data-root", type=Path, default=_default_data_root(),
                        help="Existing ignored historical dataset root; never copied")
    parser.add_argument("--results-root", type=Path,
                        default=_default_data_root() / "system_benchmark/results")
    parser.add_argument("--checkout", type=Path, default=ROOT,
                        help="Checkout containing the registered Aetron Dart engine")
    sub = parser.add_subparsers(dest="command", required=True)
    listing = sub.add_parser("inventory", help="Show the nine approved verified historical groups")
    listing.add_argument("--json", action="store_true")
    listing.set_defaults(func=inventory_command)
    validation = sub.add_parser("validate", help="Validate data checksums, schemas and input contracts")
    validation.add_argument("--json", action="store_true")
    validation.set_defaults(func=validate_command)
    run = sub.add_parser("run", help="Replay the actual registered Aetron engine")
    run.add_argument("--engine", required=True,
                     help="Engine identifier (pre-thesis, full-thesis or registered revision)")
    run.add_argument("--module", choices=MODULES)
    run.add_argument("--dataset", choices=tuple(DATASET_MODULES))
    run.add_argument("--field", type=Path,
                     help="Future independently documented field-v1 JSON recording")
    run.add_argument("--limit", type=int, help="Diagnostic maximum recordings per selected dataset")
    run.set_defaults(func=run_command)
    compare = sub.add_parser("compare", help="Compare identical reference support")
    compare.add_argument("--baseline", required=True)
    compare.add_argument("--candidate", required=True)
    compare.set_defaults(func=compare_command)
    report = sub.add_parser("report", help="Inspect the immutable generated report")
    report.add_argument("--run", required=True)
    report.add_argument("--baseline-doc", type=Path,
                        help="Explicitly write a check-in-ready baseline Markdown receipt")
    report.set_defaults(func=report_command)
    args = parser.parse_args(argv)
    if getattr(args, "limit", None) is not None and args.limit < 1:
        parser.error("--limit must be a positive number")
    try:
        code = args.func(args)
    except (ValueError, FileNotFoundError, RuntimeError) as exc:
        parser.exit(2, f"aetron-benchmark: {exc}\n")
    raise SystemExit(code)
