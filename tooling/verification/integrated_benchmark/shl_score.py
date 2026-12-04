"""Score archived SHL labels against timestamped Running Record outputs."""

import argparse
from collections import Counter, defaultdict
import csv
import json
from pathlib import Path
from statistics import median

from dataset import PRE, POST, sha256
from shl_archive import BASE, RELEASES

ARMS = ("pre", "post")
TASKS = ("gps_stationary", "terminal_moving", "iod_indoor")
METRICS = ("tp", "fp", "fn", "tn", "unknown_positive", "unknown_negative")
ACTIVITY = {0: "still", 1: "still", 2: "still", 3: "still", 4: "walk", 5: "walk", 6: "run"}
ENVIRONMENT = {0: False, 1: True, 2: False, 3: True, 4: False, 5: True}


def ratio(numerator, denominator):
    return numerator / denominator if denominator else None


def classification(counter):
    tp, fp, fn, tn, up, un = (counter[k] for k in METRICS)
    decided = tp + fp + fn + tn
    eligible = decided + up + un
    return {**{key: counter[key] for key in METRICS}, "eligible": eligible, "decided": decided,
            "coverage": ratio(decided, eligible), "precision": ratio(tp, tp + fp),
            "recall": ratio(tp, tp + fn + up), "f1": ratio(2 * tp, 2 * tp + fp + fn + up),
            "decided_recall": ratio(tp, tp + fn), "decided_f1": ratio(2 * tp, 2 * tp + fp + fn)}


def observe(counter, truth, prediction):
    if truth is None:
        return
    if prediction is None:
        counter["unknown_positive" if truth else "unknown_negative"] += 1
    elif truth:
        counter["tp" if prediction else "fn"] += 1
    else:
        counter["fp" if prediction else "tn"] += 1


def reference_at(labels, at_ms):
    matches = [code for start, end, code in labels if start <= at_ms < end]
    return matches[0] if len(matches) == 1 else None


def interval_contains(intervals, us):
    return any(start <= us < end for start, end in intervals)


def terminal_motion(intervals, epoch_us):
    if intervals is None:
        return None
    at = epoch_us - 500_000
    moving = interval_contains(intervals["moving"], at)
    stationary = interval_contains(intervals["stationary"], at)
    return moving if moving != stationary else None


def score_session(record, start, end, labels):
    states = {}
    for state in record.get("states", []):
        if state[0] in states or state[0] % 1_000_000:
            raise ValueError(f"Invalid state clock for {record['id']}")
        states[state[0]] = state
    counts = {task: Counter() for task in TASKS}
    availability = Counter()
    decisions = Counter()
    matched_gps = {}
    epochs = {"gps_stationary": {}, "iod_indoor": {}}
    intervals = record.get("motion_intervals")
    for t in range(11_000_000, (end - start) * 1000 + 1, 1_000_000):
        label_ms = start + t // 1000
        # Do not read across a boundary when the terminal midpoint and current
        # live observation refer to different independently labelled classes.
        fine = reference_at(labels, label_ms)
        midpoint_fine = reference_at(labels, label_ms - 500)
        activity = ACTIVITY.get(fine)
        midpoint_activity = ACTIVITY.get(midpoint_fine)
        _, stationary, paused, lane, hint, iod, sensors = states.get(t, [t, None, None, None, None, None, None])
        motion = terminal_motion(intervals, t)
        stationary_truth = (activity == "still") if activity else None
        indoor_truth = ENVIRONMENT.get(fine)
        indoor_prediction = (iod == "indoor") if iod in {"indoor", "outdoor"} else None
        observe(counts["gps_stationary"], stationary_truth, stationary)
        observe(counts["terminal_moving"], (midpoint_activity != "still") if midpoint_activity else None, motion)
        observe(counts["iod_indoor"], indoor_truth, indoor_prediction)
        if stationary_truth is not None and stationary is not None:
            matched_gps[t] = (stationary_truth, stationary)
        epochs["gps_stationary"][t] = (stationary_truth, stationary)
        epochs["iod_indoor"][t] = (indoor_truth, indoor_prediction)
        decisions[f"activity:{activity or 'unscored'}"] += 1
        decisions[f"lane:{lane or 'missing'}"] += 1
        decisions[f"activity_lane:{activity or 'unscored'}:{lane or 'missing'}"] += 1
        decisions[f"hint:{hint or 'missing'}"] += 1
        decisions[f"iod:{iod or 'missing'}"] += 1
        if paused:
            decisions[f"auto_pause:{activity or 'unscored'}"] += 1
        for name, available in (sensors or {}).items():
            availability[name] += int(available)
    client, worker = record.get("client"), record.get("worker")
    terminal = {"client": client is not None, "worker": worker is not None,
                "isar": client is not None and client["storage"] == "isar_readback",
                "gps_rows": client["gps_raw_count"] if client else None,
                "step_rows": client["step_raw_count"] if client else None,
                "metric_steps": client["steps"] if client else None,
                "sessions_with_metric_steps": client["steps"] > 0 if client else None,
                "xu_observations": client.get("xu_observations") if client else None,
                "auto_pause_entries": record.get("auto_pause_entries"),
                "distance_mm_agreement": worker.get("equal_at_mm") if worker else None,
                "moving_agreement": client["moving_s"] == worker["moving_s"] if client and worker else None,
                "duration_agreement": client["duration_s"] == worker["duration_s"] if client and worker else None,
                "steps_agreement": client["steps"] == worker["steps"] if client and worker else None}
    return counts, decisions, availability, terminal, matched_gps, epochs


