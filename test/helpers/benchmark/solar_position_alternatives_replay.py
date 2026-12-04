"""Stage-only geometric solar elevation checks for WP-13.07.

The NOAA author's spreadsheet and compact factsheet are separate algorithms.
See https://gml.noaa.gov/grad/solcalc/calcdetails.html and
https://gml.noaa.gov/grad/solcalc/solareqns.PDF.
The USNO civil boundary uses the solar center at 6 degrees below the horizon:
https://aa.usno.navy.mil/faq/RST_defs.
"""

import argparse
from calendar import isleap
from collections import Counter
from csv import DictReader
from datetime import datetime, timedelta, timezone
import hashlib
import json
from math import acos, asin, cos, degrees, isfinite, pi, radians, sin, tan
from pathlib import Path
from statistics import fmean
from xml.etree import ElementTree
from zipfile import ZipFile


UTC = timezone.utc
TABLE = "{urn:oasis:names:tc:opendocument:xmlns:table:1.0}"
OFFICE = "{urn:oasis:names:tc:opendocument:xmlns:office:1.0}"
TWILIGHT_DEG = -6


def _geometry(latitude, longitude, time, declination, equation_of_time):
    minutes = 60 * time.hour + time.minute + time.second / 60
    minutes += time.microsecond / 60_000_000
    solar_minutes = (minutes + equation_of_time + 4 * longitude) % 1440
    hour_angle = radians(solar_minutes / 4 - 180)
    latitude = radians(latitude)
    cos_zenith = (sin(latitude) * sin(declination)
                  + cos(latitude) * cos(declination) * cos(hour_angle))
    return 90 - degrees(acos(max(-1, min(1, cos_zenith))))


def noaa_workbook_elevation(latitude, longitude, time):
    """NOAA day workbook F2–V2, AB2–AE2, in UTC and before refraction."""
    julian_day = 2440587.5 + time.timestamp() / 86400
    century = (julian_day - 2451545) / 36525
    mean_longitude = (280.46646 + century * (36000.76983 + century * 0.0003032)) % 360
    mean_anomaly = radians(357.52911 + century * (35999.05029 - 0.0001537 * century))
    eccentricity = 0.016708634 - century * (0.000042037 + 0.0000001267 * century)
    equation_of_center = (
        sin(mean_anomaly) * (1.914602 - century * (0.004817 + 0.000014 * century))
        + sin(2 * mean_anomaly) * (0.019993 - 0.000101 * century)
        + sin(3 * mean_anomaly) * 0.000289
    )
    omega = radians(125.04 - 1934.136 * century)
    apparent_longitude = radians(
        mean_longitude + equation_of_center - 0.00569 - 0.00478 * sin(omega)
    )
    obliquity_seconds = 21.448 - century * (46.815 + century * (0.00059 - century * 0.001813))
    mean_obliquity = 23 + (26 + obliquity_seconds / 60) / 60
    obliquity = radians(mean_obliquity + 0.00256 * cos(omega))
    declination = asin(sin(obliquity) * sin(apparent_longitude))
    mean_longitude = radians(mean_longitude)
    y = tan(obliquity / 2) ** 2
    equation_of_time = 4 * degrees(
        y * sin(2 * mean_longitude) - 2 * eccentricity * sin(mean_anomaly)
        + 4 * eccentricity * y * sin(mean_anomaly) * cos(2 * mean_longitude)
        - 0.5 * y ** 2 * sin(4 * mean_longitude)
        - 1.25 * eccentricity ** 2 * sin(2 * mean_anomaly)
    )
    return _geometry(latitude, longitude, time, declination, equation_of_time)


def noaa_compact_elevation(latitude, longitude, time):
    """NOAA General Solar Position Calculations p. 1, in UTC."""
    year_length = 366 if isleap(time.year) else 365
    day = time.timetuple().tm_yday
    gamma = 2 * pi / year_length * (day - 1 + (time.hour - 12) / 24)
    equation_of_time = 229.18 * (
        0.000075 + 0.001868 * cos(gamma) - 0.032077 * sin(gamma)
        - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma)
    )
    declination = (
        0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma)
        - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
        - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma)
    )
    return _geometry(latitude, longitude, time, declination, equation_of_time)


def aetron_baseline_elevation(latitude, longitude, time):
    """Numerical comparator for IodSensorAcquisitionService.calculateSolarElevationDeg."""
    gamma = 2 * pi * (time.timetuple().tm_yday - 81) / 365
    declination = asin(sin(radians(23.44)) * sin(gamma))
    equation_of_time = 9.87 * sin(2 * gamma) - 7.53 * cos(gamma) - 1.5 * sin(gamma)
    return _geometry(latitude, longitude, time.replace(microsecond=0), declination,
                     equation_of_time)


METHODS = {
    "workbook": noaa_workbook_elevation,
    "compact": noaa_compact_elevation,
    "aetron": aetron_baseline_elevation,
}


def _workbook_rows(path):
    with ZipFile(path) as archive:
        document = ElementTree.fromstring(archive.read("content.xml"))
    table = next(t for t in document.iter(TABLE + "table")
                 if t.get(TABLE + "name") == "Calculations")
    rows = []
    for row in table.findall(TABLE + "table-row"):
        cells = []
        for cell in row.findall(TABLE + "table-cell"):
            repeats = int(cell.get(TABLE + "number-columns-repeated", 1))
            cells.extend([cell] * min(repeats, 31 - len(cells)))
            if len(cells) == 31:
                break
        rows.append(cells)
    return rows


