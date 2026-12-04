"""Evaluate Kang et al. (2018), §4, on ShakeUnlock, HAPT and ULISS."""

import argparse
from collections import defaultdict
import csv
import io
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np


SAMPLE_HZ = 20
WINDOW_LENGTH = 64
HOP_LENGTH = 24  # Table 3: 1.2 s.


def classify_windows(times, gyro):
    """Kang Eqs. (1)–(5), one-sided DFT magnitudes in rad/s."""
    times, first = np.unique(times, return_index=True)
    # A recording can contain idle gaps between separate shakes. Never
    # synthesize a complete FFT window across a gap of that duration.
    gaps = np.flatnonzero(np.diff(times) >= WINDOW_LENGTH / SAMPLE_HZ) + 1
    parts = [
        continuous_windows(t, v)
        for t, v in zip(np.split(times, gaps), np.split(gyro[first], gaps))
    ]
    return np.concatenate([t for t, _ in parts]), np.concatenate([w for _, w in parts])


def continuous_windows(times, gyro):
    grid = np.arange(times[0], times[-1] + 1e-9, 1 / SAMPLE_HZ)
    sampled = np.column_stack([np.interp(grid, times, axis) for axis in gyro.T])
    if len(sampled) < WINDOW_LENGTH:
        return np.empty(0), np.empty(0, dtype=bool)
    windows = np.lib.stride_tricks.sliding_window_view(sampled, WINDOW_LENGTH, axis=0)[
        ::HOP_LENGTH
    ]
    axis = np.abs(windows).sum(axis=2).argmax(axis=1)
    spectrum = np.abs(np.fft.rfft(windows[np.arange(len(windows)), axis]))
    frequency = np.fft.rfftfreq(WINDOW_LENGTH, 1 / SAMPLE_HZ)
    low = spectrum[:, frequency < 0.6].mean(axis=1)
    gait = spectrum[:, (frequency >= 0.6) & (frequency <= 2)].mean(axis=1)
    return grid[np.arange(len(windows)) * HOP_LENGTH], (gait > low) & (gait > 10)


def shake_report(root, aetron_steps):
    results = defaultdict(
        lambda: dict(trials=0, eligible=0, false_walk=0, windows=0, false_windows=0)
    )
    with (root / "gyroscope_metadata.csv").open() as metadata:
        for entry in csv.DictReader(metadata):
            if entry["device_Model"] not in {"GTI9505", "XT1032"}:
                continue
            report = results[entry["experimentalPosture"]]
            report["trials"] += 1
            signal = np.loadtxt(root / "gyroscope" / entry["file_Name"], ndmin=2)
            if not len(signal):
                continue
            _, walking = classify_windows(signal[:, 0] / 1000, signal[:, 1:4])
            report["eligible"] += bool(len(walking))
            report["false_walk"] += bool(walking.any())
            report["windows"] += len(walking)
            report["false_windows"] += int(walking.sum())
            if len(walking) and aetron_steps is not None:
                baseline = aetron_steps[entry["file_Name"].replace("-Gyro-", "-Accel-")]
                for detector in ("oxford", "xu"):
                    key = f"aetron_{detector}_false_walk"
                    report[key] = report.get(key, 0) + (baseline[detector] > 0)
    return results


def hapt_report(zip_path):
    results = defaultdict(
        lambda: dict(segments=0, recognized=0, windows=0, walking_windows=0)
    )
    with ZipFile(zip_path) as archive:
        # Use the author's official test subjects, and match the activity labels.
        subjects = set(
            np.loadtxt(io.BytesIO(archive.read("Test/subject_id_test.txt")), dtype=int)
        )
        labels = np.loadtxt(io.BytesIO(archive.read("RawData/labels.txt")), dtype=int)
        names = {
            1: "walking",
            2: "upstairs",
            3: "downstairs",
            4: "sitting",
            5: "standing",
            6: "lying",
        }
        for experiment, subject in sorted(set(map(tuple, labels[:, :2]))):
            if subject not in subjects:
                continue
            relative_path = f"RawData/gyro_exp{experiment:02}_user{subject:02}.txt"
            gyro = np.loadtxt(io.BytesIO(archive.read(relative_path)))
            starts, walking = classify_windows(np.arange(len(gyro)) / 50, gyro)
            for exp, user, label, first, last in labels:
                if (exp, user) != (experiment, subject) or label not in names:
                    continue
                valid = (starts >= (first - 1) / 50) & (
                    starts + (WINDOW_LENGTH - 1) / SAMPLE_HZ <= (last - 1) / 50
                )
                if not valid.any():
                    continue
                report = results[names[label]]
                report["segments"] += 1
                report["recognized"] += bool(walking[valid].any())
                report["windows"] += int(valid.sum())
                report["walking_windows"] += int(walking[valid].sum())
    return results


def uliss_report(root):
    results = {}
    all_windows = []
    for run in sorted(root.glob("S*/TEST_*")):
        gyro = np.loadtxt(
            run / "raw_measurement/rotation.csv", delimiter=",", skiprows=1
        )
        refs = np.loadtxt(
            run / "ground_truth/stride_instants.csv",
            delimiter=",",
            skiprows=1,
            usecols=(1, 2),
            ndmin=2,
        )
        if not len(refs):
            continue
        starts, walking = classify_windows(gyro[:, 0] + gyro[:, 1] * 1e-9, gyro[:, 2:])
        ends = starts + (WINDOW_LENGTH - 1) / SAMPLE_HZ
        # Keep only complete windows bracketed by annotated stride instants.
        valid = (starts >= refs[0, 0]) & (ends <= refs[-1, 0])
        if not valid.any():
            continue
        distance = np.cumsum(refs[:, 1])
        speed = (
            np.interp(ends[valid], refs[:, 0], distance)
            - np.interp(starts[valid], refs[:, 0], distance)
        ) / ((WINDOW_LENGTH - 1) / SAMPLE_HZ)
        choices = walking[valid]
        if not np.isfinite(speed).all():
            raise ValueError(f"Invalid ULISS reference speed in {run}")
        all_windows.extend(zip(speed, choices))
        results[run.name] = dict(
            windows=len(choices), walking_windows=int(choices.sum())
        )
    all_windows.sort(key=lambda item: item[0])
    slow = all_windows[: len(all_windows) // 4]
    return dict(
        routes=results,
        slowest_quarter=dict(
            windows=len(slow),
            walking_windows=sum(int(walking) for _, walking in slow),
            max_reference_speed_mps=float(slow[-1][0]),
        ),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shakeunlock", type=Path)
    parser.add_argument("hapt_zip", type=Path)
    parser.add_argument("uliss", type=Path)
    parser.add_argument("--aetron-trials", type=Path)
    args = parser.parse_args()
    baseline = (
        json.loads(args.aetron_trials.read_text()) if args.aetron_trials else None
    )
    print(
        json.dumps(
            {
                "shakeunlock": shake_report(args.shakeunlock, baseline),
                "hapt": hapt_report(args.hapt_zip),
                "uliss": uliss_report(args.uliss),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
