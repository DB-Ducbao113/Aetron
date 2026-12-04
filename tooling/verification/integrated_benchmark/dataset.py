"""Audit Dryad v6 and prepare label-free paired host replays."""

import argparse
from collections import Counter
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import statistics
from zipfile import ZipFile

ARCHIVE_HASH = "6b99cfd72b4917ac38464186d6b0ce1ad11a6c9da2709602993d2f5d2bbcee63"
README_HASH = "57bc59f3196a897ee094fadb6f915d5013a5283a0e7d2cf3bcf35ab59a0a5c3e"
PRE = "52b774a877fb0898836e82a51ec6a774a5af9246"
POST = "e595ff1e5e73261fb936e01d85b53a6487e49dea"
STREAMS = ("positions", "motion", "steps", "orientation", "reference_cont_distance")


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def number(value):
    if value is None or not value.strip():
        return None
    try:
        value = float(value)
    except ValueError:
        return None
    return value if math.isfinite(value) else None


def values(row, *keys):
    return [number(row.get(key)) for key in keys]


def millis(value):
    return round(value * 1000) if value is not None else None


def rows(archive, path):
    if path not in archive.NameToInfo:
        return []
    with archive.open(path) as stream:
        return list(csv.DictReader(io.TextIOWrapper(stream, encoding="utf-8-sig")))


def stream_audit(times, end, gap_us):
    valid = [time for time in times if time is not None]
    ordered = [time for time in valid if end is not None and 0 <= time <= end]
    support = sorted(set(ordered))
    intervals = [b - a for a, b in zip(support, support[1:])]
    edges = [support[0], end - support[-1]] if support else [end or 0]
    return {
        "rows": len(times), "missing_time": len(times) - len(valid),
        "first_ms": min(valid) / 1000 if valid else None,
        "last_ms": max(valid) / 1000 if valid else None,
        "negative_time": sum(time < 0 for time in valid),
        "after_end": sum(end is not None and time > end for time in valid),
        "duplicate_time": len(valid) - len(set(valid)),
        "reversals": sum(a > b for a, b in zip(valid, valid[1:])),
        "in_window": len(ordered),
        "median_hz": 1e6 / statistics.median(intervals) if intervals else None,
        "max_internal_gap_s": max(intervals) / 1e6 if intervals else None,
        "gap_s_including_edges": sum(gap for gap in intervals + edges if gap > gap_us) / 1e6,
    }


def normalized(data, end):
    events = []
    for row in data["positions"]:
        t, lat, lon, acc, speed, heading, alt = values(
            row, "ms", "latitude", "longitude", "confInterval", "speed", "heading", "altitude")
        if lat is not None and lon is not None and -90 <= lat <= 90 and -180 <= lon <= 180:
            events.append([millis(t), "gps", lat, lon, acc if acc is not None and acc > 0 else None,
                           speed, heading, alt])
    for row in data["motion"]:
        t = millis(number(row.get("ms")))
        raw = values(row, "accelWithGX", "accelWithGY", "accelWithGZ")
        linear = values(row, "accelX", "accelY", "accelZ")
        rotation = values(row, "rotRateBeta", "rotRateGamma", "rotRateAlpha")
        if any(None not in triplet for triplet in (raw, linear, rotation)):
            events.append([t, "imu", raw if None not in raw else None,
                           linear if None not in linear else None,
                           [math.radians(v) for v in rotation] if None not in rotation else None])
    for row in data["steps"]:
        t, steps, captured = values(row, "ms", "steps", "endDate")
        if steps is not None and steps >= 0 and steps.is_integer():
            events.append([millis(t), "steps", int(steps), millis(captured)])
    # Stable ties retain source order, then published row order within the source.
    return sorted((e for e in events if e[0] is not None and end is not None and 0 <= e[0] <= end),
                  key=lambda e: e[0])


