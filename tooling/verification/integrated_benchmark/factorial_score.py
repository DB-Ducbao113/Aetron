"""Evaluate registered host factorial results against separate archives."""

import argparse
from bisect import bisect_left
from collections import Counter, defaultdict
import csv
from itertools import product
import json
import math
from pathlib import Path
import random
from statistics import mean

from dataset import sha256
from multisport import distance
from score import measurements
from shl_score import classification, observe, score_session, transitions


def replay_rows(root, matrix):
    outputs, receipts, failures = {}, {}, {}
    for cell in matrix["cells"]:
        name = cell["id"]
        run = root / "runs" / name
        result = run / "post-results.jsonl"
        receipt = run / "post-receipt.json"
        if not receipt.is_file():
            failures[name] = "no completed Record/worker receipt"
            continue
        data = json.loads(receipt.read_text())
        if (data["cell"] != cell or data["runtime_sha"] != matrix["checkout"] or
                data["input_sha256"] != matrix["input_sha256"][cell["mode"]] or
                data["host_result_sha256"] != sha256(result)):
            raise ValueError(f"Invalid experimental execution receipt {name}")
        with result.open() as stream:
            rows = [json.loads(line) for line in stream]
        outputs[name] = {r["id"]: r for r in rows}
        if len(rows) != len(outputs[name]):
            raise ValueError(f"Duplicate session identifier in {name}")
        receipts[name] = data
    return outputs, receipts, failures


def reconstructed(geometry, at):
    times = [row[0] for row in geometry]
    index = bisect_left(times, at)
    if index < len(times) and times[index] == at:
        point = geometry[index]
        return point[1:3] if point[3] else None
    if index == 0 or index == len(times):
        return None
    left, right = geometry[index - 1], geometry[index]
    if (not (left[3] or right[3]) or right[0] - left[0] > 2_000_000
            or "indeterminateOutage" in (left[4], right[4])):
        return None
    fraction = (at - left[0]) / (right[0] - left[0])
    return [left[i] + (right[i] - left[i]) * fraction for i in (1, 2)]


def cycling_row(record, track, ref, mask):
    truth = {int(k): v for k, v in ref["ref"].items()}
    pairs = {int(k): v for k, v in ref["pairs"].items()}
    paired = set(pairs) - set(mask)
    live = {row[0]: row[1:] for row in record.get("epochs", [])}
    points = {t: live[pairs[t]] for t in paired if pairs[t] in live and live[pairs[t]][0] is not None}
    geometry = record.get("timed_reconstruction", [])
    pos = {t: distance(v[:2], truth[t]) ** 2 for t, v in points.items()}
    velocity = {t: abs(v[2] - distance(truth[t - 1000], truth[t])) for t, v in points.items()
                if v[2] is not None and t - 1000 in truth}
    route = {}
    for t in mask:
        if pt := reconstructed(geometry, pairs[t]):
            route[t] = distance(pt, truth[t]) ** 2
    return {
        "reference_m": track,
        "position": pos, "speed": velocity, "reconstruction": route,
        "position_offer": len(paired), "speed_offer": sum(t - 1000 in truth for t in paired),
        "reconstruction_offer": len(mask),
    }


def running_rows(manifest):
    return {f"{job['id']}-{i:02d}": (job, start, end) for job in manifest["jobs"]
            for i, (start, end) in enumerate(job["windows"], 1)}


def step_guard(row, mode):
    client, worker = row.get("client"), row.get("worker")
    if not client or not worker:
        return "terminal_result_missing"
    if client["storage"] != "isar_readback":
        return "isar_readback_missing"
    if mode in {"cycling", "running"} and (client["steps"] or worker["steps"] or row["step_distance_m"] != 0):
        return "unsupported_step_authority"
    if mode == "running" and set(client["step_sources"]) - {"xuRunning_observational"}:
        return "unsupported_step_source"
    if not worker.get("equal_at_mm"):
        return "worker_distance_mismatch"
    if any(client[k] != worker[k] for k in ("duration_s", "moving_s", "steps")):
        return "worker_time_or_step_mismatch"
    return None


