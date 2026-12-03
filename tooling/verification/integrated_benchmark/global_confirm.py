"""Freeze the promoted configurations on enlarged, still-exposed Record cohorts."""

import argparse
from collections import Counter
from hashlib import sha256 as digest
import json
from pathlib import Path
import shutil

from dataset import sha256
from global_inputs import cases, load, running, shake


def all_shl(directory):
    index = {}
    for job in load(directory / "replay-manifest.json")["jobs"]:
        for i, (start, end) in enumerate(job["windows"], 1):
            index[f"{job['id']}-{i:02d}"] = {"dataset": "SHL",
                "group": job["group"].split("-")[0],
                "shl": {"start": start, "end": end, "labels": job["labels"]}}
    for path in sorted((directory / "shards").glob("shl-*.jsonl")):
        for row in cases(path):
            yield row, index.pop(row["id"])
    if index:
        raise ValueError("Missing SHL source windows")


def full_walking(prior, screen, wheel):
    refs = {t["track"]: t for t in load(wheel)["tracks"]}
    for row in cases(prior):
        r = refs.pop(row["id"])
        yield row, {"dataset": "Caramaschi", "tier": r["cohort"], "group": str(r["participant"]),
                    "distance_m": r["reference_m"], "timed_walk_m": r["timed_walk_m"]}
    if refs:
        raise ValueError("Incomplete Caramaschi membership")
    predicted = load(screen / "walking-reference.json")
    for row in cases(screen / "walking.jsonl"):
        ref = predicted[row["id"]]
        # ShakeUnlock is supplied separately in its full standing/seated scope.
        if ref["dataset"] not in ("Caramaschi", "ShakeUnlock"):
            yield row, ref


def serialized_scope(out, mode, cohorts):
    refs = {}
    target = out / f"{mode}.jsonl"
    with target.open("w") as stream:
        for source in cohorts:
            for row, reference in source:
                if row["id"] in refs:
                    raise ValueError(f"Duplicate expanded input: {row['id']}")
                refs[row["id"]] = reference
                stream.write(json.dumps(row, separators=(",", ":"), allow_nan=False) + "\n")
    ref = out / f"{mode}-reference.json"
    ref.write_text(json.dumps(refs, allow_nan=False))
    return {"input_sha256": sha256(target), "reference_sha256": sha256(ref),
            "windows": dict(Counter(row["dataset"] for row in refs.values())),
            "ids_sha256": digest("\n".join(refs).encode()).hexdigest()}


def prepare(args):
    root = args.output
    root.mkdir(parents=True, exist_ok=True)
    executed = load(args.scores)
    registry = load(args.registry)["modes"]
    selected = {}
    for mode, study in registry.items():
        current = study["registered_screen_cells"][0]
        shortlist = executed[mode]["selection"]["shortlisted_noncontrol"]
        selected[mode] = [current] + [
            row for row in study["registered_screen_cells"] if row["id"] == shortlist and row != current]
    # The previous complete Cycling factorial already verified this compatible
    # joint Level. Here its final reconstruction is scored alongside the screen
    # winner on precisely the same native and imposed-gap inputs.
    cycling = selected["cycling"]
    if len(cycling) > 1 and cycling[1]["reconstruction"] == "fritsch_carlson_s2":
        cycling.append({**cycling[1], "id": "c-confirm-pchip", "reconstruction": "monotone_pchip",
                        "previous_cell": "c-cartesian_cv-monotone_pchip"})
    oxiod = running(args.data / "oxiod_running_2_0", None)[1]
    manifest = {
        "walking": serialized_scope(root, "walking", (full_walking(args.walking, args.screen, args.wheel),
                                                      shake(args.data / "shakeunlock_2014", "Walking", all_trials=True))),
        "running": serialized_scope(root, "running", (all_shl(args.data / "shl_2018"),
            ((row, {"dataset": "OxIOD", "group": "same-release"}) for row in oxiod),
            shake(args.data / "shakeunlock_2014", "Running", all_trials=True))),
        "cycling": load(args.screen / "input_manifest.json")["cycling"],
    }
    for name in ("cycling.jsonl", "cycling-reference.json"):
        target = root / name
        source = (args.screen / name).resolve()
        if not (target.is_symlink() and target.resolve() == source):
            target.symlink_to(source)
    for cell in cycling:
        if cell["id"] == "c-confirm-pchip":
            continue
        target = root / "runs" / cell["id"]
        target.mkdir(parents=True, exist_ok=True)
        for f in ("post-receipt.json", "post-results.jsonl"):
            shutil.copyfile(args.screen / "runs" / cell["id"] / f, target / f)
    (root / "input_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (root / "matrix.json").write_text(json.dumps({
        "protocol": "GLOBAL-DEVELOPMENT-CONFIRM-v1",
        "modes": {m: {"registered_screen_cells": cells} for m, cells in selected.items()},
        "input_manifest": manifest,
    }, indent=2) + "\n")
    print({m: [c["id"] for c in cells] for m, cells in selected.items()})


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("screen", "scores", "registry", "output", "data", "walking", "wheel"):
        p.add_argument(name, type=Path)
    prepare(p.parse_args())


if __name__ == "__main__":
    main()
