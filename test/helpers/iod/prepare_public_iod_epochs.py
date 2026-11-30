"""Prepare recorded HAR-PMD and ADVIO signals for the public Dart IOD replay."""

import argparse
from collections import defaultdict
import csv
import hashlib
import io
import json
import math
from pathlib import Path
from statistics import fmean
from tempfile import NamedTemporaryFile
from zipfile import ZipFile

HEADER = (
    "recording", "cluster", "scenario", "label", "second", "daytime",
    "light", "mag", "acc", "gps_accuracy", "gps_speed", "pressure",
    "pressure_delta_10s",
)
HAR_SUBJECTS = (1, 2, 9, 11, 19, 20, 22, 28, 32, 39, 45, 54, 78)
HAR_MD5 = "cdc7b79aaa0450d68d94f430f2a2de63"
# Author's Table 1 and published ZIP checksums (Zenodo v3, 10.5281/zenodo.1476931).
ADVIO_ROUTES = {
    "07": ("mall", "indoor", "ec22ead3bdc9a153f2423b9a60e854ee"),
    "12": ("metro", "indoor", "0289d49bb7901abb34a624242f249988"),
    "15": ("office", "indoor", "f5febcd087acd90531aea98efff71c7c"),
    "19": ("office", "indoor", "0bb1dcc18754b766252ab6d38b2caa8d"),
    "20": ("outdoor", "outdoor", "2f7a99c24960acf0be73e9ec235e8e24"),
    "21": ("outdoor", "outdoor", "b96da89895c81c5dd15d95f142729873"),
    "22": ("urban_outdoor", "outdoor", "8099d5a0e19ae2e8ae1a553bcd9cfbf5"),
    "23": ("urban_outdoor", "outdoor", "2ae1f7b95a25077a5a94578fc2435600"),
}


def check_archive(path, expected_md5):
    with path.open("rb") as stream:
        actual_md5 = hashlib.file_digest(stream, "md5").hexdigest()
    if actual_md5 != expected_md5:
        raise ValueError(f"{path}: MD5 {actual_md5} differs from {expected_md5}")


def har_recordings():
    for subject in HAR_SUBJECTS:
        for activity in ("walking", "still"):
            for label in ("indoor", "outdoor"):
                yield subject, activity, label


def har_raw_epochs(rows):
    seconds = defaultdict(lambda: ([], [], []))
    for row in rows:
        light, mag, acc = seconds[int(float(row["Time"]))]
        if row["Light"] != "":
            light.append(float(row["Light"]))
        for samples, prefix in ((mag, "Mag"), (acc, "LAcc")):
            axes = [row[f"{prefix}{axis}"] for axis in "XYZ"]
            if all(axes):
                samples.append(math.hypot(*map(float, axes)))
    for second, (light, mag, acc) in sorted(seconds.items()):
        if mag and acc:
            yield second, fmean(light) if light else None, fmean(mag), fmean(acc)


def har_rows(path, daytime):
    if path.is_dir():
        yield from har_cache_rows(path, daytime)
        return
    check_archive(path, HAR_MD5)
    with ZipFile(path) as archive:
        for subject, activity, label in har_recordings():
            recording = f"{subject}_{activity}_{label}"
            member = f"data_publish/{subject}/phone/{subject}_{activity}_phone_{label}.csv"
            with archive.open(member) as stream:
                rows = csv.DictReader(io.TextIOWrapper(stream, encoding="utf-8-sig"))
                for second, light, mag, acc in har_raw_epochs(rows):
                    yield (
                        recording, subject, activity, label, second, daytime,
                        light, mag, acc, None, None, None, None,
                    )


