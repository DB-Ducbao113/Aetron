"""Seven already-audited historical source adapters for System Benchmark v1.

Sources remain in their existing ignored data directory. The original audit
functions and manifests enforce archive membership and checksum integrity.
Ground truth is returned only under session['truth']; every event is label-free.
Normalized, untimed classification epochs use their original row order; no
physical transition timing is inferred from that order.
"""

from __future__ import annotations

from collections import defaultdict
import csv
import hashlib
import json
import math
from pathlib import Path
import sys
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[4]
VERIFICATION = ROOT / "tooling/verification"
IB = VERIFICATION / "integrated_benchmark"
sys.path.insert(0, str(VERIFICATION))
sys.path.insert(0, str(IB))
sys.path.insert(0, str(ROOT / "tooling/benchmark"))

import audit_system_datasets as existing_audit  # noqa: E402
import dataset as dryad  # noqa: E402
import multisport  # noqa: E402
from . import selected_datasets

DATASET_IDS = (
    "caramaschi", "tu-wien-walking", "tu-wien-cycling", "shl-running",
    "ciod", "har-pmd", "advio", "oxford-wpd", "hervanta",
    *selected_datasets.SPECS,
)
TITLES = {
    "caramaschi": "Caramaschi",
    "tu-wien-walking": "TU Wien Walking",
    "tu-wien-cycling": "TU Wien Cycling",
    "shl-running": "SHL",
    "ciod": "CIOD",
    "har-pmd": "HAR-PMD",
    "advio": "ADVIO", "oxford-wpd": "Oxford WPD", "hervanta": "Hervanta",
}
MODULES = {
    "caramaschi": "outdoor", "tu-wien-walking": "outdoor",
    "tu-wien-cycling": "outdoor", "shl-running": "environment",
    "ciod": "environment", "har-pmd": "environment", "advio": "environment",
    "oxford-wpd": "steps", "hervanta": "outdoor",
}
REFERENCE_ENV = {0: "outdoor", 1: "indoor", 2: "outdoor",
                 3: "indoor", 4: "outdoor", 5: "indoor"}
DESIGNATION = "EXPOSED_DEVELOPMENT"


def _registry() -> dict[str, dict]:
    document = json.loads((ROOT / "docs/research/SYSTEM_DATASET_PREPARATION.json").read_text())
    records = {row["dataset"]: row for row in document["historical_sources"]}
    for name in TITLES.values():
        if name not in records or records[name].get("independent_eligibility") == "approved":
            raise ValueError(f"Historical split provenance invalid for {name}")
        if records[name].get("local_audit", {}).get("split") != "historical_exposed_development":
            raise ValueError(f"Historical exposed/development status changed for {name}")
    return records


def _source_file(data_root: Path, dataset_id: str) -> Path:
    if dataset_id in selected_datasets.SPECS:
        return selected_datasets.source_file(data_root, dataset_id)
    mapped = existing_audit.ASSETS[TITLES[dataset_id]]
    return data_root / mapped


def inventory(data_root: Path) -> list[dict]:
    registry = _registry()
    entries = []
    for dataset_id in DATASET_IDS:
        if dataset_id in selected_datasets.SPECS:
            entries.append(selected_datasets.inventory(data_root, dataset_id))
            continue
        report = registry[TITLES[dataset_id]]["local_audit"]
        entries.append({
            "dataset_id": dataset_id,
            "name": TITLES[dataset_id],
            "units": report["valid_units"],
            "unit_type": report["unit"],
            "module": MODULES[dataset_id],
            "status": "READY_SCOPED_EXPOSED" if _source_file(data_root, dataset_id).exists() else "MISSING",
            "designation": DESIGNATION,
            "split": report["split"],
            "reference": report.get("reference"),
            "independent_eligible": False,
            "limitations": report.get("limitation"),
        })
    return entries


