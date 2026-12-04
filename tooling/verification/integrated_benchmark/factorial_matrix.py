"""Register the detached-runtime factorial roster and freeze replay inputs."""

import argparse
from itertools import product
import json
from pathlib import Path

from dataset import sha256

CONTROL = "661f85e33d2cb1dfb6f2cb720879072d46142a67"
CLOSED = "e595ff1e5e73261fb936e01d85b53a6487e49dea"
ESTIMATORS = ("heading_joseph", "heading_simplified", "cartesian_cv", "cartesian_igg3",
              "cartesian_iae", "cartesian_igg3_iae")
RECONSTRUCTION = ("fritsch_carlson_s2", "linear_chord", "monotone_pchip")


def designs():
    cycling = [
        {"id": f"c-{est}-{route}", "mode": "cycling", "estimator": est, "reconstruction": route,
         "correction": "adaptive_p02" if est.startswith("heading") else "cartesian_native"}
        for est, route in product(ESTIMATORS, RECONSTRUCTION)
    ]
    cycling += [
        {"id": f"c-{est}-fixed", "mode": "cycling", "estimator": est,
         "reconstruction": RECONSTRUCTION[0], "correction": "p02_adaptations_off"}
        for est in ESTIMATORS[:2]
    ]

    def walking(detector, length, cadence, lane):
        return {"id": f"w-{detector}-{length}-{cadence}-{lane}", "mode": "walking",
                "detector": detector, "length": length, "cadence": cadence, "lane": lane}

    walk_a = [walking(*p, "source", "gnss") for p in product(("oak", "oxford"), ("renaudin", "fallback"))]
    walk_b = [walking("oak", length, cadence, lane) for cadence, length, lane in product(
        ("source", "window"), ("renaudin", "fallback"), ("gnss", "environment"))]
    running = [
        {"id": f"r-{motion}-{iod}", "mode": "running", "motion": motion, "iod": iod}
        for motion, iod in product(("gps_stationary", "imm"), ("live_hmm", "magio"))
    ]
    cycling_by = {(c["estimator"], c["reconstruction"], c["correction"]): c["id"] for c in cycling}
    blocks = {
        "cycling_correction": {
            "factors": {"correction": ["adaptive_p02", "p02_adaptations_off"], "state": list(ESTIMATORS[:2])},
            "cells": [cycling_by[est, RECONSTRUCTION[0], correction] for correction, est in product(
                ("adaptive_p02", "p02_adaptations_off"), ESTIMATORS[:2])],
        },
        "cycling_reconstruction": {
            "factors": {"state": list(ESTIMATORS), "reconstruction": list(RECONSTRUCTION)},
            "cells": [c["id"] for c in cycling[:18]],
        },
        "walking_detector": {
            "factors": {"detector": ["oak", "oxford"], "length": ["renaudin", "fallback"]},
            "cells": [c["id"] for c in walk_a],
        },
        "walking_arbitration": {
            "factors": {"cadence": ["source", "window"], "length": ["renaudin", "fallback"],
                        "arbitration": ["gnss", "environment"]},
            "cells": [c["id"] for c in walk_b],
        },
        "running_motion": {
            "factors": {"motion": ["gps_stationary", "imm"], "iod": ["live_hmm", "magio"]},
            "cells": [c["id"] for c in running],
        },
    }
    return list({cell["id"]: cell for cell in cycling + walk_a + walk_b + running}.values()), blocks


def masked_cycling(track, ref):
    seconds = {int(second): value for second, value in ref["pairs"].items()}
    all_times = ref["fix_seconds"]
    center = (min(seconds) + max(seconds)) / 2
    candidates = []
    for a in sorted(seconds):
        grid = list(range(a - 1000, a + 3000, 1000))
        if not all(t in seconds for t in grid):
            continue
        fixes = [seconds[t] for t in grid]
        if not all(750_000 <= y - x <= 1_250_000 for x, y in zip(fixes, fixes[1:])):
            continue
        candidates.append((abs(a + 500 - center), a))
    if not candidates:
        raise ValueError(f"No eligible Cycling two-fix mask: {track['id']}")
    _, a = min(candidates)
    masked = {a, a + 1000}
    withheld = {key for key, t in all_times if t in masked}
    if not {seconds[t] for t in masked}.issubset(withheld):
        raise ValueError(f"Unpaired masked Cycling epochs for {track['id']}")
    return {**track, "id": "masked/" + track["id"],
            "events": [e for e in track["events"] if e[1] != "gps" or e[0] not in withheld]}, sorted(masked)


def prepare(root, walking, wheel, cycling, rtk, shl):
    root.mkdir(parents=True, exist_ok=True)
    references = json.loads(rtk.read_text())
    masks = {}
    with (root / "cycling.jsonl").open("w") as output, cycling.open() as source:
        for line in source:
            track = json.loads(line)
            masked, times = masked_cycling(track, references[track["id"]])
            masks[track["id"]] = times
            output.write(line)
            output.write(json.dumps(masked, separators=(",", ":")) + "\n")

    diagnostic = []
    with (root / "walking.jsonl").open("w") as output, walking.open() as source:
        for line in source:
            output.write(line)
            if len(diagnostic) >= 6:
                continue
            track = json.loads(line)
            if (track["end_us"] < 60_000_000 or not any(e[1] == "imu" and e[2] for e in track["events"])
                    or not any(e[1] == "steps" for e in track["events"])):
                continue
            diagnostic.append({**track, "id": "diagnostic/" + track["id"], "height_cm": 170,
                               "events": [e for e in track["events"]
                                          if e[1] != "gps" or not 10_000_000 <= e[0] < 60_000_000]})
        for track in diagnostic:
            output.write(json.dumps(track, separators=(",", ":")) + "\n")
    with (root / "running.jsonl").open("wb") as output:
        for shard in sorted((shl / "shards").glob("shl-*.jsonl")):
            with shard.open("rb") as stream:
                while chunk := stream.read(1024 * 1024):
                    output.write(chunk)
    cells, blocks = designs()
    pin = {
        "protocol": "SYS-FACTORIAL-v2", "checkout": CONTROL, "historical_source_identity": CLOSED,
        "randomization_seed": 20261203, "cells": cells, "blocks": blocks,
        "input_sha256": {mode: sha256(root / f"{mode}.jsonl") for mode in ("cycling", "walking", "running")},
        "reference_sha256": {"wheel": sha256(wheel), "rtk": sha256(rtk),
                             "shl": sha256(shl / "replay-manifest.json")},
        "withheld_cycling_reference_epochs_ms": masks,
        "walking_diagnostic_ids": [track["id"] for track in diagnostic],
    }
    (root / "matrix.json").write_text(json.dumps(pin, indent=2) + "\n")
    print(f"Registered {len(cells)} unique configurations across {len(blocks)} blocks")


def main():
    args = argparse.ArgumentParser(description=__doc__)
    for name in ("output", "walking", "wheel", "cycling", "rtk", "shl"):
        args.add_argument(name, type=Path)
    p = args.parse_args()
    prepare(p.output, p.walking, p.wheel, p.cycling, p.rtk, p.shl)


if __name__ == "__main__":
    main()
