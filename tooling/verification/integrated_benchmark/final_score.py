"""Score the unified Record run and reproduce the frozen development endpoints."""

import argparse
from collections import Counter, defaultdict
import csv
import json
import math
from pathlib import Path
from statistics import mean, stdev

from dataset import sha256
from final_replay import MODES, RESEARCH
from global_inputs import cases, load
from global_score import reduce, session
from shl_score import TASKS, classification, observe, terminal_motion

EXPECTED = {
    "walking": ("accepted_gnss", "fritschCarlsonS2"),
    "running": ("aekf_4state", "fritschCarlsonS2"),
    "cycling": ("cartesian_cv", "monotonePchip"),
}
ALGORITHM_NAMES = {
    "walking": ("Accepted GNSS coordinates with stationary marker hold", "Fritsch–Carlson S2"),
    "running": ("Heading adaptive extended Kalman filter with Joseph covariance", "Fritsch–Carlson S2"),
    "cycling": ("Cartesian constant-velocity Kalman filter", "Monotone piecewise cubic Hermite interpolation"),
}
CYCLING_RECONSTRUCTION_NAMES = {
    "monotonePchip": ALGORITHM_NAMES["cycling"][1],
    "fritschCarlsonS2": "Fritsch–Carlson S2",
}
DISPLAY_FILTER_NAMES = {
    "accepted_gnss": ALGORITHM_NAMES["walking"][0],
    "aekf_4state": ALGORITHM_NAMES["running"][0],
    "cartesian_cv": ALGORITHM_NAMES["cycling"][0],
}
CLIENT_KEYS = ("mode", "distance_m", "duration_s", "moving_s", "steps", "calories_kcal",
               "avg_speed_kmh", "gps_raw_count", "step_raw_count", "step_sources", "coverage", "xu_observations")
WORKER_KEYS = ("distance_m", "duration_s", "moving_s", "steps", "calories_kcal", "equal_at_mm")
RECONCILIATION_KEYS = ("reason", "selected", "exact_replay")


def prior_rows(output, proof):
    path = output / "post-results.jsonl"
    if sha256(path) != proof["host_result_sha256"] or load(output / "post-receipt.json") != proof:
        raise ValueError(f"Retained development result differs: {output}")
    return {row["id"]: row for row in cases(path)}


def historical_rows(development, auxiliary, selection):
    publication = load(RESEARCH / "global_system_confirmation_results.json")
    for mode in MODES:
        selected = selection["modes"][mode]["configuration"]["id"]
        for key, row in prior_rows(development / "runs" / selected, publication[mode]["proofs"][selected]).items():
            yield f"{mode}/{key}", row
    archive = load(RESEARCH / "global_system_step_cadence_results.json")["cells"]["a00"]
    for key, row in prior_rows(auxiliary / "runs" / "a00", archive["receipt"]).items():
        if key.startswith(("Cambridge/", "PedEval/", "OxfordWPD/")):
            yield f"aux/walking/{key}", row


def same(current, previous):
    if isinstance(current, bool) or isinstance(previous, bool):
        return current is previous
    if isinstance(current, (int, float)) and isinstance(previous, (int, float)):
        return math.isclose(current, previous, rel_tol=1e-12, abs_tol=1e-10)
    if isinstance(current, list) and isinstance(previous, list):
        return len(current) == len(previous) and all(same(a, b) for a, b in zip(current, previous))
    if isinstance(current, dict) and isinstance(previous, dict):
        return current.keys() == previous.keys() and all(same(v, previous[k]) for k, v in current.items())
    return current == previous


