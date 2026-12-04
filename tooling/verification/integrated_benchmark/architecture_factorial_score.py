"""Verify full-cohort receipts and score the frozen joint design."""

import argparse
from functools import lru_cache
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from architecture_factorial import MANIFEST, PROTOCOL, registered
from exhaustive_effects import effects
from exhaustive_primary import digest, load
from exhaustive_reuse import ReuseStore
from exhaustive_reuse_snapshot import project
from exhaustive_run import claim, registry, source_hash
from exhaustive_score import COVERAGE, atomic_json, compare, cycling_support, matched_accuracy, pareto, read_compact, verify_batch

IOD_MODELS = {
    "live_hmm": {"aetron-deepiod-c-mobile-live-v1.0", "aetron-deepiod-gps-table4-adapted-v1.0",
                 "aetron-ios-magio-hmm-v1.0"},
    "magio": {"magio-gnb-hmm-ciod-v1.0"},
    "ios_hmm": {"aetron-ios-magio-hmm-v1.0"},
}


def verified_scores(root, mode, scope, work, physical, rtk_source):
    historical = {cell["id"]: cell for cell in registry(root, mode)}
    selected = set(scope["configurations"])
    if not selected <= historical.keys():
        raise ValueError(f"Unregistered factorial configuration: {mode}")
    manifest = load(root / "input_manifest.json")[mode]
    reference = root / f"{mode}-reference.json"
    if (digest(reference) != manifest["reference_sha256"] or
            digest(root / f"{mode}.jsonl") != manifest["input_sha256"]):
        raise ValueError(f"Primary data does not match the freeze: {mode}")
    refs = load(reference)
    if (len(refs) != scope["sessions_per_configuration"] or
            sha256("\n".join(refs).encode()).hexdigest() != manifest["ids_sha256"]):
        raise ValueError(f"Primary workout roster differs: {mode}")
    speeds = cycling_support(rtk_source, refs) if mode == "cycling" else {}

    paths = sorted((root / "receipts" / mode).glob("*.json"))
    aliases = {}
    if mode == "walking" and any((root / "reuse" / mode).glob("*.json")):
        store = ReuseStore(root, mode, historical, input_verified=True)
        aliases = store.validated(selected)
        paths = sorted(store.batches)
    needed = selected | {alias["donor_configuration_id"] for alias in aliases.values()}
    seen = set()
    for path in paths:
        receipt = load(path)
        ids = {cell["id"] for cell in receipt["batch"]}
        if len(ids) != len(receipt["batch"]) or ids & seen:
            raise ValueError(f"Duplicate physical result in {path}")
        seen.update(ids)
        if not ids & needed:
            continue
        if receipt["debug_location"] is not False or receipt["debug_mock_playback"] is not False:
            raise ValueError(f"Debug replay flags differ from the frozen execution in {path}")
        verify_batch(root, mode, path, refs, speeds, historical, physical)
        for uid in ids & needed:
            for suffix in (".json", ".jsonl.gz"):
                name = uid + suffix
                (work / name).symlink_to((physical / name).resolve())
    if aliases:
        project(store, refs, aliases, work)

    failures = set()
    for uid in selected - seen - aliases.keys():
        path = root / "failures" / mode / f"{uid}.json"
        if path.exists():
            failure = load(path)
            if (failure["configuration_id"] != uid or failure["status"] != "FAILED_EXECUTION" or
                    failure["input_sha256"] != manifest["input_sha256"] or
                    failure["adapter_sha256"] != source_hash()):
                raise ValueError(f"Unverified execution failure: {path}")
            failures.add(uid)
    results = {uid: load(work / f"{uid}.json") for uid in sorted(selected & (seen | aliases.keys()))}
    if any(row["cell"] != historical[uid] or row["sessions"] != len(refs) for uid, row in results.items()):
        raise ValueError(f"Score has different cell identity or primary support: {mode}")
    return results, failures


def dependency_signals(mode, results, rows):
    findings = {}
    for uid, result in results.items():
        cell, calls = result["cell"], result["witnesses"]
        active = []
        if mode == "walking":
            if calls.get("step_length_renaudin_available") or calls.get("step_length_renaudin"):
                active.append("height_dependent_step_length")
            if cell["detector"] != "oak" and calls.get("source_cadence_available"):
                active.append("non_oak_source_cadence")
        if mode == "running" and (calls.get("arbitration_supported_step") or any(
                (row["steps"] or 0) > 0 for row in rows(uid).values())):
            active.append("positive_metric_steps")
        if cell["preprocess"] == "legacy" and calls.get("adaptive_gate_applied"):
            active.append("adaptive_quality_under_legacy_admission")
        if active:
            findings[uid] = active
    return findings


