"""Immutable, human-readable and machine-readable System Benchmark reports.

Only unit-level diagnostics are stored; sensor recordings remain in ignored
historical datasets. All aggregate means use physical session groups rather
than correlated reference views as independent observations.
"""

from __future__ import annotations

import csv
from collections import Counter, defaultdict
from datetime import datetime, timezone
from html import escape
import hashlib
import json
import math
from pathlib import Path
import statistics
import uuid

from . import BENCHMARK_VERSION

# Preserve both sealed pre-freeze result formats for historical custody.
# Reading a verified legacy artifact never promotes its metrics to the current
# scientific method: compare_runs still enforces exact benchmark/methodology
# and scorer-source identities. Do not mutate historical artifacts.
READABLE_BENCHMARK_VERSIONS = frozenset(("1.0.0", "1.0.1", "1.1.0", BENCHMARK_VERSION))
STATUS_CATEGORIES = ("EVALUATED", "NOT_TESTED", "NOT_SUPPORTED",
                     "UNAVAILABLE", "ENGINE_FAILURE")

METRIC_ROWS = (
    ("Outdoor Walking MAPE", "outdoor", "walking", "distance_mape_pct"),
    ("Outdoor Running MAPE", "outdoor", "running", "distance_mape_pct"),
    ("Outdoor Cycling MAPE", "outdoor", "cycling", "distance_mape_pct"),
    ("Walking fallback distance MAPE", "indoor", "walking", "distance_mape_pct"),
    ("Running fallback distance MAPE", "indoor", "running", "distance_mape_pct"),
    ("Walking step-count error", "steps", "walking", "step_count_percentage_error"),
    ("Running step-count error", "steps", "running", "step_count_percentage_error"),
    ("Environment macro F1", "environment", None, "macro_f1"),
    ("Indoor-to-Outdoor latency", "switching", None, "indoor_to_outdoor_latency_s"),
    ("Outdoor-to-Indoor latency", "switching", None, "outdoor_to_indoor_latency_s"),
    ("Mixed-route distance error", "switching", None, "mixed_route_distance_error_m"),
    ("Stationary false GPS distance", "stationary", "stationary", "stationary_false_distance_m"),
)


def canonical_json(document: object) -> bytes:
    return json.dumps(document, sort_keys=True, ensure_ascii=False,
                      separators=(",", ":"), allow_nan=False).encode("utf-8")


def sha256_json(document: object) -> str:
    return hashlib.sha256(canonical_json(document)).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True,
                               ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8")


def new_result_directory(root: Path, prefix: str = "run") -> Path:
    root.mkdir(parents=True, exist_ok=True)
    # UTC timestamp is informative; UUID prevents collisions without overwrites.
    for _ in range(4):
        name = (f"{prefix}-{datetime.now(timezone.utc):%Y%m%dT%H%M%SZ}-"
                f"{uuid.uuid4().hex[:12]}")
        path = root / name
        try:
            path.mkdir()
            return path
        except FileExistsError:
            continue
    raise FileExistsError("Unable to allocate an immutable result directory")


def read_run(directory: Path) -> dict:
    path = directory / "run.json"
    if not path.is_file():
        raise FileNotFoundError(f"No recorded benchmark run at {path}")
    receipts = directory / "artifacts_sha256.json"
    if receipts.is_file():
        expected = json.loads(receipts.read_text(encoding="utf-8"))
        for relative, digest in expected.items():
            artifact = directory / relative
            if (not artifact.is_file() or
                    hashlib.sha256(artifact.read_bytes()).hexdigest() != digest):
                raise ValueError(f"Benchmark artifact checksum mismatch: {relative}")
    result = json.loads(path.read_text(encoding="utf-8"))
    if result.get("benchmark_version") not in READABLE_BENCHMARK_VERSIONS:
        raise ValueError("Incompatible benchmark results version")
    return result


def metric_value(record: dict, metric: str) -> float | None:
    source = record.get("metrics", {})
    if "." in metric:
        parent, child = metric.split(".", 1)
        group = source.get(parent, {})
        if not isinstance(group, dict) or group.get("status") != "EVALUATED":
            return None
        value = group.get(child)
    else:
        value = source.get(metric)
    if isinstance(value, dict):
        if value.get("status") not in (None, "AVAILABLE", "EVALUATED"):
            return None
        value = value.get("value")
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    return float(value) if math.isfinite(value) else None


