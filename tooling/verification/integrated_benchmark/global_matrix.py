"""Count the audited space and select a deterministic, interaction-aware screen."""

import argparse
from collections import Counter
import csv
from hashlib import sha256
from itertools import combinations, product
import json
from math import prod
from pathlib import Path
import random

AXES = ("preprocess", "quality", "correction", "estimator", "reconstruction",
        "detector", "cadence", "length", "motion", "iod", "lane")
MODE = {"walking": "W", "running": "R", "cycling": "C"}
CONTROL = {
    "preprocess": "p01", "quality": "stock", "correction": "adaptive_p02",
    "estimator": "heading_joseph", "reconstruction": "fritsch_carlson_s2",
    "cadence": "source", "length": "renaudin", "motion": "gps_stationary", "iod": "live_hmm",
}
LIMIT = {"walking": 36, "running": 27, "cycling": 28}
SEED = 20261203


def correction_kind(estimator):
    if estimator.startswith("heading"):
        return {"adaptive_p02", "p02_adaptations_off"}
    if estimator.startswith("cartesian"):
        return {"cartesian_native"}
    return {"none"}


def control(mode, axes):
    return {axis: CONTROL.get(axis, {"detector": "oak" if mode == "walking" else "xu_observational",
                                   "lane": "gnss_only" if mode == "cycling" else "gnss"}[axis]
                              if axis in ("detector", "lane") else None) for axis in axes}


def fix_configuration(row):
    if row["correction"] not in correction_kind(row["estimator"]):
        row["correction"] = sorted(correction_kind(row["estimator"]))[0]
    return row


def audit_mode(registry, mode):
    scope = {axis: [r for r in registry if r["axis"] == axis and MODE[mode] in r["modes"]] for axis in AXES}
    scope = {axis: rows for axis, rows in scope.items() if rows}
    levels = {axis: [r["id"] for r in rows if r["status"] in {"runtime", "current"}]
              for axis, rows in scope.items()}
    theoretical = prod(map(len, scope.values()))
    right = theoretical
    excluded = {}
    for axis, rows in scope.items():
        each = right // len(rows)
        for r in rows:
            if r["id"] not in levels[axis]:
                excluded[r["id"]] = {"count": each, "axis": axis, "reason": r["limitation_or_failure"]}
                right -= each
    correction_state = sum(c in correction_kind(e) for c, e in product(levels["correction"], levels["estimator"]))
    compatible = right // (len(levels["correction"]) * len(levels["estimator"])) * correction_state
    excluded["correction_estimator_interface"] = {
        "count": right - compatible, "reason": "Adaptive GNSS correction needs heading innovation/covariance and Q/R injection; "
        "Cartesian CV owns its own update; Fixed Alpha and Raw Display expose no innovation state.",
    }
    # The second count includes choices with structurally valid runtime paths, but no data
    # capable of identifying their effect on step-owned metrics in Running.
    blocked = 0
    if mode == "running":
        denominator = prod(len(levels[k]) for k in ("detector", "cadence", "length", "lane"))
        observable_neutral = sum(a == "xu_observational" and b == "source" and c == "renaudin" and d == "gnss"
                                 for a, b, c, d in product(*(levels[k] for k in ("detector","cadence","length","lane"))))
        blocked = compatible // denominator * (denominator - observable_neutral)
    return levels, {"theoretical": theoretical, "technically_compatible": compatible,
                    "incompatible_by_first_exclusion": excluded, "running_unidentifiable_pedestrian_choices": blocked}


def matches_heldout_eligibility(mode, row, base):
    if mode != "running":
        return True
    return all(row[k] == base[k] for k in ("detector", "cadence", "length", "lane"))


def signature(row):
    return tuple(row[k] for k in row)


