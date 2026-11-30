"""Replay Ducharme's published SDT with the walking 0.8.2 filter design."""

import argparse
import csv
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfiltfilt

SAMPLE_RATE = 60
FILTER = butter(4, [0.25, 2.5], btype="bandpass", fs=SAMPLE_RATE, output="sos")
WRIST_THRESHOLD_G = 0.0359
WAIST_THRESHOLD_G = 0.0267


def replay(raw, seconds_per_tick):
    ticks, unique_rows = np.unique(raw[:, 0], return_index=True)
    seconds = (ticks - ticks[0]) * seconds_per_tick
    acceleration = raw[unique_rows, 1:4] / 9.80665
    chunks = np.split(np.arange(seconds.size), np.flatnonzero(np.diff(seconds) >= 1) + 1)
    measured = False
    counts = [0, 0]
    for indices in chunks:
        elapsed = seconds[indices]
        if elapsed[-1] - elapsed[0] < 1:
            continue
        grid = np.arange(elapsed[0], elapsed[-1], 1 / SAMPLE_RATE)
        axes = np.column_stack(
            [np.interp(grid, elapsed, acceleration[indices, axis]) for axis in range(3)]
        )
        magnitude = np.linalg.norm(axes, axis=1)
        filtered = sosfiltfilt(FILTER, magnitude - magnitude.mean())
        center = filtered[1:-1]
        peaks = center[(center > filtered[:-2]) & (center > filtered[2:])]
        counts[0] += int(np.count_nonzero(peaks > WRIST_THRESHOLD_G))
        counts[1] += int(np.count_nonzero(peaks > WAIST_THRESHOLD_G))
        measured = True
    return counts if measured else [None, None]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shake_root", type=Path)
    parser.add_argument("oxford_root", type=Path)
    args = parser.parse_args()
    writer = csv.writer(sys.stdout)
    writer.writerow(["dataset", "record", "posture", "truth", "wrist", "waist"])
    with (args.shake_root / "metadata.csv").open() as metadata:
        for row in csv.DictReader(metadata):
            if row["device_Model"] not in {"GTI9505", "XT1032"}:
                continue
            name = row["file_Name"]
            raw = np.loadtxt(args.shake_root / "acceleration" / name)
            writer.writerow(
                ["ShakeUnlock", name, row["experimentalPosture"], 0, *replay(raw, 1e-3)]
            )
    for path in sorted(args.oxford_root.glob("*.csv")):
        raw = np.loadtxt(path, delimiter=",")
        truth = int(raw[-1, 5] - raw[0, 5])
        writer.writerow(["Oxford", path.name, "walking", truth, *replay(raw, 1e-9)])


if __name__ == "__main__":
    main()