def _grouped_metric(rows: list[dict], metric: str) -> tuple[float | None, int, int]:
    """Two-level macro mean: physical group, then dataset.

    The group count is reported alongside support; no reference-tier copy can
    increase the denominator of independent physical sessions.
    """
    groups: dict[tuple[str, str], list[float]] = defaultdict(list)
    for row in rows:
        value = metric_value(row, metric)
        if value is None:
            continue
        key = (row.get("dataset_id", "unknown"),
               row.get("group_id") or row.get("recording_id") or row["session_id"])
        groups[key].append(value)
    datasets: dict[str, list[float]] = defaultdict(list)
    for (dataset_id, _), values in groups.items():
        datasets[dataset_id].append(statistics.mean(values))
    if not datasets:
        return None, 0, 0
    return statistics.mean(statistics.mean(v) for v in datasets.values()), len(groups), len(datasets)


def metric_table(rows: list[dict]) -> list[dict]:
    table = []
    for label, module, activity, metric in METRIC_ROWS:
        eligible = [r for r in rows
                    if r.get("module") == module and
                    (activity is None or r.get("activity") == activity)]
        value, groups, datasets = _grouped_metric(eligible, metric)
        status = ("AVAILABLE" if value is not None else
                  "UNAVAILABLE" if any(r.get("status") in ("UNAVAILABLE", "ENGINE_FAILURE")
                                       for r in eligible) else
                  "NOT_SUPPORTED" if eligible and
                  all(r.get("status") == "NOT_SUPPORTED" for r in eligible)
                  else "NOT_SUPPORTED")
        table.append({"label": label, "module": module, "activity": activity,
                      "key": metric, "value": value, "physical_groups": groups,
                      "datasets": datasets, "attempted_units": len(eligible),
                      "status": status})
    return table


def scoped_metrics(rows: list[dict], dimension: str) -> list[dict]:
    """Macro means with physical group IDs, separately for each dataset/activity."""
    grouped: dict[str, list[dict]] = defaultdict(list)
    for row in rows:
        grouped[str(row.get(dimension) or "unknown")].append(row)
    result = []
    for name, subset in sorted(grouped.items()):
        for metric in metric_table(subset):
            result.append({dimension: name, **metric})
    return result


def _csv(path: Path, rows: list[dict], headings: list[str]) -> None:
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=headings, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def _flatten(row: dict) -> dict:
    item = {k: row.get(k) for k in
            ("dataset_id", "session_id", "recording_id", "group_id", "participant_id",
             "device_id", "reference_tier", "activity", "module", "status", "reason",
             "observations", "coverage", "reference_provenance", "designation")}
    item["diagnostics"] = json.dumps(row.get("diagnostics", []), sort_keys=True)
    for key, value in row.get("metrics", {}).items():
        item[key] = value.get("value") if isinstance(value, dict) else value
    return item


def _svg(path: Path, title: str, labels: list[str], values: list[float | None],
         unit: str = "") -> None:
    """Zero-dependency, portable SVG bar chart (null values stay unplotted)."""
    width = 940
    step = 37
    height = max(165, 110 + step * len(labels))
    valid = [abs(v) for v in values if v is not None and math.isfinite(v)]
    scale = (max(valid) or 1) if valid else 1
    elements = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        '<rect width="100%" height="100%" fill="#fff"/>',
        f'<text x="20" y="33" font-family="sans-serif" font-size="19" font-weight="600">{escape(title)}</text>',
        '<line x1="390" y1="60" x2="390" y2="' + str(height - 20) + '" stroke="#999"/>',
    ]
    for index, (label, value) in enumerate(zip(labels, values)):
        y = 66 + index * step
        elements.append(f'<text x="375" y="{y + 16}" text-anchor="end" font-family="sans-serif" font-size="12">{escape(str(label)[:53])}</text>')
        if value is None or not math.isfinite(value):
            elements.append(f'<text x="401" y="{y + 16}" fill="#777" font-family="sans-serif" font-size="12">NO_SCORE</text>')
            continue
        bar_width = round(430 * abs(value) / scale)
        color = "#9f3535" if value < 0 else "#266b8a"
        elements.append(f'<rect x="390" y="{y + 2}" width="{bar_width}" height="22" fill="{color}"/>')
        elements.append(f'<text x="{400 + bar_width}" y="{y + 18}" font-family="sans-serif" font-size="12">{value:.3f}{escape(unit)}</text>')
    elements.append("</svg>")
    path.write_text("\n".join(elements) + "\n", encoding="utf-8")


