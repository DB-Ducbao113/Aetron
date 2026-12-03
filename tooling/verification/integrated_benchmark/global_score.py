"""Score the multi-dataset development screen with explicit missing outcomes."""

import argparse
from collections import Counter, defaultdict
import csv
import json
import math
from pathlib import Path
import random
from statistics import mean, median

from dataset import sha256
from factorial_run import PIN
from factorial_score import reconstructed, step_guard
from global_inputs import load
from global_matrix import AXES, fix_configuration
from multisport import distance
from shl_score import classification, score_session, transitions

LOSSES = {
    "distance_mae_m": 1.0, "position_rmse_m": 1.0, "speed_mae_mps": 0.1,
    "reconstructed_rmse_m": 1.0, "step_mae": 1.0, "stationary_false_steps": 1.0,
    "step_missing": 0.01,
    "position_missing": 0.01, "reconstructed_missing": 0.01, "distance_partial": 0.01,
    "still_f1_loss": 0.01, "indoor_f1_loss": 0.01, "still_false_rate": 0.01,
    "indoor_false_rate": 0.01, "motion_unknown_fraction": 0.01,
}


def runtime_rows(folder, cell, input_hash):
    receipt = folder / "post-receipt.json"
    result = folder / "post-results.jsonl"
    if not receipt.is_file():
        return None
    proof = load(receipt)
    if (proof["runtime_sha"] != PIN or proof["cell"] != cell or proof["input_sha256"] != input_hash or
            proof["host_result_sha256"] != sha256(result)):
        raise ValueError(f"Unverified result: {folder}")
    with result.open() as f:
        source = [json.loads(line) for line in f]
    indexed = {row["id"]: row for row in source}
    if len(source) != len(indexed):
        raise ValueError(f"Duplicate terminal record: {folder}")
    return indexed, proof


def offer(estimate, reference, mask):
    epochs = {int(t): row for t, *row in estimate.get("epochs", ()) if row[0] is not None and row[1] is not None}
    positions = {int(t): distance(epochs[int(t)][:2], xy) ** 2 for t, xy in reference.items() if int(t) in epochs}
    speed = {}
    ordered = [(int(t), p) for t, p in sorted(reference.items(), key=lambda e: int(e[0]))]
    for (before, left), (t, right) in zip(ordered, ordered[1:]):
        if not 750_000 <= t - before <= 1_250_000 or t not in epochs or epochs[t][2] is None:
            continue
        speed[t] = abs(epochs[t][2] - distance(left, right))
    route = {}
    for key, xy in mask.items():
        point = reconstructed(estimate.get("timed_reconstruction", ()), int(key))
        if point is not None:
            route[int(key)] = distance(point, xy) ** 2
    return {"position": positions, "speed": speed, "reconstructed": route}


