"""Publish physical and exact-reused scores without changing the frozen scorer."""

import argparse
from collections import defaultdict
import csv
import gzip
import json
from pathlib import Path
from tempfile import TemporaryDirectory

from exhaustive_effects import run as effects
from exhaustive_primary import PRIMARY, RESEARCH, digest, load
from exhaustive_publish import publish
from exhaustive_reuse import RULES, ReuseStore
from exhaustive_run import registry
from exhaustive_score import (
    atomic_json, cell_result, compress_scores, cycling_support, progress, scorer_hash, verify_batch,
)


def project(store, references, approved, stage):
    by_batch = defaultdict(list)
    for target, value in approved.items():
        by_batch[store.physical[value["donor_configuration_id"]]].append(target)
    for batch, targets in by_batch.items():
        wanted = {approved[uid]["donor_configuration_id"] for uid in targets}
        physical = store.inspect_batch(batch, wanted)
        for uid in targets:
            value = approved[uid]
            donor = value["donor_configuration_id"]
            if not (stage / f"{donor}.json").exists():
                raise ValueError(f"Exact donor is outside this snapshot: {donor}")
            cell = store.registry[uid]
            if not store.healthy(donor):
                raise ValueError(f"Exact reuse donor lost eligibility: {donor}")
            rows = []
            for row in physical[donor]:
                projected = {**row, "configuration_id": uid}
                projected.pop("host_record_save_us", None)
                rows.append(compress_scores(projected, references[row["id"]], cell, {}))
            scores = stage / f"{uid}.jsonl.gz"
            with scores.open("wb") as encoded:
                with gzip.GzipFile(filename="", mode="wb", compresslevel=3, fileobj=encoded, mtime=0) as stream:
                    for row in rows:
                        stream.write((json.dumps(row, allow_nan=False, separators=(",", ":")) + "\n").encode())
            alias_path = store.directory / f"{uid}.json"
            result = cell_result(cell, rows, digest(alias_path))
            if result["status"] == "FAILED_EXECUTION" or result["unobserved_witnesses"]:
                raise ValueError(f"Reused workout is outside the proven scope: {uid}")
            atomic_json(stage / f"{uid}.json", {**result, "scorer_sha256": scorer_hash(),
                        "session_scores_sha256": digest(scores), "exact_reuse": value})


def reconcile_counts(snapshot, reused):
    for mode, data in snapshot["modes"].items():
        count = sum(uid.startswith(f"ex-{mode[0]}-") for uid in reused)
        workouts = count * PRIMARY[mode][1]
        data["exact_reused_configurations"] = count
        data["exact_reused_logical_evaluations"] = workouts
        data["physically_executed_configurations"] -= count
        data["physical_primary_evaluations"] -= workouts
    for field in ("exact_reused_configurations", "exact_reused_logical_evaluations",
                  "physically_executed_configurations", "physical_primary_evaluations"):
        snapshot[field] = sum(data[field] for data in snapshot["modes"].values())
    if (snapshot["logical_replays_completed"] + snapshot["remaining_unexecuted"]
            + snapshot["execution_or_replay_failures"] != snapshot["planned_replays"]):
        raise ValueError("Physical and reused counts do not reconcile with the frozen roster")


def annotate_ranking(stage, snapshot, reused):
    defer = snapshot["remaining_unexecuted"] > 0
    if defer:
        for mode in snapshot["modes"].values():
            mode["ranking_released"] = False
    ranking = stage / "COMPLETE_CONFIGURATION_RANKING.csv"
    temporary = ranking.with_suffix(".tmp")
    with ranking.open(newline="") as src, temporary.open("w", newline="") as out:
        reader = csv.DictReader(src)
        writer = csv.DictWriter(out, reader.fieldnames + ["evaluation_kind", "donor_configuration_id"],
                                lineterminator="\n")
        writer.writeheader()
        for row in reader:
            alias = reused.get(row["configuration_id"])
            row["evaluation_kind"] = ("EXACT_REUSE" if alias else "PHYSICAL" if row["score_sha256"] != "—"
                                      else "FAILED_ATTEMPT" if row["status"] == "FAILED_EXECUTION" else "PENDING")
            row["donor_configuration_id"] = alias["donor_configuration_id"] if alias else "—"
            if defer:
                row["development_rank"] = row["pareto"] = "—"
            writer.writerow(row)
    temporary.replace(ranking)


def snapshot(root, physical, output, rtk_source):
    plan = load(RESEARCH / "exhaustive_execution_plan.json")
    if (digest(root / "input_manifest.json") != plan["input_manifest_sha256"]
            or digest(root / "matrix/index.json") != plan["matrix_index_sha256"]):
        raise ValueError("Snapshot input or registry differs from the freeze")
    physical.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="exhaustive-score-assembly-", dir=physical.parent) as stage_name:
        stage = Path(stage_name)
        reused = {}
        for mode in PRIMARY:
            registered = {cell["id"]: cell for cell in registry(root, mode)}
            manifest = load(root / "input_manifest.json")[mode]
            reference = root / f"{mode}-reference.json"
            if digest(reference) != manifest["reference_sha256"]:
                raise ValueError(f"Unverified cohort references: {mode}")
            refs = load(reference)
            speeds = cycling_support(rtk_source, refs) if mode == "cycling" else {}
            for path in sorted((root / "receipts" / mode).glob("*.json")):
                verify_batch(root, mode, path, refs, speeds, registered, physical)
                for cell in load(path)["batch"]:
                    uid = cell["id"]
                    for suffix in (".json", ".jsonl.gz"):
                        artifact = f"{uid}{suffix}"
                        (stage / artifact).symlink_to((physical / artifact).resolve())
            if any((root / "reuse" / mode).glob("*.json")):
                if mode not in RULES:
                    raise ValueError(f"No exact reuse rule for {mode}")
                store = ReuseStore(root, mode, registered)
                aliases = store.validated()
                project(store, refs, aliases, stage)
                reused.update(aliases)
        progress(root, stage)
        path = stage / "EXHAUSTIVE_CONFIGURATION_PROGRESS.json"
        ledger = load(path)
        reconcile_counts(ledger, reused)
        annotate_ranking(stage, ledger, reused)
        atomic_json(path, ledger)
        atomic_json(stage / "exhaustive_interactions.json", effects(root, stage))
        publish(stage, output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Campaign root or stable receipt snapshot")
    parser.add_argument("physical_scores", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rtk-source", type=Path, required=True)
    args = parser.parse_args()
    snapshot(args.root, args.physical_scores, args.output, args.rtk_source)
