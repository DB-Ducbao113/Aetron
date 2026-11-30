"""Replay phone accelerometer recordings through the published Forest Oak code."""

import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from pathlib import Path
import subprocess
import sys

import numpy as np


def read_cambridge(path):
    if path.suffix == ".dat":
        rows = np.loadtxt(path)
        return rows[rows[:, 1] == 1][:, [0, 2, 3, 4]]
    dtype = [("time", ">i8"), ("sensor", "u1"), ("xyz", ">f4", (3,))]
    rows = np.fromfile(path, dtype=dtype)
    acc = rows[rows["sensor"] == 1]
    return np.column_stack((acc["time"], acc["xyz"]))


def count_walks(raw, tick_seconds, preprocess_bout, find_walking, bout_seconds):
    times, unique_rows = np.unique(raw[:, 0], return_index=True)
    seconds = (times - times[0]) * tick_seconds
    _, magnitude = preprocess_bout(seconds, *raw[unique_rows, 1:4].T)
    if bout_seconds is None or magnitude.size == 0:
        return find_walking(magnitude)
    samples_per_bout = bout_seconds * 10
    return np.concatenate(
        [
            find_walking(magnitude[start : start + samples_per_bout])
            for start in range(0, magnitude.size, samples_per_bout)
        ]
    )