def transitions(epochs):
    """Authored-boundary response proxy on known 1 Hz reference support."""
    counter = Counter()
    delays = []
    second = 1_000_000
    for t, (target, _) in epochs.items():
        if target is None:
            continue
        before = [epochs.get(t + i * second, (None, None)) for i in range(-10, 0)]
        after = [epochs.get(t + i * second, (None, None)) for i in range(30)]
        if any(truth is not (not target) for truth, _ in before) or any(truth is not target for truth, _ in after):
            continue
        counter["eligible"] += 1
        if before[-1][1] is target:
            counter["already_in_target"] += 1
            continue
        first = next((i for i, (_, prediction) in enumerate(after) if prediction is target), None)
        if first is None:
            counter["missed"] += 1
        else:
            counter["detected"] += 1
            delays.append(first)
    return counter, delays


def read_results(directories, arm, receipts):
    output = {}
    for directory in directories:
        path = directory / f"{arm}-results.jsonl"
        receipt_path = directory / f"{arm}-receipt.json"
        if not path.exists() and not receipt_path.exists():
            continue
        receipt = json.loads(receipt_path.read_text())
        if receipt["runtime_sha"] != {"pre": PRE, "post": POST}[arm] or receipt["host_result_sha256"] != sha256(path):
            raise ValueError(f"Invalid {arm} replay receipt for {directory}")
        receipts.append(receipt)
        with path.open() as stream:
            for line in stream:
                row = json.loads(line)
                if row["id"] in output:
                    raise ValueError(f"Duplicate {arm} replay row {row['id']}")
                output[row["id"]] = row
    return output