def validate(data_root: Path) -> list[dict]:
    """Re-run existing scientific checksum/schema admission against live files."""
    registry = _registry()
    results = []
    for dataset_id in DATASET_IDS:
        if dataset_id in selected_datasets.SPECS:
            results.append(selected_datasets.validate(data_root, dataset_id))
            continue
        name = TITLES[dataset_id]
        previous = registry[name]["local_audit"]
        base = {"dataset_id": dataset_id, "units": previous["valid_units"],
                "designation": DESIGNATION, "module": MODULES[dataset_id],
                "source_path": str(existing_audit.ASSETS[name])}
        try:
            if not _source_file(data_root, dataset_id).exists():
                raise FileNotFoundError(str(_source_file(data_root, dataset_id)))
            observed = existing_audit.AUDITORS[name](data_root)
            if observed.get("valid_units") != previous["valid_units"]:
                raise ValueError("Admitted unit count changed")
            if observed.get("split") != "historical_exposed_development":
                raise ValueError("Historical exposure split changed")
            for key in ("source_sha256", "source_md5", "normalized_source_sha256",
                        "local_file_sha256", "local_shard_sha256"):
                if key in previous and observed.get(key) != previous[key]:
                    raise ValueError(f"Source checksum or manifest mismatch: {key}")
            results.append({**base, "status": "READY_SCOPED_EXPOSED",
                            "reason": "Checksum, source schema, reference and unit roster verified",
                            "compatibility": (
                                "scoped_real_gps" if MODULES[dataset_id] == "outdoor"
                                else "observed_features_only_no_native_workout_stream"),
                            "source_hash": observed.get("source_sha256") or
                            observed.get("source_md5") or observed.get("normalized_source_sha256")})
        except Exception as exc:
            results.append({**base, "status": "FAILED",
                            "reason": f"{type(exc).__name__}: {exc}"})
    return results


def _number(value):
    if value is None or value == "":
        return None
    try:
        number = float(value)
    except (TypeError, ValueError):
        return None
    return number if math.isfinite(number) else None


def _haversine(a: tuple[float, float], b: tuple[float, float]) -> float:
    """Ground-truth trajectory distance only; never used as engine estimate."""
    lat1, lon1 = map(math.radians, a)
    lat2, lon2 = map(math.radians, b)
    d_lat, d_lon = lat2-lat1, lon2-lon1
    h = math.sin(d_lat/2)**2 + math.cos(lat1)*math.cos(lat2)*math.sin(d_lon/2)**2
    return 6378137.0 * 2 * math.asin(min(1.0, math.sqrt(h)))


def _event(row: list, *, timestamp_divisor: int = 1000) -> dict:
    """Adapt verified legacy event arrays without reimplementing algorithms."""
    timestamp = row[0]
    result = {"timestamp_ms": round(timestamp / timestamp_divisor)
              if timestamp is not None else None, "type": row[1]}
    if row[1] == "gps":
        result.update(latitude=row[2], longitude=row[3], horizontal_accuracy_m=row[4],
                      speed_mps=row[5] if len(row) > 5 else None,
                      heading_deg=row[6] if len(row) > 6 else None,
                      altitude_m=row[7] if len(row) > 7 else None)
        if len(row) > 8:
            result["speed_accuracy_mps"] = row[8]
        if len(row) > 9:
            result["heading_accuracy_deg"] = row[9]
    elif row[1] == "imu":
        result.update(acceleration_mps2=row[2] if len(row) > 2 else None,
                      linear_acceleration_mps2=row[3] if len(row) > 3 else None,
                      gyroscope_rad_s=row[4] if len(row) > 4 else None)
        if len(row) > 5:
            result["magnetometer"] = row[5]
        if len(row) > 6:
            result["pressure_hpa"] = row[6]
    elif row[1] == "steps":
        result.update(native_step_count=row[2],
                      sensor_capture_timestamp_ms=(
                          round(row[3] / timestamp_divisor) if len(row) > 3 and row[3] is not None else None))
    elif row[1] == "mag":
        result["magnetometer"] = row[2]
    elif row[1] == "pressure":
        result["pressure_hpa"] = row[2]
    return result


def _session(dataset_id: str, session_id: str, activity: str, *, group_id: str,
             device_id: str | None, recording_id: str | None, participant_id: str | None,
             channels: dict, events: list[dict], truth: dict,
             reference_tier: str | None = None, reference_provenance: str,
             sensor_provenance: str, platform: str | None = None) -> dict:
    return {
        "dataset_id": dataset_id, "session_id": session_id, "activity": activity,
        "group_id": group_id, "device_id": device_id,
        "recording_id": recording_id, "participant_id": participant_id,
        "reference_tier": reference_tier,
        "evaluation_domain": "system_benchmark", "designation": DESIGNATION,
        "platform": platform, "channels": channels, "events": events,
        "truth": truth, "reference_provenance": reference_provenance,
        "sensor_provenance": sensor_provenance,
    }