def session(record, ref, cell):
    client, worker = record.get("client") or {}, record.get("worker") or {}
    claim = client.get("coverage") or {}
    distance_m = ref.get("distance_m")
    steps = ref.get("steps")
    step_eligible = cell["mode"] == "walking" and ref["dataset"] in ("OxfordWPD", "ShakeUnlock")
    step_supported = step_eligible and (ref["dataset"] == "OxfordWPD" or cell["detector"] != "native")
    classified, boundary_response, available_sensors = None, {}, {}
    if "shl" in ref:
        s = ref["shl"]
        classified, _, available_sensors, _, _, epochs = score_session(
            record, s["start"], s["end"], s["labels"])
        boundary_response = {task: transitions(values) for task, values in epochs.items()}
    result = {
        "id": record["id"], "cohort": ref["dataset"] + (":" + ref["tier"] if ref.get("tier") else ""),
        "dataset": ref["dataset"], "group": ref["group"], "stationary": ref.get("stationary", False),
        "distance_m": client.get("distance_m"), "worker_m": worker.get("distance_m"),
        "reference_m": distance_m, "distance_ape": None,
        "distance_claim": (claim.get("metric_availability") or {}).get("distance"),
        "steps": client.get("steps"), "reference_steps": steps, "step_abs": None,
        "step_eligible": step_eligible,
        "xu_observations": client.get("xu_observations"), "pauses": record.get("auto_pause_entries"),
        "integrity": step_guard(record, cell["mode"]), "reconciliation": (worker.get("reconciliation") or {}).get("reason"),
        "unknown_fraction": (claim["unknown_active_ms"] / claim["elapsed_active_ms"]
                             if claim.get("elapsed_active_ms", 0) > 0 else None),
        "isar_readback": client.get("storage") == "isar_readback",
        "distance_agreement_mm": worker.get("equal_at_mm"),
        "step_agreement": client["steps"] == worker["steps"] if client and worker else None,
        "host_ms": (record["host_record_save_us"] / 1000 if record.get("host_record_save_us") else None),
        "us_per_event": (record["host_record_save_us"] / record["offered_events"]
                         if record.get("host_record_save_us") and record.get("offered_events") else None),
        "offered_position": len(ref.get("rtk", {})), "offered_reconstructed": len(ref.get("masked_rtk", {})),
        "classified": classified, "boundary_response": boundary_response, "available_sensors": available_sensors,
        "timed_walk_m": ref.get("timed_walk_m"), "calls": record.get("factorial_calls", {}),
        **offer(record, ref.get("rtk", {}), ref.get("masked_rtk", {})),
    }
    if distance_m is not None and result["distance_m"] is not None:
        result["distance_error"] = result["distance_m"] - distance_m
        if distance_m > 0:
            result["distance_ape"] = 100 * abs(result["distance_error"]) / distance_m
    if step_supported and steps is not None and result["steps"] is not None:
        result["step_abs"] = abs(steps - result["steps"])
    return result


def finite_avg(values):
    samples = [v for v in values if v is not None]
    return mean(samples) if samples else None