def differences(row, previous):
    fields = [name for name in ("epochs", "states", "motion_intervals", "timed_reconstruction",
                                 "auto_pause_entries", "step_distance_m", "sources")
              if not same(row.get(name), previous.get(name))]
    for side, keys in (("client", CLIENT_KEYS), ("worker", WORKER_KEYS)):
        fields.extend(f"{side}.{key}" for key in keys if not same(row[side].get(key), previous[side].get(key)))
    current = row["worker"].get("reconciliation") or {}
    old = previous["worker"].get("reconciliation") or {}
    fields.extend(f"worker.{key}" for key in RECONCILIATION_KEYS if not same(current.get(key), old.get(key)))
    return fields


def report_hapt(row, ref):
    counts = {task: Counter() for task in TASKS}
    for timestamp, *_ in row.get("states", ()):
        midpoint = timestamp - 500_000
        if timestamp <= 10_000_000:
            continue
        labels = [moving for start, end, moving in ref["activity_intervals_us"] if start <= midpoint < end]
        if len(labels) == 1:
            observe(counts["terminal_moving"], labels[0], terminal_motion(row.get("motion_intervals"), timestamp))
    return counts


def measure(row, ref, mode, previous, aux, expected):
    cell = {"mode": mode, "detector": "oak"}
    result = session(row, ref, cell)
    if ref["dataset"] in ("Cambridge", "PedEval"):
        result["step_eligible"] = True
        if result["steps"] is not None:
            result["step_abs"] = abs(result["steps"] - ref["steps"])
    if ref["dataset"] == "ShakeUnlock":
        result["cohort"] += ":" + ref["posture"]
    if ref["dataset"] == "HAPT":
        result["classified"] = report_hapt(row, ref)
    cadence = ref.get("cadence", {})
    timestamps = sorted(map(int, ref.get("rtk", {})))
    speed_offer = sum(750_000 <= after - before <= 1_250_000 for before, after in zip(timestamps, timestamps[1:]))
    measured = {str(t): spm for t, spm in row["cadence_epochs"] if spm is not None}
    cadence_errors = [abs(measured[key] - label) for key, label in cadence.items() if key in measured]
    selected = (row["gps_algorithm"], row["reconstruction_method"])
    expected_filter, expected_interpolation = expected[mode]
    row_worker = row.get("worker") or {}
    row_client = row.get("client") or {}
    result.update(mode=mode, gps_algorithm=selected[0], reconstruction_method=selected[1],
                  correct_selection=selected[0] == expected_filter and selected[1] in (None, expected_interpolation),
                  cadence_n=len(cadence_errors), cadence_reference_n=len(cadence),
                  cadence_error=sum(cadence_errors), speed_reference_n=speed_offer,
                  duration_s=row_client.get("duration_s"),
                  moving_s=row_client.get("moving_s"), avg_speed_kmh=row_client.get("avg_speed_kmh"),
                  worker_duration_s=row_worker.get("duration_s"), worker_moving_s=row_worker.get("moving_s"),
                  calories_kcal=row_client.get("calories_kcal"), worker_steps=row_worker.get("steps"),
                  worker_calories_kcal=row_worker.get("calories_kcal"),
                  xu_reference=ref.get("xu_reference_steps"),
                  parity_scope="expanded" if previous else ("auxiliary" if aux else "new_inertial_scope"),
                  parity=differences(row, previous or aux) if (previous or aux) else None,
                  cadence_parity=same(row["cadence_epochs"], aux.get("cadence_epochs")) if cadence and aux else None)
    return result


