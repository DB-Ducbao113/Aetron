"""Extract fixed WP-11 benchmark inputs without running any parameter fit."""

import argparse
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import numpy as np

# Import only the two fixed input extractors. Do not invoke their fit or main.
sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tooling" / "benchmark"))
from renaudin_running_rbds import contact_events
from renaudin_step_length_replay import spectral_cadence


def walking(root):
    revision = subprocess.check_output(
        ["git", "-C", str(root.parent), "rev-parse", "HEAD"], text=True
    ).strip()
    if revision != "6b8a8d475e6984b4d2744ff31fe4ad254cf76896":
        raise ValueError("Unexpected SLEDataset2 revision")
    for path in sorted(root.glob("person*/person*.json")):
        data = json.loads(path.read_text())
        if "stride_lengths" not in data:
            continue
        if data["sampling_frequency"] != 100:
            raise ValueError("Expected 100 Hz prepared SLEDataset2")
        acc = np.array([data["linear_acceleration"][axis] for axis in "xyz"]).T
        rates = spectral_cadence(acc, data["sampling_frequency"])
        stride_m = np.asarray(data["stride_lengths"])
        if not (np.isfinite(acc).all() and np.isfinite(stride_m).all() and np.all(stride_m > 0)):
            raise ValueError(f"Invalid Walking inputs or references in {path.name}")
        yield {
            "subject": path.parent.name,
            "group": data["walking_speed"],
            "placement": data["smartphone_position"],
            "height_m": data["height"],
            "group_sex": data["gender"],
            "step_frequency_hz": float(np.average(rates, weights=rates)),
            "reference_mean_step_m": float(stride_m.mean()) / 2,
            "source_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        }


def running(root):
    metadata = json.loads((root / "metadata.json").read_text())
    if metadata["doi"] != "10.6084/m9.figshare.4543435.v5":
        raise ValueError("Unexpected RBDS revision")
    inputs = {item["name"]: item["computed_md5"] for item in metadata["files"]}
    people = {}
    roster = root / "RBDSinfo_2017.txt"
    roster_md5 = next(item["computed_md5"] for item in metadata["files"] if item["id"] == 7841131)
    if hashlib.md5(roster.read_bytes()).hexdigest() != roster_md5:
        raise ValueError("RBDS roster checksum mismatch")
    with roster.open(encoding="utf-8-sig") as source:
        for row in csv.DictReader(source, delimiter="\t"):
            if row["Subject"]:
                subject = int(row["Subject"])
                people[subject] = (
                    float(row["Height"]) / 100, int(row["Age"]),
                    {"M": "male", "F": "female"}[row["Gender"]],
                )
    if len(people) != 28:
        raise ValueError("Expected all 28 RBDS athletes")
    for subject, (height_m, age, sex) in sorted(people.items()):
        for speed_code in (25, 35, 45):
            path = root / f"RBDS{subject:03d}runT{speed_code}forces.txt"
            path_bytes = path.read_bytes()
            if hashlib.md5(path_bytes).hexdigest() != inputs[path.name]:
                raise ValueError(f"RBDS source checksum mismatch for {path.name}")
            raw = np.loadtxt(path, skiprows=1)
            events, _ = contact_events(raw[:, 2])
            periods = np.diff(events) / 300
            if not np.isfinite(raw).all() or not periods.size or not np.all(periods > 0):
                raise ValueError(f"Invalid Running source or intervals for {path.name}")
            step_frequency = 1 / np.mean(periods)
            speed = speed_code / 10
            yield {
                "subject": str(subject), "group": f"{speed:.1f} m/s",
                "height_m": height_m, "age_years": age, "group_sex": sex,
                "step_frequency_hz": float(step_frequency),
                "belt_speed_kmh": speed * 3.6,
                "reference_mean_step_m": float(speed / step_frequency),
                "source_sha256": hashlib.sha256(path_bytes).hexdigest(),
            }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sled", type=Path)
    parser.add_argument("rbds", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    paths = {"walking": list(walking(args.sled)), "running": list(running(args.rbds))}
    if len(paths["walking"]) != 114 or len(paths["running"]) != 84:
        raise ValueError("Expected the registered WP-11 session counts")
    args.output.write_text(json.dumps(paths) + "\n")


if __name__ == "__main__":
    main()
