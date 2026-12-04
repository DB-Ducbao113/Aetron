"""Compute registered paired interactions when all required cells have receipts."""

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
from statistics import mean

from exhaustive_primary import RESEARCH, load
from exhaustive_run import registry
from exhaustive_score import read_compact
from global_score import contrast_summary
from shl_score import classification


# Every comparison is anchored to the applicable adopted control unless its
# correction interface requires the heading estimator as the local baseline.
CONTRASTS = {
    "walking": [
        ("Oxford detector × fallback length", {}, {"detector": "oxford"}, {"length": "fallback"}),
        ("Window cadence × fallback length", {}, {"cadence": "window"}, {"length": "fallback"}),
        ("Window cadence × environment preference", {}, {"cadence": "window"}, {"lane": "environment"}),
        ("Fallback length × environment preference", {}, {"length": "fallback"}, {"lane": "environment"}),
    ],
    "running": [
        ("IMM stopping × MagIO", {}, {"motion": "imm"}, {"iod": "magio"}),
        ("Zheng dwell × direct iOS HMM", {}, {"motion": "zheng"}, {"iod": "ios_hmm"}),
    ],
    "cycling": [
        ("Heading correction × covariance update",
         {"correction": "adaptive_p02", "estimator": "heading_joseph"},
         {"correction": "p02_adaptations_off"}, {"estimator": "heading_simplified"}),
        ("Estimator × route reconstruction", {},
         {"estimator": "heading_joseph", "correction": "adaptive_p02"}, {"reconstruction": "fritsch_carlson_s2"}),
        ("Preprocessing × quality gate", {}, {"preprocess": "legacy"}, {"quality": "adaptive"}),
    ],
}


def group_values(index, metric):
    first = index[0]
    groups = defaultdict(list)
    for uid, row in first.items():
        arms = [part[uid] for part in index]
        if metric == "distance_absolute":
            values = [abs(arm["distance_error"]) if arm["distance_error"] is not None else None for arm in arms]
        else:
            key = {"position_mse": "position", "reconstruction_mse": "reconstructed", "speed_mae": "speed"}[metric]
            shared = set.intersection(*(set(arm[key]) for arm in arms))
            values = [mean(arm[key][t] for t in sorted(shared)) if shared else None for arm in arms]
        if all(v is not None for v in values):
            groups[row["cohort"], row["group"]].append(values)
    for (cohort, _), rows in groups.items():
        yield cohort, [mean(values) for values in zip(*rows)]


def group_f1(index, task):
    by_group = defaultdict(lambda: [Counter() for _ in index])
    for uid, row in index[0].items():
        samples = [part[uid]["classified"] for part in index]
        if all(samples):
            for acc, counts in zip(by_group[row["cohort"], row["group"]], samples):
                acc.update(counts[task])
    for (cohort, _), arms in by_group.items():
        values = [classification(a)["f1"] for a in arms]
        if all(v is not None for v in values):
            yield cohort, values


def effects(index):
    result = {}
    endpoints = {metric: group_values(index, metric) for metric in (
        "distance_absolute", "position_mse", "reconstruction_mse", "speed_mae")}
    for task in ("gps_stationary", "iod_indoor", "terminal_moving"):
        endpoints[task + "_f1"] = group_f1(index, task)
    for metric, groups in endpoints.items():
        cells = defaultdict(list)
        for cohort, (a, b, c, d) in groups:
            cells[cohort].append(((b - a + d - c) / 2, (c - a + d - b) / 2, d - b - c + a))
        for cohort, deltas in cells.items():
            result.setdefault(cohort, {})[metric] = {
                name: contrast_summary(list(samples)) for name, samples in
                zip(("main_first", "main_second", "interaction"), zip(*deltas))}
    return result


def run(root, scores):
    frozen = load(RESEARCH / "global_system_development_selection.json")
    report = {}
    for mode, tests in CONTRASTS.items():
        base = frozen["modes"][mode]["configuration"]
        original = tuple(k for k in base if k not in ("id", "mode", "previous_cell"))
        candidates = {tuple(cell[k] for k in original): cell["id"] for cell in registry(root, mode)}
        report[mode] = {}
        for name, overrides, first, second in tests:
            baseline = {**base, **overrides}
            ids = [candidates[tuple(cell[k] for k in original)] for cell in (
                baseline, {**baseline, **first}, {**baseline, **second}, {**baseline, **first, **second})]
            files = [scores / f"{uid}.jsonl.gz" for uid in ids]
            missing = [uid for uid, file in zip(ids, files) if not file.exists()]
            report[mode][name] = {"cells": ids, "pending_cells": missing,
                                 "effects": None if missing else effects([read_compact(p) for p in files])}
    return report


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root", type=Path)
    p.add_argument("scores", type=Path)
    args = p.parse_args()
    output = args.scores / "exhaustive_interactions.json"
    output.write_text(json.dumps(run(args.root, args.scores), ensure_ascii=False, indent=2) + "\n")
