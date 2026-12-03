"""Read-only verification of registered partitions, runtime receipts and scores."""

import argparse
from collections import Counter, defaultdict
import csv
import gzip
from hashlib import sha256
import io
import itertools
import json
from pathlib import Path
import subprocess

from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, ROOT, digest, load
from exhaustive_run import registry, source_hash
from exhaustive_score import (
    AXIS_WITNESSES, cell_result, compress_scores, cycling_support, expected_witnesses, scorer_hash,
)

CHECKPOINT = "bad5157c3bb9e7f455a5177a80281a7f7b1b7747"
REQUESTED_RANGES = {
    "walking": ((0, 23039), (23040, 46079), (46080, 69119)),
    "running": ((0, 17279), (17280, 34559)),
    "cycling": ((0, 1439),),
}
ACTIVATION_COUNTERS = {
    "cadence": ("source_cadence_", "count_window_called"),
    "length": ("step_length_",),
    "reconstruction": ("reconstruction_",),
    "iod": ("iod_model:",),
    "lane": ("arbitration_",),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def committed(checkpoint, name):
    return subprocess.check_output(
        ["git", "show", f"{checkpoint}:docs/research/{name}"], cwd=ROOT,
    )


def approved_partitions(mode, registered):
    """Independently reconstruct the inclusive user-assigned ID ranges."""
    offered = set()
    partitions = []
    for start, end in REQUESTED_RANGES[mode]:
        ids = {f"ex-{mode[0]}-{i:05d}" for i in range(start, end + 1)}
        require(offered.isdisjoint(ids), f"{mode}: overlapping partition")
        partitions.append((start, end, ids))
        offered.update(ids)
    require(offered == registered.keys(), f"{mode}: registry differs from partition coverage")
    return partitions


def validate_witnesses(cell, calls):
    for axis in ("estimator", "correction", "preprocess", "quality"):
        options = AXIS_WITNESSES[axis]
        other = set(options.values()) - {options.get(cell[axis])}
        require(not any(calls.get(item) for item in other), f"{cell['id']}: conflicting {axis} witness")
    if cell["reconstruction"] == "disabled":
        require(not calls.get("reconstruction_called"), f"{cell['id']}: disabled reconstruction called")
    return sorted(name for name in expected_witnesses(cell) if not calls.get(name))


def count_activation(activation, cell, calls, sources, route_status):
    for axis, prefixes in ACTIVATION_COUNTERS.items():
        if axis not in cell:
            continue
        level = activation[axis].setdefault(cell[axis], {
            "verified_configurations": 0, "configurations_without_counter": 0, "witnessed_cells": Counter(),
        })
        observed = [key for key, count in calls.items() if count and key.startswith(prefixes)]
        level["verified_configurations"] += 1
        level["configurations_without_counter"] += not observed
        level["witnessed_cells"].update(observed)
        if axis == "lane":
            level.setdefault("workouts_by_record_source", Counter()).update(sources)
        if axis == "reconstruction":
            level.setdefault("workouts_by_saved_route_status", Counter()).update(route_status)


def verify_score(path, expected, scoring_sha, compact):
    scored = load(path)
    require(scored.get("scorer_sha256") == scoring_sha, f"{path.name}: scorer differs from freeze")
    require(scored.pop("session_scores_sha256") == digest(path.with_suffix(".jsonl.gz")),
            f"{path.name}: compact score checksum mismatch")
    scored.pop("scorer_sha256")
    require(scored == expected, f"{path.name}: independently reproduced aggregate differs")
    with gzip.open(path.with_suffix(".jsonl.gz"), "rt") as archive:
        for saved, rebuilt in itertools.zip_longest(archive, compact):
            # JSON normalization makes numeric reference epoch keys comparable.
            require(saved is not None and rebuilt is not None and
                    json.loads(saved) == json.loads(json.dumps(rebuilt)),
                    f"{path.name}: independently reproduced session score differs")


def audit_mode(root, mode, registered, reference, speeds, freeze, published):
    receipt_paths = sorted((root / "receipts" / mode).glob("*.json"))
    present_witnesses, missing_witnesses = Counter(), Counter()
    activation = defaultdict(dict)
    completed, verified_score_ids = {}, set()
    ranges = REQUESTED_RANGES[mode]
    partition_crossing_batches = []
    instrumented_sources = None
    sessions = 0
    for receipt_path in receipt_paths:
        receipt = load(receipt_path)
        receipt_sha = digest(receipt_path)
        batch = receipt["batch"]
        ids = [cell["id"] for cell in batch]
        by_id = {cell["id"]: cell for cell in batch}
        require(ids and len(ids) == len(by_id) and not completed.keys() & by_id.keys(),
                f"{receipt_path.name}: duplicate or empty configuration batch")
        require(all(registered.get(uid) == cell for uid, cell in by_id.items()),
                f"{receipt_path.name}: configuration differs from frozen registry")
        indices = [int(uid.rsplit("-", 1)[1]) for uid in ids]
        if not any(start <= min(indices) and max(indices) <= end for start, end in ranges):
            partition_crossing_batches.append({"receipt": receipt_path.name, "sha256": receipt_sha, "ids": ids})
        require(receipt["runtime_sha"] == EXPERIMENT_RUNTIME and
                receipt["input_sha256"] == freeze["input_sha256"] and
                receipt["adapter_sha256"] == freeze["adapter_sha256"] and
                receipt["debug_location"] is False and receipt["debug_mock_playback"] is False,
                f"{receipt_path.name}: runtime, input, or build flags differ from freeze")
        observed_sources = receipt["instrumented_sources"]
        require(bool(observed_sources) and
                all(len(checksum) == 64 for checksum in observed_sources.values()),
                f"{receipt_path.name}: missing instrumented source identity")
        if instrumented_sources is None:
            instrumented_sources = observed_sources
        require(instrumented_sources == observed_sources,
                f"{receipt_path.name}: instrumented runtime differs within mode")
        archive = receipt_path.with_suffix(".jsonl.gz")
        require(digest(archive) == receipt["compressed_output_sha256"] and
                archive.stat().st_size == receipt["compressed_bytes"],
                f"{receipt_path.name}: compressed result bytes differ")
        raw_digest, seen, uncompressed, longest = sha256(), [], 0, 0
        with gzip.open(archive, "rb") as stream:
            def rows():
                nonlocal uncompressed, longest
                for line in stream:
                    raw_digest.update(line)
                    uncompressed += len(line)
                    longest = max(longest, len(line))
                    yield json.loads(line)

            for uid, group in itertools.groupby(rows(), key=lambda row: row["configuration_id"]):
                require(uid in by_id and uid not in completed,
                        f"{receipt_path.name}: duplicate or unregistered replay {uid}")
                seen.append(uid)
                calls, observed_sessions, compact = Counter(), set(), []
                sources, route_status = Counter(), Counter()
                score_path = root / "scores" / f"{uid}.json"
                check_score = score_path.is_file()
                for row in group:
                    session = row["id"]
                    require(session in reference and session not in observed_sessions,
                            f"{uid}: unknown or duplicate workout")
                    observed_sessions.add(session)
                    counts = row.get("factorial_calls", {})
                    require(all(type(value) is int and value >= 0 for value in counts.values()),
                            f"{uid}: invalid activation counter")
                    calls.update(counts)
                    sources.update(sorted(set(row.get("sources", ()))))
                    if row.get("saved_route_status") is not None:
                        route_status[row["saved_route_status"]] += 1
                    if check_score:
                        compact.append(compress_scores(row, reference[session], by_id[uid], speeds.get(session, {})))
                require(observed_sessions == reference.keys(), f"{uid}: primary workout coverage differs")
                missing = validate_witnesses(by_id[uid], calls)
                missing_witnesses.update(missing)
                present_witnesses.update(expected_witnesses(by_id[uid]) - set(missing))
                count_activation(activation, by_id[uid], calls, sources, route_status)
                if check_score:
                    rebuilt = cell_result(by_id[uid], compact, receipt_sha)
                    verify_score(score_path, rebuilt, freeze["scorer_sha256"], compact)
                    if uid in published:
                        require(rebuilt == published[uid], f"{uid}: verified checkpoint scores changed")
                    verified_score_ids.add(uid)
                completed[uid] = receipt_sha
                sessions += len(observed_sessions)
        require(seen == ids and raw_digest.hexdigest() == receipt["host_result_sha256"] and
                uncompressed == receipt["bytes_uncompressed"] and longest == receipt["sample_bytes"],
                f"{receipt_path.name}: batch order or uncompressed result checksum mismatch")
    failures = set()
    for path in sorted((root / "failures" / mode).glob("*.json")):
        failed = load(path)
        uid = failed["configuration_id"]
        require(uid in registered and uid == path.stem and failed["status"] == "FAILED_EXECUTION" and
                failed["adapter_sha256"] == freeze["adapter_sha256"] and
                failed["input_sha256"] == freeze["input_sha256"],
                f"{path.name}: invalid terminal failure receipt")
        failures.add(uid)
    return (completed, verified_score_ids, sessions, failures, present_witnesses, missing_witnesses,
            len(receipt_paths), partition_crossing_batches, activation)


def audit(root, rtk_source, checkpoint=CHECKPOINT):
    plan = json.loads(committed(checkpoint, "exhaustive_execution_plan.json"))
    progress = json.loads(committed(checkpoint, "EXHAUSTIVE_CONFIGURATION_PROGRESS.json"))
    input_manifest = root / "input_manifest.json"
    matrix = root / "matrix" / "index.json"
    require(plan["experimental_runtime"] == EXPERIMENT_RUNTIME, "Runtime differs from pinned plan")
    require(digest(input_manifest) == plan["input_manifest_sha256"], "Input manifest digest differs")
    require(digest(matrix) == plan["matrix_index_sha256"], "Matrix index digest differs")
    require(source_hash() == progress["adapter_sha256"], "Local adapter differs from published protocol")
    require(scorer_hash() == progress["scorer_sha256"], "Local scorer differs from published protocol")
    published = json.loads(committed(checkpoint, "exhaustive_configuration_benchmarks.json"))["configurations"]
    published = {row["cell"]["id"]: {k: v for k, v in row.items() if k not in
                                    ("scorer_sha256", "session_scores_sha256")} for row in published}
    all_ranked = set()
    with io.StringIO(committed(checkpoint, "COMPLETE_CONFIGURATION_RANKING.csv").decode()) as stream:
        for row in csv.DictReader(stream):
            uid = row["configuration_id"]
            require(uid not in all_ranked and row["development_rank"] == "—",
                    f"{uid}: checkpoint ranking is duplicated or premature")
            all_ranked.add(uid)
    settings = load(input_manifest)
    modes = {}
    all_verified = set()
    all_registered = set()
    all_completed = set()
    for mode, (dataset, expected) in PRIMARY.items():
        sources = settings[mode]
        ref_path = root / f"{mode}-reference.json"
        require(digest(root / f"{mode}.jsonl") == sources["input_sha256"] and
                digest(ref_path) == sources["reference_sha256"],
                f"{mode}: primary sensor or reference bytes differ")
        reference = load(ref_path)
        require(Counter(row["dataset"] for row in reference.values()) == {dataset: expected} and
                sha256("\n".join(reference).encode()).hexdigest() == sources["ids_sha256"],
                f"{mode}: frozen primary workout membership differs")
        registered = {}
        for position, cell in enumerate(registry(root, mode)):
            uid = cell["id"]
            require(cell["mode"] == mode and uid == f"ex-{mode[0]}-{position:05d}",
                    f"{mode}: noncanonical registered position {position}")
            registered[uid] = cell
        partitions = approved_partitions(mode, registered)
        speeds = cycling_support(rtk_source, reference) if mode == "cycling" else {}
        completed, scored, sessions, failures, witnessed, missing, receipts, crossing, activation = audit_mode(
            root, mode, registered, reference, speeds, {**sources, **{key: progress[key] for key in
            ("adapter_sha256", "scorer_sha256")}}, published,
        )
        all_verified.update(scored)
        all_registered.update(registered)
        all_completed.update(completed)
        modes[mode] = {
            "verified_batches": receipts, "verified_configurations": len(completed),
            "verified_workouts": sessions, "rescored_configurations": len(scored),
            "unscored_verified_configurations": len(completed) - len(scored),
            "terminal_execution_failures": len(failures - completed.keys()),
            "witnessed_cells": dict(sorted(witnessed.items())),
            "unobserved_witness_cells": dict(sorted(missing.items())),
            "activation_by_selected_level": activation,
            "partition_crossing_batches": crossing,
            "partitions": [
                {"range": f"{start:05d}-{end:05d}", "registered": len(ids),
                 "verified": len(ids & completed.keys()), "remaining": len(ids - completed.keys())}
                for start, end, ids in partitions
            ],
        }
    require(all_ranked == all_registered and len(all_registered) == 105120,
            "Published ranking and full canonical registry differ")
    require(published.keys() <= all_verified, "Some published configurations lack verified scores")
    historical_recoveries = []
    for path in sorted((root / "scratch").glob("*/post-flutter.log")):
        if "Too many open files" in path.read_text(errors="replace"):
            old_batch = {cell["id"] for cell in load(path.with_name("schedule.json"))}
            historical_recoveries.append({"configurations": sorted(old_batch),
                                          "all_recovered": old_batch <= all_completed})
    return {"checkpoint": checkpoint, "runtime": EXPERIMENT_RUNTIME, "registered": len(all_registered),
            "verified_configurations": sum(v["verified_configurations"] for v in modes.values()),
            "verified_workouts": sum(v["verified_workouts"] for v in modes.values()),
            "rescored_configurations": len(all_verified), "historical_recoveries": historical_recoveries,
            "modes": modes}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    parser.add_argument("--rtk-source", type=Path, required=True)
    parser.add_argument("--checkpoint", default=CHECKPOINT)
    args = parser.parse_args()
    print(json.dumps(audit(args.primary, args.rtk_source, args.checkpoint), indent=2))