def analyze_mode(mode, scope, results, failures, rows):
    control = results.get(scope["control"])
    usable_control = control and control["status"] in {"COMPLETE", "PARTIALLY_IDENTIFIABLE"}
    eligible = {}
    missing_paths = {}
    for uid, result in results.items():
        absent = result["unobserved_witnesses"][:]
        models = IOD_MODELS[result["cell"]["iod"]]
        if not any(result["witnesses"].get(f"iod_model:{model}") for model in models):
            absent.append("configured_iod_prediction")
        if absent:
            missing_paths[uid] = absent
    if usable_control:
        eligible = {uid: value for uid, result in results.items() if uid not in missing_paths
                    and (value := compare(mode, result, control)) is not None}
    pending = sorted(set(scope["configurations"]) - results.keys() - failures)
    replay_errors = sorted(failures | {uid for uid, result in results.items()
                                      if result["status"] == "FAILED_EXECUTION"})
    dependency = dependency_signals(mode, results, rows)
    expansions, interactions = [], []
    for number, test in enumerate(scope["interactions"]):
        ids = test["cells"]
        missing = [uid for uid in ids if uid not in results or uid in replay_errors]
        outcome = None if missing else effects([rows(uid) for uid in ids])
        interactions.append({"index": number, "pending_cells": missing, "effects": outcome})
        if outcome is None or mode != "walking" or "state" not in test["factors"]:
            continue
        a, b, c, d = (int(uid in eligible) for uid in ids)
        shift = []
        if usable_control and d - b - c + a:
            shift.append("non_additive_guard_eligibility")
        for cohort in results[ids[0]]["metrics"]:
            for name in COVERAGE[mode]:
                values = [results[uid]["metrics"].get(cohort, {}).get(name) for uid in ids]
                if all(value is not None for value in values):
                    a, b, c, d = values
                    if abs(d - b - c + a) > 1e-12:
                        shift.append(f"{cohort}_{name}_interaction")
        for cohort, metrics in outcome.items():
            distance = metrics.get("distance_absolute", {}).get("interaction", {})
            bounds = distance.get("bootstrap_95")
            if bounds and (bounds[0] > 1 or bounds[1] < -1):
                shift.append(cohort + "_absolute_distance_interaction")
        if shift:
            expansions.append({"interaction": number, "cells": ids, "signals": shift})

    blockers = []
    if pending:
        blockers.append("pending_registered_replays")
    if replay_errors:
        blockers.append("failed_execution")
    if not usable_control or scope["control"] not in eligible:
        blockers.append("control_requires_valid_reference_support_and_witnesses")
    if mode != "cycling" and (dependency or expansions):
        blockers.append("factorial_expansion_required")
    ranking = []
    if not blockers:
        frontier = pareto(value[0] for value in eligible.values())
        ranking = [{"configuration_id": uid, "losses": eligible[uid][0], "order": eligible[uid][1],
                    "pareto": eligible[uid][0] in frontier}
                   for uid in sorted(eligible, key=lambda uid: eligible[uid][1])]
    physical = sum("exact_reuse" not in row for row in results.values())
    return {"registered": len(scope["configurations"]), "control": scope["control"],
            "sessions_per_configuration": scope["sessions_per_configuration"],
            "physical_results": physical, "exact_reused_results": len(results) - physical,
            "physical_workout_replays": physical * scope["sessions_per_configuration"],
            "exact_reused_workout_results": (len(results) - physical) * scope["sessions_per_configuration"],
            "pending_cells": pending, "execution_failures": replay_errors,
            "guard_eligible": len(eligible), "missing_paths": missing_paths,
            "blockers": blockers, "ranking": ranking,
            "dependency_signals": dependency, "expansion_signals": expansions,
            "interactions": interactions,
            "development_selection": results[ranking[0]["configuration_id"]]["cell"] if ranking else None}


def score(root, physical, output, rtk_source):
    scopes = registered(root)
    physical.mkdir(parents=True, exist_ok=True)
    output.mkdir(parents=True, exist_ok=True)
    reports = {}
    with (claim(physical / ".architecture-factorial-score.lock") as acquired,
          TemporaryDirectory(prefix="aetron-factorial-scores-", dir=output) as stage):
        if not acquired:
            raise ValueError("Another factorial scorer owns the physical score cache")
        work = Path(stage)

        @lru_cache(maxsize=16)
        def rows(uid):
            return read_compact(work / f"{uid}.jsonl.gz")

        for mode, scope in scopes.items():
            results, failures = verified_scores(root, mode, scope, work, physical, rtk_source)
            reports[mode] = analyze_mode(mode, scope, results, failures, rows)
            if mode == "cycling" and scope["control"] in results:
                baseline = rows(scope["control"])
                reports[mode]["matched_support"] = {uid: matched_accuracy(rows(uid), baseline) for uid in results}
            atomic_json(output / f"{mode}-cell-scores.json", results)
        rows.cache_clear()
        report = {"protocol": PROTOCOL, "registration_sha256": digest(MANIFEST), "modes": reports}
        atomic_json(output / "factorial-results.json", report)
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("physical_scores", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rtk-source", type=Path, required=True)
    args = parser.parse_args()
    report = score(args.root, args.physical_scores, args.output, args.rtk_source)
    for activity, result in report["modes"].items():
        print(activity, result["physical_results"], result["exact_reused_results"], len(result["pending_cells"]),
              result["blockers"], flush=True)