def per_cell(cell, raw, wheel, cyclists, running, masks, diagnostic_ids):
    mode = cell["mode"]
    if mode == "cycling":
        roster = list(cyclists) + ["masked/" + key for key in cyclists]
    elif mode == "walking":
        roster = list(wheel) + diagnostic_ids
    else:
        roster = list(running)
    if set(roster) != set(raw):
        raise ValueError(f"Result roster does not match {cell['id']}")

    for row_id in roster:
        row = raw[row_id]
        client, worker = row.get("client", {}), row.get("worker", {})
        coverage = client.get("coverage") or {}
        shared = {"id": row_id, "cell": cell["id"], "mode": mode, "client_m": client.get("distance_m"),
                  "worker_m": worker.get("distance_m"), "steps": client.get("steps"),
                  "distance_availability": (coverage.get("metric_availability") or {}).get("distance"),
                  "step_distance_m": row.get("step_distance_m"), "moving_s": client.get("moving_s"),
                  "duration_s": client.get("duration_s"), "pauses": row.get("auto_pause_entries"),
                  "unknown_active_ms": coverage.get("unknown_active_ms"),
                  "confirmed_stationary_ms": coverage.get("confirmed_stationary_ms"),
                  "calls": row.get("factorial_calls", {}), "integrity": step_guard(row, mode),
                  "worker_reason": (worker.get("reconciliation") or {}).get("reason")}
        if mode == "cycling":
            key = row_id.removeprefix("masked/")
            tier, course, _ = key.split("/", 2)
            ref = cyclists[key]
            truth = list(ref["ref"].values())
            length = sum(distance(x, y) for x, y in zip(truth, truth[1:]))
            masked = row_id.startswith("masked/")
            yield {**shared, "cohort": tier + ("_imposed_gap" if masked else "_native"),
                   "group": course, **cycling_row(row, length, ref, masks[key] if masked else [])}
        elif mode == "walking":
            track = wheel[row_id.removeprefix("diagnostic/")]
            diagnostic = row_id in diagnostic_ids
            yield {**shared, "cohort": "profile_diagnostic" if diagnostic else track["cohort"],
                   "group": str(track["participant"]), "timed_walk_m": None if diagnostic else track.get("timed_walk_m"),
                   "reference_m": None if diagnostic else track["reference_m"]}
        else:
            job, start, end = running[row_id]
            counts, lane, _, _, _, epochs = score_session(row, start, end, job["labels"])
            yield {**shared, "cohort": "shl", "group": job["group"].split("-")[0],
                   "placement": job["placement"], "classification": counts, "epochs": lane,
                   "scoring_epochs": epochs,
                   "boundaries": {k: transitions(v)[0] for k, v in epochs.items()}}


def shared_support(cells, metric):
    return {i: set.intersection(*(set(cell[i][metric]) for cell in cells))
            for i in cells[0]}


def matched_classification(cells, task):
    shared = {key: set.intersection(*(
        {t for t, (truth, prediction) in cell[key]["scoring_epochs"][task].items()
         if truth is not None and prediction is not None}
        for cell in cells.values()
    )) for key in next(iter(cells.values()))}
    results = {}
    for name, rows in cells.items():
        counts = Counter()
        for key, row in rows.items():
            for epoch in shared[key]:
                observe(counts, *row["scoring_epochs"][task][epoch])
        results[name] = classification(counts)
    return results

def mean_or_none(data):
    values = [x for x in data if x is not None]
    return mean(values) if values else None


def summarize(rows, common):
    stats = {"n": len(rows), "integrity": Counter(r["integrity"] or "ok" for r in rows),
             "worker_reconciliation": Counter(r["worker_reason"] or "unavailable" for r in rows),
             "distance_availability": Counter(r["distance_availability"] or "missing" for r in rows),
             "witness": Counter(), "auto_pause_entries": sum(r["pauses"] or 0 for r in rows),
             "step_distance_cases": sum((r["step_distance_m"] or 0) > 0 for r in rows),
             "terminal_unknown_mean_s": mean_or_none((r["unknown_active_ms"] / 1000
                                                     if r["unknown_active_ms"] is not None else None) for r in rows)}
    if not rows:
        return stats
    for r in rows:
        stats["witness"].update(r["calls"])
    scored = [r for r in rows if r.get("reference_m") is not None]
    paired = [r for r in scored if r.get("timed_walk_m") and r["client_m"] is not None]
    for stage in ("client", "worker"):
        stats[f"{stage}_distance"] = measurements([(r["reference_m"], r[f"{stage}_m"]) for r in scored
                                                  if r[f"{stage}_m"] is not None])
    if paired:
        stats["timed_walk_same_track"] = measurements([(r["reference_m"], r["timed_walk_m"]) for r in paired])
        stats["client_same_timed_walk_tracks"] = measurements([(r["reference_m"], r["client_m"]) for r in paired])
    for metric, support in common.items():
        errors = [r[metric][t] for r in rows for t in sorted(support[r["id"]])]
        offered = sum(r[f"{metric}_offer"] for r in rows)
        available = sum(len(r[metric]) for r in rows)
        average = mean(errors) if errors else None
        value = math.sqrt(average) if average is not None and metric != "speed" else average
        stats[metric] = {"loss": value, "common": len(errors), "available": available,
                         "offered": offered, "coverage": available / offered if offered else None}
    if "classification" in rows[0]:
        for task in rows[0]["classification"]:
            count = sum((r["classification"][task] for r in rows), Counter())
            negatives = count["tn"] + count["fp"] + count["unknown_negative"]
            stats[task] = {**classification(count), "false_alarm_rate": count["fp"] / negatives if negatives else None}
        for field in ("epochs", "boundaries"):
            values = Counter()
            if field == "epochs":
                for row in rows:
                    values.update(row[field])
            else:
                for row in rows:
                    for task, counts in row[field].items():
                        values.update({f"{task}:{key}": value for key, value in counts.items()})
            stats[field] = values
    return stats


