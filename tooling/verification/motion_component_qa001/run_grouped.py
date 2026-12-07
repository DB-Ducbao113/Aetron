#!/usr/bin/env python3
"""Grouped ShakeUnlock/HAPT IMU-only screening (preregistered 2026-12-07).

Read-only raw datasets; outputs only derived classifications and digests.
Not a step detector, packet reconstruction, native validator implementation, or
physical fitness accuracy estimate. See QA001_COMPONENT_GROUPED_PREREG_20261207.md.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import math
import platform
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile

import numpy as np


G = 9.80665
GAP_MS = 120.0
WINDOW_MS = 2500.0
SUPPORT_MS = 6250.0
HOP_MS = 1250.0
VALID_SHAKE_SUBJECTS = set(range(1, 8)) | set(range(9, 31))
SHAKE_DEVICES = {"GTI9505", "XT1032"}


def candidates():
    arms = [("A0", "none", 0.0, False, 6250)]
    arms.append(("FROZEN", "gyro", 7.5, True, 6250))
    for family, coupled in (("GYRO", False), ("COUPLED", True)):
        for rms in (1.0, 2.5, 5.0, 7.5):
            for ms in (2500, 6250):
                arms.append((f"{family}_{rms:g}_{ms}", "gyro", rms, coupled, ms))
    for variation in (1.0, 3.0, 6.0):
        for ms in (2500, 6250):
            arms.append((f"ACC_{variation:g}_{ms}", "acc", variation, False, ms))
    return arms


ARMS = candidates()


def split_for_subject(subject: int) -> str:
    return {0: "train", 1: "train", 2: "train", 3: "validation", 4: "diagnostic"}[subject % 5]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for block in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def read_shake(path: Path) -> tuple[np.ndarray, int]:
    x = np.loadtxt(path, delimiter="\t", ndmin=2)
    if x.shape[1] != 4 or len(x) < 2 or not np.isfinite(x).all():
        raise ValueError("invalid_shape_or_nonfinite")
    # Existing Aetron ShakeUnlock parser discards non-increasing *samples*.
    # Preserve its measured time grid and count drops; do not interpolate.
    keep = np.concatenate(([True], x[1:, 0] > np.maximum.accumulate(x[:-1, 0])))
    discarded = int(np.count_nonzero(~keep))
    retained = x[keep]
    if len(retained) < 2:
        raise ValueError("less_than_two_ordered_samples")
    return retained, discarded


def complete_feature(acc: np.ndarray, gyro: np.ndarray, start: float, end: float):
    """Mirrors the source window completeness / variance math on raw SI inputs."""
    extracts = []
    for array in (acc, gyro):
        if array[0, 0] > start or array[-1, 0] < end:
            return None
        first = int(np.searchsorted(array[:, 0], start, side="left"))
        last = int(np.searchsorted(array[:, 0], end, side="left"))
        if first < 0 or last >= len(array) or last - first < 30:
            return None
        if array[last - 1, 0] - array[first, 0] < WINDOW_MS - GAP_MS:
            return None
        previous = max(first - 1, 0)
        if np.any(np.diff(array[previous : last + 1, 0]) > GAP_MS):
            return None
        extracts.append(array[first:last, 1:4])
    a, g = extracts
    variance = float(np.sqrt(np.mean(np.sum((a - np.mean(a, axis=0)) ** 2, axis=1))))
    gyro_rms = float(np.sqrt(np.mean(np.sum(g * g, axis=1))))
    acc_norm = np.linalg.norm(a, axis=1)
    acc_mag_std = float(np.std(acc_norm))
    return {"gyro_rms": gyro_rms, "acc_variation": variance, "acc_mag_std": acc_mag_std}


def extract_windows(acc: np.ndarray, gyro: np.ndarray, anchor: float):
    # Enforce the full first 6.25 s with only origin-anchored feature positions.
    end = anchor + SUPPORT_MS
    starts = (anchor, anchor + HOP_MS, anchor + 2 * HOP_MS, anchor + 3 * HOP_MS)
    features = [complete_feature(acc, gyro, x, x + WINDOW_MS) for x in starts]
    # Source validator additionally checks end-window, equivalent to last start.
    tail = complete_feature(acc, gyro, end - WINDOW_MS, end)
    if any(item is None for item in features) or tail is None:
        return None
    features.append(tail)
    return features


def support_failure_reason(acc: np.ndarray, gyro: np.ndarray, anchor: float) -> str:
    """Explain coverage failures without changing the preregistered predicates."""
    end = anchor + SUPPORT_MS
    for name, stream in (("acc", acc), ("gyro", gyro)):
        if stream[0, 0] > anchor or stream[-1, 0] < end:
            return f"{name}_insufficient_duration_or_edge"
        for offset in (0, 1250, 2500, 3750):
            first = int(np.searchsorted(stream[:, 0], anchor + offset))
            last = int(np.searchsorted(stream[:, 0], anchor + offset + WINDOW_MS))
            if last >= len(stream) or last - first < 30:
                return f"{name}_too_sparse"
            if stream[last - 1, 0] - stream[first, 0] < WINDOW_MS - GAP_MS:
                return f"{name}_insufficient_sample_span"
            previous = max(first - 1, 0)
            if np.any(np.diff(stream[previous : last + 1, 0]) > GAP_MS):
                return f"{name}_gap_over_120ms"
    return "other_incomplete_6250ms_capture"


def predict(arm, features) -> int | None:
    name, family, minimum, coupled, persistence = arm
    if features is None:
        return None
    if family == "none":
        return 0
    active = features if persistence == 6250 else [features[-1]]
    for f in active:
        if family == "gyro":
            if f["gyro_rms"] < minimum:
                return 0
            if coupled and f["gyro_rms"] < 0.35 * f["acc_variation"]:
                return 0
        elif f["acc_variation"] < minimum:
            return 0
    return 1


def shake_cases(root: Path):
    with (root / "metadata.csv").open(newline="") as fh:
        rows = list(csv.DictReader(fh))
    for row in rows:
        if row["device_Model"] not in SHAKE_DEVICES:
            continue
        subject = int(row["subject_ID"])
        if subject not in VALID_SHAKE_SUBJECTS:
            continue
        filename = row["file_Name"]
        key = f"S_{subject:03d}_{row['try_ID']}"
        source = {"dataset": "ShakeUnlock", "subject": subject,
                  "split": split_for_subject(subject), "id": key,
                  "label": "shake", "stratum": row["experimentalPosture"],
                  "device": row["device_Model"],
                  "dropped_acc": 0, "dropped_gyro": 0}
        a_path = root / "acceleration" / filename
        g_path = root / "gyroscope" / filename.replace("-Accel-", "-Gyro-")
        if not a_path.is_file() or not g_path.is_file():
            yield {**source, "reason": "missing_matched_acc_or_gyro", "features": None}
            continue
        try:
            a, dropped_acc = read_shake(a_path)
            g, dropped_gyro = read_shake(g_path)
            source["dropped_acc"], source["dropped_gyro"] = dropped_acc, dropped_gyro
            anchor = max(float(a[0, 0]), float(g[0, 0]))
            windows = extract_windows(a, g, anchor)
            reason = ("ELIGIBLE" if windows is not None
                      else support_failure_reason(a, g, anchor))
        except (ValueError, OSError) as exc:
            reason, windows = str(exc).splitlines()[0], None
        yield {**source, "reason": reason, "features": windows}


def load_hapt_stream(zf: ZipFile, filename: str, multiplier: float) -> np.ndarray:
    values = np.loadtxt(io.BytesIO(zf.read(filename)), ndmin=2)
    if values.ndim != 2 or values.shape[1] != 3 or not np.isfinite(values).all():
        raise ValueError("invalid_hapt_raw_stream")
    times = np.arange(len(values), dtype=np.float64) * 20.0
    return np.column_stack((times, values * multiplier))


def hapt_cases(zip_path: Path):
    with ZipFile(zip_path, "r") as zf:
        labels = np.loadtxt(io.BytesIO(zf.read("RawData/labels.txt")), dtype=np.int64, ndmin=2)
        names = set(zf.namelist())
        previous_id, a, g, error = None, None, None, ""
        for exp, subject, activity, one_based_start, inclusive_end in labels:
            if activity not in (1, 2, 3, 4, 5, 6):
                continue
            label = "locomotion" if activity <= 3 else "stationary"
            source = {"dataset": "HAPT", "subject": int(subject),
                      "split": split_for_subject(int(subject)),
                      "id": f"H_{exp:02d}_{one_based_start}_{inclusive_end}",
                      "label": label, "stratum": str(int(activity)), "device": "waist_samsung_s2",
                      "dropped_acc": 0, "dropped_gyro": 0}
            if exp != previous_id:
                previous_id = exp
                a_path = f"RawData/acc_exp{exp:02d}_user{subject:02d}.txt"
                g_path = f"RawData/gyro_exp{exp:02d}_user{subject:02d}.txt"
                try:
                    if a_path not in names or g_path not in names:
                        raise ValueError("missing_hapt_acc_or_gyro")
                    a = load_hapt_stream(zf, a_path, G)
                    g = load_hapt_stream(zf, g_path, 1.0)
                    if len(a) != len(g):
                        raise ValueError("hapt_stream_length_mismatch")
                    error = ""
                except (ValueError, KeyError) as exc:
                    error, a, g = str(exc), None, None
            if error:
                yield {**source, "reason": error, "features": None}
                continue
            # Publisher: inclusive 1-based boundaries in the 50Hz sample sequence.
            if one_based_start < 1 or inclusive_end > len(a) or one_based_start > inclusive_end:
                yield {**source, "reason": "hapt_invalid_label_bounds", "features": None}
                continue
            start_index = int(one_based_start) - 1
            end_index = int(inclusive_end)
            if (end_index - start_index - 1) * 20 < SUPPORT_MS:
                yield {**source, "reason": "short_hapt_label_bout", "features": None}
                continue
            anchor = float(a[start_index, 0])
            # Restrict to one labeled activity bout so no transition leaks in.
            windows = extract_windows(a[start_index:end_index], g[start_index:end_index], anchor)
            yield {**source, "reason": "ELIGIBLE" if windows else "incomplete_6250ms_capture",
                   "features": windows}


def metrics(cases, predictions):
    cohorts = defaultdict(list)
    for case in cases:
        cohorts[(case["dataset"], case["split"], case["label"], case["stratum"])].append(case)
        cohorts[(case["dataset"], case["split"], case["label"], "ALL")].append(case)
    lookup = {(x["id"], x["arm"]): x["reject"] for x in predictions}
    output = []
    for (dataset, split, label, stratum), sample in sorted(cohorts.items()):
        eligible = [x for x in sample if x["reason"] == "ELIGIBLE"]
        for arm in ARMS:
            values = [lookup[(case["id"], arm[0])] for case in eligible]
            yes = sum(x == 1 for x in values)
            per_person = defaultdict(list)
            for case, outcome in zip(eligible, values):
                per_person[case["subject"]].append(outcome)
            macro = (sum(sum(v) / len(v) for v in per_person.values()) / len(per_person)
                     if per_person else None)
            output.append({"dataset": dataset, "split": split, "label": label,
                           "stratum": stratum, "arm": arm[0], "total": len(sample),
                           "eligible": len(eligible), "excluded": len(sample) - len(eligible),
                           "subjects": len(per_person), "rejected": yes,
                           "reject_fraction": yes / len(eligible) if eligible else None,
                           "subject_macro_reject_fraction": macro})
    return output


def diagnostic_choice(summary):
    lookup = {(r["dataset"], r["split"], r["label"], r["stratum"], r["arm"]): r
              for r in summary}
    feasible = []
    for arm in ARMS:
        shake = lookup.get(("ShakeUnlock", "validation", "shake", "ALL", arm[0]))
        walk = lookup.get(("HAPT", "validation", "locomotion", "ALL", arm[0]))
        if not shake or not walk or min(shake["eligible"], walk["eligible"]) == 0:
            continue
        if walk["reject_fraction"] <= 0.05:
            feasible.append((shake["reject_fraction"], arm[0]))
    if not feasible:
        return "NO_ELIGIBLE_ARM"
    max_reject = max(x[0] for x in feasible)
    return sorted(arm for value, arm in feasible if value == max_reject)[0]


def write_csv(path: Path, rows):
    if not rows:
        raise ValueError("No rows available to export")
    with path.open("w", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shake", type=Path, required=True)
    parser.add_argument("--hapt-zip", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if not (args.shake / "metadata.csv").is_file() or not args.hapt_zip.is_file():
        raise SystemExit("NOT_SUPPORTED: raw ShakeUnlock metadata or HAPT original ZIP is missing")
    args.out.mkdir(parents=True, exist_ok=True)
    cases = list(shake_cases(args.shake)) + list(hapt_cases(args.hapt_zip))
    if len(cases) < 50:
        raise SystemExit("Insufficient original trials; report coverage, do not compute a rate")
    case_rows, predictions = [], []
    for case in cases:
        f = case.pop("features")
        case_rows.append({**case, "first_window_gyro_rms": f[0]["gyro_rms"] if f else None,
                          "first_window_acc_variation": f[0]["acc_variation"] if f else None,
                          "last_window_gyro_rms": f[-1]["gyro_rms"] if f else None,
                          "last_window_acc_variation": f[-1]["acc_variation"] if f else None,
                          "last_window_acc_mag_std": f[-1]["acc_mag_std"] if f else None})
        for arm in ARMS:
            predictions.append({"id": case["id"], "dataset": case["dataset"],
                                "split": case["split"], "label": case["label"],
                                "arm": arm[0], "reject": predict(arm, f)})
    summary = metrics(cases, predictions)
    choice = diagnostic_choice(summary)
    hashes = {name: sha256(path) for name, path in {
        "shake_acceleration_archive": args.shake / "acceleration.7z",
        "shake_gyroscope_archive": args.shake / "gyroscope.7z",
        "shake_metadata": args.shake / "metadata.csv",
        "shake_gyro_metadata": args.shake / "gyroscope_metadata.csv",
        "hapt_zip": args.hapt_zip,
    }.items() if path.is_file()}
    reason_count = defaultdict(int)
    for case in cases:
        reason_count[(case["dataset"], case["reason"])] += 1
    manifest = {"experiment": "QA001_COMPONENT_GROUPED_PREREG_20261207",
                "policy": "preregistered_non_native_component_screening_only",
                "python": platform.python_version(), "numpy": np.__version__,
                "source_sha256": hashes, "cases": len(cases), "arms": [x[0] for x in ARMS],
                "support_reasons": [{"dataset": a, "reason": b, "count": v}
                                    for (a, b), v in sorted(reason_count.items())],
                "diagnostic_choice_validation_only": choice,
                "unsupported": ["native_false_steps_per_min", "true_step_recall",
                                "individual_step_time", "native_packet_ownership",
                                "treadmill_distance", "gyro_native_clock_alignment",
                                "physical_ios_android", "record_persistence_signed_worker"]}
    write_csv(args.out / "cases.csv", case_rows)
    write_csv(args.out / "predictions.csv", predictions)
    write_csv(args.out / "summary.csv", summary)
    (args.out / "receipt.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"counts": manifest["support_reasons"], "choice": choice,
                      "cases": len(cases), "arms": len(ARMS)}, indent=2))


if __name__ == "__main__":
    main()