def reduce(rows, support):
    num_pos = sum(r["offered_position"] for r in rows)
    num_recon = sum(r["offered_reconstructed"] for r in rows)
    scored_steps = [r for r in rows if r["step_eligible"]]
    outcome = {
        "n": len(rows),
        "distance_mae_m": finite_avg(abs(r["distance_error"]) if "distance_error" in r else None for r in rows),
        "distance_mape_pct": finite_avg(r["distance_ape"] for r in rows),
        "worker_mae_m": finite_avg(abs(r["worker_m"] - r["reference_m"])
                                   if r["worker_m"] is not None and r["reference_m"] is not None else None for r in rows),
        "step_mae": finite_avg(r["step_abs"] for r in rows),
        "stationary_false_steps": finite_avg(r["step_abs"] for r in rows if r["stationary"]),
        "step_missing": mean(r["step_abs"] is None for r in scored_steps) if scored_steps else None,
        "step_accuracy_support": sum(r["step_abs"] is not None for r in scored_steps),
        "stationary_saved_step_observations": sum(r["steps"] or 0 for r in rows if r["stationary"]),
        "xu_observations": sum(r["xu_observations"] or 0 for r in rows),
        "auto_pause_entries": sum(r["pauses"] or 0 for r in rows),
        "distance_availability": dict(Counter(r["distance_claim"] or "unavailable" for r in rows)),
        "distances_scored": sum("distance_error" in r for r in rows),
        "position_missing": (1 - sum(len(r["position"]) for r in rows) / num_pos) if num_pos else None,
        "position_support": sum(len(r["position"]) for r in rows),
        "position_reference_support": num_pos,
        "reconstructed_support": sum(len(r["reconstructed"]) for r in rows),
        "reconstructed_reference_support": num_recon,
        "reconstructed_missing": (1 - sum(len(r["reconstructed"]) for r in rows) / num_recon) if num_recon else None,
        "distance_partial": (sum(r["distance_claim"] != "available" for r in rows) / len(rows)
                             if any(r["reference_m"] is not None and not r["stationary"] for r in rows) else None),
        "motion_unknown_fraction": finite_avg(r["unknown_fraction"] for r in rows),
        "host_record_median_ms": median([r["host_ms"] for r in rows if r["host_ms"] is not None])
                                 if any(r["host_ms"] is not None for r in rows) else None,
        "host_avg_us_per_event": finite_avg(r["us_per_event"] for r in rows),
        "isar_readbacks": sum(r["isar_readback"] for r in rows),
        "distance_agreement_mm": sum(r["distance_agreement_mm"] is True for r in rows),
        "step_agreement": sum(r["step_agreement"] is True for r in rows),
        "integrity": dict(Counter(r["integrity"] or "ok" for r in rows)),
        "worker_policy": dict(Counter(r["reconciliation"] or "unavailable" for r in rows)),
    }
    for metric in ("position", "speed", "reconstructed"):
        shared = [r[metric][t] for r in rows for t in sorted(support[metric][r["id"]]) if t in r[metric]]
        outcome[metric + "_common"] = len(shared)
        if metric == "speed":
            outcome["speed_mae_mps"] = mean(shared) if shared else None
        else:
            outcome[metric + "_rmse_m"] = math.sqrt(mean(shared)) if shared else None
    for task, name in (("gps_stationary", "still"), ("iod_indoor", "indoor"), ("terminal_moving", "moving")):
        count = sum((r["classified"][task] for r in rows if r["classified"]), Counter())
        if not count:
            continue
        c = classification(count)
        outcome[name] = c
        outcome[name + "_f1_loss"] = 1 - c["f1"] if c["f1"] is not None else None
        negative = c["fp"] + c["tn"] + c["unknown_negative"]
        outcome[name + "_false_rate"] = c["fp"] / negative if negative else None
    sensor_counts = sum((Counter(r["available_sensors"]) for r in rows), Counter())
    if sensor_counts:
        outcome["sensor_available_epochs"] = dict(sensor_counts)
    for task in ("gps_stationary", "iod_indoor"):
        samples = [r["boundary_response"][task] for r in rows if task in r["boundary_response"]]
        if samples:
            counts = sum((c for c, _ in samples), Counter())
            lags = [lag for _, delays in samples for lag in delays]
            outcome[task + "_boundary_proxy"] = {
                **{k: counts[k] for k in ("eligible", "already_in_target", "missed", "detected")},
                "median_delay_s": median(lags) if lags else None,
            }
    archive = [r for r in rows if r["timed_walk_m"] is not None and r["reference_m"] is not None and
               r["distance_m"] is not None]
    if archive:
        outcome["timed_walk_same_track"] = {"n": len(archive), "archive_mae": mean(abs(
            r["timed_walk_m"] - r["reference_m"]) for r in archive),
            "record_mae": mean(abs(r["distance_error"]) for r in archive)}
    calls = Counter()
    for row in rows:
        calls.update(row["calls"])
    outcome["witness"] = dict(calls)
    return outcome


def rank(control, outcomes, guards):
    base = outcomes[control]
    common = [(cohort, metric) for cohort, m in base.items() for metric in LOSSES if
              m.get(metric) is not None and all(s[cohort].get(metric) is not None for s in outcomes.values())]
    vectors = {}
    averages = {}
    for key, data in outcomes.items():
        if guards[key]:
            continue
        projected = defaultdict(list)
        vector = []
        for cohort, metric in common:
            baseline = base[cohort][metric]
            change = (data[cohort][metric] - baseline) / max(abs(baseline), LOSSES[metric])
            vector.append(change)
            projected[cohort.split(":")[0]].append(change)
        if vector:
            vectors[key] = vector
            averages[key] = (max(vector), mean(mean(a) for a in projected.values()))
    frontier = [key for key, v in vectors.items() if not any(
        all(y <= x + 1e-9 for x, y in zip(v, other)) and any(y < x - 1e-9 for x, y in zip(v, other))
        for k, other in vectors.items() if k != key)]
    return {"frontier": frontier, "objective_support": common,
            "relative_rank": {k: averages[k] for k in sorted(averages, key=lambda k: (*averages[k], k))},
            "shortlisted_noncontrol": min((k for k in frontier if k != control),
                                         key=lambda k: (*averages[k], k), default=None)}


