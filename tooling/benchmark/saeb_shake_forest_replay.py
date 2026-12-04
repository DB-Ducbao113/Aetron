"""External-data evaluation of the random-forest approach from Saeb et al."""

import argparse
from collections import Counter
import csv
import io
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import GroupShuffleSplit


FREQUENCY = 50
FRAME = 200
HOP = 50
GRAVITY = 9.81  # HAPT publishes acceleration in g.
HANDHELD_PHONES = {"GTI9505", "XT1032"}


def frames(signal):
    if len(signal) < FRAME:
        return np.empty((0, FRAME, 3))
    return np.lib.stride_tricks.sliding_window_view(signal, FRAME, axis=0)[
        ::HOP
    ].transpose(0, 2, 1)


def standardized(window):
    shifted = window - window.mean(axis=1, keepdims=True)
    std = shifted.std(axis=1, keepdims=True)
    return np.divide(shifted, std, out=np.zeros_like(shifted), where=std > 0)


def features(window):
    # Saeb Table 1, omit the unspecified overall mean and correlation definitions.
    z = standardized(window)
    derivative = np.diff(window, axis=1) * FREQUENCY
    dz = standardized(derivative)
    frequencies = np.abs(np.fft.rfft(window, axis=1)[:, 1:20, :])
    return np.concatenate(
        [
            window.mean(axis=1),
            np.abs(window).mean(axis=1),
            np.sqrt(np.square(window).mean(axis=1)),
            window.std(axis=1),
            np.power(z, 3).mean(axis=1),
            np.power(z, 4).mean(axis=1),
            derivative.mean(axis=1),
            derivative.std(axis=1),
            np.power(dz, 3).mean(axis=1),
            np.power(dz, 4).mean(axis=1),
            window.min(axis=1),
            window.max(axis=1),
            np.abs(window).min(axis=1),
            np.abs(window).max(axis=1),
            *((((z >= left) & (z < left + 1)).sum(axis=1)) for left in range(-3, 3)),
            frequencies.reshape(len(window), 57),
        ],
        axis=1,
    )


def recording(accel, gyro):
    return np.column_stack((features(frames(accel)), features(frames(gyro))))


def align(accel, gyro):
    unique = []
    for samples in (accel, gyro):
        _, indices = np.unique(samples[:, 0], return_index=True)
        unique.append(samples[indices])
    start = max(s[0, 0] for s in unique)
    end = min(s[-1, 0] for s in unique)
    grid = np.arange(start, end + 1e-8, 1 / FREQUENCY)
    return [
        np.column_stack(
            [np.interp(grid, sample[:, 0], axis) for axis in sample[:, 1:].T]
        )
        for sample in unique
    ]


def timed_recording(accel, gyro):
    # Do not interpolate 4-second classification windows across entire
    # missing 4-second intervals in either sensor.
    parts = []
    for sensor in (accel, gyro):
        gaps = np.flatnonzero(np.diff(sensor[:, 0]) >= FRAME / FREQUENCY) + 1
        parts.append(np.split(sensor, gaps))
    return np.concatenate(
        [
            recording(*align(a, g))
            for a in parts[0]
            for g in parts[1]
            if min(a[-1, 0], g[-1, 0]) >= max(a[0, 0], g[0, 0])
        ]
        or [np.empty((0, 234))]
    )


def shake_pair(entry):
    keys = (
        "subject_ID",
        "try_ID",
        "device_Model",
        "experimental_Hand",
        "experimentalPosture",
        "watch_Facing",
    )
    return tuple(entry[key] for key in keys)


def shake_segments(root):
    with (root / "metadata.csv").open() as file:
        acceleration = {
            shake_pair(row): row["file_Name"] for row in csv.DictReader(file)
        }
    with (root / "gyroscope_metadata.csv").open() as file:
        for entry in csv.DictReader(file):
            key = shake_pair(entry)
            if entry["device_Model"] not in HANDHELD_PHONES:
                continue
            accel = np.loadtxt(root / "acceleration" / acceleration[key], ndmin=2)
            gyro = np.loadtxt(root / "gyroscope" / entry["file_Name"], ndmin=2)
            accel[:, 0] /= 1000
            gyro[:, 0] /= 1000
            rows = timed_recording(accel, gyro)
            if len(rows):
                yield (
                    entry["device_Model"],
                    entry["subject_ID"],
                    entry["experimentalPosture"],
                    rows,
                )


