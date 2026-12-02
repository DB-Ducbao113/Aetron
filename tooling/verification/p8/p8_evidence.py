#!/usr/bin/env python3
"""Build and report local P8 evidence without connecting to a device or server."""

import argparse
from datetime import datetime
from decimal import Decimal
import hashlib
import json
import math
import os
from pathlib import Path
import plistlib
import re
import subprocess
from zipfile import ZipFile

RUNTIME = "6579d87ca5a98b16307905926d09b44c44c75d19"
RECORDS = {
    "R01": ("Walking", (1, 2, 3, 4, 5, 6, 7, 10)),
    "R02": ("Running", (8, 11, 12)),
    "R03": ("Cycling", (9, 13, 14)),
}
ACTIONS = (
    "Stand still", "Stationary shake", "100 manually counted slow steps",
    "Known-length walk", "Change walking speed", "Walk, stop, resume",
    "Shake, then walk", "Known-length run", "Known-length cycle",
    "Outdoor, indoor, outdoor", "Natural weak GNSS", "Screen lock",
    "Offline and reconnect", "Continuous ride",
)
WORKFLOW = ("start", "manual_pause_resume", "stop", "summary", "history",
            "local_persistence", "authorized_cloud")
CLOCKS = {"operator_wall", "device_utc_wall", "host_utc_wall", "session_monotonic",
          "native_monotonic", "unknown"}
TIMES = ("elapsed_active_ms", "manual_paused_ms", "supported_moving_ms",
         "confirmed_stationary_ms", "unknown_active_ms")
SCALARS = ("distance_km", "duration_sec", "moving_time_sec", "steps",
           "avg_speed_kmh", "calories_kcal")
AVAILABILITY = {"available", "partial_estimate", "unavailable",
                "not_applicable", "legacy_unspecified"}
TOKEN = re.compile(r"[a-zA-Z0-9_.+-]{1,85}")
HEX256 = re.compile(r"[a-f0-9]{64}")
EXPECTED_DEFINES = {
    "FLOWFIT_DEBUG_LOCATION": False,
    "FLOWFIT_DEBUG_MOCK_PLAYBACK": False,
    "FLOWFIT_DEBUG_BYPASS_AUTH": False,
    "FLOWFIT_GPS_FILTER_ALGO": "ekf4State",
    "FLOWFIT_ENABLE_TRAJECTORY_PREPROCESSING": True,
    "FLOWFIT_ENABLE_GNSS_CORRECTION": True,
    "FLOWFIT_ENABLE_TRAJECTORY_RECONSTRUCTION": True,
    "FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD": "fritschCarlsonS2",
    "FLOWFIT_ENABLE_GPS_QUALITY_GATE": False,
    "FLOWFIT_TRAJECTORY_PREPROCESSING_SHADOW": False,
    "FLOWFIT_GNSS_CORRECTION_SHADOW": False,
    "FLOWFIT_TRAJECTORY_RECONSTRUCTION_SHADOW": False,
    "FLOWFIT_GPS_QUALITY_GATE_SHADOW": False,
}
LIVE_ONLY = ("cadence_spm", "pace_sec_per_km")



def read_json(path):
    if not path.is_file():
        return {}
    value = json.loads(path.read_text())
    if not isinstance(value, dict):
        raise ValueError(f"Expected JSON object in {path.name}")
    return value


def write_new(path, value):
    with path.open("x") as output:
        output.write(json.dumps(value, indent=2) + "\n")