def cohort_stats(rows):
    support = {key: {row["id"]: set(row[key]) for row in rows}
               for key in ("position", "speed", "reconstructed")}
    outcome = reduce(rows, support)
    distances = [r["distance_error"] for r in rows if "distance_error" in r]
    bias = mean(distances) if distances else None
    spread = 1.96 * stdev(distances) if len(distances) > 1 else None
    cadence_n = sum(r["cadence_n"] for r in rows)
    cadence_offer = sum(r["cadence_reference_n"] for r in rows)
    speed_offer = sum(r["speed_reference_n"] for r in rows)
    valid_stationary_steps = [r["step_abs"] for r in rows if r["stationary"] and r["step_abs"] is not None]
    paired = [r for r in rows if r["parity"] is not None]
    outcome.update(
        signed_distance_bias_m=bias,
        distance_rmse_m=math.sqrt(mean(x * x for x in distances)) if distances else None,
        distance_agreement_95_m=[bias - spread, bias + spread] if spread is not None else None,
        cadence_mae_spm=sum(r["cadence_error"] for r in rows) / cadence_n if cadence_n else None,
        cadence_coverage=cadence_n / cadence_offer if cadence_offer else None,
        cadence_scored=cadence_n, cadence_offered=cadence_offer,
        stationary_false_step_workouts=sum(count > 0 for count in valid_stationary_steps)
        if valid_stationary_steps else None,
        speed_reference_support=speed_offer,
        estimator_counts=dict(Counter(r["gps_algorithm"] for r in rows)),
        reconstruction_counts=dict(Counter(r["reconstruction_method"] or "not_used" for r in rows)),
        exact_prior_comparisons=len(paired),
        prior_difference_counts=dict(Counter(d for r in paired for d in r["parity"])),
        cadence_exact_comparisons=sum(r["cadence_parity"] is True for r in rows),
    )
    return outcome


