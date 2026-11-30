"""Normalize Android system location and valid PedROAM reference epochs."""

import argparse
import csv
import hashlib
import json
import math
from pathlib import Path

SECOND_NS = 1_000_000_000
ROLE = "PedRoamRigGnssIns"


def read_rows(path):
    with path.open(newline="") as source:
        return list(csv.DictReader(source))


def location_epochs(rows):
    epochs = {}
    for row in rows:
        ns = int(row["time"])
        epoch = (ns + SECOND_NS // 2) // SECOND_NS
        offset = abs(ns - epoch * SECOND_NS)
        values = tuple(float(row[key]) for key in (
            "latitude", "longitude", "altitude", "speed",
            "horizontalAccuracy", "bearing", "bearingAccuracy",
        ))
        if not all(map(math.isfinite, values)) or values[4] <= 0:
            continue
        if epoch not in epochs or offset < epochs[epoch][0]:
            epochs[epoch] = (offset, values, ns)
    return epochs


def reference_spans(rows):
    span = []
    for row in rows:
        if row["gt_valid"] != "true":
            if span:
                yield span
                span = []
            continue
        epoch = round(float(row["observation_utc_seconds"]))
        lat, lon = float(row["gt_latitude"]), float(row["gt_longitude"])
        if not math.isfinite(lat) or not math.isfinite(lon):
            raise ValueError(f"Non-finite coordinates in valid reference epoch {epoch}")
        if span and epoch != span[-1][0] + 1:
            yield span
            span = []
        span.append((epoch, lat, lon))
    if span:
        yield span


def write_rows(path, header, rows):
    with path.open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(header)
        writer.writerows(rows)


def prepare_device(source, output, device):
    loc_file = source / f"phones/{device}/sensorlogger/Location.csv"
    ref_file = source / f"reference/{device}/trajectory-gt.csv"
    loc_rows = read_rows(loc_file)
    reference = read_rows(ref_file)
    fixes = location_epochs(loc_rows)
    spans = []
    for span in reference_spans(reference):
        both = [t for t, _, _ in span if t in fixes]
        if len(both) < 2 or both[-1] - both[0] < 60:
            continue
        span = [(t, lat, lon) for t, lat, lon in span if both[0] <= t <= both[-1]]
        dest = output / device / f"span_{len(spans) + 1:02}"
        dest.mkdir(parents=True, exist_ok=True)
        write_rows(
            dest / "raw_gps.csv",
            (
                "timestamp_ms", "latitude", "longitude", "altitude",
                "speed", "accuracy", "bearing", "bearing_accuracy",
                "source_time_ns",
            ),
            ((t * 1000, *fixes[t][1], fixes[t][2]) for t in both),
        )
        write_rows(
            dest / "truth.csv",
            ("timestamp_ms", "latitude", "longitude", "role"),
            ((t * 1000, lat, lon, ROLE) for t, lat, lon in span),
        )
        offsets = sorted(fixes[t][0] / 1_000_000 for t in both)
        spans.append({
            "span": dest.name,
            "reference_epochs": len(span),
            "location_epochs": len(both),
            "maximum_snap_ms": offsets[-1],
        })
    if not spans:
        raise ValueError(f"No usable reference span for {device}")
    return {
        "location_source_rows": len(loc_rows),
        "reference_source_rows": len(reference),
        "source_sha256": {
            str(path.relative_to(source)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in (loc_file, ref_file)
        },
        "spans": spans,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    devices = {
        device: prepare_device(args.source, args.output, device)
        for device in ("P02", "P04")
    }
    manifest = {"capture": "0423-PM-2026", "reference_role": ROLE, "devices": devices}
    summary = json.dumps(manifest, indent=2) + "\n"
    (args.output / "manifest.json").write_text(summary)
    print(summary, end="")


if __name__ == "__main__":
    main()