def _environment_svg(path: Path, records: list[dict]) -> None:
    matrix: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    for row in records:
        if row.get("module") != "environment":
            continue
        original = row.get("confusion_matrix", {})
        for actual, predictions in original.items():
            if not isinstance(predictions, dict):
                continue
            for prediction, count in predictions.items():
                if isinstance(count, int) and count >= 0:
                    matrix[actual][prediction] += count
    labels = ("indoor", "outdoor", "uncertain")
    max_count = max([matrix[a][p] for a in labels for p in labels] or [0], default=0)
    if max_count == 0:
        path.write_text(
            '<svg xmlns="http://www.w3.org/2000/svg" width="580" height="120">'
            '<rect width="100%" height="100%" fill="#fff"/>'
            '<text x="20" y="35" font-family="sans-serif" font-size="18">'
            'Environment confusion matrix</text>'
            '<text x="20" y="70" font-family="sans-serif" font-size="14">'
            'NO_SCORE — no eligible classifier outputs</text>'
            '</svg>\n', encoding="utf-8")
        return
    shapes = ['<svg xmlns="http://www.w3.org/2000/svg" width="580" height="400">',
              '<rect width="100%" height="100%" fill="#fff"/>',
              '<text x="20" y="32" font-size="19" font-family="sans-serif">Environment confusion matrix</text>',
              '<text x="20" y="62" font-size="12" font-family="sans-serif">Rows: reference, columns: engine prediction (uncertain included)</text>']
    for i, actual in enumerate(labels):
        shapes.append(f'<text x="140" y="{140+i*72}" font-size="13" text-anchor="end" font-family="sans-serif">{actual}</text>')
        for j, pred in enumerate(labels):
            if i == 0:
                shapes.append(f'<text x="{185+j*110}" y="99" font-size="13" text-anchor="middle" font-family="sans-serif">{pred}</text>')
            n = matrix[actual][pred]
            opacity = 0.08 + 0.77 * n / max_count if max_count else 0.08
            shapes.append(f'<rect x="{132+j*110}" y="{108+i*72}" width="104" height="65" fill="#246b95" fill-opacity="{opacity:.3f}"/>')
            shapes.append(f'<text x="{185+j*110}" y="{146+i*72}" font-size="14" text-anchor="middle" font-family="sans-serif">{n}</text>')
    shapes.append("</svg>")
    path.write_text("\n".join(shapes) + "\n", encoding="utf-8")


def _format(value: float | None, suffix: str = "") -> str:
    return f"{value:.4f}{suffix}" if value is not None else "NOT_TESTED"


