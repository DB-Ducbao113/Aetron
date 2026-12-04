"""Prepare exposed Walking diagnostics without fitting or reading protected data."""

import argparse
import csv
import json
from pathlib import Path

import joblib
import numpy as np
from scipy import signal

from .p17_faithful_reproduction import (
    HOP_N, SAMPLE_HZ, WINDOW_N, extract_p17_21_features, preprocess_p17_9d,
)
from .run_empirical_dev_val import _parse_time_val, _read_citius_csv, _read_citius_gt_binary
from .walking_coverage import CITIUS, SHAKE, load_json, verify_files

MODELS = ("p17_transfer_disjoint_svm", "c1_aetron_adapt_rf40")
MAX_GAP_US = 500_000


def export_models(svm, forest):
    scaler, estimator = [entry[1] for entry in svm.steps]
    assert estimator.kernel == "rbf" and list(estimator.classes_) == list(forest.classes_) == [0, 1]
    return {
        "svm": dict(mean=scaler.mean_.tolist(), scale=scaler.scale_.tolist(), gamma=estimator._gamma,
                    support=estimator.support_vectors_.tolist(),
                    weights=estimator.dual_coef_[0].tolist(), intercept=float(estimator.intercept_[0])),
        "forest": [
            dict(left=tree.children_left.tolist(), right=tree.children_right.tolist(),
                 feature=tree.feature.tolist(), threshold=tree.threshold.tolist(),
                 walk=(tree.value[:, 0, 1] / tree.value[:, 0, :].sum(axis=1)).tolist())
            for tree in (estimator.tree_ for estimator in forest.estimators_)
        ],
        "sos": signal.butter(10, 3, fs=SAMPLE_HZ, output="sos").tolist(),
    }


def write_line(file, obj):
    file.write(json.dumps(obj, separators=(",", ":"), allow_nan=False) + "\n")


def channel_us(ts, values, origin=0, scale=1e6):
    return np.rint((ts - origin) * scale).astype(np.int64), values


def grid_align(channel, grid):
    stamp, xyz = channel
    aligned = np.column_stack([np.interp(grid, stamp, xyz[:, axis]) for axis in range(3)])
    right = np.minimum(np.searchsorted(stamp, grid), len(stamp) - 1)
    left = np.maximum(right - 1, 0)
    good = (grid >= stamp[0]) & (grid <= stamp[-1])
    good &= (grid == stamp[right]) | (stamp[right] - stamp[left] < MAX_GAP_US)
    return aligned, stamp[right], good


def diagnostic_windows(acc, gyro, accq, models, capture_parity):
    if not len(acc[0]) or not len(gyro[0]):
        return [], None
    start = max(acc[0][0], gyro[0][0])
    stop = min(acc[0][-1], gyro[0][-1])
    grid = np.arange(start, stop, 10_000, dtype=np.int64)
    if len(grid) < WINDOW_N:
        return [], None
    a, a_ready, a_good = grid_align(acc, grid)
    g, g_ready, g_good = grid_align(gyro, grid)
    q = None
    ready = np.maximum(a_ready, g_ready)
    good = a_good & g_good
    if accq is not None and len(accq[0]) >= 50 and accq[0][0] <= start + MAX_GAP_US and accq[0][-1] >= stop - MAX_GAP_US:
        q, q_ready, q_good = grid_align(accq, grid)
        ready = np.maximum(ready, q_ready)
        good &= q_good
    centered = preprocess_p17_9d(a, g, acc_earth=q)
    windows = []
    features = []
    for index in range(0, len(grid) - WINDOW_N + 1, HOP_N):
        end = index + WINDOW_N
        available = max(grid[end - 1], ready[index:end].max())
        windows.append([int(grid[end - 1]), int(available), None, None, None])
        if good[index:end].all():
            features.append((len(windows) - 1, extract_p17_21_features(centered[index:end])))
    if features:
        batch = np.stack([row for _, row in features])
        svm, forest = models
        svm_scores = svm.decision_function(batch)
        rf_scores = forest.predict_proba(batch)[:, 1]
        svm_labels, rf_labels = svm.predict(batch), forest.predict(batch)
        for i, (index, row) in enumerate(features):
            windows[index][2:] = [row.tolist(), [float(svm_scores[i]), float(rf_scores[i])],
                                  [int(svm_labels[i]), int(rf_labels[i])]]
    parity = None
    if capture_parity and features:
        end = min(len(a), 3 * WINDOW_N)
        parity = dict(acc=a[:end].tolist(), gyro=g[:end].tolist(),
                      accq=None if q is None else q[:end].tolist(),
                      centered=centered[:end].tolist())
    return windows, parity


def shake_metadata(file):
    phones = {"GTI9505", "XT1032"}
    with file.open(encoding="utf-8-sig", newline="") as stream:
        rows = {}
        for row in csv.DictReader(stream):
            if row["device_Model"] not in phones:
                continue
            key = tuple(row[field] for field in
                        ("subject_ID", "try_ID", "device_Model", "experimental_Hand", "experimentalPosture"))
            if key in rows:
                raise ValueError(f"Duplicate ShakeUnlock metadata key: {key}")
            rows[key] = row["file_Name"]
    return rows


