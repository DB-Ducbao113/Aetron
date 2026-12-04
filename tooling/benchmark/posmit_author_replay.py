"""Benchmark the pinned POSMIT Java source on Hervanta, PedROAM and slow motion."""

import argparse
import csv
from itertools import accumulate
from math import asin, cos, pi, radians, sin, sqrt
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend/tests"))
from hervanta_gps_cases import hervanta_cases


AUTHOR_REVISIONS = {
    "137-stopmove": "b91a05a7319414433df529bfdab0ed4423729cae",
    "137-common": "c942472c3703fbe15b3b509f2db18f6a055f6da2",
    "137-datastructures": "16937a97d42905b0450d20dc1c45277677dcddf3",
    "137-geo": "8e15a50ba8c4b8d6bcbe44b7ec9c18edc8bba00b",
    "137-trajsuitePlugin": "e04604de110e2fb67a313fc29bfe63063e37a13a",
}


def reference_distance(first, second):
    lat1, lat2 = (radians(float(row["latitude"])) for row in (first, second))
    lon1, lon2 = (radians(float(row["longitude"])) for row in (first, second))
    a = sin((lat2 - lat1) / 2) ** 2 + cos(lat1) * cos(lat2) * sin((lon2 - lon1) / 2) ** 2
    return 2 * 6_371_000 * asin(min(1, sqrt(a)))


def least_moving_minute(reference_path, raw):
    """Rank complete 60-second windows by path length from the independent reference."""
    with reference_path.open() as source:
        truth = list(csv.DictReader(source))
    times = [int(row["timestamp_ms"]) for row in truth]
    by_time = {int(row["timestamp_ms"]): row for row in raw}
    traveled = list(accumulate(map(reference_distance, truth, truth[1:]), initial=0))
    path_m, start = min(
        (traveled[i + 60] - traveled[i], times[i])
        for i in range(len(times) - 60)
        if times[i + 60] - times[i] == 60_000
        and all(times[i] + offset in by_time for offset in range(0, 60_001, 1000))
    )
    return path_m, [by_time[start + offset] for offset in range(0, 60_001, 1000)]


def input_rows(archive, pedroam):
    for name, _, points in hervanta_cases(archive):
        for timestamp, point in points:
            yield name, timestamp, point["latitude"], point["longitude"]
    spans = sorted(pedroam.glob("*/*/raw_gps.csv"))
    if len(spans) != 4:
        raise ValueError("Expected four normalized PedROAM spans from 0423-PM-2026")
    for span in spans:
        with span.open() as source:
            raw = list(csv.DictReader(source))
        name = "/".join(span.parts[-3:-1])
        for row in raw:
            yield name, row["timestamp_ms"], row["latitude"], row["longitude"]
        path_m, window = least_moving_minute(span.with_name("truth.csv"), raw)
        for row in window:
            yield f"{name}/shortest-path-{path_m:.2f}m-in-60s", row["timestamp_ms"], row["latitude"], row["longitude"]
    # Known displacement controls, never used to estimate a shared parameter.
    latitude = 61.45
    meters_per_longitude_degree = 2 * pi * 6_371_000 * cos(radians(latitude)) / 360
    for speed in (0.2, 0.3, 0.4, 0.6, 1.2):
        for second in range(61):
            longitude = 23.85 + speed * second / meters_per_longitude_degree
            yield f"synthetic_slow_{speed}", 1676620502000 + second * 1000, latitude, longitude


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("authors", type=Path, help="Parent directory of the five pinned author repositories")
    parser.add_argument("hervanta_zip", type=Path)
    parser.add_argument("pedroam", type=Path)
    args = parser.parse_args()
    with TemporaryDirectory(prefix="aetron-posmit-") as temp:
        work = Path(temp)
        packages = work / "onethreeseven"
        for name, revision in AUTHOR_REVISIONS.items():
            repo = args.authors / name
            head = subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"], text=True).strip()
            changes = subprocess.check_output(["git", "-C", repo, "status", "--porcelain", "--", "src"])
            if head != revision or changes:
                raise ValueError(f"Expected unmodified {name} at {revision}")
            shutil.copytree(repo / "src/main/java/onethreeseven", packages, dirs_exist_ok=True)

        cases = work / "cases.csv"
        with cases.open("w", newline="") as output:
            csv.writer(output).writerows(input_rows(args.hervanta_zip, args.pedroam))
        runner = Path(__file__).with_name("PosmitAuthorReplay.java")
        subprocess.run(["javac", "--source-path", work, "-d", work, runner], check=True)
        subprocess.run(["java", "-cp", work, "PosmitAuthorReplay", cases], check=True)


if __name__ == "__main__":
    main()