def publish_run(run_dir: Path, document: dict) -> None:
    """Write initial immutable result set; fail closed on existing output."""
    if any(run_dir.iterdir()):
        raise FileExistsError(f"Refusing to overwrite benchmark results: {run_dir}")
    write_json(run_dir / "run.json", document)
    rows = document.get("results", [])
    with (run_dir / "sessions.jsonl").open("w", encoding="utf-8") as handle:
        for row in rows:
            handle.write(canonical_json(row).decode("utf-8") + "\n")
    flattened = [_flatten(row) for row in rows]
    headings = list(dict.fromkeys(key for row in flattened for key in row))
    _csv(run_dir / "sessions.csv", flattened, headings or ["session_id"])
    summary = metric_table(rows)
    metric_headings = ["label", "module", "activity", "key", "value", "physical_groups",
                       "datasets", "attempted_units", "status"]
    _csv(run_dir / "metrics.csv", summary,
         metric_headings)
    dataset_table = scoped_metrics(rows, "dataset_id")
    activity_table = scoped_metrics(rows, "activity")
    _csv(run_dir / "dataset_metrics.csv", dataset_table, ["dataset_id"] + metric_headings)
    _csv(run_dir / "activity_metrics.csv", activity_table, ["activity"] + metric_headings)
    coverage = coverage_rows(rows)
    _csv(run_dir / "coverage.csv", coverage,
         ["dataset_id", "attempted_units", "evaluated_units",
          "not_tested_units", "not_supported_units", "unavailable_units",
          "failed_units"])
    plots = run_dir / "charts"
    plots.mkdir()
    dist = [r for r in rows if r.get("module") in ("outdoor", "indoor")]
    ordered = sorted(dist, key=lambda r: metric_value(r, "distance_mape_pct") or -1, reverse=True)[:30]
    _svg(plots / "distance-errors.svg", "Distance error by recording (MAPE)",
         [r.get("session_id", "") for r in ordered],
         [metric_value(r, "distance_mape_pct") for r in ordered], "%")
    _environment_svg(plots / "environment-confusion.svg", rows)
    for dataset_id, dataset_rows in sorted(_by_dataset(rows).items()):
        if any(row.get("module") == "environment" and
               row.get("status") == "EVALUATED" for row in dataset_rows):
            _environment_svg(plots / f"environment-confusion-{dataset_id}.svg",
                             dataset_rows)
    _svg(plots / "coverage.svg", "Evaluated units per historical dataset",
         [r["dataset_id"] for r in coverage],
         [float(r["evaluated_units"]) for r in coverage])
    designation = document.get("designation", "UNKNOWN")
    scope = ("Historical exposed/development; diagnostic use only"
             if designation == "EXPOSED_DEVELOPMENT"
             else "Field recording schema validated; physical evidence requires independent review")
    lines = [
        "# AETRON System Benchmark — Diagnostic Run", "",
        f"- Run: `{document['run_id']}`",
        f"- Engine: `{document['engine_id']}` at `{document['engine_commit']}`",
        f"- Algorithm version: `{document.get('algorithm_version')}`",
        f"- Configuration SHA-256: `{document['configuration_hash']}`",
        f"- Dataset manifest SHA-256: `{document['dataset_manifest_hash']}`",
        f"- Benchmark version: `{BENCHMARK_VERSION}`",
        f"- Split: `{designation}`; {scope}", "",
        "## Measured metric support", "",
        "| Metric | Value | Physical groups | Datasets | Status |",
        "|---|---:|---:|---:|---|",
    ]
    lines += [f"| {r['label']} | {_format(r['value'])} | {r['physical_groups']} | "
              f"{r['datasets']} | {r['status']} |" for r in summary]
    lines += ["", "## Per-dataset coverage", "",
              "| Dataset | Attempted | Evaluated | Not tested | Not supported | Unavailable | Engine failures |",
              "|---|---:|---:|---:|---:|---:|---:|"]
    lines += [f"| {r['dataset_id']} | {r['attempted_units']} | {r['evaluated_units']} | "
              f"{r['not_tested_units']} | {r['not_supported_units']} | "
              f"{r['unavailable_units']} | "
              f"{r['failed_units']} |" for r in coverage]
    lines += ["", "## Per-dataset available metrics", "",
              "| Dataset | Metric | Value | Physical groups |",
              "|---|---|---:|---:|"]
    for metric in dataset_table:
        if metric["value"] is not None:
            lines.append(f"| {metric['dataset_id']} | {metric['label']} | "
                         f"{_format(metric['value'])} | {metric['physical_groups']} |")
    lines += ["", "## Per-activity available metrics", "",
              "| Activity | Metric | Value | Physical groups |",
              "|---|---|---:|---:|"]
    for metric in activity_table:
        if metric["value"] is not None:
            lines.append(f"| {metric['activity']} | {metric['label']} | "
                         f"{_format(metric['value'])} | {metric['physical_groups']} |")
    lines += ["", "## Worst supported distance recordings", ""]
    worst = [r for r in ordered if metric_value(r, "distance_mape_pct") is not None][:10]
    if worst:
        lines += ["| Dataset | Recording | Distance MAPE |", "|---|---|---:|"]
        lines += [f"| {r['dataset_id']} | {r['session_id']} | "
                  f"{metric_value(r, 'distance_mape_pct'):.3f}% |" for r in worst]
    else:
        lines += ["No eligible distance outputs."]
    lines += ["", "## Diagnostics", ""]
    issues = [r for r in rows if r.get("status") != "EVALUATED"]
    for row in issues[:35]:
        lines.append(f"- `{row.get('dataset_id')}/{row.get('session_id')}` "
                     f"({row.get('module')}): {row.get('status')} — {row.get('reason', 'no compatible evidence')}")
    if len(issues) > 35:
        lines.append(f"- {len(issues)-35} further unsupported/failure units in `sessions.csv`.")
    lines += ["", "## Charts", "",
              "![Distance error distribution](charts/distance-errors.svg)",
              "![Environment confusion matrix](charts/environment-confusion.svg)",
              "![Dataset coverage](charts/coverage.svg)", "",
              f"Interpretation: {scope}. Missing native sensor channels, "
              "unsupported transitions and engine failures do not equal zero error. "
              "Independent application claims require physical Field Evaluation.", ""]
    (run_dir / "report.md").write_text("\n".join(lines), encoding="utf-8")
    _write_receipts(run_dir)


