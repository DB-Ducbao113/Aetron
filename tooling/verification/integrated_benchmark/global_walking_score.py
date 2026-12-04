"""Score the full Walking pedestrian factorial on shared empirical records."""

import argparse
import csv
import json
from pathlib import Path

from dataset import sha256
from factorial_score import block_results, per_cell
from global_inputs import load


def read_run(parent, cell, input_hash, pin):
    folder = parent / "runs" / cell["id"]
    receipt = load(folder / "post-receipt.json")
    source = folder / "post-results.jsonl"
    if (receipt["cell"] != cell or receipt["input_sha256"] != input_hash or
            receipt["runtime_sha"] != pin or sha256(source) != receipt["host_result_sha256"]):
        raise ValueError(f"Nonidentical runtime or source receipt: {folder}")
    with source.open() as f:
        return {r["id"]: r for line in f if (r := json.loads(line))}


def score(closure, previous, wheel, output):
    matrix = load(closure / "matrix.json")
    inputs = matrix["input_sha256"]["walking"]
    historical = matrix["previous_input_sha256"]
    if sha256(closure / "walking.jsonl") != inputs or sha256(previous / "walking.jsonl") != historical:
        raise ValueError("Walking input hash differs from the phase registry")
    with (closure / "walking.jsonl").open("rb") as now, (previous / "walking.jsonl").open("rb") as before:
        for line in now:
            if line != before.readline():
                raise ValueError("Prior empirical input lines differ")
    wheel_tracks = {r["track"]: r for r in load(wheel)["tracks"]}
    historical_cells = {c["id"]: c for c in load(previous / "matrix.json")["cells"]}
    scores = {}
    for cell in matrix["all_cells"]:
        name = cell["id"]
        if name in matrix["previous_cells"]:
            raw = read_run(previous, historical_cells[name], historical, matrix["checkout"])
            raw = {k: r for k, r in raw.items() if k in wheel_tracks}
        else:
            raw = read_run(closure, cell, inputs, matrix["checkout"])
        scores[name] = list(per_cell(cell, raw, wheel_tracks, {}, {}, {}, []))
    summary = block_results({"cells": [c["id"] for c in matrix["all_cells"]], "factors": matrix["factors"]},
                            scores, {})
    output.mkdir(parents=True, exist_ok=True)
    (output / "global_walking_closure_aggregate.json").write_text(json.dumps(summary, indent=2) + "\n")
    fields = ("cell", "id", "cohort", "group", "reference_m", "client_m", "worker_m",
              "distance_availability", "steps", "moving_s", "pauses", "integrity")
    with (output / "global_walking_closure_sessions.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fields, lineterminator="\n")
        writer.writeheader()
        for values in scores.values():
            for row in values:
                writer.writerow({key: row.get(key) for key in fields})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("closure", "previous", "wheel", "output"):
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    score(args.closure, args.previous, args.wheel, args.output)


if __name__ == "__main__":
    main()
