"""Freeze exactly the three primary integrated development cohorts for exhaustive replay.

This is input preparation, not a benchmark result. It consumes the previously
verified expanded-development directory (global_confirm.py output) and verifies
its tracked confirmation registry before filtering. It preserves the original
sensor JSONL lines and keeps reference labels outside the runtime.

Usage (repository root):
    python3 tooling/verification/integrated_benchmark/exhaustive_primary.py \
      <expanded-development-directory> <new-empty-output-directory>

Then use global_run.py with the original detached 661f85e runtime and each
registry shard under <output>/matrix, explicitly passing <output>/input_manifest.json.
Before large-scale execution, validate ALL research substitution seams, notably
Running's detector/cadence/length/arbitration alternatives; the previous runner
was only exercised with those axes frozen. Do not count inert or unidentifiable
branches as empirical evidence. The original scorer is designed for a small
screen: use an audited streaming scorer with fixed objectives, per-reference
coverage penalties, and common support for paired comparisons. Do not let a
single missing candidate erase an endpoint for the entire cohort. A missing
metric cannot win. Use the same frozen ranking and guard rules across shards.
"""

import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path

from exhaustive_matrix import register, write_json

ROOT = Path(__file__).resolve().parents[3]
RESEARCH = ROOT / "docs" / "research"
PRIMARY = {"walking": ("Caramaschi", 203),
           "running": ("SHL", 88),
           "cycling": ("TuWienBike", 28)}
EXPERIMENT_RUNTIME = "661f85e33d2cb1dfb6f2cb720879072d46142a67"
CURRENT_APPLICATION = "b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a"


def digest(path):
    h = sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def load(path):
    return json.loads(path.read_text())


def prepare(expanded, output, research=RESEARCH, shard_size=64):
    original = load(research / "global_system_confirmation_registry.json")["input_manifest"]
    if load(expanded / "input_manifest.json") != original:
        raise ValueError("Expanded input manifest does not match the frozen registry")
    if output.resolve() == expanded.resolve():
        raise ValueError("Never overwrite the original input directory")
    if output.exists() and any(output.iterdir()):
        raise ValueError("Output directory must be empty")

    references = {}
    # Verify every original source before producing a new scope.
    for mode, (dataset, expected_count) in PRIMARY.items():
        inputs = expanded / f"{mode}.jsonl"
        truth = expanded / f"{mode}-reference.json"
        meta = original[mode]
        if digest(inputs) != meta["input_sha256"] or digest(truth) != meta["reference_sha256"]:
            raise ValueError(f"Frozen source digest mismatch: {mode}")
        refs = load(truth)
        if dict(Counter(r["dataset"] for r in refs.values())) != meta["windows"]:
            raise ValueError(f"Original roster mismatch: {mode}")
        selected = {i: r for i, r in refs.items() if r["dataset"] == dataset}
        if len(selected) != expected_count:
            raise ValueError(f"Primary roster mismatch: {mode}")
        references[mode] = (refs, selected)

    output.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for mode, (dataset, expected_count) in PRIMARY.items():
        refs, selected = references[mode]
        source = expanded / f"{mode}.jsonl"
        target = output / f"{mode}.jsonl"
        truth = output / f"{mode}-reference.json"
        seen, ordered = set(), {}
        with source.open("rb") as incoming, target.open("wb") as outgoing:
            for line in incoming:
                row_id = json.loads(line)["id"]
                if row_id not in refs or row_id in seen:
                    raise ValueError(f"Duplicate or unknown original row: {mode}/{row_id}")
                seen.add(row_id)
                if row_id in selected:
                    ordered[row_id] = selected[row_id]
                    outgoing.write(line if line.endswith(b"\n") else line + b"\n")
        if seen != set(refs) or set(ordered) != set(selected):
            raise ValueError(f"Incomplete original or primary roster: {mode}")
        truth.write_text(json.dumps(ordered, allow_nan=False))
        manifest[mode] = {"input_sha256": digest(target),
                          "reference_sha256": digest(truth),
                          "windows": {dataset: expected_count},
                          "ids_sha256": sha256("\n".join(ordered).encode()).hexdigest()}
    write_json(output / "input_manifest.json", manifest)

    matrix = register(research / "global_system_compatibility_matrix.json",
                      output / "matrix", shard_size)
    plan = {"protocol": "EXHAUSTIVE-PRIMARY-3-v1",
            "experimental_runtime": EXPERIMENT_RUNTIME,
            "current_application_reference": CURRENT_APPLICATION,
            "status": "INPUTS_PREPARED_NOT_RUN",
            "matrix_index_sha256": digest(output / "matrix" / "index.json"),
            "input_manifest_sha256": digest(output / "input_manifest.json"),
            "modes": {}}
    for mode, (dataset, n) in PRIMARY.items():
        count = matrix["modes"][mode]["registered"]
        unidentifiable = matrix["modes"][mode]["pedestrian_axes_unidentifiable"]
        plan["modes"][mode] = {"dataset": dataset, "sessions_per_configuration": n,
                               "registered_configurations": count,
                               "planned_replays": count * n,
                               "pedestrian_variation_unidentifiable": unidentifiable,
                               "pedestrian_variation_unidentifiable_replays": unidentifiable * n,
                               "completed_replays": 0}
    plan["total_planned_replays"] = sum(m["planned_replays"] for m in plan["modes"].values())
    if plan["total_planned_replays"] != 17112960:
        raise ValueError("Unexpected exhaustive replay count")
    write_json(output / "execution_plan.json", plan)
    return plan


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("expanded", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--shard-size", type=int, default=64)
    a = p.parse_args()
    print(json.dumps(prepare(a.expanded, a.output, shard_size=a.shard_size), indent=2))