def digest(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def named_entry(reason):
    return {"outcome": "NOT TESTED", "reason": reason, "evidence": [], "markers": [],
            "subchecks": {}}


def init(folder):
    folder.mkdir(mode=0o700)
    write_new(folder / "evidence.json", {
        "environment": "unobserved",
        "preflight": {
            key: None for key in ("installed_build", "artifact_to_install_receipt",
                                  "build_mode", "effective_defines", "iphone_model", "ios",
                                  "device_clock", "placement", "permissions",
                                  "native_first_use", "backend_alias", "worker_schema",
                                  "running_owner_decision")
        },
        "artifacts": {},
        "records": {
            record: {"workflow": {check: named_entry("No physical observation")
                                  for check in WORKFLOW},
                     "worker_readback_evidence": None,
                     "scenarios": {f"F{case:02}": named_entry("No physical observation")
                                   for case in cases}}
            for record, (_, cases) in RECORDS.items()
        },
    })


def run_git(source, *argv):
    return subprocess.check_output(("git", "-C", str(source), *argv), text=True).strip()


def fingerprint(folder, artifact, source):
    if artifact.is_dir() and artifact.suffix == ".app":
        info = plistlib.loads((artifact / "Info.plist").read_bytes())
        tree = hashlib.sha256()
        for path in sorted(artifact.rglob("*")):
            name = path.relative_to(artifact).as_posix()
            if path.is_symlink():
                row = [name, "link", os.readlink(path)]
            elif path.is_file():
                row = [name, "file", digest(path)]
            else:
                continue
            tree.update((json.dumps(row, ensure_ascii=True) + "\n").encode())
        artifact_hash = tree.hexdigest()
        digest_kind = "bundle_file_tree_sha256_v1"
        signature = subprocess.run(
            ["codesign", "--verify", "--deep", "--strict", str(artifact)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False,
        ).returncode == 0
    elif artifact.is_file() and artifact.suffix == ".ipa":
        with ZipFile(artifact) as archive:
            plist, = [name for name in archive.namelist()
                      if re.fullmatch(r"Payload/[^/]+\.app/Info.plist", name)]
            info = plistlib.loads(archive.read(plist))
        artifact_hash = digest(artifact)
        digest_kind = "ipa_bytes_sha256"
        signature = None
    else:
        raise ValueError("Expected a signed .app directory or .ipa file")
    result = {
        "source_commit": run_git(source, "rev-parse", "HEAD"),
        "source_tree": run_git(source, "rev-parse", "HEAD^{tree}"),
        "source_clean_at_fingerprint": not run_git(source, "status", "--porcelain"),
        "source_matches_runtime_outside_docs": not run_git(
            source, "diff", "--name-only", RUNTIME, "HEAD", "--", ".", ":(exclude)docs/"
        ),
        "artifact_sha256": artifact_hash,
        "artifact_digest_kind": digest_kind,
        "codesign_verified_on_host": signature,
        "bundle_id": info["CFBundleIdentifier"],
        "version": info["CFBundleShortVersionString"],
        "build": info["CFBundleVersion"],
    }
    write_new(folder / "build.json", result)
    return result


def numbers(row, names):
    values = {}
    for name in names:
        value = row.get(name)
        if type(value) is int and value >= 0:
            values[name] = value
        elif name not in (*TIMES, "duration_sec", "moving_time_sec", "steps"):
            values[name] = value if type(value) is float and math.isfinite(value) and value >= 0 else None
        else:
            values[name] = None
    return values


def machine_token(value):
    return value if isinstance(value, str) and TOKEN.fullmatch(value) else None


def obj(value):
    if isinstance(value, str):
        value = json.loads(value)
    return value if isinstance(value, dict) else {}


def metrics(row, metadata, *, coverage=None):
    coverage = obj(metadata.get("coverage") if coverage is None else coverage)
    availability = obj(coverage.get("metric_availability"))
    clock = obj(coverage.get("clock_basis"))
    tokens = coverage.get("moving_support_sources")
    sources = [machine_token(item) for item in tokens] if isinstance(tokens, list) else None
    values = {**numbers(row, SCALARS), **numbers(coverage, TIMES)}
    if all(values[key] is not None for key in TIMES):
        active_delta = values[TIMES[0]] - sum(values[key] for key in TIMES[2:])
    else:
        active_delta = None
    return {**values, **numbers(metadata, ("gps_live_distance_m", "step_distance_m")),
            "coverage_evidence": ("absent" if not coverage else "provided"),
            "stationary_evidence_basis": machine_token(coverage.get("stationary_evidence_basis")),
            "active_partition_delta_ms": active_delta,
            "coverage_version": numbers(coverage, ("coverage_version",))["coverage_version"],
            "moving_sources": sources,
            "coverage_completeness": machine_token(coverage.get("coverage_completeness")),
            "moving_availability": machine_token(coverage.get("moving_availability")),
            "distance_time_alignment": machine_token(coverage.get("distance_time_alignment")),
            "elapsed_clock": machine_token(clock.get("elapsed_clock")),
            "wall_clock_reversal_observed": (clock.get("wall_clock_reversal_observed")
                                             if type(clock.get("wall_clock_reversal_observed")) is bool
                                             else None),
            "capture_clock_mapping": machine_token(clock.get("capture_clock_mapping")),
            "metric_availability": {name: availability[name] if availability.get(name) in AVAILABILITY else None
                                    for name in ("distance", "avg_speed", "avg_pace", "moving_speed",
                                                 "moving_pace", "cadence", "calories", "max_speed")},
            "energy_basis": machine_token(coverage.get("energy_basis")),
            "weight_provenance": machine_token(coverage.get("weight_provenance")),
            "met_code_used": machine_token(coverage.get("met_code_used")),
            "met_value_used": numbers(coverage, ("met_value_used",))["met_value_used"]}


def compare(folder, record, approved_worker=False):
    live = read_json(folder / f"{record}-live.json")
    local = read_json(folder / f"{record}-local.json")
    remote = read_json(folder / f"{record}-remote.json")
    audit_counts = read_json(folder / f"{record}-custody.json")
    local_meta = obj(local.get("route_match_metrics_json"))
    remote_meta = obj(remote.get("route_match_metrics_json"))
    claim = obj(remote.get("client_research_result_json"))
    audit = obj(claim.get("audit"))
    selection = obj(remote_meta.get("client_scientific_reconciliation"))
    metric_rows = {
        "owner_recorded_live_or_summary": {
            **metrics(live, live), **numbers(live, LIVE_ONLY),
        } if live else None,
        "local_isar_snapshot": metrics(local, local_meta) if local.get("row_found") is True else None,
        "remote_archived_client_claim": metrics(claim, audit, coverage=claim.get("coverage"))
        if claim else None,
        "remote_row": metrics(remote, remote_meta) if remote else None,
    }
    remote_status = machine_token(remote.get("processing_status"))
    version = numbers(remote, ("metrics_version",))["metrics_version"]
    worker_established = (approved_worker and remote_status == "client_finalized"
                          and version == 2)
    comparisons = (
        ("local_minus_live", "local_isar_snapshot", "owner_recorded_live_or_summary"),
        ("archive_minus_local", "remote_archived_client_claim", "local_isar_snapshot"),
        ("remote_minus_archive", "remote_row", "remote_archived_client_claim"),
    )
    result = {
        "record": record,
        "stages": metric_rows,
        "local_custody": {
            **numbers(local, ("raw_gps_rows", "raw_step_rows", "unsynced_gps_rows", "unsynced_step_rows")),
            "gps_sources": source_counts(local.get("gps_source_counts")),
            "step_sources": source_counts(local.get("step_source_counts")),
            "synced": local.get("synced") if type(local.get("synced")) is bool else None,
            "checkpoint": local.get("checkpoint") if type(local.get("checkpoint")) is bool else None,
            "snapshot_sha256": (local.get("snapshot_sha256") if
                                HEX256.fullmatch(str(local.get("snapshot_sha256"))) else None),
        },
        "local_snapshot_server_status": machine_token(
            local_meta.get("scientific_server_processing_status")
        ),
        "local_declared_build": {
            key: machine_token(local_meta.get(key))
            for key in ("source_revision", "source_fingerprint")
        },
        "archive_declared_build": {
            key: machine_token(audit.get(key))
            for key in ("source_revision", "source_fingerprint")
        },
        "remote_custody_observations": numbers(audit_counts, (
            "raw_gps_rows", "raw_step_rows", "local_only_gps_keys", "remote_only_gps_keys",
            "local_only_step_keys", "remote_only_step_keys",
        )),
        "remote_row_status": remote_status,
        "remote_metrics_version": version,
        "canonical_worker_readback_supported": worker_established,
        "reported_worker_selection": {
            "reason": machine_token(selection.get("reason")),
            "policy": machine_token(selection.get("client_distance_policy")),
            "selected": selection.get("selected") if type(selection.get("selected")) is bool else None,
            "exact_replay": selection.get("exact_replay") if type(selection.get("exact_replay")) is bool else None,
        },
        "deltas": {
            label: (
                {("distance_m" if name == "distance_km" else name): scalar_delta(
                    metric_rows[right][name], metric_rows[left][name], name)
                 for name in (*SCALARS, *TIMES)}
                if metric_rows[right] is not None and metric_rows[left] is not None else None
            )
            for label, right, left in comparisons
        },
    }
    return result


def scalar_delta(candidate, baseline, name):
    if candidate is None or baseline is None:
        return None
    delta = Decimal(str(candidate)) - Decimal(str(baseline))
    if name == "distance_km":
        return str(delta * 1000)  # Report the difference in metres, not km.
    return str(delta)


def source_counts(value):
    return {key: count for key, count in obj(value).items()
            if machine_token(key) and type(count) is int and count >= 0}


def artifact_hashes(folder, references):
    hashes = {}
    for alias, relative in references.items():
        if not machine_token(alias) or not isinstance(relative, str):
            raise ValueError("Use simple evidence aliases and private relative paths")
        candidate = (folder / relative).resolve()
        if not candidate.is_relative_to(folder.resolve()) or not candidate.is_file():
            raise ValueError(f"Artifact {alias} must be a file inside the private folder")
        hashes[alias] = digest(candidate)
    return hashes


def entry(row, physical, artifacts):
    outcome = row.get("outcome", "NOT TESTED")
    if outcome not in {"PASS", "FAIL", "NOT TESTED"}:
        raise ValueError("Unknown outcome")
    refs = row.get("evidence", [])
    if not isinstance(refs, list) or any(ref not in artifacts for ref in refs):
        raise ValueError("Outcome references unregistered evidence")
    if outcome != "NOT TESTED" and (not physical or not refs or not row.get("reason")):
        raise ValueError("PASS/FAIL requires identified physical preflight, evidence and a reason")
    markers = []
    for marker in row.get("markers", []):
        stamp, kind, clock = marker["time"], marker["kind"], marker["clock"]
        if clock not in CLOCKS or kind not in {"action", "capture", "receipt", "publication", "decision"}:
            raise ValueError("Unknown marker kind or clock")
        if clock.endswith("_wall"):
            if not isinstance(stamp, str) or datetime.fromisoformat(stamp.replace("Z", "+00:00")).tzinfo is None:
                raise ValueError("Wall timestamps need an explicit zone")
        elif clock.endswith("_monotonic") and not (type(stamp) is int and stamp >= 0):
            raise ValueError("Monotonic timestamps use nonnegative integer ms")
        elif clock == "unknown" and stamp is not None:
            raise ValueError("Unknown clocks retain a null timestamp")
        epoch = marker.get("epoch")
        if epoch is not None and not machine_token(epoch):
            raise ValueError("Use a pseudonymous clock epoch label")
        markers.append({"kind": kind, "clock": clock, "time": stamp, "epoch": epoch})
    return {"outcome": outcome, "reason": row.get("reason") or "No physical observation",
            "evidence": refs, "markers": markers,
            "subchecks": {name: entry(check, physical, artifacts)
                          for name, check in row.get("subchecks", {}).items()}}


def report(folder):
    request = read_json(folder / "evidence.json")
    if not request:
        raise ValueError("Run init first")
    preflight = request["preflight"]
    build = read_json(folder / "build.json")
    artifacts = artifact_hashes(folder, request["artifacts"])
    install_ref = preflight["artifact_to_install_receipt"]
    declared_environment = request["environment"]
    if declared_environment not in {"unobserved", "host_synthetic", "physical_iphone"}:
        raise ValueError("Unknown evidence environment")
    defines = obj(preflight["effective_defines"])
    observed_revision = defines.get("GIT_COMMIT_SHA")
    observed_fingerprint = defines.get("FLOWFIT_SOURCE_FINGERPRINT")
    observed_flags_match = all(
        type(defines.get(key)) is type(expected) and defines[key] == expected
        for key, expected in EXPECTED_DEFINES.items()
    )
    source_commit = build.get("source_commit", "")
    declared_revision_matches = (
        isinstance(observed_revision, str) and len(observed_revision) >= 7
        and source_commit.startswith(observed_revision) and machine_token(observed_fingerprint)
    )
    physical = (declared_environment == "physical_iphone" and bool(build)
                and build.get("source_clean_at_fingerprint") is True
                and build.get("source_matches_runtime_outside_docs") is True
                and build.get("codesign_verified_on_host") is not False
                and install_ref in artifacts
                and observed_flags_match and declared_revision_matches
                and preflight["build_mode"] in {"profile", "release"}
                and all(preflight[key] for key in (
                    "installed_build", "iphone_model", "ios", "permissions",
                    "placement", "device_clock"))
                and build.get("build") == preflight["installed_build"])
    print("# P8 iPhone functional evidence\n")
    print(f"Evidence environment: {declared_environment}. "
          f"Physical evidence prerequisites declared: {bool(physical)}.\n")
    print("Outcome judgments are operator-supplied, with explicit evidence and remaining limits.\n")
    for label, reference in (("Build fingerprint", build), ("Preflight", preflight),
                             ("Evidence alias SHA-256", artifacts)):
        print(f"## {label}\n\n```json\n{json.dumps(reference, indent=2)}\n```\n")
    for record, (mode, cases) in RECORDS.items():
        source = request["records"][record]
        print(f"## {record} {mode}\n")
        for case in cases:
            key = f"F{case:02}"
            check = entry(source["scenarios"][key], physical, artifacts)
            print(f"- {key} {ACTIONS[case - 1]} — **{check['outcome']}**. {check['reason']}")
            if check["evidence"] or check["markers"] or check["subchecks"]:
                print("\n```json\n" + json.dumps(check, indent=2) + "\n```\n")
        workflow = {key: entry(source["workflow"][key], physical, artifacts) for key in WORKFLOW}
        worker = bool(physical and source["worker_readback_evidence"] in artifacts
                      and preflight["backend_alias"] and preflight["worker_schema"])
        print("\n```json\n" + json.dumps(
            {"workflow": workflow, "scalar_comparison": compare(folder, record, worker)},
            indent=2,
        ) + "\n```\n")
    print("A named observed clock domain is required before computing any timing difference. "
          "A scalar match is not full raw custody. Unknown support, gross estimated kcal, and "
          "physical ground truth retain distinct interpretations.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    for command in ("init", "fingerprint", "compare", "report"):
        sub = commands.add_parser(command)
        sub.add_argument("private_dir", type=Path)
        if command == "fingerprint":
            sub.add_argument("artifact", type=Path)
            sub.add_argument("--source-dir", type=Path, default=Path("."))
        elif command == "compare":
            sub.add_argument("record", choices=RECORDS)
    args = parser.parse_args()
    try:
        os.umask(0o077)
        if args.command == "init":
            init(args.private_dir)
        elif args.command == "fingerprint":
            print(json.dumps(fingerprint(args.private_dir, args.artifact, args.source_dir), indent=2))
        elif args.command == "compare":
            print(json.dumps(compare(args.private_dir, args.record), indent=2))
        else:
            report(args.private_dir)
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        parser.exit(2, f"{error}\n")


if __name__ == "__main__":
    main()
