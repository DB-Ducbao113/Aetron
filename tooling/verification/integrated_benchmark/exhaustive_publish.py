"""Publish a scalar snapshot of verified scores without recording geometry."""

import argparse
import csv
import gzip
from hashlib import sha256
import json
import math
from pathlib import Path
import shutil
from statistics import mean

from exhaustive_primary import digest, load


def publish(scores, output):
    output.mkdir(parents=True, exist_ok=True)
    progress = load(scores / "EXHAUSTIVE_CONFIGURATION_PROGRESS.json")
    for name in ("EXHAUSTIVE_CONFIGURATION_PROGRESS.json", "COMPLETE_CONFIGURATION_RANKING.csv",
                 "exhaustive_interactions.json", "cycling_matched_support.jsonl"):
        if (scores / name).exists():
            shutil.copyfile(scores / name, output / ("exhaustive_" + name if name.startswith("cycling_") else name))

    paths = []
    with (output / "COMPLETE_CONFIGURATION_RANKING.csv").open() as stream:
        for row in csv.DictReader(stream):
            name = row["configuration_id"]
            if row["score_sha256"] != "—":
                path = scores / f"{name}.json"
                if digest(path) != row["score_sha256"]:
                    raise ValueError(f"Scored cell changed during snapshot: {name}")
                paths.append(path)
    aggregate = {"scorer_sha256": progress["scorer_sha256"], "configurations": []}
    with (output / "exhaustive_configuration_sessions.csv").open("w", newline="") as stream:
        fields = ["configuration_id", "mode", "record_id", "cohort", "cluster", "record_m", "worker_m",
                  "reference_m", "distance_error", "distance_ape", "distance_claim", "steps", "worker_steps",
                  "duration_s", "worker_duration_s", "moving_s", "worker_moving_s", "isar", "agreed", "integrity",
                  "host_ms", "auto_pause_entries", "position_rmse_m", "position_n", "position_scored",
                  "speed_mae_mps", "speed_n", "speed_scored", "reconstruction_rmse_m", "recon_n",
                  "reconstruction_scored"]
        writer = csv.DictWriter(stream, fields, lineterminator="\n")
        writer.writeheader()
        for path in paths:
            configuration = load(path)
            aggregate["configurations"].append(configuration)
            data = path.with_suffix(".jsonl.gz")
            if digest(data) != configuration["session_scores_sha256"]:
                raise ValueError(f"Unverified session score artifact: {data}")
            with gzip.open(data, "rt") as source:
                for row in map(json.loads, source):
                    row.update(configuration_id=path.stem, mode=configuration["cell"]["mode"],
                               record_id=sha256(row["id"].encode()).hexdigest()[:16],
                               cluster=sha256(str(row["group"]).encode()).hexdigest()[:12])
                    for key, column in (("speed", "speed_mae_mps"), ("position", "position_rmse_m"),
                                        ("reconstructed", "reconstruction_rmse_m")):
                        values = row[key].values()
                        base = column.split("_")[0]
                        row[base + "_scored"] = len(values)
                        row[column] = (mean(values) if key == "speed" else math.sqrt(mean(values))) if values else None
                    writer.writerow({k: ("—" if row.get(k) is None else row[k]) for k in fields})
    if len(paths) != progress["physically_executed_configurations"]:
        raise ValueError("Publication did not cover every scored cell")
    (output / "exhaustive_configuration_benchmarks.json").write_text(
        json.dumps(aggregate, indent=2, ensure_ascii=False, allow_nan=False) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scores", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    publish(args.scores, args.output)
