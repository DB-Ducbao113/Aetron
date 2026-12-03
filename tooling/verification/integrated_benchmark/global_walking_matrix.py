"""Freeze the complete Walking pedestrian grid against the actual empirical input."""

import argparse
from itertools import product
import json
from pathlib import Path

from dataset import sha256
from factorial_run import PIN


def register(previous, empirical):
    digest = sha256(empirical)
    levels = {
        "detector": ["oak", "oxford"],
        "length": ["renaudin", "fallback"],
        "cadence": ["source", "window"],
        "lane": ["gnss", "environment"],
    }
    cells = []
    for detector, length, cadence, lane in product(*levels.values()):
        cells.append({
            "id": f"w-{detector}-{length}-{cadence}-{lane}",
            "mode": "walking", "detector": detector, "length": length,
            "cadence": cadence, "lane": lane,
        })
    known = {cell["id"]: cell for cell in previous["cells"] if cell["mode"] == "walking"}
    reused = [cell["id"] for cell in cells if cell == known.get(cell["id"])]
    missing = [cell for cell in cells if cell["id"] not in reused]
    if len(reused) != 10 or len(missing) != 6:
        raise ValueError("Expected ten previously run Walking cells and six missing cells")
    return {
        "protocol": "GLOBAL-WALK-CLOSURE-v1",
        "checkout": PIN,
        "development_checkpoint": "f2db2a27c4b6933df24b97175075600168bd1669",
        "randomization_seed": previous["randomization_seed"],
        "factors": levels, "all_cells": cells,
        "previous_cells": reused,
        "cells": missing,
        "input_sha256": {"walking": digest},
        "previous_input_sha256": previous["input_sha256"]["walking"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("previous", "empirical", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    matrix = register(json.loads(args.previous.read_text()), args.empirical)
    args.output.mkdir(parents=True, exist_ok=True)
    target = args.output / "walking.jsonl"
    if target.resolve() != args.empirical.resolve():
        target.symlink_to(args.empirical.resolve())
    (args.output / "matrix.json").write_text(json.dumps(matrix, indent=2) + "\n")


if __name__ == "__main__":
    main()