def walking_counts(args, preprocess_bout, find_walking, write_fixture):
    counts = {}
    if args.oxford_directory:
        for path in sorted(args.oxford_directory.glob("*.csv")):
            raw = np.loadtxt(path, delimiter=",")
            detected = count_walks(
                raw, 1e-9, preprocess_bout, find_walking, args.bout_seconds
            )
            counts[path.name] = {
                "expected": int(raw[-1, 5] - raw[0, 5]),
                "estimated": round(float(detected.sum())),
            }
            write_fixture("oxford", path.name, raw, 1e-9, detected, counts[path.name]["expected"])
    if args.cambridge_directory:
        root = args.cambridge_directory
        limits = {
            name: (int(start), int(end))
            for name, start, end in re.findall(
                r"^(\S+)\s+\((\d+)\s+(\d+)\)\s*$",
                (root / "groundtruth_WD.txt").read_text(),
                flags=re.MULTILINE,
            )
        }
        labels = {
            name: int(steps)
            for name, steps in re.findall(
                r"^(\S+)\s+(\d+)\s*$",
                (root / "groundtruth_SC.txt").read_text(),
                flags=re.MULTILINE,
            )
        }
        for path in sorted(root.iterdir()):
            if path.suffix not in {".out", ".dat"}:
                continue
            experiment, _, _, _, *placement = path.stem.split("_")
            label = limits.get(experiment + "_".join(placement))
            if label is None or experiment not in labels:
                continue
            raw = read_cambridge(path)[slice(*label)]
            detected = count_walks(
                raw, 1e-9, preprocess_bout, find_walking, args.bout_seconds
            )
            counts[path.name] = {
                "expected": labels[experiment],
                "estimated": round(float(detected.sum())),
                "walking_seconds": int((detected > 0).sum()),
                "recorded_seconds": int(detected.size),
            }
            write_fixture("cambridge", path.name, raw, 1e-9, detected, labels[experiment])
    return counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("forest_checkout", type=Path)
    parser.add_argument("data_directory", type=Path)
    parser.add_argument("--oxford-directory", type=Path)
    parser.add_argument("--cambridge-directory", type=Path)
    parser.add_argument("--pedeval-directory", type=Path)
    parser.add_argument("--iphone-directory", type=Path)
    parser.add_argument("--bout-seconds", type=int, choices=[10])
    parser.add_argument("--dart-fixture", type=Path)
    args = parser.parse_args()
    repo = args.forest_checkout.resolve()
    revision = subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"], text=True).strip()
    changes = subprocess.check_output(["git", "-C", repo, "status", "--porcelain", "--", "src"])
    if revision != "45fb41038bd46c25d9e6a4442aa74fa03b501317" or changes:
        raise ValueError("Expected the unmodified Forest Oak source at 45fb410")
    sys.path.insert(0, str(repo / "src"))
    from forest.oak.base import find_walking, preprocess_bout

    if args.dart_fixture:
        args.dart_fixture.write_text("")

    def write_fixture(dataset, name, raw, tick_seconds, cadence, expected):
        if not args.dart_fixture:
            return
        ticks, rows = np.unique(raw[:, 0], return_index=True)
        relative_us = np.rint((ticks - ticks[0]) * tick_seconds * 1e6)
        samples = np.column_stack([relative_us, raw[rows, 1:4]])
        with args.dart_fixture.open("a") as out:
            out.write(json.dumps({
                "dataset": dataset, "name": name, "truth": expected,
                "author": round(float(cadence.sum())), "samples": samples.tolist(),
            }) + "\n")

    summary = defaultdict(Counter)
    with (args.data_directory / "metadata.csv").open() as metadata:
        for row in csv.DictReader(metadata):
            if row["device_Model"] not in {"GTI9505", "XT1032"}:
                continue
            path = args.data_directory / "acceleration" / row["file_Name"]
            raw = np.loadtxt(path, delimiter="\t")
            cadence = count_walks(
                raw, 1e-3, preprocess_bout, find_walking, args.bout_seconds
            )
            detected = cadence > 0
            counts = summary[row["experimentalPosture"]]
            counts["trials"] += 1
            counts["seconds"] += detected.size
            counts["false_walking_trials"] += int(detected.any())
            counts["false_walking_seconds"] += int(detected.sum())
            counts["false_steps"] += round(float(cadence.sum()))
            if row["experimentalPosture"] == "standing":
                write_fixture("shake", path.name, raw, 1e-3, cadence, 0)
    if args.oxford_directory or args.cambridge_directory:
        summary["walks"] = walking_counts(args, preprocess_bout, find_walking, write_fixture)
    if args.pedeval_directory:
        pedeval = {}
        for labels in sorted(args.pedeval_directory.glob("*/*/steps.txt")):
            signal, = (p for p in labels.parent.glob("*.txt") if p != labels)
            # Clemson Data.zip orders columns wrist XYZ, hip XYZ, ankle XYZ.
            acceleration = np.loadtxt(signal, usecols=(3, 4, 5)) * 9.80665
            raw = np.column_stack([np.arange(len(acceleration)), acceleration])
            expected = sum(
                bool(re.match(r"^\s*\d+\s+(left|right)\b", line, re.IGNORECASE))
                for line in labels.read_text().splitlines()
            )
            name = f"{labels.parent.parent.name}/{labels.parent.name}"
            cadence = count_walks(raw, 1 / 15, preprocess_bout, find_walking, args.bout_seconds)
            full = count_walks(raw, 1 / 15, preprocess_bout, find_walking, None)
            pedeval[name] = {
                "truth": expected,
                "author_full": round(float(full.sum())),
                "author_bouts": round(float(cadence.sum())),
            }
            write_fixture("pedeval", name, raw, 1 / 15, cadence, expected)
        if len(pedeval) != 90:
            raise ValueError("Expected 90 PedEval sessions")
        summary["pedeval"] = pedeval
    if args.iphone_directory:
        iphone = {}
        for path in sorted(args.iphone_directory.glob("aetron-oak-*.csv")):
            lines = path.read_text().splitlines()
            if len(lines) < 3:
                continue
            source = lines[0].split(",")[4].removesuffix("_steps")
            raw = np.loadtxt(lines[1:], delimiter=",", ndmin=2)
            if len(raw) < 2:
                continue
            final = lines[-1].removeprefix("# final_steps=")
            cadence = count_walks(
                raw, 1e-6, preprocess_bout, find_walking, args.bout_seconds
            )
            iphone[path.name] = {
                "samples": len(raw),
                "seconds": cadence.size,
                "walking_seconds": int((cadence > 0).sum()),
                "aetron_source": "oxfordWpd" if source == "raw" else source,
                "aetron_steps": int(final) if final.isdecimal() else int(raw[-1, 4]),
                "forest_oak_steps": round(float(cadence.sum())),
            }
        summary["iphone"] = iphone
    print(json.dumps(summary, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