def export_sessions(output, rows):
    fields = ("mode", "cohort", "group", "id", "gps_algorithm", "reconstruction_method", "distance_m",
              "worker_m", "reference_m", "distance_ape", "distance_claim", "avg_speed_kmh", "duration_s",
              "moving_s", "worker_duration_s", "worker_moving_s", "calories_kcal", "worker_calories_kcal",
              "steps", "worker_steps", "reference_steps", "step_abs", "cadence_mae_spm", "cadence_n",
              "cadence_reference_n", "xu_observations", "xu_reference", "position_rmse_m", "position_n",
              "speed_mae_mps", "speed_n", "speed_reference_n", "reconstruction_rmse_m", "reconstruction_n", "offered_position",
              "offered_reconstructed", "still_f1", "still_coverage", "moving_f1", "moving_coverage",
              "indoor_f1", "indoor_coverage", "pauses", "unknown_fraction", "integrity", "reconciliation",
              "isar_readback", "distance_agreement_mm", "step_agreement", "host_ms", "us_per_event",
              "parity_scope", "parity", "cadence_parity")
    with (output / "final_integrated_system_sessions.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fields, lineterminator="\n")
        writer.writeheader()
        for row in rows:
            row["cadence_mae_spm"] = row["cadence_error"] / row["cadence_n"] if row["cadence_n"] else None
            for axis, name in (("position", "position_rmse_m"), ("speed", "speed_mae_mps"),
                               ("reconstructed", "reconstruction_rmse_m")):
                values = row[axis].values()
                row[("reconstruction" if axis == "reconstructed" else axis) + "_n"] = len(values)
                row[name] = (mean(values) if axis == "speed" else math.sqrt(mean(values))) if values else None
            for task, label in (("gps_stationary", "still"), ("terminal_moving", "moving"), ("iod_indoor", "indoor")):
                if row["classified"]:
                    classified = classification(row["classified"][task])
                    for metric in ("f1", "coverage"):
                        row[f"{label}_{metric}"] = classified[metric]
            if row["parity"] is not None:
                row["parity"] = "|".join(row["parity"]) or "pass"
            writer.writerow({k: row[k] if row.get(k) is not None else "—" for k in fields})


def score(
    root,
    development,
    auxiliary,
    output,
    runtime,
    *,
    running_filter=EXPECTED["running"][0],
    cycling_filter=EXPECTED["cycling"][0],
    cycling_reconstruction=EXPECTED["cycling"][1],
):
    expected = {
        **EXPECTED,
        "running": (running_filter, EXPECTED["running"][1]),
        "cycling": (cycling_filter, cycling_reconstruction),
    }
    algorithm_names = {
        **ALGORITHM_NAMES,
        "running": (
            DISPLAY_FILTER_NAMES[running_filter],
            ALGORITHM_NAMES["running"][1],
        ),
        "cycling": (
            DISPLAY_FILTER_NAMES[cycling_filter],
            CYCLING_RECONSTRUCTION_NAMES[cycling_reconstruction],
        ),
    }
    manifest = load(root / "input_manifest.json")
    receipt = load(root / "post-receipt.json")
    path = root / "post-results.jsonl"
    if (receipt["runtime_sha"] != runtime or receipt["input_sha256"] != manifest["input_sha256"]
            or not receipt["application_defaults"] or receipt["host_result_sha256"] != sha256(path)
            or manifest["reference_sha256"] != sha256(root / "reference.json")):
        raise ValueError("Unified Record or reference receipt differs")
    selection_path = RESEARCH / "global_system_development_selection.json"
    selection = load(selection_path)
    for name, digest in selection["evidence"].items():
        if sha256(RESEARCH / name) != digest:
            raise ValueError(f"Frozen supporting result differs: {name}")
    previous = dict(historical_rows(development, auxiliary, selection))
    refs = load(root / "reference.json")
    cohorts = defaultdict(list)
    all_rows, failures = [], {}
    for row in cases(path):
        key = row["id"]
        ref = refs.pop(key)
        if not row.get("worker"):
            failures[key] = row.get("failure") or row.get("worker_failure") or "terminal worker unavailable"
            continue
        mode = key.split("/")[0]
        aux = previous.get("aux/" + key)
        result = measure(row, ref, mode, previous.get(key), aux, expected)
        cohorts[mode, result["cohort"]].append(result)
        all_rows.append(result)
    if refs:
        raise ValueError(f"Missing {len(refs)} registered replay outputs")
    if failures:
        raise ValueError(f"Terminal replay failures: {failures}")
    if not all(r["correct_selection"] for r in all_rows):
        raise ValueError("Unexpected algorithm selection in Isar audit")
    results = {m: {dataset: cohort_stats(rows) for (mode, dataset), rows in sorted(cohorts.items()) if mode == m}
               for m in MODES}
    for m in MODES:
        if not any(outcome["reconstruction_counts"].get(expected[m][1]) for outcome in results[m].values()):
            raise ValueError(f"{m}: registered reconstruction never executed")
    output.mkdir(parents=True, exist_ok=True)
    (output / "final_integrated_system_results.json").write_text(json.dumps({
        "runtime": runtime, "scope": "exposed_development", "selection_sha256": sha256(selection_path),
        "input_manifest": manifest, "receipt": receipt, "terminal_success": len(all_rows),
        "selected_algorithms": {m: {"live_display": display, "display_reconstruction": reconstruction}
                                for m, (display, reconstruction) in algorithm_names.items()},
        "modes": results,
    }, indent=2, allow_nan=False) + "\n")
    export_sessions(output, all_rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("input", "development", "auxiliary", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("runtime")
    parser.add_argument("--running-filter", choices=DISPLAY_FILTER_NAMES,
                        default=EXPECTED["running"][0],
                        help="Expected Running display filter for the supplied runtime pin")
    parser.add_argument("--cycling-filter", choices=DISPLAY_FILTER_NAMES,
                        default=EXPECTED["cycling"][0],
                        help="Expected Cycling display filter for the supplied runtime pin")
    parser.add_argument("--cycling-reconstruction", choices=CYCLING_RECONSTRUCTION_NAMES,
                        default=EXPECTED["cycling"][1],
                        help="Expected Cycling finalizer for the supplied runtime pin")
    args = parser.parse_args()
    score(args.input, args.development, args.auxiliary, args.output, args.runtime,
          running_filter=args.running_filter,
          cycling_filter=args.cycling_filter,
          cycling_reconstruction=args.cycling_reconstruction)
