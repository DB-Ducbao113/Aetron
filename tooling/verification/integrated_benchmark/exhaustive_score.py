"""Score complete replay receipts one cell at a time on frozen reference support."""

import argparse
from collections import Counter, defaultdict
import csv
import gzip
from hashlib import sha256
import itertools
import json
import math
import os
from pathlib import Path
from statistics import mean, stdev
from tempfile import NamedTemporaryFile

from exhaustive_primary import PRIMARY, RESEARCH, EXPERIMENT_RUNTIME, digest, load
from exhaustive_run import registry, source_hash
from global_score import offer, session
from multisport import distance
from shl_score import classification

AXIS_WITNESSES = {
    "estimator": {
        "heading_joseph": "state_heading_joseph_update",
        "heading_simplified": "state_heading_simplified_update",
        "cartesian_cv": "state_cartesian_update", "cartesian_igg3": "state_cartesian_update",
        "cartesian_iae": "state_cartesian_update", "cartesian_igg3_iae": "state_cartesian_update",
        "fixed_alpha": "state_fixed_alpha_update", "raw": "state_raw_update",
    },
    "correction": {"adaptive_p02": "p02_adaptive", "p02_adaptations_off": "p02_fixed"},
    "motion": {"gps_stationary": "motion_current_fix", "imm": "motion_imm_fix", "zheng": "motion_zheng_fix"},
    "preprocess": {"legacy": "legacy_offered", "p01": "p01_offered"},
    "quality": {"stock": "quality_stock", "adaptive": "quality_adaptive"},
}
LOSSES = {
    "walking": {"distance_mae_m": 1., "distance_rmse_m": 1., "distance_mape_pct": 1.},
    "running": {"still_f1_loss": .01, "still_false_rate": .01, "indoor_f1_loss": .01,
                "indoor_recall_loss": .01, "indoor_false_rate": .01, "moving_f1_loss": .01,
                "still_precision_loss": .01, "still_recall_loss": .01},
    "cycling": {"distance_mae_m": 1., "distance_mape_pct": 1., "position_rmse_m": 1.,
                "speed_mae_mps": .1, "reconstructed_rmse_m": 1.},
}
COVERAGE = {
    "walking": ("distance_scored_coverage", "distance_available_coverage", "worker_agreement"),
    "running": ("still_coverage", "indoor_coverage", "moving_coverage", "worker_agreement"),
    "cycling": ("distance_scored_coverage", "distance_available_coverage", "position_coverage",
                "speed_coverage", "reconstructed_coverage", "worker_agreement"),
}


def reference_velocity(reference):
    """Join measured speed to its phone epoch using the independent RTK clock."""
    points = sorted((int(k), p) for k, p in reference["ref"].items())
    velocity = {}
    for (start, a), (end, b) in zip(points, points[1:]):
        dt = (end - start) / 1000
        fix = reference["pairs"].get(str(end))
        if .75 <= dt <= 1.25 and fix is not None:
            velocity[int(fix)] = distance(a, b) / dt
    return velocity


def cycling_support(source, refs):
    expected = load(RESEARCH / "integrated_cycling_summary_20261203.json")["reference_file_sha256"]
    if digest(source) != expected:
        raise ValueError("RTK archive clock manifest differs")
    native = load(source)
    result = {}
    for key, ref in refs.items():
        track = native[key.removeprefix("masked/")]
        archive = {str(t): track["ref"][stamp] for stamp, t in track["pairs"].items()}
        if any(archive.get(t) != xy for t, xy in (ref["rtk"] | ref["masked_rtk"]).items()):
            raise ValueError(f"RTK coordinate join differs: {key}")
        full = reference_velocity(track)
        result[key] = {t: full[t] for t in map(int, ref["rtk"]) if t in full}
    return result


def summary_metric(rows, key):
    return [r[key] for r in rows if r.get(key) is not None]


def ratio(a, b):
    return a / b if b else None