def _write_receipts(directory: Path) -> None:
    """Integrity receipts seal output bytes without including source recordings."""
    artifacts = {}
    for item in directory.rglob("*"):
        if item.is_file() and item.name != "artifacts_sha256.json":
            artifacts[item.relative_to(directory).as_posix()] = hashlib.sha256(
                item.read_bytes()).hexdigest()
    write_json(directory / "artifacts_sha256.json", artifacts)


def _by_dataset(rows: list[dict]) -> dict[str, list[dict]]:
    data: dict[str, list[dict]] = defaultdict(list)
    for row in rows:
        data[row.get("dataset_id", "unknown")].append(row)
    return data


def coverage_rows(rows: list[dict]) -> list[dict]:
    """Partition *every* module unit, including component-only exclusions.

    A source admitted for one component is not silently counted as NOT_TESTED
    for every unrelated module. Any unknown result status fails closed rather
    than disappearing from the CSV/report denominator.
    """
    result = []
    for dataset_id, items in sorted(_by_dataset(rows).items()):
        counts = Counter(row.get("status") for row in items)
        unknown = set(counts) - set(STATUS_CATEGORIES)
        if unknown:
            raise ValueError(f"Unsupported benchmark result status for {dataset_id}: {unknown}")
        record = {"dataset_id": dataset_id, "attempted_units": len(items)}
        record.update({
            "evaluated_units": counts["EVALUATED"],
            "not_tested_units": counts["NOT_TESTED"],
            "not_supported_units": counts["NOT_SUPPORTED"],
            "unavailable_units": counts["UNAVAILABLE"],
            "failed_units": counts["ENGINE_FAILURE"],
        })
        assert sum(record[key] for key in (
            "evaluated_units", "not_tested_units", "not_supported_units",
            "unavailable_units", "failed_units")) == record["attempted_units"]
        result.append(record)
    return result


def _paired(baseline: list[dict], candidate: list[dict]) -> tuple[list[dict], list[dict]]:
    index = {(r.get("dataset_id"), r.get("session_id"), r.get("module"),
              r.get("reference_tier")): r for r in candidate}
    a, b = [], []
    for row in baseline:
        key = (row.get("dataset_id"), row.get("session_id"),
               row.get("module"), row.get("reference_tier"))
        other = index.get(key)
        if other is not None:
            a.append(row)
            b.append(other)
    return a, b


