"""Register the architecture-aware subsets of the historical replay matrix."""

import argparse
from itertools import combinations, product
from pathlib import Path

from exhaustive_matrix import enumerate_mode, write_json
from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, RESEARCH, digest, load
from exhaustive_run import source_hash
from exhaustive_score import scorer_hash

PROTOCOL = "ARCHITECTURE-FACTORIAL-v1"
MANIFEST = RESEARCH / "architecture_factorial_registry_20261203.json"
CRITERIA = RESEARCH / "ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md"
COUNTS = {"walking": 648, "running": 270, "cycling": 1440}
ADMISSION = tuple(dict(preprocess=p, quality=q) for p, q in (
    ("p01", "stock"), ("p01", "adaptive"), ("legacy", "stock")))
PEDESTRIAN = tuple(dict(detector=d, cadence=c) for d, c in (
    ("oak", "source"), ("oak", "window"), ("oxford", "source"),
    ("oxford_stream", "source"), ("native", "source")))


def axis_levels(key, values):
    return tuple({key: value} for value in values)


def has(cell, level):
    return all(cell[k] == v for k, v in level.items())


def factor_levels(mode, rows, levels):
    state = sorted({(c["estimator"], c["correction"]) for c in rows})
    factors = {
        "admission": ADMISSION,
        "state": tuple(dict(estimator=e, correction=c) for e, c in state),
        "motion": axis_levels("motion", levels["motion"]),
        "iod": axis_levels("iod", levels["iod"]),
    }
    if mode == "walking":
        factors.update(pedestrian=PEDESTRIAN, lane=axis_levels("lane", levels["lane"]))
    if mode == "cycling":
        factors["reconstruction"] = axis_levels("reconstruction", levels["reconstruction"])
    return factors


def walking_bridge(factors, control):
    """The 27 shared contexts for all ten compatible display/stop paths."""
    alternatives = {key: tuple(x for x in levels if not has(control, x))
                    for key, levels in factors.items() if key != "state"}
    contexts = [{}] + [x for values in alternatives.values() for x in values]
    for first, second in (("admission", "motion"), ("motion", "iod"), ("iod", "lane")):
        contexts.extend({**a, **b} for a, b in product(alternatives[first], alternatives[second]))
    contexts.extend({**pedestrian, "lane": "environment"}
                    for pedestrian in (PEDESTRIAN[1], PEDESTRIAN[3]))
    if len(contexts) != 27 or len({tuple(sorted(x.items())) for x in contexts}) != 27:
        raise ValueError("Walking bridge must contain 27 different contexts")
    return contexts


def select(mode, rows, levels, control):
    factors = factor_levels(mode, rows, levels)
    axes = tuple(levels)
    lookup = {tuple(c[k] for k in axes): c["id"] for c in rows}

    def identify(*overrides):
        cell = control.copy()
        for changes in overrides:
            cell.update(changes)
        return lookup[tuple(cell[k] for k in axes)]

    if mode == "cycling":
        chosen = set(lookup.values())
    else:
        crossed = [levels for name, levels in factors.items() if mode != "walking" or name != "state"]
        chosen = {identify(*choices) for choices in product(*crossed)}
        if mode == "walking":
            chosen.update(identify(state, context) for state, context in
                          product(factors["state"], walking_bridge(factors, control)))
    if len(chosen) != COUNTS[mode] or identify() not in chosen:
        raise ValueError(f"Incorrect registered scope for {mode}")

    # Pre-register complete control-anchored rectangles. Each arm changes
    # exactly one factor group. Further strata use explicitly registered cells.
    tests = []
    if mode == "cycling":
        factors["admission"] = ADMISSION + ({"preprocess": "legacy", "quality": "adaptive"},)
    for first, second in combinations(factors, 2):
        for a, b in product(factors[first], factors[second]):
            if has(control, a) or has(control, b):
                continue
            corners = [identify(), identify(a), identify(b), identify(a, b)]
            if chosen.issuperset(corners):
                tests.append({"factors": [first, second], "levels": [a, b], "cells": corners})

    heading = {"estimator": "heading_joseph", "correction": "adaptive_p02"}
    fixed = {"correction": "p02_adaptations_off"}
    simplified = {"estimator": "heading_simplified"}
    corners = [identify(heading, *changes) for changes in ((), (fixed,), (simplified,), (fixed, simplified))]
    if not chosen.issuperset(corners):
        raise ValueError(f"Correction and covariance interaction missing for {mode}")
    tests.append({"factors": ["correction", "covariance"], "levels": [fixed, simplified], "cells": corners})
    if mode == "cycling":
        legacy, adaptive = {"preprocess": "legacy"}, {"quality": "adaptive"}
        tests.append({"factors": ["preprocess", "quality"], "levels": [legacy, adaptive],
                      "cells": [identify(*changes) for changes in ((), (legacy,), (adaptive,), (legacy, adaptive))]})
    return {"control": identify(), "configurations": sorted(chosen), "interactions": tests}


def freeze():
    historical = load(RESEARCH / "exhaustive_execution_plan.json")
    compatibility = RESEARCH / "global_system_compatibility_matrix.json"
    audit = load(compatibility)["modes"]
    controls = load(RESEARCH / "global_system_development_selection.json")["modes"]
    modes = {}
    for mode, (dataset, sessions) in PRIMARY.items():
        rows = list(enumerate_mode(mode, audit[mode]))
        modes[mode] = {"dataset": dataset, "sessions_per_configuration": sessions,
                       **select(mode, rows, audit[mode]["runtime_levels"], controls[mode]["configuration"])}
    return {"protocol": PROTOCOL, "runtime_sha": EXPERIMENT_RUNTIME, "adapter_sha256": source_hash(),
            "scorer_sha256": scorer_hash(), "criteria_sha256": digest(CRITERIA),
            "historical_index_sha256": historical["matrix_index_sha256"],
            "input_manifest_sha256": historical["input_manifest_sha256"],
            "compatibility_sha256": digest(compatibility), "modes": modes}


def registered(primary):
    freeze_record = load(MANIFEST)
    if (freeze_record != freeze()
            or digest(primary / "matrix/index.json") != freeze_record["historical_index_sha256"]
            or digest(primary / "input_manifest.json") != freeze_record["input_manifest_sha256"]):
        raise ValueError("Architecture-aware registry, runtime, scorer or cohorts differ from the freeze")
    return freeze_record["modes"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    print(write_json(args.output, freeze()))