def outcome(row, name, support):
    if name.endswith("_abs_m"):
        key = name.split("_")[0] + "_m"
        return abs(row[key] - row["reference_m"]) if row[key] is not None else None
    if name in support:
        return mean_or_none(row[name][t] for t in support[name][row["id"]])
    if name == "worker_disagreement":
        return float(row["integrity"] == "worker_distance_mismatch")
    if name == "distance_availability_loss":
        return float(row["distance_availability"] != "available")
    if name == "step_distance_m":
        return row[name]
    if name.endswith("_coverage_loss"):
        task = name.removesuffix("_coverage_loss")
        scores = classification(row["classification"][task])
        return 1 - scores["coverage"] if scores["coverage"] is not None else None
    task = name.removesuffix("_errors")
    counts = row["classification"][task]
    eligible = classification(counts)["eligible"]
    return sum(counts[k] for k in ("fp", "fn", "unknown_positive", "unknown_negative")) / eligible if eligible else None


def factorial_effects(cells, levels, metrics, support):
    expected = list(product(*levels.values()))
    if len(expected) != len(cells):
        raise ValueError("Invalid factorial shape")
    grid = dict(zip(expected, cells))
    keys = list(levels)
    effects = {}
    for mask in range(1, 1 << len(keys)):
        selected = [i for i in range(len(keys)) if mask & (1 << i)]
        for alternatives in product(*(levels[keys[i]][1:] for i in selected)):
            base_alt = dict(zip(selected, alternatives))
            weights = {}
            for coordinate in expected:
                sign = 1
                for i in selected:
                    if coordinate[i] not in (levels[keys[i]][0], base_alt[i]):
                        sign = 0
                        break
                    if coordinate[i] == levels[keys[i]][0]:
                        sign *= -1
                if sign:
                    weights[coordinate] = sign / math.prod(
                        len(levels[key]) for i, key in enumerate(keys) if i not in selected)
            name = " × ".join(f"{keys[i]}={base_alt[i]}" for i in selected)
            result = {}
            for metric in metrics:
                groups = defaultdict(list)
                for identity, first in cells[0].items():
                    values = [outcome(grid[k][identity], metric, support) for k in weights]
                    if any(v is None for v in values):
                        continue
                    groups[first["group"]].append(sum(w * v for w, v in zip(weights.values(), values)))
                scores = [mean(groups[k]) for k in sorted(groups)]
                interval = None
                if len(scores) >= 5:
                    rng = random.Random(20261203)
                    draws = sorted(mean(rng.choices(scores, k=len(scores))) for _ in range(10000))
                    interval = [draws[249], draws[9749]]
                result[metric] = {"contrast": mean_or_none(scores), "groups": len(groups),
                                  "sessions": sum(map(len, groups.values())), "bootstrap_95": interval}
            effects[name] = result
    return effects


def pareto(stats, objectives, valid):
    vectors = {cell: [get(s) for get in objectives] for cell, s in stats.items() if cell in valid}
    vectors = {cell: values for cell, values in vectors.items() if all(x is not None for x in values)}
    return [cell for cell, v in vectors.items() if not any(
        all(x <= y + 1e-9 for x, y in zip(other, v)) and any(x < y - 1e-9 for x, y in zip(other, v))
        for rival, other in vectors.items() if cell != rival)]


