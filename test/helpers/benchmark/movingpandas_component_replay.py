"""Isolated comparison against MovingPandas v0.23.0 source and TU Wien RTK."""

import argparse
import csv
from dataclasses import dataclass
import json
import math
from importlib.metadata import version
from pathlib import Path
import statistics

import geopandas
import movingpandas
import pandas
from pyproj import Geod


WGS84 = Geod(ellps="WGS84")


@dataclass(frozen=True)
class Fix:
    time_ms: int
    lat: float
    lon: float
    speed_ms: float | None = None


def distance(a, b):
    return WGS84.inv(a.lon, a.lat, b.lon, b.lat)[2]


def speed(a, b):
    return distance(a, b) / ((b.time_ms - a.time_ms) / 1000)


def quantile(values, fraction):
    ordered = sorted(values)
    index = (len(ordered) - 1) * fraction
    low, high = math.floor(index), math.ceil(index)
    left, right = ordered[low], ordered[high]
    return left + (right - left) * (index - low)


def clean_speed(rows, limit=None):
    """Reimplement source trajectory_cleaner.py L134–172 for ordered WGS84."""
    if len(rows) < 2 or any(a.time_ms >= b.time_ms for a, b in zip(rows, rows[1:])):
        raise ValueError("expected monotonic WGS84 trajectory")
    if limit is None:
        adjacent = [speed(a, b) for a, b in zip(rows, rows[1:])]
        limit = quantile([adjacent[0], *adjacent], 0.95) * 3
    kept = [rows[0]]
    for row in rows[1:]:
        if speed(kept[-1], row) <= limit:
            kept.append(row)
    return kept if len(kept) > 1 else rows


def clean_iqr(rows):
    """Reimplement the author's speed-column example with alpha 3."""
    known = [row.speed_ms for row in rows if row.speed_ms is not None]
    if not known:
        raise ValueError("IQR speed requires a nonempty speed series")
    low, high = (quantile(known, p) for p in (0.25, 0.75))
    iqr = high - low
    return [
        row for row in rows
        if row.speed_ms is None or low - 3 * iqr <= row.speed_ms <= high + 3 * iqr
    ]


def author(rows, arm="default", limit=None):
    frame = geopandas.GeoDataFrame(
        {"timestamp": pandas.to_datetime([r.time_ms for r in rows], unit="ms"),
         "native_speed_ms": [r.speed_ms for r in rows]},
        geometry=geopandas.points_from_xy([r.lon for r in rows], [r.lat for r in rows]),
        crs="EPSG:4326",
    )
    trajectory = movingpandas.Trajectory(frame, traj_id=0, t="timestamp")
    if arm == "iqr":
        cleaned = movingpandas.IqrCleaner(trajectory).clean(columns={"native_speed_ms": 3})
    elif limit is None:
        cleaned = movingpandas.OutlierCleaner(trajectory).clean()
    else:
        cleaned = movingpandas.OutlierCleaner(trajectory).clean(v_max=limit)
    by_time = {row.time_ms: row for row in rows}
    return [by_time[t.value // 1_000_000] for t in cleaned.df.index]


def fixture():
    # MovingPandas' test_outlier_cleaner, test_trajectory_cleaner.py L72–102.
    route = [
        (41.1451, -8.5829), (41.1464, -8.5843), (41.1458, -8.6108),
        (41.1464, -8.6100), (41.1468, -8.6090), (41.1470, -8.6089),
        (41.1487, -8.5860), (41.1492, -8.5872), (41.1489, -8.5882),
    ]
    rows = [Fix(15000 * i, lat, lon) for i, (lat, lon) in enumerate(route)]
    verified = {"source_test_vectors": 0, "default_author_equivalence": 0}
    for limit, expected in ((100 / 3.6, [0, 1, 6, 7, 8]), (0.001, list(range(9)))):
        target = [rows[i] for i in expected]
        assert author(rows, limit=limit) == clean_speed(rows, limit=limit) == target
        verified["source_test_vectors"] += 1
    assert author(rows) == clean_speed(rows)
    verified["default_author_equivalence"] += 1
    values = [0, 1, 3, 10, 2, 1, 1]
    rows = [Fix(15000 * i, a[0], a[1], values[i]) for i, a in enumerate(route[:7])]
    assert author(rows, "iqr") == clean_iqr(rows) == [r for r in rows if r.speed_ms != 10]
    verified["source_test_vectors"] += 1
    return verified


def read_raw(path):
    with path.open(newline="") as handle:
        return [
            Fix(int(r["time_ms"]), float(r["latitude"]), float(r["longitude"]),
                float(r["speed"]) if r["speed"] else None)
            for r in csv.DictReader(handle)
        ]


def read_truth(path):
    with path.open(newline="") as handle:
        return {
            int(r["time_ms"]): Fix(int(r["time_ms"]), float(r["latitude"]), float(r["longitude"]))
            for r in csv.DictReader(handle)
            if r["quality"] == "GNSSPhaseMeasuredRTK"
        }


def summarize(errors):
    if not errors:
        return {"n": 0, "rmse_m": None, "mae_m": None, "p95_m": None}
    return {
        "n": len(errors),
        "rmse_m": math.sqrt(statistics.mean(x * x for x in errors)),
        "mae_m": statistics.mean(errors),
        "p95_m": sorted(errors)[math.ceil(0.95 * len(errors)) - 1],
    }


def evaluate(root):
    totals = {arm: {"retained": [], "raw_rejected": []} for arm in ("raw", "default", "iqr")}
    details = []
    for path in sorted(root.rglob("raw_gps.csv")):
        raw = read_raw(path)
        truth = read_truth(path.with_name("truth.csv"))
        detail = {"id": str(path.parent.relative_to(root)),
                  "raw_n": len(raw), "matched_phase": sum(r.time_ms in truth for r in raw)}
        for arm, rows in (("raw", raw), ("default", clean_speed(raw)), ("iqr", clean_iqr(raw))):
            assert arm == "raw" or rows == author(raw, arm)
            times = {r.time_ms for r in rows}
            retained = [distance(r, truth[r.time_ms]) for r in rows if r.time_ms in truth]
            raw_rejected = [distance(r, truth[r.time_ms]) for r in raw
                            if r.time_ms not in times and r.time_ms in truth]
            totals[arm]["retained"].extend(retained)
            totals[arm]["raw_rejected"].extend(raw_rejected)
            detail[arm] = {"kept": len(rows), "matched": len(retained),
                           "rejected_matched": len(raw_rejected)}
        details.append(detail)
    return {
        "tracks": len(details), "raw": sum(x["raw_n"] for x in details),
        "matched_phase": sum(x["matched_phase"] for x in details),
        "totals": {arm: {key: summarize(es) for key, es in result.items()}
                   for arm, result in totals.items()},
        "kept": {arm: sum(x[arm]["kept"] for x in details) for arm in totals},
        "no_phase_match": sum(x["matched_phase"] == 0 for x in details),
        "parity": {arm: len(details) for arm in ("default", "iqr")},
        "details": details,
    }


def main():
    if version("movingpandas") != "0.23.0":
        raise RuntimeError("Use author MovingPandas v0.23.0 for parity")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--walking", type=Path)
    parser.add_argument("--cycling", type=Path)
    args = parser.parse_args()
    checks = fixture()
    result = {"fidelity": checks}
    for mode in ("walking", "cycling"):
        root = getattr(args, mode)
        if root:
            result[mode] = evaluate(root)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
