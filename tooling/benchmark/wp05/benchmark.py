"""Run isolated Stage 5 methods and write coordinate-free WP-05 evidence."""

import argparse
from bisect import bisect_right
from collections import Counter
import csv
import json
import math
import os
from pathlib import Path
import platform
from statistics import correlation, mean, median, stdev
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from geographiclib.geodesic import Geodesic

from tooling.verification.integrated_benchmark.dataset import (
    ARCHIVE_HASH,
    README_HASH,
    number,
    rows,
    sha256,
    values,
)

ROOT = Path(__file__).resolve().parents[3]
SOURCE = Path(__file__).resolve().parent
SPHERE = Geodesic(6378137, 0)
SALVI_SHA = "ad18c54f29a319afec369f029317c632421a3283880c02b7d9468f268c329d5d"
SALVI_ARMS = ("salvi_steps", "salvi_gnss", "caramaschi_qss")
ARMS = (*SALVI_ARMS, "caramaschi_sensors", "caramaschi_gnss", "caramaschi_unfiltered")


def timeline(archive, file, fields):
    points = [values(row, "ms", *fields) for row in rows(archive, file)]
    return sorted((p for p in points if None not in p), key=lambda p: p[0])


def prepare_fixes(archive, prefix, end):
    step_records = timeline(archive, prefix + "steps.csv", ("steps",))
    steps = [(t, int(n)) for t, n in step_records if n >= 0 and n.is_integer()]
    step_times = [t for t, _ in steps]
    motion = timeline(archive, prefix + "motion.csv", ("accelX", "accelY", "accelZ"))
    motion_times = [point[0] for point in motion]
    norms = [math.hypot(*point[1:]) for point in motion]
    fixes = []
    previous = None
    for row in rows(archive, prefix + "positions.csv"):
        t, lat, lon, acc, alt = values(
            row, "ms", "latitude", "longitude", "confInterval", "altitude"
        )
        if None in (t, lat, lon) or t > end:
            continue
        if not (-90 <= lat <= 90 and -180 <= lon <= 180):
            continue
        step = bisect_right(step_times, t) - 1
        acceleration = None
        if previous is not None and 0 <= previous < t:
            first = bisect_right(motion_times, previous)
            last = bisect_right(motion_times, t)
            if last > first:
                acceleration = mean(norms[first:last])
        fixes.append({
            "timestamp": t,
            "coords": {
                "latitude": lat, "longitude": lon,
                "accuracy": acc if acc is not None and acc > 0 else None,
                "altitude": alt,
            },
            "steps": steps[step][1] if step >= 0 else None,
            "acceleration": acceleration,
        })
        previous = t
    return fixes


def prepare(archive_path):
    inputs = []
    metadata = {}
    with ZipFile(archive_path) as archive:
        for row in rows(archive, "data/metadata_tracks.csv"):
            track = row["testName"]
            assert track not in metadata
            prefix = f"data/subject_{row['subject']}/{track}/"
            (event,) = rows(archive, prefix + "events.csv")
            end = number(event["testEnd"])
            wheel = number(row["distanceReference"])
            exclusion = ""
            if row["smartphone app"] != "Timed Walk":
                exclusion = "other app"
            elif not wheel or wheel <= 0:
                exclusion = "no positive wheel reference"
            elif not end or end <= 0:
                exclusion = "no positive testEnd"
            details = {
                "track": track,
                "country": row["country"],
                "app": row["smartphone app"],
                "archive_exclusion": exclusion,
                "wheel_m": wheel,
                "archived_test_start_ms": number(event["testStart"]),
                "archived_test_end_ms": end,
                "archived_app_m": number(row["distanceByApp"]),
            }
            metadata[track] = details
            if not exclusion:
                fixes = prepare_fixes(archive, prefix, end)
                active = [f for f in fixes if f["timestamp"] >= 0]
                details.update(
                    active_fixes=len(active),
                    active_fixes_with_accuracy=sum(f["coords"]["accuracy"] is not None for f in active),
                    warmup_fixes=len(fixes) - len(active),
                    fixes_with_steps=sum(f["steps"] is not None for f in active),
                    fixes_with_acceleration=sum(f["acceleration"] is not None for f in active),
                    last_fix_ms=active[-1]["timestamp"] if active else None,
                )
                inputs.append({
                    "id": track, "fixes": fixes,
                    "filtered_indices": paper_baseline(fixes, with_sensors=True)["retained"],
                })
    return inputs, metadata


