"""WP-05 isolated distance arithmetic. Vincenty (1975), §4–5 and Table II.

https://www.ngs.noaa.gov/PUBS_LIB/inverse.pdf
"""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import fmean

WGS84 = 6378137.0, 298.257223563


def inverse(lat_a, lat_b, longitude, ellipsoid):
    """Distance only. Inputs are two latitudes and signed lon difference in degrees."""
    major, reciprocal_flattening = ellipsoid
    flat = 1 / reciprocal_flattening
    minor = major * (1 - flat)
    lon = math.radians(math.remainder(longitude, 360))
    if lat_a == lat_b and (lon == 0 or abs(lat_a) == 90):
        return 0.0
    # Eq. (13), reduced latitudes from the notation in §2.
    u_a, u_b = (math.atan((1 - flat) * math.tan(math.radians(p)))
                for p in (lat_a, lat_b))
    su_a, cu_a, su_b, cu_b = math.sin(u_a), math.cos(u_a), math.sin(u_b), math.cos(u_b)
    auxiliary_lon = lon
    visited = set()
    while abs(auxiliary_lon) <= math.pi and auxiliary_lon not in visited:
        visited.add(auxiliary_lon)
        sl, cl = math.sin(auxiliary_lon), math.cos(auxiliary_lon)
        ss = math.hypot(cu_b * sl, cu_a * su_b - su_a * cu_b * cl)  # Eq. (14).
        cs = su_a * su_b + cu_a * cu_b * cl                       # Eq. (15).
        sigma = math.atan2(ss, cs)
        sin_az = cu_a * cu_b * sl / ss
        cos_az_sq = 1 - sin_az * sin_az
        middle = cs - 2 * su_a * su_b / cos_az_sq if cos_az_sq > 0 else 0
        c = flat / 16 * cos_az_sq * (4 + flat * (4 - 3 * cos_az_sq))
        next_lon = lon + (1 - c) * flat * sin_az * (
            sigma + c * ss * (middle + c * cs * (2 * middle**2 - 1))
        )
        if abs(next_lon - auxiliary_lon) <= 1e-12:  # Author's §5 test criterion.
            u2 = cos_az_sq * ((major / minor)**2 - 1)
            a = 1 + u2 / 16384 * (4096 + u2 * (-768 + u2 * (320 - 175 * u2)))
            b = u2 / 1024 * (256 + u2 * (-128 + u2 * (74 - 47 * u2)))
            correction = b * ss * (
                middle + b / 4 * (
                    cs * (2 * middle**2 - 1)
                    - b / 6 * middle * (4 * ss**2 - 3) * (4 * middle**2 - 3)
                )
            )
            return minor * a * (sigma - correction)
        auxiliary_lon = next_lon
    return None  # §4 does not supply a near-antipodal fallback.


def dms(degrees, minutes, seconds):
    return math.copysign(abs(degrees) + minutes / 60 + seconds / 3600, degrees)


def paper_table_ii():
    bessel = 6377397.155, 299.1528128
    international = 6378388.0, 297.0
    rows = [
        (bessel, (55, 45, 0), (-33, 26, 0), (108, 13, 0), 14110526.170, -0.4),
        (international, (37, 19, 54.95367), (26, 7, 42.83946), (41, 28, 35.50729), 4085966.703, -0.4),
        (international, (35, 16, 11.24862), (67, 22, 14.77638), (137, 47, 28.31435), 8084823.839, -0.7),
        (international, (1, 0, 0), (-0.0, 59, 53.83076), (179, 17, 48.02997), 19960000.000, -0.2),
        (international, (1, 0, 0), (1, 1, 15.18952), (179, 46, 17.84244), 19780006.558, 0.8),
    ]
    outcomes = []
    for ellipsoid, a, b, lon, rainsford, author_mm in rows:
        distance = inverse(dms(*a), dms(*b), dms(*lon), ellipsoid)
        residual_mm = (distance - rainsford) * 1000
        # Table II prints the inverse distance difference to 0.1 mm.
        assert round(residual_mm, 1) == author_mm, (residual_mm, author_mm)
        outcomes.append({"actual_mm": residual_mm, "table_mm": author_mm})
    assert inverse(48, 48, 360, WGS84) == 0
    assert inverse(0, 0, 180, WGS84) is None
    return outcomes


def sphere(lat_a, lat_b, longitude):
    a, b, lon = map(math.radians, (lat_a, lat_b, longitude))
    hav = math.sin((b - a) / 2)**2 + math.cos(a) * math.cos(b) * math.sin(lon / 2)**2
    return 2 * WGS84[0] * math.asin(math.sqrt(min(1, hav)))


def positions(file, *, reference=False):
    with file.open(newline="") as source:
        for i, row in enumerate(csv.reader(source)):
            if i == 0 or (reference and row[3] != "GNSSPhaseMeasuredRTK"):
                continue
            yield int(row[0]), float(row[1]), float(row[2])


def stage(root):
    from geographiclib.geodesic import Geodesic

    files = sorted(root.rglob("raw_gps.csv"))
    if not files:
        raise ValueError(f"No replay files in {root}")
    edges = []
    track_errors = []
    offered = 0
    for file in files:
        gps = list(positions(file))
        truth = {t: (lat, lon) for t, lat, lon in positions(file.with_name("truth.csv"), reference=True)}
        track = []
        for (t_a, a, x), (t_b, b, y) in zip(gps, gps[1:]):
            if t_b <= t_a:
                continue
            offered += 1
            if t_a not in truth or t_b not in truth:
                continue
            a_ref, x_ref = truth[t_a]
            b_ref, y_ref = truth[t_b]
            reference = Geodesic.WGS84.Inverse(a_ref, x_ref, b_ref, y_ref)["s12"]
            ellipsoid = inverse(a, b, y - x, WGS84)
            assert ellipsoid is not None
            spherical = sphere(a, b, y - x)
            track.append((ellipsoid - reference, spherical - reference, ellipsoid - spherical, t_b - t_a))
        if track:
            edges.extend(track)
            track_errors.append(tuple(math.fsum(x) for x in zip(*track)))
    return {
        "tracks_offered": len(files), "tracks_with_support": len(track_errors),
        "edges_offered": offered, "matched_edges": len(edges),
        "matched_gaps_gt_5s": sum(dt > 5000 for *_, dt in edges),
        "mean_absolute_vincenty_minus_sphere_m": fmean(abs(delta) for _, _, delta, _ in edges),
        "max_absolute_vincenty_minus_sphere_m": max(abs(delta) for _, _, delta, _ in edges),
        "distance_arms": {
            arm: {
                "edge_mae_m": fmean(abs(row[i]) for row in edges),
                "edge_bias_m": fmean(row[i] for row in edges),
                "track_total_mae_on_common_support_m": fmean(abs(row[i]) for row in track_errors),
            }
            for i, arm in enumerate(("vincenty_wgs84", "aetron_radius_sphere"))
        },
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--walking", type=Path)
    parser.add_argument("--cycling", type=Path)
    args = parser.parse_args()
    result = {"table_ii": paper_table_ii()}
    for activity in ("walking", "cycling"):
        if root := getattr(args, activity):
            result[activity] = stage(root)
    print(json.dumps(result, indent=2, allow_nan=False))