def contrast_summary(group_deltas):
    bounds = None
    if len(group_deltas) >= 5:
        seed = random.Random(20261203)
        draws = sorted(mean(seed.choices(group_deltas, k=len(group_deltas))) for _ in range(2000))
        bounds = [draws[49], draws[1949]]
    return {"effect": mean(group_deltas), "groups": len(group_deltas), "bootstrap_95": bounds}


def grouped_effect(ids, weights, index, support):
    report = {}
    for field in ("distance_abs", "position_squared", "speed_abs", "reconstructed_squared",
                  "step_abs", "unknown_fraction"):
        by_cohort = defaultdict(lambda: defaultdict(list))
        for record, first in index[ids[0]].items():
            selected = [index[k][record] for k in ids]
            if field in ("position_squared", "speed_abs", "reconstructed_squared"):
                key = field.rsplit("_", 1)[0]
                clock = support[first["cohort"]][key][record]
                values = [finite_avg(r[key].get(t) for t in sorted(clock)) for r in selected]
            elif field == "distance_abs":
                values = [abs(r["distance_error"]) if "distance_error" in r else None for r in selected]
            else:
                values = [r[field] for r in selected]
            if all(v is not None for v in values):
                by_cohort[first["cohort"]][first["group"]].append(sum(x * y for x, y in zip(weights, values)))
        for cohort, people in by_cohort.items():
            report.setdefault(cohort, {})[field] = contrast_summary([mean(v) for v in people.values()])
    for task in ("gps_stationary", "iod_indoor"):
        counts = defaultdict(lambda: [Counter() for _ in ids])
        for record, first in index[ids[0]].items():
            if not first.get("classified"):
                continue
            for cell, total in zip(ids, counts[first["cohort"], first["group"]]):
                total.update(index[cell][record]["classified"][task])
        by_cohort = defaultdict(list)
        for (cohort, _), totals in counts.items():
            f1 = [classification(total)["f1"] for total in totals]
            if all(value is not None for value in f1):
                by_cohort[cohort].append(sum(weight * value for weight, value in zip(weights, f1)))
        for cohort, deltas in by_cohort.items():
            report.setdefault(cohort, {})[task + "_f1"] = contrast_summary(deltas)
    return report


def contrasts(configs, index, support):
    base = configs[0]
    axes = [k for k in AXES if k in base]
    settings = {tuple(c[k] for k in axes): c["id"] for c in configs if c["id"] in index}
    def of(r):
        return settings.get(tuple(r[k] for k in axes))
    result = {"anchored": {}, "interactions": {}}
    origin = base["id"]
    if origin not in index:
        return result
    for cell in configs[1:]:
        if cell["id"] not in index:
            continue
        differences = [k for k in axes if cell[k] != base[k]]
        if len(differences) == 1 or differences == ["correction", "estimator"]:
            name = " / ".join(f"{k}={cell[k]}" for k in differences)
            result["anchored"][name] = grouped_effect([origin, cell["id"]], [-1, 1], index, support)
    intended = {
        "walking": (("preprocess", "legacy", "detector", "oxford"),
                    ("motion", "imm", "lane", "environment")),
        "running": (("motion", "imm", "iod", "magio"),
                    ("preprocess", "legacy", "estimator", "cartesian_cv")),
        "cycling": (("preprocess", "legacy", "estimator", "cartesian_cv"),
                    ("quality", "adaptive", "correction", "p02_adaptations_off")),
    }
    for a, x, b, y in intended[base["mode"]]:
        keys = [origin, of(fix_configuration({**base, a: x})), of(fix_configuration({**base, b: y})),
                of(fix_configuration({**base, a: x, b: y}))]
        if all(keys):
            result["interactions"][f"{a}={x} × {b}={y}"] = grouped_effect(keys, [1, -1, -1, 1], index, support)
    return result


