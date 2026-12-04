"""Score pinned host results against the frozen per-track wheel references."""

import argparse
from collections import Counter, defaultdict
import csv
import json
import math
from pathlib import Path
import statistics

from dataset import PRE, POST, sha256

METHODS = ("pre_client", "post_client", "pre_worker", "post_worker", "timed_walk")


def measurements(pairs):
    """Each row holds a positive reference and one estimate in metres."""
    if not pairs:
        return None
    errors = [estimate - reference for reference, estimate in pairs]
    percent = [100 * error / ref for error, (ref, _) in zip(errors, pairs)]

    def limits(series):
        if len(series) < 2:
            return None
        bias = statistics.mean(series)
        margin = 1.96 * statistics.stdev(series)
        return [bias - margin, bias + margin]

    return {
        "n": len(pairs), "mae_m": statistics.mean(map(abs, errors)),
        "rmse_m": math.sqrt(statistics.mean(x * x for x in errors)),
        "mape_pct": statistics.mean(map(abs, percent)), "bias_m": statistics.mean(errors),
        "bias_pct": statistics.mean(percent), "loa_m": limits(errors), "loa_pct": limits(percent),
    }


def distance(row, method):
    if method == "timed_walk":
        value = row["track"]["timed_walk_m"]
        return value if value is not None and value > 0 else None
    arm, stage = method.split("_")
    value = row[arm].get(stage, {}).get("distance_m")
    return value if isinstance(value, (int, float)) and math.isfinite(value) and value >= 0 else None


def method_summary(rows, method):
    pairs = [(row["track"]["reference_m"], value) for row in rows
             if (value := distance(row, method)) is not None]
    groups = defaultdict(list)
    for row in rows:
        value = distance(row, method)
        if value is not None:
            groups[row["track"]["participant"]].append(abs(value - row["track"]["reference_m"]))
    result = measurements(pairs)
    if result is not None:
        result["equal_participant_mae_m"] = statistics.mean(statistics.mean(g) for g in groups.values())
    return result


def common_rows(rows, methods):
    return [row for row in rows if all(distance(row, method) is not None for method in methods)]


def reconciliation(rows, arm):
    completed = [row[arm]["worker"] for row in rows if distance(row, arm + "_worker") is not None]
    both = common_rows(rows, (arm + "_client", arm + "_worker"))
    deltas = [distance(row, arm + "_worker") - distance(row, arm + "_client") for row in both]
    reasons = Counter()
    exact_replay = 0
    for value in completed:
        audit = value.get("reconciliation")
        reason = str(audit.get("reason", "unknown")) if isinstance(audit, dict) else "unavailable"
        reasons[reason] += 1
        exact_replay += int(isinstance(audit, dict) and audit.get("exact_replay") is True)
    return {
        "n": len(both), "equal_at_mm": sum(abs(delta) <= 0.001 for delta in deltas),
        "mean_absolute_delta_m": statistics.mean(map(abs, deltas)) if deltas else None,
        "max_absolute_delta_m": max(map(abs, deltas), default=None),
        "steps_equal": sum(row[arm]["client"]["steps"] == row[arm]["worker"]["steps"] for row in both),
        "duration_equal": sum(row[arm]["client"]["duration_s"] == row[arm]["worker"]["duration_s"] for row in both),
        "moving_equal": sum(row[arm]["client"]["moving_s"] == row[arm]["worker"]["moving_s"] for row in both),
        "energy_equal_at_centikcal": sum(abs(row[arm]["client"]["calories_kcal"] -
                                            row[arm]["worker"]["calories_kcal"]) <= 0.01 for row in both),
        "exact_raw_replay_claims": exact_replay if arm == "post" else None,
        "reasons": dict(reasons),
    }


def group_summary(rows):
    client = common_rows(rows, METHODS[:2])
    worker = common_rows(rows, METHODS[2:4])
    compare_clients = (METHODS[0], METHODS[1], METHODS[4])
    compare_workers = (METHODS[2], METHODS[3], METHODS[4])
    comparator = common_rows(rows, compare_clients)
    comparator_worker = common_rows(rows, compare_workers)
    return {
        "eligible": len(rows), "participants": len({row["track"]["participant"] for row in rows}),
        "storage_readback": {arm: sum(row[arm].get("client", {}).get("storage") == "isar_readback"
                                      for row in rows) for arm in ("pre", "post")},
        "coverage": {method: sum(distance(row, method) is not None for row in rows) for method in METHODS},
        "paired_clients": {m: method_summary(client, m) for m in METHODS[:2]},
        "paired_workers": {m: method_summary(worker, m) for m in METHODS[2:4]},
        "matched_timed_walk": {m: method_summary(comparator, m) for m in compare_clients},
        "matched_timed_walk_workers": {m: method_summary(comparator_worker, m) for m in compare_workers},
        "reconciliation": {arm: reconciliation(rows, arm) for arm in ("pre", "post")},
    }


def quality(track):
    value = track["gps_median_accuracy_m"]
    if value is None:
        return "unavailable"
    if value <= 15:
        return "<=15 m"
    return ">15-25 m" if value <= 25 else ">25 m"


