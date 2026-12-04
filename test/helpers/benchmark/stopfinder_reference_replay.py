"""Independent Python port of the published stopFinderFast component.
Source: 09dfab37d3491bb6eca51df86e0de809341ef46d/src/stopFinder.cpp.
"""

import argparse
import json
from itertools import accumulate
from math import atan2, cos, radians, sin, sqrt
from pathlib import Path
import re
import sys


def distance_m(a, b):
    lat_a, lng_a = map(radians, a)
    lat_b, lng_b = map(radians, b)
    hav = sin((lat_b - lat_a) / 2) ** 2 + cos(lat_a) * cos(lat_b) * sin((lng_b - lng_a) / 2) ** 2
    return 2 * 6_371_000 * atan2(sqrt(hav), sqrt(1 - hav))


def stopFinder(timed_locations, radius_m, dwell_s):
    labels = [False] * len(timed_locations)
    seed = 0
    while seed < len(timed_locations) - 1:
        t0, anchor = timed_locations[seed]
        boundary = next(
            (j for j in range(seed + 1, len(timed_locations))
             if distance_m(anchor, timed_locations[j][1]) >= radius_m),
            len(timed_locations),
        )
        limit_time = timed_locations[min(boundary, len(timed_locations) - 1)][0]
        if limit_time - t0 >= dwell_s:
            labels[seed:boundary] = [True] * (boundary - seed)
        seed = boundary
    return labels


def states(labels):
    if not labels:
        return []
    return list(accumulate([1] + [int(a != b) for a, b in zip(labels, labels[1:])]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("author_test", type=Path)
    parser.add_argument("hervanta_zip", type=Path)
    parser.add_argument("backend_tests", type=Path)
    args = parser.parse_args()
    fixture = args.author_test.read_text()

    def vector(label):
        return [float(x) for x in re.search(rf"{label} = c\(\s*([^)]*)\)", fixture)[1].split(",")]

    source_observations = list(zip(vector("timestamp"), zip(vector("latitude"), vector("longitude"))))
    source = stopFinder(source_observations, 200, 200)
    checks = [
        source == [False] * 11 + [True] * 13 + [False] * 3,
        states(source) == [1] * 11 + [2] * 13 + [3] * 3,
        states(stopFinder(source_observations, 300, 400)) == [1] * 9 + [2] * 18,
        stopFinder([], 100, 300) == [],
    ]
    assert all(checks), checks
    print(json.dumps({"author_test_checks_passed": len(checks), "source_fixture_points": len(source)}))
    sys.path.insert(0, str(args.backend_tests))
    from hervanta_gps_cases import hervanta_cases

    for name, stationary, fixes in hervanta_cases(args.hervanta_zip):
        samples = [(timestamp / 1000, (p["latitude"], p["longitude"])) for timestamp, p in fixes]
        labels = stopFinder(samples, 200, 200)
        print(json.dumps({
            "case": name,
            "reference_stationary": stationary,
            "fixes": len(labels),
            "stop_labels": sum(labels),
            "whole_window_stop": all(labels),
            "duration_s": samples[-1][0] - samples[0][0],
        }))


if __name__ == "__main__":
    main()