def compare_runs(baseline: dict, candidate: dict) -> dict:
    for run in (baseline, candidate):
        provenance = run.get("scoring_source_sha256")
        if not (isinstance(provenance, str) and len(provenance) == 64 and
                all(c in "0123456789abcdef" for c in provenance)):
            raise ValueError(
                "Ineligible comparison: scoring source SHA-256 receipt missing or malformed; "
                "rerun legacy diagnostics with the reproducible v1.0 runner")
    for key in ("benchmark_version", "dataset_manifest_hash", "methodology_hash",
                "scoring_source_sha256",
                "designation"):
        if baseline.get(key) != candidate.get(key):
            raise ValueError(f"Ineligible comparison: {key} differs")
    base_rows, cand_rows = _paired(baseline.get("results", []),
                                   candidate.get("results", []))
    table = []
    supported_pair_keys: set[tuple] = set()
    for label, module, activity, metric in METRIC_ROWS:
        eligible = [(a, b) for a, b in zip(base_rows, cand_rows)
                    if a.get("module") == module and
                    (activity is None or a.get("activity") == activity) and
                    metric_value(a, metric) is not None and
                    metric_value(b, metric) is not None]
        supported_pair_keys.update(
            (a.get("dataset_id"), a.get("session_id"), a.get("module"),
             a.get("reference_tier")) for a, _ in eligible)
        a_score, a_groups, _ = _grouped_metric([a for a, _ in eligible], metric)
        b_score, b_groups, _ = _grouped_metric([b for _, b in eligible], metric)
        endpoint_rows = [r for r in base_rows + cand_rows
                         if r.get("module") == module and
                         (activity is None or r.get("activity") == activity)]
        missing_status = ("UNAVAILABLE" if any(
            r.get("status") in ("UNAVAILABLE", "ENGINE_FAILURE")
            for r in endpoint_rows) else "NOT_SUPPORTED")
        table.append({"label": label, "baseline": a_score, "candidate": b_score,
                      "difference": b_score-a_score if a_score is not None and b_score is not None else None,
                      "common_physical_groups": min(a_groups, b_groups),
                      "baseline_actual_groups": _grouped_metric(
                          [r for r in baseline.get("results", []) if r.get("module") == module and
                           (activity is None or r.get("activity") == activity)], metric)[1],
                      "candidate_actual_groups": _grouped_metric(
                          [r for r in candidate.get("results", []) if r.get("module") == module and
                           (activity is None or r.get("activity") == activity)], metric)[1],
                      "status": "AVAILABLE" if a_score is not None else missing_status})
    return {"benchmark_version": BENCHMARK_VERSION,
            "baseline_run": baseline["run_id"], "candidate_run": candidate["run_id"],
            "dataset_manifest_hash": baseline["dataset_manifest_hash"],
            "comparison_method": "common physical groups; dataset-balanced macro means",
            "comparison_reporting_source_sha256": hashlib.sha256(
                Path(__file__).read_bytes()).hexdigest(),
            "matched_units": len(base_rows),
            "matched_evaluable_units": len(supported_pair_keys),
            "baseline_attempted_units": len(baseline.get("results", [])),
            "candidate_attempted_units": len(candidate.get("results", [])),
            "table": table}


def publish_comparison(directory: Path, comparison: dict) -> None:
    if any(directory.iterdir()):
        raise FileExistsError("Refusing to overwrite comparison output")
    write_json(directory / "comparison.json", comparison)
    _csv(directory / "comparison.csv", comparison["table"],
         ["label", "baseline", "candidate", "difference", "common_physical_groups",
          "baseline_actual_groups", "candidate_actual_groups", "status"])
    lines = ["# AETRON System Benchmark — Common-Support Comparison", "",
             f"- Baseline: `{comparison['baseline_run']}`",
             f"- Candidate: `{comparison['candidate_run']}`",
             f"- Matched session-module keys (including unsupported): {comparison['matched_units']}",
             f"- Scored common-support session-module pairs: {comparison['matched_evaluable_units']}",
             "- Matched method, dataset manifest and evaluation designation; diagnostic interpretation only", "",
             "| Metric | Pre-Thesis / Baseline | Full Thesis / Candidate | Difference | Coverage |",
             "|---|---:|---:|---:|---|"]
    for row in comparison["table"]:
        support = (f"{row['common_physical_groups']} common groups; "
                   f"{row['baseline_actual_groups']} baseline, {row['candidate_actual_groups']} candidate")
        values = [_format(row[key]) if row[key] is not None else row["status"]
                  for key in ("baseline", "candidate", "difference")]
        lines.append(f"| {row['label']} | {values[0]} | "
                     f"{values[1]} | {values[2]} | {support} |")
    lines += ["", "A signed difference is candidate minus baseline. Lower is better for "
              "distance errors and latency; higher is better for macro F1. "
              "Missing common reference/input support is NOT_SUPPORTED; missing engine output "
              "is UNAVAILABLE. Neither can be called an improvement or a physical experiment.", "",
              "![Distance MAPE differences](comparison-distance-mape.svg)",
              "![Step-count differences](comparison-step-count.svg)",
              "![Environment F1 differences](comparison-environment-f1.svg)",
              "![Transition latency differences](comparison-transition-latency.svg)",
              "![Mixed-route distance differences](comparison-mixed-distance.svg)", ""]
    (directory / "comparison.md").write_text("\n".join(lines), encoding="utf-8")
    for name, indices, unit in (
        ("comparison-distance-mape.svg", (0, 1, 2, 3, 4), "%"),
        ("comparison-step-count.svg", (5, 6), "%"),
        ("comparison-environment-f1.svg", (7,), ""),
        ("comparison-transition-latency.svg", (8, 9), "s"),
        ("comparison-mixed-distance.svg", (10,), "m"),
    ):
        selected = [comparison["table"][index] for index in indices]
        _svg(directory / name, "Candidate minus baseline — "+name.removesuffix(".svg"),
             [r["label"] for r in selected], [r["difference"] for r in selected], unit)
    _write_receipts(directory)