def distance_metrics(errors, ape):
    bias = mean(errors) if errors else None
    spread = 1.96 * stdev(errors) if len(errors) > 1 else None
    return {
        "distance_mae_m": mean(map(abs, errors)) if errors else None,
        "distance_rmse_m": math.sqrt(mean(x * x for x in errors)) if errors else None,
        "distance_mape_pct": mean(ape) if ape else None, "bias_m": bias,
        "agreement_95_m": [bias - spread, bias + spread] if spread is not None else None,
    }


def compress_scores(row, ref, cell, speeds):
    guard = None
    if row.get("failure") or not row.get("client") or not row.get("worker"):
        guard = row.get("failure") or row.get("worker_failure") or "missing terminal output"
    speed = {}
    if speeds:
        for t, _, _, v, *_ in row.get("epochs", ()):
            if t in speeds and v is not None:
                speed[t] = abs(v - speeds[t])
    seen = row.get("factorial_calls", {})
    result = session(row, {**ref, "rtk": {}, "masked_rtk": {}}, cell) if guard is None else {
        "cohort": ref["dataset"] + (":" + ref["tier"] if ref.get("tier") else ""),
        "group": ref["group"], "reference_m": ref.get("distance_m"),
        "distance_ape": None, "distance_claim": None, "distance_m": None, "worker_m": None,
        "classified": None, "distance_agreement_mm": None, "isar_readback": False,
        "host_ms": None, "reconciliation": None, "xu_observations": None,
    }
    position = offer(row, ref.get("rtk", {}), ref.get("masked_rtk", {}))
    client, worker = row.get("client") or {}, row.get("worker") or {}
    timed_walk = ref.get("timed_walk_m")
    return {
        "id": row["id"], "cohort": result["cohort"], "group": result["group"],
        "distance_error": result.get("distance_error"), "distance_ape": result["distance_ape"],
        "distance_claim": result["distance_claim"],
        "record_m": result["distance_m"], "worker_m": result["worker_m"],
        "timed_walk_abs_m": abs(timed_walk - ref["distance_m"]) if timed_walk is not None else None,
        "reference_m": result["reference_m"],
        "classified": result["classified"], "has_terminal": guard is None,
        "integrity": guard or result["integrity"], "agreed": result["distance_agreement_mm"],
        "isar": result["isar_readback"], "host_ms": result["host_ms"],
        "position": position["position"], "position_n": len(ref.get("rtk", {})),
        "speed": speed, "speed_n": len(speeds),
        "reconstructed": position["reconstructed"], "recon_n": len(ref.get("masked_rtk", {})),
        "calls": seen, "reconciliation": result["reconciliation"], "xu_observations": result["xu_observations"],
        "steps": client.get("steps"), "worker_steps": worker.get("steps"),
        "duration_s": client.get("duration_s"), "moving_s": client.get("moving_s"),
        "worker_duration_s": worker.get("duration_s"), "worker_moving_s": worker.get("moving_s"),
        "calories": client.get("calories_kcal"), "worker_calories": worker.get("calories_kcal"),
        "auto_pause_entries": row.get("auto_pause_entries"),
        "raw_gps_count": client.get("gps_raw_count"), "raw_step_count": client.get("step_raw_count"),
    }