def hapt_segments(path):
    with ZipFile(path) as archive:

        def read(name):
            return np.loadtxt(io.BytesIO(archive.read(name)))

        test_ids = set(read("Test/subject_id_test.txt").astype(int))
        labels = read("RawData/labels.txt").astype(int)
        for experiment, subject in sorted(set(map(tuple, labels[:, :2]))):
            name = f"exp{experiment:02}_user{subject:02}.txt"
            accel = read(f"RawData/acc_{name}") * GRAVITY
            gyro = read(f"RawData/gyro_{name}")
            for _, _, activity, first, last in labels[
                (labels[:, 0] == experiment) & (labels[:, 1] == subject)
            ]:
                if activity not in range(1, 7):
                    continue
                rows = recording(accel[first - 1 : last], gyro[first - 1 : last])
                if len(rows):
                    yield subject in test_ids, activity, rows


def uliss_segments(root):
    for run in sorted(root.glob("S*/TEST_*")):
        refs = np.loadtxt(
            run / "ground_truth/stride_instants.csv",
            delimiter=",",
            skiprows=1,
            usecols=(1,),
            ndmin=1,
        )
        samples = []
        for sensor in ("acceleration", "rotation"):
            data = np.loadtxt(
                run / f"raw_measurement/{sensor}.csv", delimiter=",", skiprows=1
            )
            gps_seconds = data[:, 0] + data[:, 1] * 1e-9
            span = (gps_seconds >= refs[0]) & (gps_seconds <= refs[-1])
            samples.append(np.column_stack((gps_seconds[span], data[span, 2:])))
        yield run.name, timed_recording(*samples)


def summary(forest, batches):
    report = Counter()
    for rows in batches:
        votes = np.zeros(len(rows), dtype=int)
        for tree in forest.estimators_:
            votes += tree.predict(rows).astype(int)
        report["trials"] += 1
        report["walking_trials"] += bool((votes > 100).any())
        report["windows"] += len(rows)
        report["walking_windows"] += int((votes > 100).sum())
        report["tied_windows"] += int((votes == 100).sum())
    return report


def fit(training, count_per_class):
    rng = np.random.default_rng(0)
    features = []
    for label in (False, True):
        candidates = np.concatenate([x for y, x in training if y == label])
        index = rng.choice(len(candidates), count_per_class, replace=True)
        features.append(candidates[index])
    model = RandomForestClassifier(
        n_estimators=200,
        max_features=16,
        criterion="entropy",
        n_jobs=-1,
        random_state=0,
    )
    labels = np.repeat([0, 1], count_per_class)
    return model.fit(np.concatenate(features), labels)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shakeunlock", type=Path)
    parser.add_argument("hapt_zip", type=Path)
    parser.add_argument("uliss", type=Path)
    args = parser.parse_args()
    shake = list(shake_segments(args.shakeunlock))
    hapt = list(hapt_segments(args.hapt_zip))
    uliss = list(uliss_segments(args.uliss))
    groups = [subject for _, subject, _, _ in shake]
    split = GroupShuffleSplit(n_splits=1, test_size=1 / 3, random_state=0)
    train, test = next(split.split(shake, groups=groups))
    shake_train = [shake[i] for i in train]
    shake_test = [shake[i] for i in test]
    normal = [(activity <= 3, data) for held, activity, data in hapt if not held]
    count_per_class = min(
        sum(len(x) for y, x in normal if y == label) for label in (False, True)
    )
    baseline = fit(normal, count_per_class)
    results = dict(
        train_shake_subjects=len({groups[i] for i in train}),
        test_shake_subjects=len({groups[i] for i in test}),
        shake_phones=sorted({phone for phone, _, _, _ in shake}),
    )
    expert = fit(normal + [(False, x) for _, _, _, x in shake_train], count_per_class)
    for method, model in (("ordinary_only", baseline), ("with_shake", expert)):
        results[method] = {
            "shake_standing": summary(
                model, (x for _, _, pose, x in shake_test if pose == "standing")
            ),
            "shake_sitting": summary(
                model, (x for _, _, pose, x in shake_test if pose == "sitting")
            ),
            "hapt_level_walking": summary(
                model, (x for held, activity, x in hapt if held and activity == 1)
            ),
            "uliss_held_walks": summary(model, (x for _, x in uliss)),
        }
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