def baseline_markdown(run: dict) -> str:
    """Produce a check-in-ready, exact-metric diagnostic baseline receipt.

    Values are derived solely from an immutable run.json. This routine never
    invokes a tracking algorithm, invents a reference, or changes any result.
    """
    rows = run.get("results", [])
    statuses = Counter(r.get("status") for r in rows)
    coverage_rows(rows)  # Verify that every unit has a recognized status.
    counts = _by_dataset(rows)
    metrics = metric_table(rows)
    limited = run.get("invocation", {}).get("limit") is not None
    lines = [
        "# AETRON System Benchmark — Recorded Engine Baseline Diagnostics",
        "",
        "**Purpose:** actually executed, previously exposed historical development evidence. "
        "**Not** an official independent benchmark, protected holdout, complete mobile "
        "application evaluation or Full Thesis acceptance.",
        "",
        f"- Run ID: `{run.get('run_id', 'UNAVAILABLE')}`",
        f"- UTC capture: `{run.get('created_at_utc', 'UNAVAILABLE')}`",
        f"- Engine: `{run.get('engine_id')}`",
        f"- Source Git SHA: `{run.get('engine_commit')}`",
        f"- Algorithm: `{run.get('algorithm_version')}`",
        f"- Engine registration: `{run.get('engine_registration', {}).get('status', 'UNVERIFIED')}`",
        f"- Engine configuration SHA-256: `{run.get('configuration_hash')}`",
        f"- Data manifest SHA-256: `{run.get('dataset_manifest_hash')}`",
        f"- Benchmark version: `{run.get('benchmark_version')}`",
        f"- Scoring source SHA-256: `{run.get('scoring_source_sha256') or 'LEGACY_RECEIPT_UNAVAILABLE'}`",
        f"- Methodology SHA-256: `{run.get('methodology_hash')}`",
        f"- Designation: `{run.get('designation')}`",
        f"- Execution scope: {'limited diagnostic subset' if limited else 'all locally admitted dataset groups'}",
        f"- Source recording/view units: {sum(len(v) for v in counts.values()) // max(1, len(run.get('invocation', {}).get('modules', [])))}",
        f"- Module-level attempted units: {len(rows)}",
        f"- Module-level EVALUATED: {statuses['EVALUATED']}",
        f"- Module-level NOT_TESTED: {statuses['NOT_TESTED']}",
        f"- Module-level NOT_SUPPORTED: {statuses['NOT_SUPPORTED']}",
        f"- Module-level UNAVAILABLE: {statuses['UNAVAILABLE']}",
        f"- Module-level ENGINE_FAILURE: {statuses['ENGINE_FAILURE']}",
        "",
        ("The historical PRE pin corresponds to Aetron's fixed-alpha tracking source. "
         "It is an actual historical revision, but equivalence to the original thesis "
         "submission binary has not been independently established. Only a compatible "
         "limited host replay of the real Dart domain services was executed."
         if run.get("engine_id") in ("pre-thesis", "historical-pre-52b774")
         else "The upgraded engine is a checked-out development revision, not a "
         "scientifically frozen Full Thesis system or a complete mobile-Record replay."),
        "",
        "## Standardized metric support",
        "",
        "| Metric | Recorded value | Physical groups | Datasets | Status |",
        "|---|---:|---:|---:|---|",
    ]
    lines += [
        f"| {metric['label']} | {_format(metric['value'])} | "
        f"{metric['physical_groups']} | {metric['datasets']} | "
        f"{metric['status']} |"
        for metric in metrics
    ]
    lines += ["", "Values are dataset-balanced macro means of physical session/group "
              "means, not 203 independent participants or 14 independent cycling "
              "rides. A missing value is never interpreted as zero error.", "",
              "## Per-dataset module support", "",
              "| Dataset | Module units | Evaluated | Not tested | Not supported | Unavailable | Engine failures |",
              "|---|---:|---:|---:|---:|---:|---:|"]
    for dataset, items in sorted(counts.items()):
        lines.append(
            f"| {dataset} | {len(items)} | "
            f"{sum(r.get('status') == 'EVALUATED' for r in items)} | "
            f"{sum(r.get('status') == 'NOT_TESTED' for r in items)} | "
            f"{sum(r.get('status') == 'NOT_SUPPORTED' for r in items)} | "
            f"{sum(r.get('status') == 'UNAVAILABLE' for r in items)} | "
            f"{sum(r.get('status') == 'ENGINE_FAILURE' for r in items)} |")
    lines += ["", "## Scoped distance error components", "",
              "| Activity | MAE (m) | RMSE (m) | Signed bias (m) | Physical groups |",
              "|---|---:|---:|---:|---:|"]
    for activity in ("walking", "running", "cycling"):
        selected = [r for r in rows if r.get("module") == "outdoor" and
                    r.get("activity") == activity]
        scores = []
        for name in ("distance.mae_m", "distance.rmse_m", "distance.bias_m"):
            score, _, _ = _grouped_metric(selected, name)
            scores.append(score)
        _, groups, _ = _grouped_metric(selected, "distance.mae_m")
        lines.append(f"| {activity.title()} | {_format(scores[0])} | "
                     f"{_format(scores[1])} | {_format(scores[2])} | {groups} |")
    lines += ["", "## Largest supported Walking/Cycling MAPE recordings", "",
              "| Dataset | Session | Reference tier | MAPE |",
              "|---|---|---|---:|"]
    worst = sorted((r for r in rows if r.get("module") == "outdoor" and
                    metric_value(r, "distance_mape_pct") is not None),
                   key=lambda r: metric_value(r, "distance_mape_pct"), reverse=True)
    for row in worst[:10]:
        lines.append(f"| {row['dataset_id']} | `{row['session_id']}` | "
                     f"{row.get('reference_tier') or 'single'} | "
                     f"{metric_value(row, 'distance_mape_pct'):.3f}% |")
    if not worst:
        lines.append("| — | — | — | NOT_TESTED |")
    lines += ["", "## Scientific and implementation limitations", "",
              f"- All {len(counts)} sources in this run were previously exposed during development. "
              "The independent readiness audit remains `HOLD`; these measurements "
              "must not be used as protected acceptance or empirical validation.",
              "- Caramaschi independent wheel lengths are outdoor Walking route "
              "references only. They do not validate indoor step distance. "
              "Partial streams and unsupported GPS fields are exposed explicitly.",
              "- TU Wien Walking phone windows share physical paths, while TU Wien "
              "Cycling has 14 correlated reference views spanning four rides. "
              "The aggregate clusters physical group IDs.",
              "- SHL supplies Running activity and some independently annotated "
              "scene intervals, but no measured Running route distance. CIOD "
              "has ordinal, untimed scene rows. HAR-PMD/ADVIO are normalized "
              "environment context streams, not a live mobile workout.",
              "- The historic PRE environment subsystem was not exercised in "
              "the scoped Dart host harness. Its classification cells are "
              "`UNAVAILABLE` when references exist, never fictitious zero F1.",
              "- No initial historical source has independently counted steps "
              "paired with verified native platform input and indoor distance, "
              "or physically timestamped Indoor↔Outdoor crossover truth. "
              "These measurements remain `NOT_TESTED`.",
              "- Host replay exercises actual Aetron Dart domain components, "
              "not OS permissions, complete Record/Isar/cloud worker, or "
              "background application execution. These require physical Field "
              "Evaluation and complete-system integration evidence.",
              "",
              "## Reproduce and inspect", "",
              "```bash",
              "python3 aetron-benchmark inventory",
              "python3 aetron-benchmark validate",
              "python3 aetron-benchmark run --engine pre-thesis",
              f"python3 aetron-benchmark report --run {run.get('run_id')}",
              "python3 -m unittest discover -s tooling/verification/integrated_benchmark/system_benchmark -p 'test_*.py' -v",
              "```",
              "",
              "Run artifacts live under ignored "
              "`tooling/data/system_benchmark/results/<run-id>/`. "
              "Each attempt receives a new result folder, and JSON/CSV/SVG "
              "artifacts have no raw scientific archive copies. "
              "A baseline with no scoring-source receipt is retained as a "
              "legacy diagnostic and is ineligible for direct method-locked "
              "comparison until rerun with the complete SHA-256 receipt.",
              ""]
    return "\n".join(lines)