def cohort(rows):
    metrics = distance_metrics(summary_metric(rows, "distance_error"), summary_metric(rows, "distance_ape"))
    n = len(rows)
    metrics.update(
        sessions=n, worker_agreement=ratio(sum(r["agreed"] is True for r in rows), n),
        distance_scored_coverage=ratio(sum(r["distance_error"] is not None for r in rows),
                                       sum(r["reference_m"] is not None for r in rows)),
        distance_available_coverage=ratio(sum(r["distance_claim"] == "available" for r in rows), n),
        availability=dict(Counter(r["distance_claim"] or "unavailable" for r in rows)),
        host_mean_ms=mean(summary_metric(rows, "host_ms")) if summary_metric(rows, "host_ms") else None,
        isar_readback_n=sum(r["isar"] for r in rows),
    )
    for key, offer_key, metric in (("position", "position_n", "position_rmse_m"),
                                   ("speed", "speed_n", "speed_mae_mps"),
                                   ("reconstructed", "recon_n", "reconstructed_rmse_m")):
        values = [v for row in rows for v in row[key].values()]
        metrics[metric] = (mean(values) if key == "speed" else math.sqrt(mean(values))) if values else None
        metrics[key + "_coverage"] = ratio(len(values), sum(r[offer_key] for r in rows))
        metrics[key + "_available"] = len(values)
    for task, label in (("gps_stationary", "still"), ("iod_indoor", "indoor"), ("terminal_moving", "moving")):
        counts = sum((Counter(r["classified"][task]) for r in rows if r["classified"]), Counter())
        if not counts:
            continue
        measured = classification(counts)
        metrics[label] = measured
        for field in ("f1", "recall", "precision"):
            value = measured[field]
            metrics[label + "_" + field + "_loss"] = 1 - value if value is not None else None
        metrics[label + "_coverage"] = measured["coverage"]
        negatives = sum(counts[k] for k in ("fp", "tn", "unknown_negative"))
        metrics[label + "_false_rate"] = ratio(counts["fp"], negatives)
    archive = [r for r in rows if r["timed_walk_abs_m"] is not None and r["distance_error"] is not None]
    if archive:
        metrics["timed_walk_comparison"] = {"sessions": len(archive), "archive_mae_m": mean(r["timed_walk_abs_m"] for r in archive),
                                             "client_mae_m": mean(abs(r["distance_error"]) for r in archive)}
    return metrics


def expected_witnesses(cell):
    required = {select[cell[axis]] for axis, select in AXIS_WITNESSES.items() if cell[axis] in select}
    estimator = cell["estimator"]
    if "igg3" in estimator:
        required.add("igg3_weight")
    if "iae" in estimator:
        required.add("iae_window")
    if cell["preprocess"] == "p01":
        required.add(cell["quality"] + "_gate_applied")
    if cell["mode"] != "cycling":
        required.add("native_counter_selected" if cell["detector"] == "native" else "research_step_adapter_selected")
    if cell["mode"] == "running" and cell["detector"] == "xu_observational":
        required.add("xu_observer_sample")
    if cell["mode"] == "walking":
        detector_witness = {"oak": "oak_sample", "oxford": "oxford_dispatch", "oxford_stream": "oxford_stream_sample"}
        if cell["detector"] in detector_witness:
            required.add(detector_witness[cell["detector"]])
    return required


def cell_result(cell, rows, receipt):
    cohorts = defaultdict(list)
    calls = Counter()
    for row in rows:
        cohorts[row["cohort"]].append(row)
        calls.update(row["calls"])
    absent = sorted(expected_witnesses(cell) - calls.keys())
    failures = {r["id"]: r["integrity"] for r in rows if r["integrity"]}
    bad_custody = any(failure in ("isar_readback_missing", "unsupported_step_authority", "unsupported_step_source")
                      for failure in failures.values())
    unidentified = cell["mode"] in ("running", "walking") or bool(absent)
    if not all(r["has_terminal"] for r in rows):
        status = "FAILED_EXECUTION"
    elif bad_custody:
        status = "FAILED_GUARD"
    else:
        status = "PARTIALLY_IDENTIFIABLE" if unidentified else "COMPLETE"
    limitations = []
    if cell["mode"] == "running":
        limitations.append("Native steps, cadence and independent trajectory are absent from SHL.")
    if cell["mode"] == "walking":
        limitations.append("The Caramaschi release lacks independent step, cadence and stride labels and measured profile height.")
    if cell["preprocess"] == "legacy":
        limitations.append("The streaming quality-gate setting is inactive with preprocessing disabled.")
    if absent:
        limitations.append("The listed algorithm paths have no observed execution witness on these inputs.")
    return {"cell": cell, "status": status, "sessions": len(rows), "witnesses": dict(calls),
            "unobserved_witnesses": absent, "failures": failures,
            "empirical_limitations": limitations,
            "metrics": {key: cohort(group) for key, group in sorted(cohorts.items())},
            "replay_receipt": receipt, "production_eligible": False}