def distance(a, b):
    return SPHERE.Inverse(
        a["latitude"], a["longitude"], b["latitude"], b["longitude"], Geodesic.DISTANCE
    )["s12"]


def paper_baseline(fixes, with_sensors, unfiltered=False):
    retained = []
    previous = None
    for i, fix in enumerate(fixes):
        if fix["timestamp"] < 0:
            continue
        if unfiltered:
            retained.append(i)
            continue
        if fix["coords"]["accuracy"] is None:
            continue
        prior, previous = previous, fix
        coords = fix["coords"]
        if coords["altitude"] is None or coords["accuracy"] > 25:
            continue
        if prior is not None:
            seconds = (fix["timestamp"] - prior["timestamp"]) / 1000
            if seconds <= 0 or distance(prior["coords"], coords) > seconds * 5:
                continue
            accel = fix["acceleration"]
            unchanged = fix["steps"] is not None and fix["steps"] == prior["steps"]
            if with_sensors and (unchanged or (accel is not None and accel < 0.5)):
                continue
        retained.append(i)
    route = [fixes[i]["coords"] for i in retained]
    return {
        "final_m": math.fsum(distance(a, b) for a, b in zip(route, route[1:]))
        if len(route) >= 2 else None,
        "retained": retained,
    }


def score(pairs, percent=False):
    errors = [(estimate - wheel) * (100 / wheel if percent else 1)
              for wheel, estimate in pairs]
    absolute = list(map(abs, errors))
    bias = mean(errors)
    sd = stdev(errors)
    return {
        "n": len(errors),
        "bias": bias,
        "median": median(errors),
        "sd": sd,
        "mae": mean(absolute),
        "mae_capped_at_100": mean(min(error, 100) for error in absolute) if percent else None,
        "absolute_sd": stdev(absolute),
        "absolute_min": min(absolute),
        "absolute_max": max(absolute),
        "correlation": correlation(*zip(*pairs)),
        "loa_lower": bias - 1.96 * sd,
        "loa_upper": bias + 1.96 * sd,
    }