def source_coverage(manifest, archives):
    releases = {}
    for name, parts in RELEASES.items():
        rows = [r for r in manifest["records"] if r["release"] == name]
        placements = [files for row in rows for files in row["placements"].values()]
        objects = []
        for key, size in parts:
            path = archives / Path(key).name if archives else None
            local_size = path.stat().st_size if path and path.is_file() else None
            objects.append({"url": BASE + key, "expected_bytes": size,
                            "local_archive_bytes": local_size,
                            "complete_local_sha256": sha256(path) if local_size == size else None})
        releases[name] = {
            **manifest["archive_index"][name], "recording_directories": len(rows),
            "calendar_days": len({(r["person"], r["day"].removeprefix("m")) for r in rows}),
            "participants": len({r["person"] for r in rows}), "placements": len(placements),
            "main_reference_members": sum(bool(r["labels"]) for r in rows),
            "reference_grid_members": sum(r["label_grid_present"] for r in rows),
            "sensor_members": dict(Counter(sensor for files in placements for sensor in files)),
            "running_replay_jobs": sum(job["release"] == name for job in manifest["jobs"]),
            "archives": objects,
        }
    return {"releases": releases, "hip_overlaps_excluded": manifest["hip_overlaps"],
            "sensor_and_reference_support": {
                "runtime_inputs": ["raw accelerometer", "linear accelerometer", "gyro", "magnetometer",
                                   "pressure", "phone location and horizontal accuracy"],
                "labels": ["still", "walk", "run", "inside and outside on labelled Still and Walk"],
                "unavailable_reference": ["distance", "position", "speed", "GPS-loss distance",
                                          "steps", "cadence", "exercise Auto-Pause intent",
                                          "physical transition latency"],
                "unavailable_runtime_inputs": ["native pedometer and cadence", "phone speed and course",
                                               "Android-only optical, GNSS status, Wi-Fi and telephony on iOS"],
            }}