def compare(mode, candidate, control):
    """Fixed coverage and loss vector. Missing endpoints affect only this cell."""
    if candidate["status"] not in ("COMPLETE", "PARTIALLY_IDENTIFIABLE"):
        return None
    if set(candidate["metrics"]) != set(control["metrics"]):
        return None
    if any(control["failures"].get(k) != failure for k, failure in candidate["failures"].items()):
        return None
    # A structural unoffered endpoint has null coverage in the control. A
    # null error with positive offered coverage remains an explicit blocker.
    vector, tiers, secondary = [], [], []
    for name, baseline in control["metrics"].items():
        observed = candidate["metrics"][name]
        tier = []
        for key, scale in LOSSES[mode].items():
            if key == "reconstructed_rmse_m" and baseline.get("reconstructed_coverage") is None:
                continue
            a, b = observed.get(key), baseline.get(key)
            if a is None or b is None:
                return None
            tier.append((a - b) / max(abs(b), scale))
        for key in COVERAGE[mode]:
            base = baseline.get(key)
            if base is None:
                continue
            value = observed.get(key)
            if value is None or value + 1e-12 < base:
                return None
            vector.append(base - value)
        vector.extend(tier)
        tiers.append(mean(tier))
        bounds = observed.get("agreement_95_m")
        if bounds is not None:
            secondary.append(bounds[1] - bounds[0])
        if observed.get("bias_m") is not None:
            secondary.append(abs(observed["bias_m"]))
    alterations = sum(candidate["cell"].get(k) != value for k, value in control["cell"].items()
                      if k not in ("id", "previous_cell"))
    return tuple(vector), (max(vector), mean(tiers), tuple(secondary), alterations, candidate["cell"]["id"])


def pareto(vectors):
    """Keep empirically equivalent front members, using unique vectors for dominance."""
    frontier = []
    for vector in dict.fromkeys(vectors):
        def dominates(a, b):
            return all(x <= y for x, y in zip(a, b)) and a != b
        if any(dominates(other, vector) for other in frontier):
            continue
        frontier = [other for other in frontier if not dominates(vector, other)]
        frontier.append(vector)
    return set(frontier)


def read_compact(path):
    with gzip.open(path, "rt") as stream:
        return {row["id"]: row for row in map(json.loads, stream)}


def matched_accuracy(candidate, control):
    """Report pairwise common reference support without changing other cells."""
    cohorts = defaultdict(lambda: defaultdict(lambda: [0, 0., 0.]))
    for uid, left in control.items():
        right = candidate[uid]
        matched = cohorts[left["cohort"]]
        for name in ("position", "speed", "reconstructed"):
            paired = matched[name]
            for key in left[name].keys() & right[name].keys():
                paired[0] += 1
                paired[1] += left[name][key]
                paired[2] += right[name][key]
    return {
        name: {metric: {"pairs": n, "control": a / n if metric == "speed" else math.sqrt(a / n),
                        "candidate": b / n if metric == "speed" else math.sqrt(b / n)}
               for metric, (n, a, b) in values.items() if n}
        for name, values in cohorts.items()
    }


def atomic_json(path, value):
    with NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as tmp:
        json.dump(value, tmp, allow_nan=False, indent=2)
        tmp.write("\n")
    os.replace(tmp.name, path)


def scorer_hash():
    base = Path(__file__).parent
    return sha256("".join(digest(base / name) for name in (
        "exhaustive_score.py", "global_score.py", "multisport.py", "shl_score.py", "factorial_score.py",
    )).encode()).hexdigest()