def har_cache_rows(path, daytime):
    manifest = json.loads((path / "har_pmd_480_manifest.json").read_text())
    for subject, activity, label in har_recordings():
        recording = f"{subject}_{activity}_{label}"
        member = f"data_publish/{subject}/phone/{subject}_{activity}_phone_{label}.csv"
        source = path / "epochs_cache" / f"{recording}.csv"
        with source.open(newline="") as stream:
            rows = list(csv.DictReader(stream))
        metadata = manifest[member]
        if metadata["status"] != "VERIFIED" or len(rows) != metadata["epochs_count"]:
            raise ValueError(f"{source}: does not match the extraction manifest")
        for row in rows:
            if (
                int(row["subject_id"]) != subject
                or row["activity"] != activity
                or row["environment"] != label
                or row["ground_truth"] != str(int(label == "outdoor"))
            ):
                raise ValueError(f"{source}: recording metadata mismatch")
            yield (
                recording, subject, activity, label, row["second"], daytime,
                row["light_lux"] if row["light_missing"] == "0" else None,
                row["mag_norm"], row["acc_norm"], None, None, None, None,
            )


def advio_sensor(archive, recording, sensor, *, optional=False):
    member = f"{recording}/iphone/{sensor}.csv"
    if optional and member not in archive.namelist():
        return []
    with archive.open(member) as stream:
        return [
            tuple(map(float, row))
            for row in csv.reader(io.TextIOWrapper(stream, encoding="utf-8-sig"))
            if row
        ]


def advio_acceleration(samples):
    # Raw vectors already have ~9.81 m/s² at rest in the v3 CSVs. Estimate
    # gravity causally with the published Android motion sensor example.
    gravity = samples[0][1:]
    for timestamp, *axes in samples:
        gravity = [0.8 * g + 0.2 * a for g, a in zip(gravity, axes)]
        yield int(timestamp), math.dist(axes, gravity)


def latest_in_seconds(samples):
    latest = {}
    for sample in samples:
        latest[int(sample[0])] = sample
    return latest


def advio_rows(path, daytime):
    for route, (scenario, label, checksum) in ADVIO_ROUTES.items():
        recording = f"advio-{route}"
        source = path / f"{recording}.zip"
        check_archive(source, checksum)
        with ZipFile(source) as archive:
            mag = defaultdict(list)
            acc = defaultdict(list)
            for timestamp, x, y, z in advio_sensor(archive, recording, "magnetometer"):
                mag[int(timestamp)].append(math.hypot(x, y, z))
            for second, magnitude in advio_acceleration(
                advio_sensor(archive, recording, "accelerometer")
            ):
                acc[second].append(magnitude)
            position = latest_in_seconds([
                sample
                for sample in advio_sensor(
                    archive, recording, "platform-locations", optional=True,
                )
                if sample[3] > 0
            ])
            barometer = latest_in_seconds(advio_sensor(archive, recording, "barometer"))

        pressure_history = {}
        last_position = None
        last_pressure = None
        for second in range(max(mag.keys() | acc.keys()) + 1):
            last_position = position.get(second, last_position)
            last_pressure = barometer.get(second, last_pressure)
            pressure = last_pressure[1] * 10 if last_pressure else None  # kPa to hPa
            pressure_history[second] = pressure
            if second not in mag or second not in acc:
                continue
            reference = pressure_history.get(second - 10)
            accuracy = speed = None
            if last_position and second + 1 - last_position[0] < 5:
                accuracy = last_position[3]
                if len(last_position) > 6 and last_position[6] >= 0:
                    speed = last_position[6]
            yield (
                recording, recording, scenario, label, second, daytime, None,
                fmean(mag[second]), fmean(acc[second]), accuracy, speed, pressure,
                pressure - reference if pressure is not None and reference is not None else None,
            )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dataset", choices=("har_pmd", "advio"))
    parser.add_argument("source", type=Path, help="HAR-PMD ZIP/cache root or directory of ADVIO ZIPs")
    parser.add_argument("output", type=Path)
    parser.add_argument("--daytime", default="1", choices=("0", "1"))
    args = parser.parse_args()

    rows = har_rows if args.dataset == "har_pmd" else advio_rows
    args.output.parent.mkdir(parents=True, exist_ok=True)
    stream = NamedTemporaryFile(
        mode="w", encoding="utf-8", newline="", dir=args.output.parent, delete=False,
    )
    temporary = Path(stream.name)
    try:
        with stream:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(HEADER)
            writer.writerows(rows(args.source, args.daytime))
        temporary.replace(args.output)
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