def gnss_gaps(track):
    gap = track["streams"]["positions"]["max_internal_gap_s"]
    if gap is None:
        return "unavailable"
    return ">6 s" if gap > 6 else "no gap >6 s"


def input_support(track):
    channel_names = {"gps_with_accuracy": "GNSS", "raw_accel": "IMU", "steps": "steps"}
    return "+".join(label for key, label in channel_names.items() if track["counts"].get(key)) or "unavailable"


def load_arm(folder, arm, roster):
    path = folder / f"{arm}-results.jsonl"
    receipt = json.loads((folder / f"{arm}-receipt.json").read_text())
    if (receipt["runtime_sha"] != (PRE if arm == "pre" else POST) or
            receipt["host_result_sha256"] != sha256(path) or
            receipt["debug_location"] or receipt["debug_mock_playback"]):
        raise ValueError(f"Unverified {arm} results")
    with path.open() as stream:
        results = [json.loads(line) for line in stream]
    if [row["id"] for row in results] != roster:
        raise ValueError(f"{arm} results differ from the frozen roster")
    return results, receipt


def write_sessions(output, rows):
    fields = ["track", "cohort", "participant", "device", "app", "curvature", "gnss_quality", "gnss_gaps",
              "reference_m", "reference_type", "timed_walk_m"]
    metrics = ["mode", "distance_m", "duration_s", "moving_s", "steps", "calories_kcal"]
    output_fields = fields + [f"{method}_{metric}" for method in METHODS[:4] for metric in metrics]
    diagnostics = ["storage", "sources", "auto_pause_entries", "failure", "worker_failure", "worker_delta_m", "worker_reconciliation"]
    recording = ("gps_raw_count", "step_raw_count", "step_sources")
    support = ("elapsed_active_ms", "supported_moving_ms", "confirmed_stationary_ms",
               "unknown_active_ms", "coverage_completeness", "moving_availability", "metric_availability")
    output_fields += [f"{arm}_{key}" for arm in ("pre", "post") for key in diagnostics + list(recording + support)]
    with output.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=output_fields, lineterminator="\n")
        writer.writeheader()
        for row in rows:
            t = row["track"]
            values = {k: t[k] for k in fields if k in t}
            values.update(gnss_quality=quality(t), gnss_gaps=gnss_gaps(t))
            for arm in ("pre", "post"):
                value = row[arm]
                for stage in ("client", "worker"):
                    values.update({f"{arm}_{stage}_{key}": value.get(stage, {}).get(key) for key in metrics})
                client = value.get("client", {})
                values[f"{arm}_storage"] = client.get("storage")
                for key in recording:
                    datum = client.get(key)
                    values[f"{arm}_{key}"] = "|".join(datum) if isinstance(datum, list) else datum
                coverage = client.get("coverage") or {}
                for key in support:
                    datum = coverage.get(key)
                    values[f"{arm}_{key}"] = json.dumps(datum, separators=(",", ":")) if isinstance(datum, dict) else datum
                for key in ("sources", "auto_pause_entries", "failure", "worker_failure"):
                    item = value.get(key)
                    values[f"{arm}_{key}"] = "|".join(item) if key == "sources" and item is not None else item
                values[f"{arm}_worker_delta_m"] = value.get("worker", {}).get("difference_m")
                audit = value.get("worker", {}).get("reconciliation")
                values[f"{arm}_worker_reconciliation"] = json.dumps(audit, separators=(",", ":")) if audit else None
            writer.writerow({key: item if item is not None else "—" for key, item in values.items()})


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("manifest", type=Path)
    p.add_argument("replay", type=Path)
    p.add_argument("summary", type=Path)
    p.add_argument("sessions", type=Path)
    args = p.parse_args()
    manifest = json.loads(args.manifest.read_text())
    tracks = [track for track in manifest["tracks"] if track["cohort"] != "excluded"]
    roster = [track["track"] for track in tracks]
    pre, pre_receipt = load_arm(args.replay, "pre", roster)
    post, post_receipt = load_arm(args.replay, "post", roster)
    if pre_receipt["input_sha256"] != post_receipt["input_sha256"]:
        raise ValueError("The two runtimes did not receive identical inputs")
    rows = [{"track": t, "pre": a, "post": b} for t, a, b in zip(tracks, pre, post)]
    summary = {"receipts": {"pre": pre_receipt, "post": post_receipt}, "cohorts": {}}
    strata = {"device": lambda t: t["device"], "participant": lambda t: str(t["participant"]),
              "curvature": lambda t: str(t["curvature"]), "gnss_quality": quality,
              "signal_gap": gnss_gaps, "collection_app": lambda t: t["app"], "input_support": input_support}
    for cohort in ("integrated", "partial", "all"):
        selected = [row for row in rows if cohort == "all" or row["track"]["cohort"] == cohort]
        by_stratum = {}
        for name, label in strata.items():
            groups = defaultdict(list)
            for row in selected:
                groups[label(row["track"])].append(row)
            by_stratum[name] = {key: group_summary(items) for key, items in sorted(groups.items())}
        summary["cohorts"][cohort] = {"overall": group_summary(selected), "strata": by_stratum}
    args.summary.write_text(json.dumps(summary, indent=2, allow_nan=False) + "\n")
    write_sessions(args.sessions, rows)


if __name__ == "__main__":
    main()