def choose(levels, mode):
    base = control(mode, levels)
    choices = {k: [base[k]] if mode == "running" and k in ("detector", "cadence", "length", "lane")
               else v for k, v in levels.items()}
    def legal(row):
        return row["correction"] in correction_kind(row["estimator"])

    configs = {signature(base): dict(base)}
    def add(row):
        configs.setdefault(signature(row), row)

    for k, values in choices.items():
        for v in values:
            candidate = dict(base)
            candidate[k] = v
            add(fix_configuration(candidate))
    # Keep identifiable small factorials anchored to the current configuration.
    prioritized = {
        "walking": (("preprocess", "detector", "legacy", "oxford"),
                    ("motion", "lane", "imm", "environment")),
        "running": (("motion", "iod", "imm", "magio"),
                    ("preprocess", "estimator", "legacy", "cartesian_cv")),
        "cycling": (("preprocess", "estimator", "legacy", "cartesian_cv"),
                    ("quality", "correction", "adaptive", "p02_adaptations_off")),
    }
    for a, b, x, y in prioritized[mode]:
        add(fix_configuration({**base, a: x, b: y}))
    # Balance the remaining pairs without using outcomes or drawing from holdouts.
    def pairs(row):
        return {((a, row[a]), (b, row[b])) for a, b in combinations(choices, 2)}

    covered = set().union(*(pairs(r) for r in configs.values()))
    rng = random.Random(SEED)
    for _ in range(LIMIT[mode] - len(configs)):
        pool = (dict(zip(choices, (rng.choice(values) for values in choices.values()))) for _ in range(384))
        scored = [(len(pairs(row) - covered), signature(row), row) for row in pool
                  if legal(row) and signature(row) not in configs]
        if not scored:
            break
        gap, _, select = max(scored, key=lambda x: (x[0], x[1]))
        if not gap:
            break
        add(select)
        covered |= pairs(select)
    eligible_pairs = {
        ((a, x), (b, y)) for a, b in combinations(choices, 2)
        for x, y in product(choices[a], choices[b])
        if (a, b) != ("correction", "estimator") or x in correction_kind(y)
    }
    return list(configs.values()), {"covered": len(covered), "eligible": len(eligible_pairs)}


def previous_cells(mode, levels, prior, walking):
    base = control(mode, levels)
    sources = {c["id"]: c for c in prior["cells"]}
    sources.update({c["id"]: c for c in walking["all_cells"]})
    out = {}
    for key, c in sources.items():
        if c["mode"] == mode:
            row = {**base, **{k: c[k] for k in c if k in base}}
            out[signature(row)] = key
    return out


def matrix(candidate_file, previous_file, walking_file):
    with candidate_file.open() as f:
        registry = list(csv.DictReader(f, delimiter="\t"))
    prior = json.loads(previous_file.read_text())
    walking = json.loads(walking_file.read_text())
    modes = {}
    for mode in MODE:
        levels, info = audit_mode(registry, mode)
        base = control(mode, levels)
        for k, v in base.items():
            if v not in levels[k]:
                raise ValueError(f"Missing baseline {mode}/{k}/{v}")
        prior_cells = previous_cells(mode, levels, prior, walking)
        chosen, coverage = choose(levels, mode)
        rows = [{"id": f"{mode[0]}{i:02d}", "mode": mode, **row,
                 "previous_cell": prior_cells.get(signature(row))}
                for i, row in enumerate(chosen)]
        modes[mode] = {
            **info, "runtime_levels": levels, "previous_distinct_after_walking_closure": len(prior_cells),
            "screen_pair_coverage": coverage,
            "registered_screen_cells": rows,
            "remaining_after_registered_screen_and_previous": (
                info["technically_compatible"] - len(set(prior_cells) | {signature(c) for c in chosen})
            ),
        }
    return {"protocol": "GLOBAL-SCREEN-v1", "seed": SEED, "modes": modes}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for k in ("candidates", "previous", "walking", "output"):
        parser.add_argument(k, type=Path)
    p = parser.parse_args()
    report = matrix(p.candidates, p.previous, p.walking)
    p.output.write_text(json.dumps(report, indent=2) + "\n")
    print({m: {k:v for k,v in info.items() if k in ("theoretical","technically_compatible","screen_pair_coverage")}
           for m,info in report["modes"].items()})


if __name__ == "__main__":
    main()
