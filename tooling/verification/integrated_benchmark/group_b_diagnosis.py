"""Attribute exposed Group B failures to pinned Forest stages without tuning."""

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch

from dataset import sha256

RESEARCH = Path(__file__).resolve().parents[3] / "docs/research"
AUTHOR = "45fb41038bd46c25d9e6a4442aa74fa03b501317"
SOURCE_HASH = "711790a461a95148f17cab835a0607d1b0382ce8d96f25058a742fe44d777792"
EXPECTED = {"OxfordWPD": 12, "Cambridge": 117, "PedEval": 90,
            "ShakeUnlock:sitting": 290, "ShakeUnlock:standing": 290}


def traced_bout(oak, magnitude):
    """Observe the author's real calls, preserving their mutation semantics."""
    counts = Counter(epochs=len(magnitude) // 10)
    spectral = oak.identify_peaks_in_cwt
    continuity = oak.find_continuous_dominant_peaks

    def observe_spectrum(*args, **kwargs):
        peaks = spectral(*args, **kwargs)
        counts["spectral_epochs"] += int((peaks > 0).any(axis=0).sum())
        return peaks

    def observe_continuity(peaks, *args, **kwargs):
        before = (peaks > 0).any(axis=0).copy()
        result = continuity(peaks, *args, **kwargs)
        counts["continuous_epochs"] += int((result > 0).any(axis=0).sum())
        # The source mutates overlapping views. Count before the call above.
        if int(before.sum()) != counts["spectral_epochs"]:
            raise ValueError("Source stage epoch accounting differs")
        return result

    counts["amplitude_epochs"] = int((oak.get_pp(magnitude) >= 0.3).sum())
    with patch.object(oak, "identify_peaks_in_cwt", observe_spectrum), \
            patch.object(oak, "find_continuous_dominant_peaks", observe_continuity):
        cadence = oak.find_walking(magnitude)
    if int((cadence > 0).sum()) != counts["continuous_epochs"]:
        raise ValueError("Cadence and continuity support differ")
    if not (counts["continuous_epochs"] <= counts["spectral_epochs"] <=
            counts["amplitude_epochs"] <= counts["epochs"]):
        raise ValueError("Stage counts violate containment")
    return cadence, counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("author_checkout", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    publication = json.loads((RESEARCH / "benchmark_1a_group_a_round1_20261205.json").read_text())
    proof = publication["candidate"]["receipt"]
    root = args.archive
    manifest = json.loads((root / "input_manifest.json").read_text())
    checks = {
        "input": sha256(root / "sensor-input.jsonl") == proof["input_sha256"],
        "reference": sha256(root / "reference.json") == manifest["reference_sha256"] ==
        "1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff",
        "results": sha256(root / "post-results.jsonl") == proof["host_result_sha256"],
        "receipt": json.loads((root / "post-receipt.json").read_text()) == proof,
    }
    git = ["git", "-C", str(args.author_checkout)]
    checks["author_pin"] = subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip() == AUTHOR
    checks["author_clean"] = not subprocess.check_output([*git, "status", "--porcelain", "--", "src"])
    checks["author_source"] = sha256(args.author_checkout / "src/forest/oak/base.py") == SOURCE_HASH
    if not all(checks.values()):
        raise ValueError(checks)
    sys.path.insert(0, str(args.author_checkout / "src"))
    import numpy as np
    from forest.oak import base as oak

    # This fixed signal is a method witness, with no human locomotion implied.
    time = np.arange(100) / 10
    signal = 0.25 * np.sin(2 * np.pi * 1.8 * time)
    traced, _ = traced_bout(oak, signal)
    checks["observation_preserves_author_output"] = np.array_equal(traced, oak.find_walking(signal))
    checks["periodic_handling_witness_positive"] = bool((traced > 0).any())
    checks["quiet_witness_zero"] = not bool(oak.find_walking(np.zeros(100)).any())
    if not all(checks.values()):
        raise ValueError(checks)

    references = json.loads((root / "reference.json").read_text())
    with (root / "post-results.jsonl").open() as stream:
        integrated = {row["id"]: row for line in stream if (row := json.loads(line))}
    cohorts = defaultdict(list)
    with (root / "sensor-input.jsonl").open() as stream:
        for line in stream:
            row = json.loads(line)
            ref = references[row["id"]]
            if not row["id"].startswith(("walking/", "aux/walking/")) or ref["dataset"] not in {"OxfordWPD", "Cambridge", "PedEval", "ShakeUnlock"}:
                continue
            group = ref["dataset"] + (":" + ref["posture"] if ref["dataset"] == "ShakeUnlock" else "")
            samples = np.asarray([[event[0], *event[2]] for event in row["events"] if event[1] == "imu"])
            intervals = np.diff(samples[:, 0])
            if np.any(intervals < 0):
                raise ValueError("Out-of-order IMU time in " + row["id"])
            # The live adapter admits the first sample at a capture timestamp.
            duplicates = int((intervals == 0).sum())
            samples = samples[np.r_[True, intervals > 0]]
            _, magnitude = oak.preprocess_bout((samples[:, 0] - samples[0, 0]) / 1e6, *samples[:, 1:].T)
            stages = Counter(duplicate_capture_samples=duplicates)
            epoch_cadence = []
            for start in range(0, len(magnitude), 100):
                cadence, counts = traced_bout(oak, magnitude[start:start + 100])
                stages.update(counts)
                epoch_cadence.extend(cadence.tolist())
            saved = integrated[row["id"]]
            cohorts[group].append({"stages": stages, "accepted": [hz for hz in epoch_cadence if hz > 0],
                                   "source_steps": round(float(np.sum(epoch_cadence))), "truth": ref["steps"],
                                   "client_steps": saved["client"]["steps"],
                                   "worker_steps": saved["worker"]["steps"],
                                   "step_distance_m": saved["step_distance_m"]})
    if {name: len(rows) for name, rows in cohorts.items()} != EXPECTED:
        raise ValueError("Changed development membership")

    summary = {}
    for group, rows in sorted(cohorts.items()):
        stages = sum((row["stages"] for row in rows), Counter())
        bins = Counter(round(hz * 20) for row in rows for hz in row["accepted"])
        summary[group] = {
            "trials": len(rows), "stages": dict(stages),
            "source_positive_trials": sum(row["source_steps"] > 0 for row in rows),
            "source_steps": sum(row["source_steps"] for row in rows),
            "source_step_mae": sum(abs(row["source_steps"] - row["truth"]) for row in rows) / len(rows),
            "accepted_epoch_frequency_hz": {str(k / 20): v for k, v in sorted(bins.items())},
            "integrated_steps": sum(row["client_steps"] for row in rows),
            "integrated_positive_trials": sum(row["client_steps"] > 0 for row in rows),
            "integrated_step_agreement": sum(row["client_steps"] == row["worker_steps"] for row in rows),
            "integrated_step_distance_m": sum(row["step_distance_m"] for row in rows),
            "archived_integrated_metrics": {key: value for key, value in publication["candidate"]["cohorts"]["walking"][group].items()
                                            if key in {"step_mae", "cadence_mae_spm", "cadence_scored", "cadence_offered", "distance_availability"}},
        }
    for posture, steps, positive in [("sitting", 986, 77), ("standing", 976, 78)]:
        cell = summary["ShakeUnlock:" + posture]
        if (cell["integrated_steps"], cell["integrated_positive_trials"]) != (steps, positive):
            raise ValueError("Archived G08 result differs")
    args.output.write_text(json.dumps({
        "runtime_pin": proof["runtime_sha"], "author_pin": AUTHOR, "checks": checks,
        "input_sha256": proof["input_sha256"], "results_sha256": proof["host_result_sha256"],
        "scope": "New stage attribution on 799 exposed trials. Whole-clip preprocessing and 10 s source chunks, without adapter gap resets or Record lifecycle. Integrated results reused from verified Round 1 archives.",
        "cohorts": summary, "runtime_changes": [], "protected_payloads_opened": 0,
    }, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"trials": sum(EXPECTED.values()), "checks": checks, "output": str(args.output)}))


if __name__ == "__main__":
    main()