def author_cases(path):
    rows = _workbook_rows(path)
    latitude = float(rows[2][1].get(OFFICE + "value"))
    longitude = float(rows[3][1].get(OFFICE + "value"))
    utc_offset = float(rows[4][1].get(OFFICE + "value"))
    day = datetime.fromisoformat(rows[6][1].get(OFFICE + "date-value")).replace(tzinfo=UTC)
    for row in rows[1:]:
        if len(row) < 31 or row[30].get(TABLE + "formula") is None:
            continue
        local_fraction = row[4].get(OFFICE + "value")
        if local_fraction is None:
            # The ODS time field is an ISO-8601 duration.
            import re

            hours, minutes, seconds = re.fullmatch(
                r"PT(?:(\d+)H)?(?:(\d+)M)?(?:([\d.]+)S)?",
                row[4].get(OFFICE + "time-value"),
            ).groups()
            local_seconds = 3600 * int(hours or 0) + 60 * int(minutes or 0) + float(seconds or 0)
        else:
            local_seconds = 86400 * float(local_fraction)
        instant = day + timedelta(seconds=local_seconds - utc_offset * 3600)
        yield latitude, longitude, instant, float(row[30].get(OFFICE + "value"))


def usno_cases(directory):
    for path in sorted(directory.glob("*.json")):
        result = json.loads(path.read_text())
        coordinates = result["geometry"]["coordinates"]
        meta = result["properties"]
        time = datetime.fromisoformat(
            f"{meta['year']:04d}-{meta['month']:02d}-{meta['day']:02d}T{meta['time']}+00:00"
        )
        solar = next(row for row in meta["data"] if row["object"] == "Sun")
        yield coordinates[1], coordinates[0], time, solar["almanac_data"]["hc"]


def score_cases(cases):
    cases = list(cases)
    result = {"n": len(cases)}
    for name, method in METHODS.items():
        pairs = [(method(lat, lon, time), target) for lat, lon, time, target in cases]
        errors = [abs(observed - target) for observed, target in pairs]
        differing = sum((observed <= TWILIGHT_DEG) != (target <= TWILIGHT_DEG)
                        for observed, target in pairs)
        result[name] = {"mean_absolute_deg": fmean(errors), "max_absolute_deg": max(errors),
                        "civil_label_disagreements": differing}
    return result


def score_phone_streams(path):
    files = list(sorted(path.glob("*/dataset_*/raw_gps.csv")))
    counts = Counter()
    differences = {name: [] for name in ("compact", "aetron")}
    heights = []
    for file in files:
        with file.open(newline="") as stream:
            for row in DictReader(stream):
                lat = float(row["latitude"])
                lon = float(row["longitude"])
                if not (isfinite(lat) and isfinite(lon) and abs(lat) <= 90 and abs(lon) <= 180):
                    counts["invalid_fixes"] += 1
                    continue
                time = datetime.fromtimestamp(int(row["time_ms"]) / 1000, tz=UTC)
                target = noaa_workbook_elevation(lat, lon, time)
                heights.append(target)
                counts["fixes"] += 1
                if target <= TWILIGHT_DEG:
                    counts["civil_night"] += 1
                for name in differences:
                    value = METHODS[name](lat, lon, time)
                    differences[name].append(abs(value - target))
                    if (target <= TWILIGHT_DEG) != (value <= TWILIGHT_DEG):
                        counts[name + "_disagreements"] += 1
    return {
        "files": len(files), "fixes": counts["fixes"], "invalid_fixes": counts["invalid_fixes"],
        "reference": "NOAA workbook candidate, sensitivity only",
        "civil_night": counts["civil_night"],
        "workbook_elevation_min_max_deg": [min(heights), max(heights)],
        "differences": {
            name: {"mean_absolute_deg": fmean(errors), "max_absolute_deg": max(errors),
                   "civil_label_disagreements": counts[name + "_disagreements"]}
            for name, errors in differences.items()
        },
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workbook", required=True, type=Path)
    parser.add_argument("--usno-cases", type=Path)
    parser.add_argument("--tu-wien", type=Path)
    parser.add_argument("--dart-cases", type=Path)
    args = parser.parse_args()
    if args.dart_cases:
        if not args.usno_cases:
            parser.error("--dart-cases requires --usno-cases")
        cases = {
            name: [[lat, lon, utc.isoformat(), elevation]
                   for lat, lon, utc, elevation in rows]
            for name, rows in {
                "author": author_cases(args.workbook),
                "boundary": usno_cases(args.usno_cases),
            }.items()
        }
        args.dart_cases.write_text(json.dumps(cases))
    payload = {
        "author_workbook_sha256": hashlib.sha256(args.workbook.read_bytes()).hexdigest(),
        "author_workbook_numeric_fidelity": score_cases(author_cases(args.workbook)),
    }
    if args.usno_cases:
        payload["independent_ephemeris_point_comparison"] = score_cases(usno_cases(args.usno_cases))
    if args.tu_wien:
        payload["exposed_aetron_phone_sensitivity"] = score_phone_streams(args.tu_wien)
    print(json.dumps(payload, indent=2))


if __name__ == "__main__":
    main()