def verify_batch(root, mode, path, references, speeds, registered, out):
    receipt = load(path)
    raw = path.with_suffix(".jsonl.gz")
    meta = load(root / "input_manifest.json")[mode]
    if (receipt["runtime_sha"] != EXPERIMENT_RUNTIME or receipt["input_sha256"] != meta["input_sha256"]
            or receipt["adapter_sha256"] != source_hash()
            or receipt["compressed_output_sha256"] != digest(raw)):
        raise ValueError(f"Unverified runtime batch: {path}")
    by_id = {c["id"]: c for c in receipt["batch"]}
    if any(registered.get(cid) != cell for cid, cell in by_id.items()):
        raise ValueError(f"Unregistered runtime batch: {path}")
    scoring_sha = scorer_hash()
    receipt_hash = digest(path)
    if all((out / f"{cid}.json").exists()
           and load(out / f"{cid}.json")["scorer_sha256"] == scoring_sha
           and load(out / f"{cid}.json")["replay_receipt"] == receipt_hash
           and digest(out / f"{cid}.jsonl.gz") == load(out / f"{cid}.json")["session_scores_sha256"]
           for cid in by_id):
        return
    seen = set()
    with gzip.open(raw, "rt") as stream:
        def records():
            for line in stream:
                row = json.loads(line)
                yield row["configuration_id"], row
        for cid, group in itertools.groupby(records(), key=lambda item: item[0]):
            if cid in seen or cid not in by_id:
                raise ValueError(f"Duplicate or unknown cell: {cid}")
            seen.add(cid)
            rows = [compress_scores(row, references[row["id"]], by_id[cid], speeds.get(row["id"], {}))
                    for _, row in group]
            if len(rows) != len(references) or set(r["id"] for r in rows) != set(references):
                raise ValueError(f"Wrong workout membership: {cid}")
            tmp = out / f".{cid}.jsonl.gz"
            with gzip.open(tmp, "wt", compresslevel=3) as scores:
                for row in rows:
                    scores.write(json.dumps(row, allow_nan=False, separators=(",", ":")) + "\n")
            result = cell_result(by_id[cid], rows, receipt_hash)
            result["scorer_sha256"] = scoring_sha
            result["session_scores_sha256"] = digest(tmp)
            os.replace(tmp, out / f"{cid}.jsonl.gz")
            atomic_json(out / f"{cid}.json", result)
    if seen != set(by_id):
        raise ValueError(f"Batch output missing cells: {path}")