def score(manifest_path, input_dir, output, result_dirs, archives=None):
    manifest = json.loads(manifest_path.read_text())
    for directory in result_dirs:
        paths = [directory / f"{arm}-receipt.json" for arm in ARMS]
        if all(path.is_file() for path in paths):
            digests = {json.loads(path.read_text())["input_sha256"] for path in paths}
            if len(digests) != 1:
                raise ValueError(f"PRE and POST input receipts differ in {directory}")
    receipts = []
    replays = {arm: read_results(result_dirs, arm, receipts) for arm in ARMS}
    totals = {arm: {task: Counter() for task in TASKS} for arm in ARMS}
    strata = defaultdict(lambda: defaultdict(Counter))
    ownership = {arm: Counter() for arm in ARMS}
    sensors = {arm: Counter() for arm in ARMS}
    terminal_totals = {arm: Counter() for arm in ARMS}
    response = {arm: defaultdict(Counter) for arm in ARMS}
    delays = {arm: defaultdict(list) for arm in ARMS}
    matched = {arm: Counter() for arm in ARMS}
    lines = []
    input_counts = Counter()
    no_imu = []
    no_location = []
    for job in manifest["jobs"]:
        audit = input_dir / (job["id"] + "-input-audit.json")
        input_rows = {r["id"]: r for r in json.loads(audit.read_text())} if audit.exists() else {}
        for i, (start, end) in enumerate(job["windows"], 1):
            row_id = f"{job['id']}-{i:02d}"
            row = {"id": row_id, "release": job["release"], "participant": job["group"].split("-")[0],
                   "placement": job["placement"], "duration_s": (end - start) / 1000}
            if item := input_rows.get(row_id):
                input_counts.update(item["counts"])
                row.update(item["counts"])
                row.update({k: v for k, v in item.items() if k not in {"id", "counts"}})
                if not item["counts"]["raw"]:
                    no_imu.append(row_id)
                if not item["counts"]["gps"]:
                    no_location.append(row_id)
            comparisons = {}
            for arm in ARMS:
                record = replays[arm].pop(row_id, None)
                row[f"{arm}_available"] = record is not None
                if record is None:
                    continue
                counts, decisions, health, terminal, gps, epochs = score_session(record, start, end, job["labels"])
                comparisons[arm] = gps
                for task, counter in counts.items():
                    totals[arm][task].update(counter)
                    for dimension in ("participant", "placement"):
                        strata[arm, dimension, row[dimension]][task].update(counter)
                    row.update({f"{arm}_{task}_{key}": value for key, value in classification(counter).items()})
                for task, values in epochs.items():
                    if task == "iod_indoor" and arm == "pre":
                        continue
                    events, lags = transitions(values)
                    response[arm][task].update(events)
                    delays[arm][task].extend(lags)
                ownership[arm].update(decisions)
                sensors[arm].update(health)
                row.update({f"{arm}_{key}": value for key, value in terminal.items()})
                for side in ("client", "worker"):
                    payload = record.get(side)
                    if payload:
                        for field in ("distance_m", "duration_s", "moving_s", "steps"):
                            row[f"{arm}_{side}_{field}"] = payload[field]
                if client := record.get("client"):
                    row[f"{arm}_raw_step_sources"] = ",".join(client["step_sources"])
                terminal_totals[arm]["replayed"] += 1
                for key, value in terminal.items():
                    if value is not None:
                        terminal_totals[arm][key] += value
            if len(comparisons) == 2:
                for epoch in comparisons["pre"].keys() & comparisons["post"].keys():
                    for arm in ARMS:
                        observe(matched[arm], *comparisons[arm][epoch])
            lines.append(row)
    if any(replays.values()):
        raise ValueError("Results contain IDs outside the frozen cohort")
    if not lines:
        raise ValueError("Frozen protocol selected no running episodes")
    fix_intervals = [row["median_fix_gap_ms"] for row in lines if row.get("median_fix_gap_ms") is not None]
    summary = {"protocol": manifest["protocol"], "manifest_sha256": sha256(manifest_path), "receipts": receipts,
               "planned": len(lines), "input_windows": sum("motion_rows" in row for row in lines),
               "input_counts": dict(input_counts), "no_raw_imu_windows": len(no_imu),
               "no_phone_fix_windows": len(no_location),
               "timing": {
                   "motion_non10ms": sum(row.get("motion_non10ms") or 0 for row in lines),
                   "median_window_fix_interval_ms": median(fix_intervals) if fix_intervals else None,
                   "windows_fix_gap_above_2s": sum((row.get("max_fix_gap_ms") or 0) > 2000 for row in lines),
               },
               "classification": {arm: {task: classification(counts) for task, counts in vals.items()}
                                  for arm, vals in totals.items()},
               "common_gps_stationary_support": {arm: classification(data) for arm, data in matched.items()},
               "unsupported_arm_tasks": {"pre": ["terminal_moving", "iod_indoor"]},
               "unsupported_accuracy": dict.fromkeys(
                   ("distance", "position", "speed", "steps", "cadence", "gps_loss_distance",
                    "exercise_auto_pause", "physical_transition_latency")),
               "terminal": terminal_totals, "epochs": ownership, "iod_channels": sensors,
               "authored_boundary_proxy": {
                   arm: {task: {**counter, "median_observed_seconds": median(delays[arm][task]) if delays[arm][task] else None}
                         for task, counter in data.items()} for arm, data in response.items()},
               "strata": [{"arm": arm, "dimension": dim, "level": level,
                           **{task: classification(c) for task, c in counts.items()}}
                          for (arm, dim, level), counts in sorted(strata.items())]}
    output.mkdir(parents=True, exist_ok=True)
    with (output / "integrated_running_shl_sessions_20261203.csv").open("w", newline="") as stream:
        fields = list(dict.fromkeys(key for line in lines for key in line))
        writer = csv.DictWriter(stream, fieldnames=fields, restval="—", lineterminator="\n")
        writer.writeheader()
        writer.writerows({k: "—" if v is None else v for k, v in row.items()} for row in lines)
    (output / "integrated_running_shl_summary_20261203.json").write_text(json.dumps(summary, indent=2) + "\n")
    (output / "integrated_running_shl_coverage_20261203.json").write_text(
        json.dumps({**source_coverage(manifest, archives), "manifest_sha256": summary["manifest_sha256"]},
                   indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("inputs", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("replays", type=Path, nargs="+")
    parser.add_argument("--archives", type=Path)
    args = parser.parse_args()
    score(args.manifest, args.inputs, args.output, args.replays, args.archives)


if __name__ == "__main__":
    main()
