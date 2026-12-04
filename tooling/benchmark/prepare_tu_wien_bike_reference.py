"""Normalize the TU Wien cycling logs, DOI 10.48436/0g1we-dm372.

Input: authors' datasets.zip, or a ZIP containing the original bike GPS logs
and RTK_points.txt members. Keep the Android Fix metadata and reference roles.
"""
import argparse
import csv
from datetime import datetime
import hashlib
import io
import json
import math
from pathlib import Path, PurePosixPath
from zoneinfo import ZoneInfo
from zipfile import ZipFile


def geographic(x, y, z):
    # EPSG method 9602, WGS 84 geocentric to geographic.
    a = 6378137.0
    b = a * (1 - 1 / 298.257223563)
    eccentricity_sq = 1 - (b / a) ** 2
    p = math.hypot(x, y)
    theta = math.atan2(z * a, p * b)
    latitude = math.atan2(
        z + eccentricity_sq / (1 - eccentricity_sq) * b * math.sin(theta) ** 3,
        p - eccentricity_sq * a * math.cos(theta) ** 3,
    )
    return math.degrees(latitude), math.degrees(math.atan2(y, x))


def reference_rows(blob):
    roles = {
        "Fixed RTK": "GNSSPhaseMeasuredRTK",
        "Code RTK": "GNSSCodeMeasuredRTK",
        "Navigated RTK": "GNSSNavigatedRTK",
    }
    vienna = ZoneInfo("Europe/Vienna")
    source = csv.DictReader(io.StringIO(blob.decode("utf-8-sig")), delimiter="\t")
    for row in source:
        local = datetime.strptime(row["Date/Time"], "%d.%m.%Y %H:%M:%S")
        utc_ms = round(local.replace(tzinfo=vienna).timestamp() * 1000)
        xyz = [float(row[f"WGS84 Cartesian {axis} [m]"].replace(",", ".")) for axis in "XYZ"]
        lat, lng = geographic(*xyz)
        yield utc_ms, lat, lng, roles[row["Point Role"]]


def phone_rows(blob, provider):
    # The logger's header follows Google's GNSS Logger Fix schema.
    # Choose the closest fix to the UTC second, breaking ties by file order.
    selected = {}
    for line in blob.decode("utf-8-sig").splitlines():
        if not line.startswith(f"Fix,{provider},"):
            continue
        row = line.split(",")
        stamp = int(row[8])
        second = (stamp + 500) // 1000 * 1000
        distance_to_second = abs(stamp - second)
        previous = selected.get(second)
        if previous is not None and abs(previous[-1] - second) <= distance_to_second:
            continue
        lat, lng, altitude = map(float, row[2:5])
        accuracy = float(row[6])
        if not (
            all(map(math.isfinite, (lat, lng, altitude, accuracy)))
            and -90 <= lat <= 90 and -180 <= lng <= 180 and accuracy > 0
        ):
            continue
        selected[second] = (
            second, lat, lng, altitude, float(row[5] or -1), accuracy,
            row[7], row[10], stamp,
        )
    return [selected[second] for second in sorted(selected)]


def write_csv(path, header, rows):
    with path.open("w", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--provider", choices=("FLP", "GPS"), default="FLP")
    args = parser.parse_args()
    sessions = []
    with ZipFile(args.archive) as source:
        for name in sorted(source.namelist()):
            path = PurePosixPath(name)
            if (
                len(path.parts) != 4 or path.parts[0] != "dataset_bike"
                or not path.name.startswith("gnss_log_") or path.suffix != ".txt"
            ):
                continue
            _, route, device, _ = path.parts
            raw_blob = source.read(name)
            truth_blob = source.read(f"dataset_bike/{route}/RTK_points.txt")
            raw = phone_rows(raw_blob, args.provider)
            truth = list(reference_rows(truth_blob))
            matched = {r[0] for r in raw} & {r[0] for r in truth}
            if not raw or not matched:
                raise ValueError(f"No common UTC timestamps for {name} ({args.provider})")
            session = args.out / device / route
            session.mkdir(parents=True, exist_ok=True)
            write_csv(session / "raw_gps.csv", [
                "time_ms", "latitude", "longitude", "altitude", "speed", "accuracy",
                "heading", "bearing_accuracy", "original_time_ms",
            ], raw)
            write_csv(session / "truth.csv", [
                "time_ms", "latitude", "longitude", "quality",
            ], truth)
            sessions.append({
                "source_log": name,
                "phone_sha256": hashlib.sha256(raw_blob).hexdigest(),
                "rtk_sha256": hashlib.sha256(truth_blob).hexdigest(),
                "phone_epochs": len(raw),
                "common_utc_epochs_all_rtk_roles": len(matched),
            })
    if not sessions:
        raise ValueError("No cycling phone logs in the archive")
    manifest = {"doi": "10.48436/0g1we-dm372", "provider": args.provider, "sessions": sessions}
    (args.out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Prepared {len(sessions)} sessions of {args.provider} fixes")


if __name__ == "__main__":
    main()