def shake_channel(file):
    if not file.is_file() or not file.stat().st_size:
        return np.array([]), np.empty((0, 3))
    rows = np.loadtxt(file, ndmin=2)
    if rows.shape[1] != 4 or not np.isfinite(rows).all():
        raise ValueError(f"Invalid ShakeUnlock channel: {file}")
    # Match the frozen Oak replay by retaining the first row for each device tick.
    stamps, indices = np.unique(rows[:, 0], return_index=True)
    return stamps, rows[indices, 1:4]


def citius_channel(directory, name):
    files = list(directory.glob(f"*@{name}.csv"))
    if len(files) > 1:
        raise ValueError(f"Ambiguous {name}: {directory}")
    return _read_citius_csv(files[0]) if files else (np.array([]), np.empty((0, 3)))


def citius_reference(directory, origin):
    binary, = directory.glob("*@GTBinary.csv")
    t, y = _read_citius_gt_binary(binary)
    gt, = directory.glob("*@GT.csv")
    with gt.open(encoding="utf-8-sig", newline="") as stream:
        peaks = []
        for row in csv.DictReader(stream):
            peak = _parse_time_val(row["global_time_peak"])
            valley = _parse_time_val(row["global_time_valley"])
            if peak is None or valley is None or not 0 <= valley - peak < 1:
                return None, "invalid peak/valley timestamps"
            peaks.append(round((peak - origin) * 1e6))
    stamp = np.rint((t - origin) * 1e6).astype(int)
    if not peaks or min(peaks) < stamp[0] or max(peaks) > stamp[-1] or len(set(peaks)) != len(peaks):
        return None, "empty, duplicate, or out-of-reference step peaks"
    # Keep only recordings whose step peaks agree with the published Walking reference.
    cuts = np.flatnonzero(np.diff(y)) + 1
    starts = stamp[np.r_[0, cuts]]
    states = y[np.r_[0, cuts]]
    if not np.all(states[np.searchsorted(starts, peaks, side="right") - 1] == 1):
        return None, "foot step peaks disagree with GTBinary walking state"
    outside = [int(point) for point, state in zip(starts[1:], states[1:]) if state == 0]
    return dict(peaks=sorted(peaks), walking_end_us=outside, from_us=int(stamp[0]),
                until_us=int(stamp[-1]), binary_changes=np.column_stack((starts, states)).tolist()), None


def pack(id_, dataset, user, acc, gyro, accq, models, parity, **truth):
    windows, sample = diagnostic_windows(acc, gyro, accq, models, parity)
    return dict(id=id_, dataset=dataset, user=user, samples=np.column_stack(acc).tolist(),
                windows=windows, parity=sample, **truth)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    args = parser.parse_args()
    args.work.mkdir(parents=True, exist_ok=True)
    fingerprints = load_json("v2_manifest_20261202.json")["frozen_model_hashes"]
    verify_files(Path("."), {name: fingerprints[name] for name in MODELS})
    models = [joblib.load(fingerprints[name]["path"]) for name in MODELS]
    with (args.work / "models.json").open("w", encoding="utf-8") as stream:
        write_line(stream, export_models(*models))
    splits = load_json("CITIUS_SPLIT_CUSTODY_MANIFEST_20261202.json")["splits"]
    protected = set(splits["protected_z3"]["participants"])
    shake_acc = shake_metadata(SHAKE / "metadata.csv")
    shake_gyro = shake_metadata(SHAKE / "metadata_gyroscope.csv")
    with (args.work / "records.jsonl").open("w", encoding="utf-8") as stream:
        for index, (key, name) in enumerate(sorted(shake_acc.items())):
            acc = shake_channel(SHAKE / "acceleration" / name)
            gyro = shake_channel(SHAKE / "gyroscope" / shake_gyro.get(key, "absent"))
            origin = acc[0][0]
            write_line(stream, pack(name, f"shake_{key[-1]}", key[0],
                                    channel_us(*acc, origin, 1000), channel_us(*gyro, origin, 1000),
                                    None, models, index == 0, gyro_samples=len(gyro[0])))
        for name in ("development", "validation"):
            parity_done = False
            for key in splits[name]["recordings"]:
                user = key.split("/")[1]
                if user in protected:
                    raise ValueError("Protected participant in diagnostic input")
                folder = CITIUS / key.replace(":", "_")
                acc = citius_channel(folder, "main_ACC")
                gyro = citius_channel(folder, "main_GYRO")
                if not len(acc[0]) or len(gyro[0]) < 50:
                    continue
                origin = acc[0][0]
                q = citius_channel(folder, "main_ACCQ")
                reference, exclusion = citius_reference(folder, origin)
                record = pack(key, f"citius_{name}", user, channel_us(*acc, origin),
                              channel_us(*gyro, origin), channel_us(*q, origin), models,
                              not parity_done, gyro_samples=len(gyro[0]), reference=reference,
                              reference_exclusion=exclusion)
                parity_done |= record["parity"] is not None
                write_line(stream, record)


if __name__ == "__main__":
    main()
