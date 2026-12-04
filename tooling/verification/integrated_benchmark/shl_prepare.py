"""Freeze SHL Running episodes and prepare timestamped, label-free replay shards."""

import argparse
from bisect import bisect_right
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor, as_completed
import hashlib
import heapq
import json
import math
from pathlib import Path, PurePosixPath
from statistics import median
from zipfile import BadZipFile

from shl_archive import RELEASES, archive

PLACEMENTS = ("Bag", "Hand", "Hips", "Torso")
SENSOR_FILES = ("Motion", "Location", "Ambient", "GPS", "API", "Battery", "Wifi", "Cells", "DeprCells")
CONTEXT_MS = 60_000


def digest(data):
    return hashlib.sha256(data).hexdigest()


def freeze_release(args):
    release, directory = args
    with archive(release, directory) as zipped:
        members = set(zipped.namelist())
        license_name = next(name for name in sorted(members) if PurePosixPath(name).name in {"LICENSE", "LICENSE.txt"})
        records = []
        for name in sorted(members):
            if not name.endswith("/00inf.txt"):
                continue
            root = name.rsplit("/", 1)[0]
            person, day = root.split("/")[-2:]
            metadata = zipped.read(name)
            values = dict(line.split(": ", 1) for line in metadata.decode().splitlines())
            low = int(values["timemsmin"])
            high = int(values["timemsmax"]) + 1
            track_name = f"{root}/labels_track_main.txt"
            label_bytes = zipped.read(track_name) if track_name in members else b""
            labels = [tuple(map(int, line.split())) for line in label_bytes.splitlines() if line.strip()]
            placements = {}
            for position in PLACEMENTS:
                files = {}
                for sensor in SENSOR_FILES:
                    path = f"{root}/{position}_{sensor}.txt"
                    if path in members:
                        item = zipped.getinfo(path)
                        files[sensor] = {"size": item.file_size, "crc32": f"{item.CRC:08x}"}
                if files:
                    placements[position] = files
            records.append({"release": release, "root": root, "person": person, "day": day,
                            "lo": low, "hi": high, "labels": labels, "placements": placements,
                            "metadata_sha256": digest(metadata), "labels_sha256": digest(label_bytes),
                            "label_grid_present": f"{root}/Label.txt" in members})
        return records, digest(zipped.read(license_name)), len(members)


def episodes(labels, low, high):
    windows = []
    for start, end, label in sorted(labels):
        if label != 6 or end <= start:
            continue
        start, end = max(low, start - CONTEXT_MS), min(high, end + CONTEXT_MS)
        if end <= start:
            continue
        if windows and start <= windows[-1][1]:
            windows[-1][1] = max(end, windows[-1][1])
        else:
            windows.append([start, end])
    return windows


def freeze(directory, output):
    with ThreadPoolExecutor() as pool:
        sources = dict(zip(RELEASES, pool.map(freeze_release, ((r, directory) for r in RELEASES))))
    records = [record for rows, _, _ in sources.values() for record in rows]
    complete_hips = {r["day"]: r for r in records if r["release"] == "complete-hips"}
    overlap = []
    jobs = []
    for record in records:
        for placement, files in record["placements"].items():
            if placement == "Hips" and record["person"] == "User1" and record["release"] != "complete-hips":
                other = complete_hips.get(record["day"])
                if other and "Motion" in other["placements"].get("Hips", {}):
                    overlap.append({"same_label_hash": other["labels_sha256"] == record["labels_sha256"],
                                    "same_motion_crc": files.get("Motion") == other["placements"]["Hips"]["Motion"],
                                    "same_location_crc": files.get("Location") == other["placements"]["Hips"].get("Location")})
                    continue
            if not files.get("Motion", {}).get("size"):
                continue
            windows = episodes(record["labels"], record["lo"], record["hi"])
            if windows:
                jobs.append({"release": record["release"], "root": record["root"], "placement": placement,
                             "group": f"{record['person']}-{digest(record['day'].encode())[:12]}",
                             "has_location": "Location" in files, "windows": windows,
                             "labels": record["labels"]})
    for number, job in enumerate(jobs, 1):
        job["id"] = f"shl-{number:03d}"
    manifest = {"protocol": "RUN-SHL-v1", "records": records, "jobs": jobs, "hip_overlaps": overlap,
                "archive_index": {name: {"license_sha256": lic, "member_count": count}
                                  for name, (_, lic, count) in sources.items()}}
    output.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"{len(records)} release recording directories, {len(overlap)} deduplicated placements, "
          f"{len(jobs)} placement/recording jobs, {sum(len(j['windows']) for j in jobs)} replay windows")


def evidence(value):
    n = float(value)
    return n if math.isfinite(n) else None


def vector(values):
    parsed = [evidence(x) for x in values]
    return None if None in parsed else parsed


def motion_events(stream, windows):
    """Read the regular 100 Hz grid and preserve finite recorded channels."""
    window = 0
    previous = None
    while window < len(windows):
        block = stream.read(16 * 1024 * 1024)
        if not block:
            break
        if block[-1:] != b"\n":
            block += stream.readline()
        for line in block.splitlines():
            if not line.strip():
                continue
            when = int(line.split(None, 1)[0].split(b".", 1)[0])
            while window < len(windows) and when >= windows[window][1]:
                window += 1
            if window == len(windows):
                break
            start, _ = windows[window]
            if when < start:
                continue
            cells = line.split()
            if len(cells) != 23 or (previous is not None and when <= previous):
                raise ValueError("Unexpected SHL motion format or timestamp order")
            previous = when
            yield window, when, [vector(cells[1:4]), vector(cells[17:20]),
                                 vector(cells[4:7]), vector(cells[7:10]), evidence(cells[20])]