def score(mode, registered, source, frozen, reference):
    expected = frozen[mode]
    if sha256(source / f"{mode}-reference.json") != expected["reference_sha256"]:
        raise ValueError(f"Reference digest differs for {mode}")
    index, proofs, missing = {}, {}, []
    control = registered[0]["id"]
    for cell in registered:
        uid = cell["id"]
        read = runtime_rows(source / "runs" / uid, cell, expected["input_sha256"])
        if read is None:
            missing.append(uid)
            continue
        raw, proofs[uid] = read
        if set(reference) != set(raw):
            raise ValueError(f"Missing reference or terminal Record session in {uid}")
        index[uid] = {i: session(raw[i], ref, cell) for i, ref in reference.items()}
    if control not in index:
        return {"unrun": missing}, []
    cohorts = {r["cohort"] for r in index[control].values()}
    reconstruction_ids = {c["id"] for c in registered if c["reconstruction"] != "disabled"}
    support = {cohort: {
        metric: {i: set.intersection(*(set(v[i][metric]) for uid, v in index.items()
                                        if metric != "reconstructed" or uid in reconstruction_ids))
                 for i, r in index[control].items() if r["cohort"] == cohort}
        for metric in ("position", "speed", "reconstructed")
    } for cohort in cohorts}
    results, guards = {}, {}
    for uid, data in index.items():
        results[uid] = {cohort: reduce([r for r in data.values() if r["cohort"] == cohort], support[cohort])
                        for cohort in sorted(cohorts)}
        other = index[control]
        guards[uid] = {
            "new_custody_failures": sum(r["integrity"] is not None and r["integrity"] != other[i]["integrity"]
                                        for i, r in data.items()),
            "new_stationary_step_excess_cases": sum(r["stationary"] and (r["steps"] or 0) > (other[i]["steps"] or 0)
                                                    for i, r in data.items()),
        }
    ranking = rank(control, results, {uid: any(g.values()) for uid, g in guards.items()})
    return {"unrun": missing, "cells": results, "guards": guards, "proofs": proofs,
            "effects": contrasts(registered, index, support), "selection": ranking}, [
                {"config": uid, **r} for uid, data in index.items() for r in data.values()]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("screen", "registry", "output"):
        p.add_argument(name, type=Path)
    p.add_argument("--manifest", type=Path, help="Frozen input manifest for the global screen")
    a = p.parse_args()
    registry = load(a.registry)
    generated = load(a.screen / "input_manifest.json")
    frozen = load(a.manifest) if a.manifest else registry.get("input_manifest", generated)
    if generated != frozen:
        raise ValueError("Generated input manifest differs from the frozen manifest")
    report, rows = {}, []
    for mode, study in registry["modes"].items():
        report[mode], trace = score(mode, study["registered_screen_cells"], a.screen, frozen,
                                   load(a.screen / f"{mode}-reference.json"))
        rows.extend({"mode": mode, **r} for r in trace)
    a.output.mkdir(parents=True, exist_ok=True)
    (a.output / "global_system_cross_dataset_results.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    fields = ["config", "mode", "cohort", "group", "id", "distance_m", "worker_m", "reference_m",
              "distance_ape", "distance_claim", "step_abs", "steps", "reference_steps", "unknown_fraction",
              "host_ms", "us_per_event", "integrity", "reconciliation", "pauses", "xu_observations",
              "isar_readback", "distance_agreement_mm", "step_agreement", "position_support", "offered_position",
              "reconstructed_support", "offered_reconstructed", "still_f1", "still_coverage", "indoor_f1",
              "indoor_coverage",
              "position_rmse_m", "speed_mae_mps", "reconstructed_rmse_m"]
    with (a.output / "global_system_per_session.csv").open("w", newline="") as f:
        out = csv.DictWriter(f, fields, lineterminator="\n")
        out.writeheader()
        for row in rows:
            for task, name in (("gps_stationary", "still"), ("iod_indoor", "indoor")):
                if row["classified"]:
                    result = classification(row["classified"][task])
                    for field in ("f1", "coverage"):
                        row[f"{name}_{field}"] = result[field]
            for key, target in [("position", "position_rmse_m"), ("speed", "speed_mae_mps"),
                                ("reconstructed", "reconstructed_rmse_m")]:
                values = row[key].values()
                row[target] = (mean(values) if key == "speed" else math.sqrt(mean(values))) if values else None
                if key != "speed":
                    row[key + "_support"] = len(values)
            out.writerow({k: row[k] if row.get(k) is not None else "—" for k in fields})


if __name__ == "__main__":
    main()
