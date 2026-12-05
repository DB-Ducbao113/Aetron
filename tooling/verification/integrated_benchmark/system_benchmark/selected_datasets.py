"""The two final additions plus the existing ULISS archive. No new screening.

Missing references stay missing. FitRec's bounded raw prefix is NOT the complete
corpus. Its undocumented speed unit is never converted into a GNSS observation.
"""
from pathlib import Path
import csv
import hashlib
import json

ROOT = Path(__file__).resolve().parents[4]
MANIFEST = ROOT / "docs/research/FINAL_DATASET_SELECTION.json"
SPECS = {
    "fitrec-raw-prefix": ("FITREC", "coverage"),
    "nantes-mixed": ("TAMPERE_NANTES_2024", "coverage"),
    "uliss-existing": ("ULISS_EXISTING", "coverage"),
}


def entry(dataset_id):
    return json.loads(MANIFEST.read_text())["selected_additions"][SPECS[dataset_id][0]]


def source_file(data_root, dataset_id):
    return data_root / entry(dataset_id)["assets"][0]["path"]


def inventory(data_root, dataset_id):
    item = entry(dataset_id)
    return {"dataset_id": dataset_id, "name": SPECS[dataset_id][0],
            "units": item["units"], "unit_type": item["unit"],
            "module": SPECS[dataset_id][1],
            "status": "READY_SCOPED_EXPOSED" if all(
                (data_root / a["path"]).is_file() for a in item["assets"]) else "MISSING",
            "designation": "EXPOSED_DEVELOPMENT", "independent_eligible": False,
            "limitations": item["limitations"]}


def validate(data_root, dataset_id):
    item = inventory(data_root, dataset_id)
    try:
        for asset in entry(dataset_id)["assets"]:
            path = data_root / asset["path"]
            if hashlib.sha256(path.read_bytes()).hexdigest() != asset["sha256"]:
                raise ValueError("Selected asset SHA-256 mismatch: " + asset["path"])
        item.update(status="READY_SCOPED_EXPOSED", reason="Selected source bytes match frozen manifest")
    except (OSError, ValueError) as error:
        item.update(status="FAILED", reason=str(error))
    return item


def iter_sessions(data_root, dataset_id):
    from .datasets import _session, _number
    base = entry(dataset_id)
    if dataset_id == "fitrec-raw-prefix":
        with source_file(data_root, dataset_id).open() as stream:
            for index, line in enumerate(stream):
                row = json.loads(line)
                times, lat, lon = row.get("timestamp", []), row.get("latitude", []), row.get("longitude", [])
                if not times or not (len(times) == len(lat) == len(lon)):
                    continue
                events = [{"type": "gps", "timestamp_ms": round((t-times[0])*1000),
                    "latitude": _number(a), "longitude": _number(b),
                    "horizontal_accuracy_m": None, "speed_mps": None}
                    for t, a, b in zip(times, lat, lon)]
                yield _session(dataset_id, f"fitrec-prefix/{index}", "running",
                    group_id="fitrec-user/"+hashlib.sha256(str(row.get("userId")).encode()).hexdigest()[:16],
                    participant_id=None, device_id=None, recording_id=str(index),
                    channels={"gps": True, "gps_accuracy": False, "native_steps": False,
                              "native_distance": False}, events=events,
                    truth={"distance_m": None, "steps": None, "environment_labels": [], "transitions": []},
                    reference_provenance="No independent distance, scene labels or native reference in raw FitRec",
                    sensor_provenance=base["limitations"])
    elif dataset_id == "nantes-mixed":
        events = []
        count_origin = None
        with source_file(data_root, dataset_id).open() as stream:
            for line in stream:
                fields = line.strip().split(",")
                if not fields or fields[0].startswith("#"): continue
                kind = fields[0]
                if kind == "Fix" and fields[1] == "GPS":
                    events.append({"type": "gps", "timestamp_ms": int(fields[8]),
                        "latitude": _number(fields[2]), "longitude": _number(fields[3]),
                        "altitude_m": _number(fields[4]), "speed_mps": _number(fields[5]),
                        "horizontal_accuracy_m": _number(fields[6]), "heading_deg": _number(fields[7])})
                elif kind == "STEP_C":
                    count = int(float(fields[3]))
                    if count_origin is None: count_origin = count
                    events.append({"type": "steps", "timestamp_ms": int(fields[1]),
                        "native_step_count": count-count_origin,
                        "sensor_capture_timestamp_ms": int(fields[1])})
                elif kind == "PSR":
                    events.append({"type": "pressure", "timestamp_ms": int(fields[1]),
                                   "pressure_hpa": _number(fields[3])})
        events.sort(key=lambda e: e["timestamp_ms"])
        origin = events[0]["timestamp_ms"]
        for event in events:
            event["timestamp_ms"] -= origin
            if "sensor_capture_timestamp_ms" in event: event["sensor_capture_timestamp_ms"] -= origin
        yield _session(dataset_id, "nantes/S2/A1/GP7", "walking",
            group_id="nantes/S2/A1", participant_id=None, device_id="GooglePixel7",
            recording_id="S2/A1/GP7", platform="android",
            channels={"gps": True, "native_steps": True, "native_distance": False},
            events=events, truth={"distance_m": None, "steps": None,
                "environment_labels": [], "transitions": []},
            reference_provenance="Author mixed scenario, no independently timed crossings or measured indoor distance",
            sensor_provenance="Original Mimir GPS m/s, metre accuracy and Android TYPE_STEP_COUNTER; same-device capture clock")
    else:
        for asset in base["assets"]:
            if not asset["path"].endswith(".csv"): continue
            with (data_root / asset["path"]).open(newline="") as stream:
                rows = list(csv.DictReader(stream))
            origin = int(rows[0]["tow_ms"])
            events = [{"type": "gps", "timestamp_ms": int(r["tow_ms"])-origin,
                "latitude": float(r["latitude"]), "longitude": float(r["longitude"]),
                "horizontal_accuracy_m": float(r["horizontal_accuracy_m"]), "speed_mps": None}
                for r in rows]
            ident = Path(asset["path"]).stem
            yield _session(dataset_id, "uliss/"+ident, "walking", group_id="uliss/"+ident,
                participant_id=None, device_id="ULISS", recording_id=ident,
                channels={"gps": True, "native_steps": False, "native_distance": False}, events=events,
                truth={"distance_m": None, "steps": None, "environment_labels": [], "transitions": []},
                reference_provenance="ULISS GNSS is observed input, not independent reference to itself",
                sensor_provenance="Reused checksum-pinned NAV-PVT extraction; original six recordings")