def _caramaschi(data_root: Path):
    base = data_root / "caramaschi_dryad_2024"
    with ZipFile(base / "Data.zip") as archive:
        metadata = dryad.rows(archive, "data/metadata_tracks.csv")
        if len(metadata) != 203:
            raise ValueError("Dryad track roster is incomplete")
        for meta in sorted(metadata, key=lambda r: (int(r["subject"]), int(r["testID"]))):
            path = f'data/subject_{meta["subject"]}/{meta["testName"]}/'
            streams = {name: dryad.rows(archive, path + name + ".csv") for name in dryad.STREAMS}
            events_meta = dryad.rows(archive, path + "events.csv")
            if len(events_meta) != 1:
                raise ValueError(f"Dryad recording event boundary invalid: {path}")
            ref_member = path + "reference_cont_distance.csv"
            ref_hash = (hashlib.sha256(archive.read(ref_member)).hexdigest()
                        if ref_member in archive.NameToInfo else None)
            info, sensor_events = dryad.audit_track(
                meta, streams, events_meta[0], ref_hash)
            if info["cohort"] == "excluded":
                continue
            observations = [_event(event) for event in sensor_events]
            counts = info["counts"]
            native_steps = counts.get("steps", 0) > 0
            yield _session(
                "caramaschi", info["track"], "walking",
                group_id=f'dryad-subject-{info["participant"]}-track-{info["track"]}',
                participant_id=str(info["participant"]), device_id=info["device"],
                recording_id=info["track"], platform=info["app"],
                channels={"gps": counts.get("gps", 0)>0,
                          "native_steps": native_steps, "native_distance": False,
                          "imu": counts.get("raw_accel", 0)>0,
                          "gps_accuracy": counts.get("gps_with_accuracy", 0)>0},
                events=observations,
                truth={"distance_m": info["reference_m"],
                       "steps": None, "environment_labels": [], "transitions": []},
                reference_provenance=(
                    "Dryad v6 author-measured trundle wheel reference metadata; "
                    + ("captured CSV SHA-256 " + info["wheel_sha256"]
                       if info["wheel_sha256"] else "per-epoch wheel CSV unavailable")),
                sensor_provenance="Dryad v6 actual recorded GNSS/IMU/platform step streams; "+
                                  info["cohort"]+" input support")


def _tu_walking(data_root: Path):
    roots = sorted((data_root / "tu_wien_scientific").glob("*/*"))
    for folder in roots:
        gps, ref = folder / "raw_gps.csv", folder / "truth.csv"
        if not gps.is_file() or not ref.is_file():
            continue
        with gps.open(newline="") as fp, ref.open(newline="") as rp:
            raw, truth = list(csv.DictReader(fp)), list(csv.DictReader(rp))
        measured = {int(r["time_ms"]): (_number(r["latitude"]), _number(r["longitude"]))
                    for r in truth if r["quality"] == "GNSSPhaseMeasuredRTK"}
        observed_times = {int(r["time_ms"]) for r in raw}
        matched = sorted(t for t in measured if t in observed_times and None not in measured[t])
        if len(matched) < 61:
            continue
        lower, upper = matched[0], matched[-1]
        events = []
        for index, row in enumerate(raw):
            t = int(row["time_ms"])
            if lower <= t <= upper:
                events.append({
                    "type": "gps", "timestamp_ms": t-lower,
                    "latitude": _number(row["latitude"]),
                    "longitude": _number(row["longitude"]),
                    "horizontal_accuracy_m": _number(row["accuracy"]),
                    "speed_mps": _number(row.get("speed")),
                    "heading_deg": _number(row.get("heading")),
                    "altitude_m": _number(row.get("altitude")),
                    "sample_index": index,
                })
        geometry = [measured[t] for t in matched]
        distance_m = sum(_haversine(a, b) for a, b in zip(geometry, geometry[1:]))
        rel = str(folder.relative_to(data_root / "tu_wien_scientific"))
        yield _session(
            "tu-wien-walking", f"tu-walk/{rel}", "walking",
            group_id=f"tu-walk/{folder.name}", device_id=folder.parent.name,
            recording_id=folder.name, participant_id=None,
            channels={"gps": True, "gps_accuracy": True,
                      "native_steps": False, "native_distance": False,
                      "imu": False},
            events=events, truth={"distance_m": distance_m, "steps": None,
                                  "environment_labels": [], "transitions": []},
            reference_tier="phase",
            reference_provenance="TU Wien independent phase-measured RTK paired by original time_ms; "+
                                 hashlib.sha256(ref.read_bytes()).hexdigest(),
            sensor_provenance="TU Wien observed phone GNSS fixes; original time_ms; no platform steps")