def run(args):
    if (sha256(args.archive) != ARCHIVE_HASH or sha256(args.readme) != README_HASH
            or sha256(args.appendix) != SALVI_SHA):
        raise ValueError("WP-05 source checksum mismatch")
    inputs, metadata = prepare(args.archive)
    print(f"Dryad v6 checksums verified. {len(inputs)}/{len(metadata)} Timed Walk tracks entered.", flush=True)
    with TemporaryDirectory(prefix="wp05-") as tmp:
        tmp = Path(tmp)
        shared_input = tmp / "input.json"
        author_output = tmp / "author.json"
        dart_output = tmp / "dart.json"
        shared_input.write_text(json.dumps(inputs, allow_nan=False))
        subprocess.run(
            ["node", str(SOURCE / "author.mjs"), str(args.appendix), str(shared_input), str(author_output)],
            check=True, cwd=ROOT,
        )
        subprocess.run(
            ["flutter", "test", "--no-pub", "--reporter", "expanded",
             str(SOURCE / "replay_test.dart")],
            env=os.environ | {"WP05_INPUT": str(shared_input), "WP05_DART_OUTPUT": str(dart_output)},
            check=True, cwd=ROOT,
        )
        author = json.loads(author_output.read_text())
        dart = json.loads(dart_output.read_text())

    parity = {arm: {"paths_checked": 0, "max_final_residual_m": 0.0} for arm in ARMS}
    for arm in SALVI_ARMS:
        parity[arm]["max_live_residual_m"] = 0.0
    for track, js, port in zip(inputs, author, dart["results"], strict=True):
        assert track["id"] == js["id"] == port["id"]
        details = metadata[track["id"]]
        for arm in ARMS:
            actual = port[arm]
            salvi = arm in SALVI_ARMS
            ref = js[arm] if salvi else paper_baseline(
                track["fixes"], arm.endswith("sensors"), unfiltered=arm.endswith("unfiltered")
            )
            path = "selected" if salvi else "retained"
            assert actual.get(path) == ref.get(path), (track["id"], arm, path)
            assert actual.get("status") == ref.get("status")
            assert actual.get("start_ms") == ref.get("start_ms")
            parity[arm]["paths_checked"] += path in actual
            for key in ("live_m", "final_m"):
                if actual.get(key) is not None:
                    error = abs(actual[key] - ref[key])
                    assert math.isfinite(error)
                    residual = f"max_{key.removesuffix('_m')}_residual_m"
                    parity[arm][residual] = max(parity[arm][residual], error)
                else:
                    assert ref.get(key) is None
            details.update({
                f"{arm}_m": actual.get("final_m"),
                f"{arm}_reference_m": ref.get("final_m"),
                f"{arm}_points": len(actual.get(path, [])),
            })
            if salvi:
                details.update({
                    f"{arm}_live_m": actual.get("live_m"),
                    f"{arm}_status": actual["status"],
                    f"{arm}_start_ms": actual["start_ms"],
                })

    result_rows = list(metadata.values())
    aggregates = {}
    for arm in ARMS:
        groups = {"all_m": (None, False), "uk_m": ("UK", False), "all_pct": (None, True)}
        aggregates[arm] = {
            group: score([
                (row["wheel_m"], row[f"{arm}_m"]) for row in result_rows
                if row.get(f"{arm}_m") is not None and country in (None, row["country"])
            ], percent)
            for group, (country, percent) in groups.items()
        }
    for case in dart["geodesic"]:
        case["wgs84_m"] = Geodesic.WGS84.Inverse(*case["coordinates_deg"], Geodesic.DISTANCE)["s12"]

    summary = {
        "source_sha256": {"Data.zip": ARCHIVE_HASH, "README.md": README_HASH, "Salvi Appendix 2": SALVI_SHA},
        "implementation_sha256": {
            name: sha256(SOURCE / name) for name in ("author.mjs", "replay_test.dart", "benchmark.py")
        },
        "software": {
            "python": platform.python_version(),
            "node": subprocess.check_output(["node", "--version"], text=True).strip(),
            "flutter": json.loads(subprocess.check_output(["flutter", "--version", "--machine"], text=True)),
            "aetron_source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
            "git_status_tracked": subprocess.check_output(
                ["git", "status", "--short", "--untracked-files=no"], cwd=ROOT, text=True
            ).splitlines(),
        },
        "registered_tracks": len(metadata),
        "registered_countries": dict(Counter(row["country"] for row in result_rows)),
        "excluded": dict(Counter(row["archive_exclusion"] for row in result_rows if row["archive_exclusion"])),
        "replay_inputs": len(inputs),
        "metrics": aggregates,
        "implementation_parity": parity,
        "geodesic": dart["geodesic"],
    }
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "summary.json").write_text(json.dumps(summary, indent=2, allow_nan=False) + "\n")
    with (args.output / "sessions.csv").open("w", newline="") as stream:
        columns = list(dict.fromkeys(column for row in result_rows for column in row))
        writer = csv.DictWriter(stream, fieldnames=columns, lineterminator="\n")
        writer.writeheader()
        writer.writerows(result_rows)
    print(f"Recorded per-method coverage, parity, and geodesic results in {args.output}")
    print(json.dumps({"coverage": {arm: aggregates[arm]["all_m"]["n"] for arm in ARMS}, "parity": parity}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("archive", "readme", "appendix", "output"):
        parser.add_argument(name, type=lambda path: Path(path).expanduser().resolve())
    run(parser.parse_args())