def locations(lines, windows):
    result = [[] for _ in windows]
    starts = [start for start, _ in windows]
    for line in lines:
        if not line.strip():
            continue
        at, _, _, accuracy, lat, lon, altitude = line.split()
        when = int(at)
        index = bisect_right(starts, when) - 1
        if index < 0 or when >= windows[index][1]:
            continue
        hacc, lat, lon, altitude = map(evidence, (accuracy, lat, lon, altitude))
        if hacc is None or hacc <= 0 or lat is None or not -90 <= lat <= 90 or lon is None or not -180 <= lon <= 180:
            continue
        result[index].append((when, [hacc, lat, lon, altitude]))
    # Retain simultaneous source entries, with source order as a stable tie.
    return [sorted(group, key=lambda value: value[0]) for group in result]


def prepare_job(args):
    job, directory, output = args
    job_id = job["id"]
    input_file = output / (job_id + ".jsonl")
    report_file = output / (job_id + "-input-audit.json")
    if report_file.exists() and input_file.exists():
        return job_id
    partial = input_file.with_suffix(".partial")
    prefix = f"{job['root']}/{job['placement']}"
    windows = job["windows"]
    audit = []
    with archive(job["release"], directory) as zipped, partial.open("w") as out:
        if job["has_location"]:
            fixes = locations(zipped.read(prefix + "_Location.txt").splitlines(), windows)
        else:
            fixes = [[] for _ in windows]
        with zipped.open(prefix + "_Motion.txt") as motion:
            groups = iter(motion_events(motion, windows))
            sample = next(groups, None)
            for index, (start, end) in enumerate(windows):
                def samples():
                    nonlocal sample
                    while sample is not None and sample[0] == index:
                        _, at, fields = sample
                        yield at, "imu", fields
                        sample = next(groups, None)

                row_id = f"{job_id}-{index + 1:02d}"
                out.write(json.dumps({"id": row_id, "activity": "Running", "capture_states": True,
                                      "base_utc_ms": start, "end_us": (end - start) * 1000})[:-1] + ',"events":[')
                found = False
                counts = dict.fromkeys(("motion_rows", "raw", "linear", "gyro", "mag", "pressure", "gps"), 0)
                motion_gaps = []
                gps_gaps = []
                last_motion = None
                last_fix = None
                gps_events = ((at, "gps", fields) for at, fields in fixes[index])
                for at, kind, fields in heapq.merge(samples(), gps_events, key=lambda event: event[0]):
                    us = (at - start) * 1000
                    if kind == "imu":
                        if last_motion is not None and at - last_motion != 10:
                            motion_gaps.append(at - last_motion)
                        last_motion = at
                        counts["motion_rows"] += 1
                        for name, value in zip(("raw", "linear", "gyro", "mag", "pressure"), fields):
                            if value is not None:
                                counts[name] += 1
                        if all(value is None for value in fields):
                            continue
                        row = [us, kind, *fields]
                    else:
                        hacc, lat, lon, altitude = fields
                        row = [us, kind, lat, lon, hacc, None, None, altitude, None, None, None]
                        counts["gps"] += 1
                        if last_fix is not None:
                            gps_gaps.append(at - last_fix)
                        last_fix = at
                    if found:
                        out.write(",")
                    out.write(json.dumps(row, separators=(",", ":"), allow_nan=False))
                    found = True
                out.write("]}\n")
                audit.append({"id": row_id, "counts": counts, "motion_non10ms": len(motion_gaps),
                              "max_motion_gap_ms": max(motion_gaps, default=None),
                              "median_fix_gap_ms": median(gps_gaps) if gps_gaps else None,
                              "max_fix_gap_ms": max(gps_gaps, default=None)})
    partial.replace(input_file)
    report_file.write_text(json.dumps(audit, indent=2) + "\n")
    return job_id


def prepare(directory, manifest_file, output, parallel):
    output.mkdir(parents=True, exist_ok=True)
    jobs = json.loads(manifest_file.read_text())["jobs"]
    with ProcessPoolExecutor(parallel) as pool:
        pending = {pool.submit(prepare_job, (job, directory, output)): job["id"] for job in jobs}
        errors = []
        for work in as_completed(pending):
            try:
                print(work.result(), flush=True)
            except (BadZipFile, OSError, ValueError) as error:
                errors.append(f"{pending[work]}: {error}")
                print(errors[-1], flush=True)
    if errors:
        raise SystemExit(f"{len(errors)} SHL input jobs failed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive_dir", type=Path)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--prepare", type=Path)
    parser.add_argument("--parallel", type=int, default=4)
    args = parser.parse_args()
    if args.prepare:
        prepare(args.archive_dir, args.manifest, args.prepare, args.parallel)
    else:
        freeze(args.archive_dir, args.manifest)


if __name__ == "__main__":
    main()