def audit_track(meta, data, event, ref_hash):
    start, end = (millis(v) for v in values(event, "testStart", "testEnd"))
    ref = number(meta.get("distanceReference"))
    streams = {name: stream_audit([millis(number(row.get("ms"))) for row in data[name]], end,
                                   6_000_000 if name == "positions" else 50_000)
               for name in STREAMS}
    events = normalized(data, end)
    gps_accuracy = [e[4] for e in events if e[1] == "gps" and e[4] is not None]
    counts = Counter(e[1] for e in events)
    counts["gps_with_accuracy"] = len(gps_accuracy)
    for idx, name in enumerate(("raw_accel", "linear_accel", "gyro"), 2):
        counts[name] = sum(e[1] == "imu" and e[idx] is not None for e in events)
    wheel = [number(r.get("distance")) for r in data["reference_cont_distance"]]
    wheel = [v for v in wheel if v is not None]
    step_counts = [e[2] for e in events if e[1] == "steps"]
    app = meta["smartphone app"]
    eligible = bool(ref and ref > 0 and end and end > 0 and events)
    # Native steps are also needed for the historical arm, which has no IMU detector.
    full = eligible and len(gps_accuracy) >= 2 and counts["raw_accel"] >= 2 and counts["steps"] >= 2
    return {
        "track": meta["testName"], "participant": int(meta["subject"]), "device": meta["device"],
        "app": app, "country": meta["country"], "curvature": int(meta["path curvature"]),
        "reference_m": ref, "reference_type": meta["gt_type"], "wheel_sha256": ref_hash,
        "wheel_max_m": max(wheel) if wheel else None,
        "wheel_decreases": sum(a > b for a, b in zip(wheel, wheel[1:])),
        "timed_walk_m": number(meta.get("distanceByApp")) if app == "Timed Walk" else None,
        "test_start_us": start, "test_end_us": end, "metadata_duration_s": number(meta.get("duration [s]")),
        "metadata_has_gnss": meta["hasGNSS"] == "TRUE", "metadata_has_motion": meta["hasMotion"] == "TRUE",
        "metadata_gnss_gap_s": number(meta.get("total_gaps_time_gnss")),
        "gps_median_accuracy_m": statistics.median(gps_accuracy) if gps_accuracy else None,
        "gps_over_25m": sum(v > 25 for v in gps_accuracy),
        "counter_decreases": sum(a > b for a, b in zip(step_counts, step_counts[1:])),
        "counter_last_matches_metadata": (step_counts[-1] == number(meta.get("totSteps"))) if step_counts else None,
        "counts": dict(counts), "streams": streams,
        "cohort": "integrated" if full else "partial" if eligible else "excluded",
    }, events


def audit_archive(archive_path, readme_path, emit=None):
    if sha256(archive_path) != ARCHIVE_HASH or sha256(readme_path) != README_HASH:
        raise ValueError("Dryad v6 file checksum mismatch")
    with ZipFile(archive_path) as archive:
        meta = rows(archive, "data/metadata_tracks.csv")
        prefixes = {f'data/subject_{r["subject"]}/{r["testName"]}/' for r in meta}
        if len(meta) != 203 or len(prefixes) != 203 or len({r['subject'] for r in meta}) != 19:
            raise ValueError("Unexpected metadata roster")
        disk_prefixes = {n.removesuffix("events.csv") for n in archive.namelist() if n.endswith("/events.csv")}
        if not prefixes <= disk_prefixes:
            raise ValueError("Metadata track missing an events file")
        audited = []
        for row in sorted(meta, key=lambda r: (int(r["subject"]), int(r["testID"]))):
            prefix = f'data/subject_{row["subject"]}/{row["testName"]}/'
            data = {name: rows(archive, prefix + name + ".csv") for name in STREAMS}
            event, = rows(archive, prefix + "events.csv")
            wheel_file = prefix + "reference_cont_distance.csv"
            wheel_hash = hashlib.sha256(archive.read(wheel_file)).hexdigest() if wheel_file in archive.NameToInfo else None
            track, events = audit_track(row, data, event, wheel_hash)
            audited.append(track)
            if emit and track["cohort"] != "excluded":
                emit.write(json.dumps({"id": track["track"], "end_us": track["test_end_us"],
                                       "events": events}, separators=(",", ":"), allow_nan=False) + "\n")
    return {"dataset_version": 325529, "archive_sha256": ARCHIVE_HASH, "readme_sha256": README_HASH,
            "pre": PRE, "post": POST, "unregistered_track_dirs": sorted(disk_prefixes - prefixes),
            "cohorts": dict(Counter(t["cohort"] for t in audited)),
            "wheel_total_m": sum(t["reference_m"] for t in audited), "tracks": audited}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("readme", type=Path)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--replay-input", type=Path)
    args = parser.parse_args()
    if args.replay_input:
        with args.replay_input.open("w", encoding="utf-8") as stream:
            audit = audit_archive(args.archive, args.readme, emit=stream)
        if json.loads(args.manifest.read_text(encoding="utf-8")) != audit:
            args.replay_input.unlink()
            raise ValueError("Replay input differs from the frozen membership and audit")
    else:
        args.manifest.write_text(json.dumps(audit_archive(args.archive, args.readme), indent=2,
                                            allow_nan=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