def _tu_cycling(data_root: Path):
    archive = data_root / "tu_wien_scenarios_20261117/bike_fix_reference_source.zip"
    catalog = ROOT / "docs/research/integrated_cycling_archive_members_20261203.json"
    manifest, replay_rows, _ = multisport.cycling(archive, catalog)
    tracks = {row["track"]: row for row in manifest["tracks"] if row["cohort"] == "scored"}
    if len(replay_rows) != 14 or len(tracks) != 14:
        raise ValueError("TU Wien Cycling scored tier membership changed")
    for raw in replay_rows:
        track = tracks[raw["id"]]
        observations = [_event(e) for e in raw["events"]]
        yield _session(
            "tu-wien-cycling", f'tu-cycling/{raw["id"]}', "cycling",
            group_id=f'tu-cycling/{track["route"]}',
            device_id=track["device"], recording_id=f'{track["route"]}/{track["device"]}',
            participant_id=None, reference_tier=track["tier"],
            channels={"gps": True, "gps_accuracy": True, "native_steps": False,
                      "native_distance": False,
                      "imu": bool(track["input_channels"].get("imu"))},
            events=observations, truth={
                "distance_m": track["reference_m"], "steps": None,
                "environment_labels": [], "transitions": []},
            reference_provenance="TU Wien route RTK "+track["tier"]+
                                 " verified original ZIP member CRC and phase source",
            sensor_provenance="TU Wien phone FLP/IMU real recorded data; no native pedometer")


def _normalized_epoch(data_root: Path, dataset_id: str):
    path = _source_file(data_root, dataset_id)
    groups = defaultdict(list)
    labels = defaultdict(list)
    scenarios = {}
    with path.open(newline="", encoding="utf-8-sig") as file:
        for row in csv.DictReader(file):
            ident = row["recording"]
            second = int(row["second"])
            sensor = {
                "type": "environment",
                "timestamp_ms": second * 1000,
                "sample_index": len(groups[ident]),
                "ambient_lux": _number(row["light"]),
                # 'mag' is observed magnetic magnitude; the Aetron rule
                # requires variance and must NOT treat it as variance.
                "magnetic_magnitude": _number(row["mag"]),
                "acceleration_magnitude": _number(row["acc"]),
                "gps_horizontal_accuracy_m": _number(row.get("gps_accuracy")),
                "speed_mps": _number(row.get("gps_speed")),
                "pressure_hpa": _number(row.get("pressure")),
                "pressure_delta_10s_hpa": _number(row.get("pressure_delta_10s")),
                "is_night_time": row.get("daytime") == "0",
                "time_basis": "source_normalized_epoch_second",
            }
            groups[ident].append(sensor)
            labels[ident].append({"timestamp_ms": second * 1000, "label": row["label"]})
            scenarios[ident] = row.get("scenario", "")
    for ident, events in sorted(groups.items()):
        activity = "running" if "running" in scenarios[ident].lower() or "running" in ident.lower() else "walking"
        yield _session(
            dataset_id, f"{dataset_id}/{ident}", activity,
            group_id=f"{dataset_id}/{ident}", device_id=None, recording_id=ident,
            participant_id=None,
            channels={"gps": any(e["gps_horizontal_accuracy_m"] is not None for e in events),
                      "gps_accuracy": any(e["gps_horizontal_accuracy_m"] is not None for e in events),
                      "native_steps": False, "native_distance": False,
                      "ambient_lux": any(e["ambient_lux"] is not None for e in events),
                      "magnetic_magnitude": any(e["magnetic_magnitude"] is not None for e in events),
                      "magnetic_variance": False},
            events=events, truth={"distance_m": None, "steps": None,
                                  "environment_labels": labels[ident], "transitions": []},
            reference_provenance="Existing labeled normalized environment epoch CSV; independent of engine",
            sensor_provenance="Previously normalized observed epoch features; no native workout or doorway timestamps")


