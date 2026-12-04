"""Read GNSS fixes from Grenier et al. (2023), doi:10.5281/zenodo.8340005."""

import csv
import re
from math import asin, cos, radians, sin, sqrt
from pathlib import Path
from zipfile import ZipFile


def gps_fixes(archive, member):
    """Both GNSSLogger and Mimir put speed uncertainty after the fix timestamp."""
    with archive.open(member) as log:
        fixes = csv.reader(line.decode("utf-8") for line in log if line.startswith(b"Fix,"))
        points = [
            (int(row[8]), {
                "latitude": float(row[2]),
                "longitude": float(row[3]),
                "speed": float(row[5]) if row[5] else None,
                "accuracy": float(row[6]) if row[6] else None,
                "speed_accuracy": float(row[9]) if len(row) > 9 and row[9] else None,
            })
            for row in fixes if row[1].lower() == "gps"
        ]
    if len(points) < 2:
        raise ValueError(f"Missing GPS fixes from {member}")
    return sorted(points, key=lambda point: point[0])


def hervanta_cases(path):
    """Reference labels come from the S1 tripod and S2 walking setups."""
    with ZipFile(path) as archive:
        for scenario, stationary in (("S1_static", True), ("S2_dynamic_campus", False)):
            for device in ("GooglePixel7", "OnePlusNord2", "SamsungA52"):
                pattern = rf"Android_GNSS_Dataset_Hervanta/{scenario}/raw/log_{device}_\d+\.txt"
                member, = (name for name in archive.namelist() if re.fullmatch(pattern, name))
                points = gps_fixes(archive, member)
                yield f"{scenario}/{device}/full", stationary, points
                if stationary:
                    # Fixed one-minute slice after initial warm-up, selected by
                    # time alone. Preserve gaps and original speed/accuracy.
                    start_ms = points[0][0] + 120_000
                    minute = [p for p in points if start_ms <= p[0] <= start_ms + 60_000]
                    yield f"{scenario}/{device}/60s", stationary, minute


def pedrelli_stationary_counts(points):
    """Pedrelli et al. (2020), supplement A.3, step 1: distance / time < 0.3 m/s."""
    stationary = comparable = 0
    for (previous_ms, previous), (current_ms, current) in zip(points, points[1:]):
        elapsed_seconds = (current_ms - previous_ms) / 1000
        if elapsed_seconds <= 0:
            continue
        lat1, lat2 = radians(previous["latitude"]), radians(current["latitude"])
        delta_lon = radians(current["longitude"] - previous["longitude"])
        a = sin((lat2 - lat1) / 2) ** 2 + cos(lat1) * cos(lat2) * sin(delta_lon / 2) ** 2
        distance = 2 * 6_371_000 * asin(min(1, sqrt(a)))
        stationary += distance / elapsed_seconds < 0.3
        comparable += 1
    return stationary, comparable


if __name__ == "__main__":
    import argparse
    import json

    parser = argparse.ArgumentParser(description="Replay the Pedrelli stationary-fix rule on Hervanta GPS")
    parser.add_argument("archive", type=Path)
    parser.add_argument("--export-fixes", type=Path)
    args = parser.parse_args()
    if args.export_fixes:
        args.export_fixes.write_text(json.dumps([
            {"case": case, "stationary": stationary, "fixes": points}
            for case, stationary, points in hervanta_cases(args.archive)
        ]))
    else:
        for case, stationary_reference, points in hervanta_cases(args.archive):
            stopped, total = pedrelli_stationary_counts(points)
            print(f"{case} reference_stationary={stationary_reference} stationary_legs={stopped}/{total}")
