"""Descriptive research tables from sealed System Benchmark outputs.

No sensor input, admission policy, engine, reference or scoring code is changed.
Correlated reference/device views are averaged within recorded physical groups.
"""
from __future__ import annotations

import argparse
from collections import Counter
import copy
import hashlib
import json
import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tooling/verification/integrated_benchmark"))
from system_benchmark import evaluation, reporting  # noqa: E402


def scalar_summary(rows: list[dict], metric: str, unit: str) -> dict:
    result = {}
    for name in (f"mae_{unit}", f"bias_{unit}", "mape_pct"):
        value, groups, datasets = reporting._grouped_metric(rows, f"{metric}.{name}")
        result[name] = value
        result[f"{name}_physical_groups"] = groups
        result[f"{name}_datasets"] = datasets
    squared = []
    for row in rows:
        value = reporting.metric_value(row, f"{metric}.rmse_{unit}")
        if value is not None:
            item = copy.deepcopy(row)
            item["metrics"]["mean_squared_error"] = value * value
            squared.append(item)
    mse, groups, _ = reporting._grouped_metric(squared, "mean_squared_error")
    result[f"rmse_{unit}"] = math.sqrt(mse) if mse is not None else None
    result["rmse_physical_groups"] = groups
    result["attempted_units"] = len(rows)
    result["supported_units"] = sum(
        reporting.metric_value(row, f"{metric}.mae_{unit}") is not None for row in rows)
    result["status"] = (
        "EVALUATED" if result["supported_units"] else
        "UNAVAILABLE" if any(row.get("status") in ("UNAVAILABLE", "ENGINE_FAILURE") or
                             row.get("metrics", {}).get(metric, {}).get("status") == "UNAVAILABLE"
                             for row in rows) else "NOT_SUPPORTED")
    return result


def summarize_run(run: dict) -> dict:
    rows = run["results"]
    # Validates the complete status partition, including unsupported attempts.
    coverage = reporting.coverage_rows(rows)
    datasets = {}
    for dataset in sorted({r["dataset_id"] for r in rows}):
        selected = [r for r in rows if r["dataset_id"] == dataset]
        entry = {"source_units": len({r["session_id"] for r in selected}),
                 "modules": {}}
        for module in sorted({r["module"] for r in selected}):
            subset = [r for r in selected if r["module"] == module]
            metrics = {"status_counts": dict(Counter(r["status"] for r in subset))}
            if module in ("outdoor", "stationary"):
                metrics["distance"] = scalar_summary(subset, "distance", "m")
                tiers = sorted({row.get("reference_tier") for row in subset if row.get("reference_tier")})
                if tiers:
                    metrics["reference_tiers"] = {tier: scalar_summary(
                        [row for row in subset if row.get("reference_tier") == tier], "distance", "m")
                        for tier in tiers}
            if module == "steps":
                metrics["steps"] = scalar_summary(subset, "steps", "steps")
            if module == "environment":
                pooled = evaluation.aggregate(subset)["modules"][module]["metrics"].get("environment", {})
                metrics["pooled_reference_epochs"] = pooled
                for key in ("macro_f1", "accuracy", "coverage", "observation_coverage"):
                    value, groups, _ = reporting._grouped_metric(subset, f"environment.{key}")
                    metrics[f"group_mean_{key}"] = value
                    metrics[f"{key}_physical_groups"] = groups
                uncertain_rows = copy.deepcopy(subset)
                for row in uncertain_rows:
                    env = row.get("metrics", {}).get("environment", {})
                    if env.get("support", 0) > 0:
                        row["metrics"]["uncertain_rate"] = env["unknown_n"] / env["support"]
                metrics["group_mean_uncertain_rate"] = reporting._grouped_metric(uncertain_rows, "uncertain_rate")[0]
            entry["modules"][module] = metrics
        # One representative diagnostic per original source unit. Do not
        # multiply observational counters by the number of evaluated modules.
        representatives = {}
        for row in selected:
            key = row["session_id"]
            diagnostics = row.get("diagnostics")
            # Admission/status rows carry a list, without native observations.
            if not isinstance(diagnostics, dict):
                continue
            if diagnostics.get("sample_n", 0) > representatives.get(key, {}).get("sample_n", -1):
                representatives[key] = diagnostics
        entry["observational_diagnostics"] = {
            field: sum(v.get(field, 0) for v in representatives.values())
            for field in ("sample_n", "source_change_n", "backward_timestamp_n",
                          "same_timestamp_distance_gain_n", "same_timestamp_distance_gain_m",
                          "distance_decrease_n", "invalid_distance_n",
                          "explicitly_unavailable_source_n")}
        entry["gps_observations"] = {
            field: sum(v.get("engine_coverage", {}).get(field, 0) for v in representatives.values())
            for field in ("gps_accepted", "gps_rejected")}
        entry["physical_source_ownership_accuracy"] = "NOT_SUPPORTED"
        datasets[dataset] = entry
    failures = [{k: row.get(k) for k in ("dataset_id", "session_id", "module", "status", "reason")}
                for row in rows if row["status"] in ("ENGINE_FAILURE", "UNAVAILABLE")]
    worst = []
    for row in sorted(rows, key=lambda r: reporting.metric_value(r, "distance.mae_m") or -1, reverse=True):
        value = reporting.metric_value(row, "distance.mae_m")
        if value is not None and row["module"] == "outdoor":
            worst.append({k: row.get(k) for k in ("dataset_id", "session_id", "group_id", "reference_tier")}
                         | {"absolute_error_m": value, "signed_error_m": reporting.metric_value(row, "distance.bias_m")})
        if len(worst) == 10:
            break
    return {"run_id": run["run_id"], "runtime_commit": run["engine_commit"],
            "configuration_hash": run["configuration_hash"],
            "benchmark_version": run["benchmark_version"],
            "methodology_hash": run["methodology_hash"],
            "scoring_source_sha256": run["scoring_source_sha256"],
            "dataset_manifest_hash": run["dataset_manifest_hash"],
            "source_units": sum(v["source_units"] for v in datasets.values()),
            "attempted_module_units": len(rows), "coverage": coverage,
            "status_counts": dict(Counter(r["status"] for r in rows)),
            "datasets": datasets, "failures_and_unavailable": failures,
            "worst_outdoor_recordings": worst}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    for directory in (args.baseline, args.candidate):
        if not (directory / "artifacts_sha256.json").is_file():
            raise ValueError(f"A checksum-sealed run is required: {directory}")
    baseline = reporting.read_run(args.baseline)
    candidate = reporting.read_run(args.candidate)
    comparison = reporting.compare_runs(baseline, candidate)
    result = {"schema_version": 1, "designation": "EXPOSED_DEVELOPMENT",
              "aggregation": "mean within physical group, then equal dataset means; RMSE is sqrt of weighted mean squared error; pooled confusion is descriptive epochs only",
              "tool_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "source_run_sha256": {run["run_id"]: hashlib.sha256((directory / "run.json").read_bytes()).hexdigest()
                                    for directory, run in ((args.baseline, baseline), (args.candidate, candidate))},
              "baseline": summarize_run(baseline), "candidate": summarize_run(candidate),
              "comparison": comparison,
              "limitations": ["Domain service replay, not physical application evaluation.",
                              "Source diagnostics do not prove physical ownership or double counting.",
                              "Null precision and unavailable/unsupported endpoints are not zero error.",
                              "Repeated executions of the same recordings do not add independent samples."]}
    if args.output.exists():
        raise FileExistsError(f"Refusing to overwrite summary: {args.output}")
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(args.output)


if __name__ == "__main__":
    main()