def _ciod(data_root: Path):
    path = _source_file(data_root, "ciod")
    # The publisher records sequential rows and boundaries but no per-row
    # timestamp. Physical timestamps cannot be inferred from row numbering.
    recording = 0
    events, labels = [], []
    def emit():
        return _session(
            "ciod", f"ciod/{recording:03d}", "walking",
            group_id=f"ciod/{recording:03d}", device_id=None,
            recording_id=f"{recording:03d}", participant_id=None,
            channels={"gps": False, "gps_accuracy": False, "native_steps": False,
                      "native_distance": False,
                      "ambient_lux": True, "magnetic_magnitude": True,
                      "magnetic_variance": False, "telephony_lte": True,
                      "proximity": True},
            events=events, truth={"distance_m": None, "steps": None,
                                  "environment_labels": labels, "transitions": []},
            reference_provenance="Publisher's Indoor/Outdoor IO label per recorded row (no physical timestamp)",
            sensor_provenance="CIOD original feature rows and recording boundaries; ordinal-only clock")
    with path.open(newline="", encoding="utf-8-sig") as stream:
        for row in csv.DictReader(stream):
            if row["New_Recording"] == "1" and events:
                yield emit()
                events, labels = [], []
                recording += 1
            index = len(events)
            events.append({
                "type": "environment", "timestamp_ms": None,
                "sample_index": index, "time_basis": "untimed_observation_order",
                "ambient_lux": _number(row["Light"]),
                "magnetic_magnitude": _number(row["Mag"]),
                "acceleration_magnitude": _number(row["Acc"]),
                "lte_rsrp_dbm": _number(row["RSRP"]),
                "lte_rsrq_db": _number(row["RSRQ"]),
                "proximity_cm": _number(row["Proximity"]),
                "is_night_time": row["Daytime"] == "0",
            })
            labels.append({"sample_index": index,
                           "label": "indoor" if row["IO"] == "1.0" else "outdoor"})
    if events:
        yield emit()


