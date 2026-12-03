"""Exhaustive registration for the previously audited Aetron algorithm space.

Research only. This supersedes the 91-cell screening budget for the user's
exhaustive-search requirement; it does not change shipping defaults or claim
that any replay was executed. The matrix is frozen to the audited runtime
levels and correction/estimator interface rules in global_system_compatibility_matrix.json.

Generate:
  python tooling/verification/integrated_benchmark/exhaustive_matrix.py \
    docs/research/global_system_compatibility_matrix.json /path/to/local/exhaustive_registry

The output is a set of bounded JSON shards, using the existing global_run.py
registry schema, plus an index with SHA-256 digests and exact counts.
Do not commit generated replay data or large local result stores.

Execution requirements:
* Use the original pinned experimental runtime, not the newly adopted mode
  defaults, until the existing substitutions have been revalidated. Pin the
  unified app separately for final parity checks.
* Use every compatible exposed development recording for every cell; prepare
  a common full per-mode sensor-only manifest with separate references.
  The old screening manifest and the old shortlist are not sufficient.
* Validate each factor and combination against actual runtime witnesses.
  In particular the existing Running adapter was not designed to exercise
  all native-step/cadence/length/arbitration alternatives. Fix and test its
  research seam before counting those cells as executed or comparable.
* No outcome-driven pruning or top-k selection before all eligible cells
  have been evaluated. Sharding, deterministic resume, and reuse of exact
  configuration/input/runtime/scorer hashes are allowed.
* A missing native observation, reference or true participant profile is not
  zero error. Record a blocked or unidentifiable endpoint explicitly.
  Retain all 34,560 Running configurations in the ledger, including the
  33,120 whose pedestrian variations lack identifying empirical support.
* Preserve failed guards and all adverse results. A failed cell must not be
  silently discarded. Existing component-only and interface-incompatible
  methods remain registered exclusions, not fabricated runtime combinations.
* The final winner is defined by frozen integrity gates and the declared
  multi-metric ordering, not by selecting a favorable metric after scoring.
  Compare all eligible cells across all compatible datasets. Report Pareto
  alternatives and blocked endpoints. A full enumeration is not an executed
  search; the index deliberately reports zero replay results.
"""

import argparse
from hashlib import sha256
from itertools import islice, product
import json
from pathlib import Path

EXPECTED = {"walking": 69120, "running": 34560, "cycling": 1440}
EXPECTED_BLOCKED = {"walking": 0, "running": 33120, "cycling": 0}


def legal(row):
    estimator, correction = row["estimator"], row["correction"]
    if estimator.startswith("heading"):
        return correction in {"adaptive_p02", "p02_adaptations_off"}
    if estimator.startswith("cartesian"):
        return correction == "cartesian_native"
    return correction == "none"


def pedestrian_unidentifiable(mode, row):
    return mode == "running" and any(
        row[k] != v for k, v in {
            "detector": "xu_observational", "cadence": "source",
            "length": "renaudin", "lane": "gnss"
        }.items()
    )


def enumerate_mode(mode, audit):
    levels = audit["runtime_levels"]
    axes = tuple(levels)
    index = 0
    for values in product(*(levels[k] for k in axes)):
        row = dict(zip(axes, values))
        if not legal(row):
            continue
        yield {"id": f"ex-{mode[0]}-{index:05d}", "mode": mode,
               **row, "previous_cell": None}
        index += 1


def write_json(path, value):
    raw = (json.dumps(value, indent=2, allow_nan=False) + "\n").encode()
    path.write_bytes(raw)
    return sha256(raw).hexdigest()


def register(source, output, shard_size=64):
    if shard_size < 1:
        raise ValueError("shard size must be positive")
    raw = source.read_bytes()
    audit = json.loads(raw)["modes"]
    if set(audit) != set(EXPECTED):
        raise ValueError("unexpected activity scope")
    # Validate complete enumeration before writing any registry files.
    rows = {m: list(enumerate_mode(m, audit[m])) for m in EXPECTED}
    for mode, cells in rows.items():
        axes = tuple(audit[mode]["runtime_levels"])
        unique = {tuple(c[k] for k in axes) for c in cells}
        blocked = sum(pedestrian_unidentifiable(mode, c) for c in cells)
        if not (len(unique) == len(cells) == EXPECTED[mode]
                == audit[mode]["technically_compatible"]
                and blocked == EXPECTED_BLOCKED[mode]
                == audit[mode]["running_unidentifiable_pedestrian_choices"]):
            raise ValueError(f"registration count mismatch for {mode}")

    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        raise ValueError("output directory must be empty")
    index = {"protocol": "EXHAUSTIVE-REGISTER-v1",
             "source_sha256": sha256(raw).hexdigest(),
             "replay_status": "NOT_RUN",
             "replays_completed": 0, "modes": {}}
    for mode, cells in rows.items():
        info = {"registered": len(cells),
                "pedestrian_axes_unidentifiable": EXPECTED_BLOCKED[mode],
                "shards": []}
        stream = iter(cells)
        for number in range((len(cells) + shard_size - 1) // shard_size):
            batch = list(islice(stream, shard_size))
            name = f"{mode}-{number:05d}.json"
            payload = {"protocol": "EXHAUSTIVE-REGISTER-v1",
                       "modes": {mode: {"registered_screen_cells": batch}}}
            digest = write_json(output / name, payload)
            info["shards"].append({"file": name, "sha256": digest,
                                   "count": len(batch),
                                   "pedestrian_axes_unidentifiable": sum(
                                       pedestrian_unidentifiable(mode, c)
                                       for c in batch)})
        index["modes"][mode] = info
    index["total_registered"] = sum(v["registered"] for v in index["modes"].values())
    write_json(output / "index.json", index)
    return index


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--shard-size", type=int, default=64)
    args = parser.parse_args()
    result = register(args.source, args.output, args.shard_size)
    print(json.dumps({"total_registered": result["total_registered"],
                      "replay_status": result["replay_status"],
                      "modes": {k: {"registered": v["registered"],
                                    "pedestrian_axes_unidentifiable": v["pedestrian_axes_unidentifiable"]}
                                for k, v in result["modes"].items()}}, indent=2))