def progress(root, output):
    selection = load(RESEARCH / "global_system_development_selection.json")
    aliases = {m: x["configuration"] for m, x in selection["modes"].items()}
    modes = {}
    implementation = source_hash()
    fields = ("mode", "configuration_id", "status", "replays", "development_rank", "pareto",
              "guard", "score_sha256")
    ranking = output / "COMPLETE_CONFIGURATION_RANKING.csv"
    snapshot = output / "EXHAUSTIVE_CONFIGURATION_PROGRESS.json"
    with ranking.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(fields)
        for mode, (_, n) in PRIMARY.items():
            registered = {c["id"]: c for c in registry(root, mode)}
            baseline = next(cell["id"] for cell in registered.values() if
                            all(cell[k] == aliases[mode][k] for k in cell if k not in ("id", "previous_cell")))
            results = {p.stem: load(p) for p in output.glob(f"ex-{mode[0]}-*.json")}
            if set(results) - registered.keys():
                raise ValueError(f"Scored unregistered {mode} cells")
            failed = {p.stem: load(p) for p in (root / "failures" / mode).glob("*.json")}
            if (set(failed) - registered.keys() or
                    any(row["adapter_sha256"] != implementation for row in failed.values())):
                raise ValueError(f"Unverified failed cell: {mode}")
            controls = results.get(baseline)
            ready = len(results.keys() | failed.keys()) == len(registered) and controls is not None
            comparisons = {uid: compare(mode, row, controls) for uid, row in results.items()} if controls else {}
            eligible = {uid: value for uid, value in comparisons.items() if value is not None}
            orders = {uid: index + 1 for index, uid in enumerate(sorted(eligible, key=lambda x: eligible[x][1]))} if ready else {}
            frontier = pareto(value[0] for value in eligible.values()) if ready else set()
            status_counts = Counter()
            matched = read_compact(output / f"{baseline}.jsonl.gz") if mode == "cycling" and controls else None
            if matched:
                comparisons_path = output / "cycling_matched_support.jsonl"
                with comparisons_path.open("w") as target:
                    for uid in sorted(results):
                        candidate = read_compact(output / f"{uid}.jsonl.gz")
                        target.write(json.dumps({"configuration_id": uid, "control": baseline,
                                                 "common_support": matched_accuracy(candidate, matched)}) + "\n")
            for uid in registered:
                row = results.get(uid)
                terminal = row["status"] if row else failed.get(uid, {}).get("status", "PENDING")
                guard = "not_evaluated"
                if row and controls:
                    guard = "scoped_checks_only" if uid in eligible else "development_requirements_failed"
                    if terminal in ("COMPLETE", "PARTIALLY_IDENTIFIABLE") and uid not in eligible:
                        terminal = "FAILED_GUARD"
                status_counts[terminal] += 1
                writer.writerow((mode, uid, terminal, row["sessions"] if row else 0,
                                 orders.get(uid, "—"),
                                 (eligible[uid][0] in frontier if uid in eligible else False) if ready else "—",
                                 guard, digest(output / f"{uid}.json") if row else "—"))
            physical = sum(row["sessions"] for row in results.values())
            logical_complete = sum(row["sessions"] for row in results.values() if row["status"] != "FAILED_EXECUTION")
            pending = status_counts["PENDING"]
            modes[mode] = {"registered": len(registered), "control": baseline,
                           "physically_executed_configurations": len(results),
                           "exact_reused_logical_evaluations": 0,
                           "physical_primary_evaluations": physical,
                           "logical_replays_completed": logical_complete,
                           "statuses": dict(status_counts), "planned_replays": len(registered) * n,
                           "remaining_unexecuted": pending * n,
                           "execution_or_replay_failures": physical - logical_complete + len(failed.keys() - results.keys()) * n,
                           "production_eligible": 0, "ranking_released": ready}
    aggregate_counts = Counter()
    for outcome in modes.values():
        aggregate_counts.update(outcome["statuses"])
    atomic_json(snapshot, {
        "protocol": "EXHAUSTIVE-PRIMARY-3-v1", "modes": modes, "statuses": dict(aggregate_counts),
        "registration_sha256": digest(root / "matrix/index.json"),
        "input_manifest_sha256": digest(root / "input_manifest.json"),
        "runtime": EXPERIMENT_RUNTIME, "adapter_sha256": implementation, "scorer_sha256": scorer_hash(),
        **{k: sum(v[k] for v in modes.values()) for k in ("registered", "physically_executed_configurations",
             "physical_primary_evaluations", "exact_reused_logical_evaluations", "logical_replays_completed",
             "planned_replays", "remaining_unexecuted", "execution_or_replay_failures", "production_eligible")},
    })


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--rtk-source", type=Path, required=True)
    a = p.parse_args()
    a.output.mkdir(parents=True, exist_ok=True)
    for mode in PRIMARY:
        values = {cell["id"]: cell for cell in registry(a.root, mode)}
        refs = load(a.root / f"{mode}-reference.json")
        if digest(a.root / f"{mode}-reference.json") != load(a.root / "input_manifest.json")[mode]["reference_sha256"]:
            raise ValueError(f"Unverified cohort references: {mode}")
        support = cycling_support(a.rtk_source, refs) if mode == "cycling" else {}
        for path in sorted((a.root / "receipts" / mode).glob("*.json")):
            verify_batch(a.root, mode, path, refs, support, values, a.output)
    progress(a.root, a.output)


if __name__ == "__main__":
    main()