def block_results(block, by_cell, failures):
    cells = [by_cell.get(name) for name in block["cells"]]
    completed = [c for c in cells if c is not None]
    complete = len(completed) == len(cells)
    if not completed:
        return {}
    results = {}
    for cohort in sorted({r["cohort"] for r in completed[0]}):
        rows = {name: {r["id"]: r for r in by_cell[name] if r["cohort"] == cohort}
                for name in block["cells"] if name in by_cell}
        mode = next(iter(next(iter(rows.values())).values()))["mode"]
        metrics = ["client_abs_m", "worker_abs_m", "worker_disagreement"]
        if mode == "cycling":
            metrics += ["position", "speed", "reconstruction"]
            support = {m: shared_support(list(rows.values()), m) for m in ("position", "speed", "reconstruction")}
            objectives = [
                lambda x: (x["client_distance"] or {}).get("mae_m"),
                lambda x: (x["worker_distance"] or {}).get("mae_m"),
                lambda x: x["position"]["loss"], lambda x: x["speed"]["loss"],
                lambda x: 1 - x["position"]["coverage"],
            ]
            if "_imposed_gap" in cohort:
                objectives += [lambda x: x["reconstruction"]["loss"],
                               lambda x: 1 - x["reconstruction"]["coverage"]]
        else:
            support = {}
            if mode == "running":
                metrics = ["worker_disagreement"]
                for task in ("gps_stationary", "terminal_moving", "iod_indoor"):
                    metrics += [f"{task}_errors", f"{task}_coverage_loss"]
                objectives = [
                    lambda x, task=task, metric=metric: 1 - x[task][metric] if x[task][metric] is not None else None
                    for task in ("gps_stationary", "terminal_moving", "iod_indoor")
                    for metric in ("f1", "coverage")
                ]
                objectives += [lambda x, task=task: x[task]["false_alarm_rate"]
                               for task in ("gps_stationary", "terminal_moving", "iod_indoor")]
            else:
                if cohort == "profile_diagnostic":
                    metrics = ["step_distance_m", "worker_disagreement"]
                else:
                    metrics += ["distance_availability_loss"]
                objectives = [lambda x: (x["client_distance"] or {}).get("mae_m"),
                              lambda x: (x["worker_distance"] or {}).get("mae_m"),
                              lambda x: 1 - x["distance_availability"].get("available", 0) / x["n"]]
        stats = {name: summarize(list(cell_rows.values()), support) for name, cell_rows in rows.items()}
        if mode == "running":
            for task in ("gps_stationary", "iod_indoor"):
                for name, scores in matched_classification(rows, task).items():
                    stats[name]["matched_" + task] = scores
        base = rows.get(block["cells"][0], {})
        introduced = {name: sum(r["integrity"] is not None and r["integrity"] != base.get(k, {}).get("integrity")
                                for k, r in cell_rows.items()) for name, cell_rows in rows.items()}
        valid = {name for name in stats if not introduced[name]}
        controls = list(rows.values())
        effects = factorial_effects(controls, block["factors"], metrics, support) if complete else None
        results[cohort] = {"cells": stats, "new_integrity_issues": introduced, "complete": complete,
                           "effects": effects, "pareto": pareto(stats, objectives, valid) if complete else [],
                           "failed_cells": {k: failures[k] for k in block["cells"] if k in failures}}
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("root", "wheel", "rtk", "shl", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    matrix = json.loads((args.root / "matrix.json").read_text())
    for kind, path in (("wheel", args.wheel), ("rtk", args.rtk), ("shl", args.shl)):
        if sha256(path) != matrix["reference_sha256"][kind]:
            raise ValueError(f"Reference input differs from registry: {kind}")
    outputs, receipts, failures = replay_rows(args.root, matrix)
    wheel = {t["track"]: t for t in json.loads(args.wheel.read_text())["tracks"]}
    cyclists = json.loads(args.rtk.read_text())
    running = running_rows(json.loads(args.shl.read_text()))
    by_cell = {}
    for cell in matrix["cells"]:
        if cell["id"] in outputs:
            by_cell[cell["id"]] = list(per_cell(cell, outputs.pop(cell["id"]), wheel, cyclists, running,
                                                matrix["withheld_cycling_reference_epochs_ms"],
                                                matrix["walking_diagnostic_ids"]))
    results = {name: block_results(block, by_cell, failures) for name, block in matrix["blocks"].items()}
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "system_factorial_aggregate_20261203.json").write_text(json.dumps(
        {"protocol": matrix["protocol"], "completed": sorted(by_cell), "failures": failures,
         "receipts": receipts, "results": results}, indent=2, allow_nan=False) + "\n")
    with (args.output / "system_factorial_sessions_20261203.csv").open("w", newline="") as file:
        keys = ("id", "cell", "mode", "cohort", "group", "placement", "reference_m", "timed_walk_m",
                "client_m", "worker_m", "distance_availability", "steps", "step_distance_m", "moving_s", "duration_s", "pauses",
                "unknown_active_ms", "confirmed_stationary_ms", "integrity", "worker_reason",
                "position", "speed", "reconstruction", "classification", "calls")
        writer = csv.DictWriter(file, keys, lineterminator="\n")
        writer.writeheader()
        for row in (r for cell in by_cell.values() for r in cell):
            record = {k: row.get(k) for k in keys}
            for k in ("position", "speed", "reconstruction"):
                if values := record[k]:
                    record[k] = math.sqrt(mean(values.values())) if k != "speed" else mean(values.values())
                else:
                    record[k] = None
            for k in ("classification", "calls"):
                if record[k]:
                    record[k] = json.dumps(record[k], sort_keys=True, separators=(",", ":"))
            writer.writerow({k: "—" if v is None else v for k, v in record.items()})


if __name__ == "__main__":
    main()