def _shl(data_root: Path):
    root = data_root / "shl_2018"
    jobs = json.loads((root / "replay-manifest.json").read_text())["jobs"]
    for job in jobs:
        with (root / "shards" / (job["id"] + ".jsonl")).open() as shard:
            for row in map(json.loads, shard):
                start = row["base_utc_ms"]
                events = [_event(e) for e in row["events"]]
                # Producer has 100 Hz IMU and ~1 Hz GNSS. Keep observed raw
                # events, but score only independently scene-labeled moments.
                labels = []
                observed_seconds = set()
                for sample in events:
                    at = sample.get("timestamp_ms")
                    if at is None or at // 1000 in observed_seconds:
                        continue
                    observed_seconds.add(at // 1000)
                    absolute_ms = start + at
                    matches = [code for lo, hi, code in job["labels"]
                               if lo <= absolute_ms < hi and code in REFERENCE_ENV]
                    if len(matches) == 1:
                        labels.append({"timestamp_ms": at,
                                       "label": REFERENCE_ENV[matches[0]]})
                # The source captures transport/activity code 6 Running; it
                # is NOT an indoor/outdoor reference. Do not infer a scene.
                yield _session(
                    "shl-running", row["id"], "running", group_id=job["group"],
                    device_id=job["placement"], recording_id=job["id"],
                    participant_id=job["group"].split("-")[0],
                    channels={"gps": any(e["type"]=="gps" for e in events),
                              "gps_accuracy": any(e["type"]=="gps" and e.get("horizontal_accuracy_m") is not None for e in events),
                              "native_steps": False, "native_distance": False,
                              "imu": any(e["type"]=="imu" for e in events),
                              "magnetic_magnitude": True, "magnetic_variance": False,
                              "ambient_lux": False},
                    events=events, truth={"distance_m": None, "steps": None,
                                          "environment_labels": labels, "transitions": []},
                    reference_provenance="SHL original labeled scene intervals: only source codes 0..5 map to indoor/outdoor",
                    sensor_provenance="SHL pinned raw motion/phone GNSS shard; no independently measured running distance")


def _oxford(data_root: Path):
    for path in sorted(_source_file(data_root, "oxford-wpd").glob("*.csv")):
        observations, reference, hardware = [], [], []
        origin = None
        previous = None
        with path.open(newline="") as stream:
            for fields in csv.reader(stream):
                ns = int(fields[0])
                if origin is None: origin = ns
                if fields[5]: reference.append(int(fields[5]))
                if fields[6]:
                    count = int(fields[6])
                    hardware.append(count)
                    if previous != count:
                        observations.append({"type": "steps", "timestamp_ms": (ns-origin)//1_000_000,
                            "native_step_count": count-hardware[0],
                            "sensor_capture_timestamp_ms": (ns-origin)//1_000_000})
                    previous = count
        available = bool(hardware and max(hardware) > min(hardware))
        yield _session("oxford-wpd", "oxford/"+path.stem, "walking",
            group_id="oxford/"+path.stem, device_id=None, recording_id=path.stem,
            participant_id=path.stem.split("_")[0], platform="android",
            channels={"gps": False, "native_steps": available, "native_distance": False},
            events=observations if available else [],
            truth={"steps": reference[-1]-reference[0], "distance_m": None,
                   "environment_labels": [], "transitions": []},
            reference_provenance="Author ground-truth device cumulative counter, not manual footfalls; whole-trace endpoints",
            sensor_provenance="Oxford pinned original column 7 hardware counter; missing/constant counters unsupported")


def _hervanta(data_root: Path):
    with ZipFile(_source_file(data_root, "hervanta")) as archive:
        for name in sorted(archive.namelist()):
            if "/S1_static/raw/log_" not in name or not name.endswith(".txt"): continue
            phone = next((p for p in ("GooglePixel7", "OnePlusNord2", "SamsungA52")
                          if "log_"+p+"_" in name), None)
            if phone is None: continue
            events, origin = [], None
            with archive.open(name) as stream:
                for line in stream:
                    if not line.startswith(b"Fix,FLP,"): continue
                    fields = line.decode().strip().split(",")
                    at = int(fields[8])
                    if origin is None: origin = at
                    if not origin <= at <= origin+60000: continue
                    events.append({"type": "gps", "timestamp_ms": at-origin,
                        "latitude": float(fields[2]), "longitude": float(fields[3]),
                        "horizontal_accuracy_m": float(fields[6]),
                        "speed_mps": _number(fields[5]), "altitude_m": _number(fields[4]),
                        "heading_deg": _number(fields[7])})
            yield _session("hervanta", "hervanta/S1/"+phone, "walking",
                group_id="hervanta/S1", participant_id=None, device_id=phone,
                recording_id="S1/"+phone, platform="android",
                channels={"gps": True, "native_steps": False, "native_distance": False},
                events=events, truth={"distance_m": 0, "steps": None,
                    "environment_labels": [], "transitions": []},
                reference_provenance="Author S1 static scenario, zero true displacement; MAPE undefined",
                sensor_provenance="Original checksum-audited FLP fixes, first 60 seconds of three intact phone members")


LOADERS = {
    "oxford-wpd": _oxford, "hervanta": _hervanta,
    "caramaschi": _caramaschi, "tu-wien-walking": _tu_walking,
    "tu-wien-cycling": _tu_cycling, "shl-running": _shl,
    "ciod": _ciod, "har-pmd": lambda data_root: _normalized_epoch(data_root, "har-pmd"),
    "advio": lambda data_root: _normalized_epoch(data_root, "advio"),
}


def iter_sessions(data_root: Path, dataset_id: str):
    if dataset_id in selected_datasets.SPECS:
        yield from selected_datasets.iter_sessions(Path(data_root), dataset_id)
        return
    if dataset_id not in LOADERS:
        raise ValueError(f"Unknown historical dataset {dataset_id}")
    yield from LOADERS[dataset_id](Path(data_root))
