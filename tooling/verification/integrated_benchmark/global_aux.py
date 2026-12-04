"""Register and score the Walking step/cadence projection on exposed archives."""

import argparse
from bisect import bisect_left
from collections import Counter, defaultdict
import csv
import json
from itertools import product
from pathlib import Path
from statistics import mean

from dataset import sha256
from global_inputs import cases, load, motion, oxford, shake, workout
from global_matrix import AXES, control
from global_score import runtime_rows


def write_records(base, sources):
    refs = {}
    with (base / "walking.jsonl").open("w") as stream:
        for source in sources:
            for case, ref in source:
                refs[case["id"]] = ref
                stream.write(json.dumps(case, separators=(",", ":"), allow_nan=False) + "\n")
    ref_path = base / "walking-reference.json"
    ref_path.write_text(json.dumps(refs))
    manifest = {
        "walking": {"input_sha256": sha256(base / "walking.jsonl"),
                    "reference_sha256": sha256(ref_path),
                    "windows": dict(Counter(r["dataset"] for r in refs.values()))},
    }
    (base / "input_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def historical(path):
    index = Counter()
    for row in cases(path):
        kind = row["dataset"]
        if kind not in ("cambridge", "pedeval"):
            continue
        name = {"cambridge": "Cambridge", "pedeval": "PedEval"}[kind]
        index[name] += 1
        owner = row["name"].split("/")[0] if kind == "pedeval" else row["name"].split("_")[0].split(".")[0]
        yield workout(f"{name}/{index[name]:03d}", "Walking",
                      [motion(round(t), raw=[a, b, c]) for t, a, b, c in row["samples"]]), {
            "dataset": name, "group": owner, "steps": row["truth"],
        }


def oxford_cadence(root):
    for (track, ref), path in zip(oxford(root), sorted((root / "validation").glob("*.csv")), strict=True):
        index, counter = [], None
        with path.open() as f:
            for r in csv.reader(f):
                t = int(r[0]) // 1000
                if r[5] and r[5] != counter:
                    counter = r[5]
                    index.append((t, int(counter)))
        first = int(next_line(path).split(",")[0]) // 1000
        times = [p[0] - first for p in index]
        ref["cadence"] = {
            t: 10 * (index[bisect_left(times, t) - 1][1] - index[bisect_left(times, t - 6_000_000) - 1][1])
            for t in range(6_000_000, track["end_us"] + 1, 1_000_000)
            if bisect_left(times, t - 6_000_000) > 0
        }
        ref["native_count_available"] = any(e[1] == "steps" for e in track["events"])
        yield track, ref


def next_line(path):
    with path.open() as f:
        return next(f)


def prepare(root, data, authority, global_matrix):
    root.mkdir(parents=True, exist_ok=True)
    runtime = global_matrix["modes"]["walking"]["runtime_levels"]
    base = control("walking", [k for k in AXES if k in runtime])
    cells = [{"id": f"a{i:02d}", "mode": "walking", **base, "detector": detector, "cadence": cadence,
              "cadence_probe": True}
             for i, (detector, cadence) in enumerate(product(runtime["detector"], runtime["cadence"]))]
    write_records(root, (oxford_cadence(data / "oxford_wpd_validation_20261118"),
                         historical(authority), shake(data / "shakeunlock_2014", "Walking", all_trials=True)))
    (root / "matrix.json").write_text(json.dumps({"modes": {"walking": {"registered_screen_cells": cells}}},
                                                 indent=2) + "\n")


def percentage(a, b):
    return a / b if b else None


def score(root, out):
    refs = load(root / "walking-reference.json")
    manifest = load(root / "input_manifest.json")["walking"]
    if sha256(root / "walking-reference.json") != manifest["reference_sha256"]:
        raise ValueError("Auxiliary reference digest differs")
    results = {}
    rows = []
    for cell in load(root / "matrix.json")["modes"]["walking"]["registered_screen_cells"]:
        r = runtime_rows(root / "runs" / cell["id"], cell, manifest["input_sha256"])
        if r is None:
            continue
        raw, receipt = r
        if set(raw) != set(refs):
            raise ValueError(f"Auxiliary session cardinality differs: {cell['id']}")
        values = defaultdict(list)
        for key, ref in refs.items():
            record = raw[key]
            dataset = ref["dataset"] + (":" + ref["posture"] if ref.get("posture") else "")
            capable = cell["detector"] != "native" or ref.get("native_count_available", False)
            client = record.get("client", {})
            steps = client.get("steps") if capable else None
            cadence = ref.get("cadence", {})
            found = dict(record.get("cadence_epochs", []))
            support = [abs(found[int(t)] - true) for t, true in cadence.items() if found.get(int(t)) is not None]
            row = {"cell": cell["id"], "dataset": dataset, "id": key, "person": ref["group"],
                   "steps": steps, "reference_steps": ref["steps"], "step_abs": abs(steps - ref["steps"]) if steps is not None else None,
                   "cadence_support": len(support), "cadence_offer": len(cadence),
                   "cadence_absolute": sum(support) if support else None,
                   "save": bool(client), "worker": bool(record.get("worker")),
                   "worker_agreement": record.get("worker", {}).get("equal_at_mm")}
            values[dataset].append(row)
            rows.append(row)
        stats = {}
        for dataset, group in values.items():
            errors = [r["step_abs"] for r in group if r["step_abs"] is not None]
            cadence_support = sum(r["cadence_support"] for r in group)
            cadence_offer = sum(r["cadence_offer"] for r in group)
            stats[dataset] = {
                "offered": len(group), "step_available": len(errors),
                "step_mae": mean(errors) if errors else None,
                "false_step_total": sum(errors) if dataset.startswith("ShakeUnlock") and errors else None,
                "false_step_positive_sessions": sum(error > 0 for error in errors)
                                                if dataset.startswith("ShakeUnlock") and errors else None,
                "cadence_mae": percentage(sum(r["cadence_absolute"] or 0 for r in group), cadence_support),
                "cadence_evaluated": cadence_support,
                "cadence_coverage": percentage(cadence_support, cadence_offer),
                "same_save_worker": sum(r["worker_agreement"] is True for r in group),
                "terminal_saves": sum(r["save"] and r["worker"] for r in group),
            }
        results[cell["id"]] = {"cell": cell, "receipt": receipt, "datasets": stats}
    report = {"manifest": manifest, "cells": results}
    (out / "global_system_step_cadence_results.json").write_text(json.dumps(report, indent=2) + "\n")
    if rows:
        with (out / "global_system_step_cadence_sessions.csv").open("w", newline="") as f:
            writer = csv.DictWriter(f, list(rows[0]), lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root", type=Path)
    p.add_argument("--data", type=Path)
    p.add_argument("--archive", type=Path)
    p.add_argument("--registry", type=Path)
    p.add_argument("--score", type=Path)
    a = p.parse_args()
    if a.score:
        a.score.mkdir(parents=True, exist_ok=True)
        score(a.root, a.score)
    else:
        prepare(a.root, a.data, a.archive, load(a.registry))


if __name__ == "__main__":
    main()
