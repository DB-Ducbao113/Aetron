"""Strict future independent smartphone field-recording importer (field-v1).

Input: one UTF-8 JSON object::

  {
    "schema_version": "1.0", "evaluation_domain": "field_evaluation",
    "designation": "INDEPENDENT_FIELD",
    "dataset_id": "future-study-1", "session_id": "session-1",
    "recording_id": "record-1", "group_id": "physical-route-participant-1",
    "participant_id": "pseudonym-or-null", "device_id": "phone-a",
    "platform": "ios", "activity": "walking", "recording_duration_ms": 60000,
    "sensor_provenance": {"capture_software": "app/version",
      "clock_domain": "recording_elapsed_ms", "recording_evidence_id": "log-hash"},
    "channels": {
      "gps": {"available": true, "origin": "phone_native",
              "native_api": "CoreLocation", "source_device_id": "phone-a"},
      "native_steps": {"available": false, "reason": "permission_denied"}
    },
    "events": [{"timestamp_ms": 100, "type": "gps", "latitude": 10.0,
                "longitude": 106.0, "horizontal_accuracy_m": 10.0}],
    "references": {
      "wheel": {"distance_m": 100.0, "scope": "whole_recording",
        "wheel_id": "wheel-a", "observer_id": "operator-a",
        "measurement_method": "measuring_wheel", "evidence_id": "wheel-log",
        "independent_from_app": true,
        "calibration": {"status": "calibrated", "evidence_id": "calibration-log"}},
      "steps": {"count": 120, "scope": "whole_recording",
        "observer_id": "counter-a", "measurement_method": "manual_count",
        "evidence_id": "count-log", "independent_from_app": true},
      "transitions": {"observer_id": "witness-a",
        "measurement_method": "observer_live_timestamp",
        "evidence_id": "doorway-log", "independent_from_app": true,
        "clock_alignment": "shared recording start marker", "events": [
          {"timestamp_ms": 30000, "timestamp_basis": "observer_physical",
           "from_environment": "indoor", "to_environment": "outdoor"}]}
    }
  }

For a whole-recording indoor or outdoor course, use an independent
`references.scene` object instead of `references.transitions`:
`{"measurement_method":"observer_whole_recording", "environment":"indoor",
"observer_id":"observer-a", "evidence_id":"scene-log",
"independent_from_app":true}`. Only this verified independent scene
reference, together with a full-recording wheel reference, authorizes the
corresponding indoor/outdoor distance module.

All identity strings must be nonempty except optional nullable participant_id.
The physical group_id must be supplied by the recorder and groups repeated
phones/traversals; it is never inferred. Native sensor availability, origin,
native API, device, and capture evidence are preserved, including unavailable
channels. External sensors require provider and source_device_id instead of a
phone-native API. Recording/event clocks use genuinely recorded elapsed ms.

At least one independent reference is required. Every claimed reference has
an observer, evidence ID and explicit independent_from_app=true; absence is
not a numeric zero. Wheel distance needs documented calibration, and is not
equivalent to a GPS/map distance. Only references with scope=whole_recording
become truth.distance_m and truth.steps. Bounded wheel courses and step bouts
remain in references with their physical endpoints, not scalar workout truth.
Observer transitions need physically observed milliseconds, an explicit clock
alignment, and indoor/outdoor direction; sample indices never become time.

The raw input must not contain truth or engine outputs. Ground truth is derived
only after validating separately recorded references and is NEVER copied into
events, channels or sensor_provenance. Returned structure is compatible with
evaluation.evaluate(session, output, module). Validation checks documented
claims and structure; independent review of underlying physical logs remains
necessary before claiming real-world accuracy. No data is written by importer.
"""

from __future__ import annotations

from copy import deepcopy
import json
import math
from pathlib import Path
import re
from typing import Any, Mapping


SCHEMA_VERSION = "1.0"
EVALUATION_DOMAIN = "field_evaluation"
FIELD_DESIGNATION = "INDEPENDENT_FIELD"
PLATFORMS = ("android", "ios")
ACTIVITIES = ("walking", "running", "cycling")
ENVIRONMENTS = ("indoor", "outdoor")
HISTORICAL_IDS = frozenset(("caramaschi", "tu-wien-walking", "tu-wien-cycling",
                            "shl-running", "ciod", "har-pmd", "advio"))
_BANNED_KEYS = frozenset(("truth", "gt", "groundtruth", "oracle", "label", "labels",
                          "reference", "references", "referencedistance", "referencedistancem",
                          "referencesteps", "referenceprovenance", "referencetrajectory",
                          "manualsteps", "manualstepcount", "wheel", "wheeldistancem",
                          "observertransition", "observertransitions", "environmentlabel",
                          "environmentlabels", "fromenvironment", "toenvironment"))
_BANNED_TYPES = frozenset(("truth", "ground_truth", "reference", "observer", "wheel",
                           "manual_steps", "annotation", "groundtruth"))
_LIFECYCLE = frozenset(("start", "stop", "pause", "resume", "finish",
                        "workout_start", "workout_pause", "workout_resume", "workout_finish"))
_CHANNEL_TYPES = {
    "gps": ("gps", "gnss", "location"), "gnss": ("gps", "gnss", "location"),
    "location": ("gps", "gnss", "location"),
    "imu": ("imu", "accelerometer", "motion"),
    "accelerometer": ("imu", "accelerometer", "motion"),
    "gyroscope": ("imu", "gyroscope", "motion"),
    "steps": ("native_steps", "steps", "pedometer"),
    "pedometer": ("native_steps", "steps", "pedometer"),
    "pressure": ("pressure", "barometer"), "barometer": ("barometer", "pressure"),
    "magnetometer": ("magnetometer", "mag"), "mag": ("magnetometer", "mag"),
}
_IOS_APIS = frozenset(("CoreLocation", "CoreMotion", "CMPedometer", "CLLocationManager"))
_ANDROID_APIS = frozenset(("SensorManager", "FusedLocationProvider",
                           "FusedLocationProviderClient", "LocationManager"))


def _mapping(value: Any, where: str) -> dict:
    if not isinstance(value, dict) or any(not isinstance(k, str) for k in value):
        raise ValueError(f"{where} must be an object with string keys")
    return value


def _text(value: Any, where: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"{where} must be a nonempty string")
    return value


def _integer(value: Any, where: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int) or value < 0:
        raise ValueError(f"{where} must be a nonnegative integer")
    return value


def _number(value: Any, where: str) -> float | int:
    if (isinstance(value, bool) or not isinstance(value, (int, float))
            or not math.isfinite(value) or value < 0):
        raise ValueError(f"{where} must be a finite nonnegative number")
    return value


def _time(value: Any, where: str, duration: int) -> int:
    t = _integer(value, where)
    if t > duration:
        raise ValueError(f"{where} exceeds recording_duration_ms")
    return t


def _check_tree(value: Any, where: str, *, engine: bool = False) -> None:
    if isinstance(value, float) and not math.isfinite(value):
        raise ValueError(f"{where} contains a nonfinite value")
    if isinstance(value, dict):
        for key, child in value.items():
            if not isinstance(key, str):
                raise ValueError(f"{where} contains a non-string key")
            normal = re.sub(r"[^a-z0-9]", "", key.casefold())
            if engine and (normal in _BANNED_KEYS or normal.startswith(
                    ("groundtruth", "truth", "oracle", "manualstep", "wheeldistance",
                     "observertransition", "reference", "environmentlabel"))):
                raise ValueError(f"Ground truth / reference leak in {where}.{key}")
            _check_tree(child, f"{where}.{key}", engine=engine)
    elif isinstance(value, list):
        for i, child in enumerate(value):
            _check_tree(child, f"{where}[{i}]", engine=engine)


def _reference_metadata(ref: Any, where: str) -> dict:
    ref = _mapping(ref, where)
    if ref.get("independent_from_app") is not True:
        raise ValueError(f"{where}.independent_from_app must be true")
    _text(ref.get("observer_id"), f"{where}.observer_id")
    _text(ref.get("evidence_id"), f"{where}.evidence_id")
    return ref


def _interval(ref: dict, where: str, duration: int) -> None:
    start = _time(ref.get("start_timestamp_ms"), f"{where}.start_timestamp_ms", duration)
    end = _time(ref.get("end_timestamp_ms"), f"{where}.end_timestamp_ms", duration)
    if end <= start:
        raise ValueError(f"{where}: interval end must exceed start")


def _check_channels(raw: dict, device_id: str, platform: str) -> None:
    channels = _mapping(raw.get("channels"), "channels")
    if not channels:
        raise ValueError("channels must declare actual native sensor availability")
    for name, value in channels.items():
        _text(name, "channel name")
        if name != name.lower():
            raise ValueError(f"channels.{name}: channel name must be lowercase")
        channel = _mapping(value, f"channels.{name}")
        available = channel.get("available")
        if not isinstance(available, bool):
            raise ValueError(f"channels.{name}.available must be boolean")
        if not available:
            _text(channel.get("reason"), f"channels.{name}.reason")
            continue
        origin = channel.get("origin")
        if origin == "phone_native":
            api = _text(channel.get("native_api"), f"channels.{name}.native_api")
            if channel.get("source_device_id") != device_id:
                raise ValueError(f"channels.{name}.source_device_id must equal device_id")
            if (platform == "android" and api in _IOS_APIS or
                    platform == "ios" and api in _ANDROID_APIS):
                raise ValueError(f"channels.{name}.native_api contradicts platform")
        elif origin == "external":
            _text(channel.get("provider"), f"channels.{name}.provider")
            _text(channel.get("source_device_id"), f"channels.{name}.source_device_id")
        else:
            raise ValueError(f"channels.{name}.origin must be phone_native or external")


def _check_events(raw: dict, duration: int) -> None:
    events = raw.get("events")
    if not isinstance(events, list):
        raise ValueError("events must be an array; [] is permitted for actual capture failure")
    channels = raw["channels"]
    for i, item in enumerate(events):
        where = f"events[{i}]"
        event = _mapping(item, where)
        _check_tree(event, where, engine=True)
        _time(event.get("timestamp_ms"), f"{where}.timestamp_ms", duration)
        event_type = _text(event.get("type"), f"{where}.type").casefold()
        if event_type in _BANNED_TYPES:
            raise ValueError(f"{where}.type cannot be a ground-truth event")
        if event_type in _LIFECYCLE:
            continue
        declared = [channels[k] for k in _CHANNEL_TYPES.get(event_type, (event_type,))
                    if k in channels]
        if not declared:
            raise ValueError(f"{where}.type has no recorded sensor provenance")
        if not any(channel["available"] for channel in declared):
            raise ValueError(f"{where}.type contradicts unavailable sensor")


def _derive_truth(raw: dict, duration: int) -> tuple[dict, dict]:
    refs = _mapping(raw.get("references"), "references")
    if not refs:
        raise ValueError("At least one independently measured reference is required")
    if set(refs) - {"wheel", "steps", "transitions", "scene"}:
        raise ValueError("Unknown reference category")
    if "scene" in refs and "transitions" in refs:
        raise ValueError("Whole-recording single-scene reference conflicts with physical scene transitions")
    truth: dict[str, Any] = {}
    for category, supplied in refs.items():
        where = f"references.{category}"
        ref = _reference_metadata(supplied, where)
        if category == "wheel":
            _number(ref.get("distance_m"), f"{where}.distance_m")
            _text(ref.get("wheel_id"), f"{where}.wheel_id")
            if ref.get("measurement_method") != "measuring_wheel":
                raise ValueError(f"{where}.measurement_method must be measuring_wheel")
            calibration = _mapping(ref.get("calibration"), f"{where}.calibration")
            if calibration.get("status") != "calibrated":
                raise ValueError(f"{where}.calibration.status must be calibrated")
            _text(calibration.get("evidence_id"), f"{where}.calibration.evidence_id")
            if ref.get("scope") == "whole_recording":
                if "start_timestamp_ms" in ref or "end_timestamp_ms" in ref:
                    raise ValueError(f"{where}: whole_recording cannot include bounded timestamps")
                truth["distance_m"] = ref["distance_m"]
            elif ref.get("scope") == "bounded_course":
                _interval(ref, where, duration)
            else:
                raise ValueError(f"{where}.scope must be whole_recording or bounded_course")
        elif category == "steps":
            _integer(ref.get("count"), f"{where}.count")
            if ref.get("measurement_method") not in ("manual_count", "video_count"):
                raise ValueError(f"{where}.measurement_method must be manual_count or video_count")
            if ref.get("scope") == "whole_recording":
                if "start_timestamp_ms" in ref or "end_timestamp_ms" in ref:
                    raise ValueError(f"{where}: whole_recording cannot include bounded timestamps")
                truth["steps"] = ref["count"]
            elif ref.get("scope") == "bounded_interval":
                _interval(ref, where, duration)
            else:
                raise ValueError(f"{where}.scope must be whole_recording or bounded_interval")
        elif category == "transitions":
            if ref.get("measurement_method") != "observer_live_timestamp":
                raise ValueError(f"{where}.measurement_method must be observer_live_timestamp")
            alignment = _text(ref.get("clock_alignment"), f"{where}.clock_alignment")
            if alignment.casefold().strip() in ("none", "unknown", "unaligned", "unsynchronized"):
                raise ValueError(f"{where}.clock_alignment must document a valid alignment")
            markers = ref.get("events")
            if not isinstance(markers, list) or not markers:
                raise ValueError(f"{where}.events must contain physical observer markers")
            last = -1
            for i, item in enumerate(markers):
                transition = _mapping(item, f"{where}.events[{i}]")
                timestamp = _time(transition.get("timestamp_ms"),
                                  f"{where}.events[{i}].timestamp_ms", duration)
                if timestamp <= last:
                    raise ValueError(f"{where}.events timestamps must strictly increase")
                last = timestamp
                if transition.get("timestamp_basis") != "observer_physical":
                    raise ValueError(f"{where}.events[{i}] must have observer_physical timestamp_basis")
                source = transition.get("from_environment")
                target = transition.get("to_environment")
                if source not in ENVIRONMENTS or target not in ENVIRONMENTS or source == target:
                    raise ValueError(f"{where}.events[{i}] requires an indoor/outdoor direction")
            truth["transitions"] = deepcopy(markers)
        elif category == "scene":
            if ref.get("measurement_method") != "observer_whole_recording":
                raise ValueError(f"{where}.measurement_method must be observer_whole_recording")
            environment = ref.get("environment")
            if environment not in ENVIRONMENTS:
                raise ValueError(f"{where}.environment must be indoor or outdoor")
            if "start_timestamp_ms" in ref or "end_timestamp_ms" in ref:
                raise ValueError(f"{where}: whole-recording scene cannot be a bounded observation")
            truth["whole_recording_environment"] = environment
    if "whole_recording_environment" in truth and "distance_m" in truth:
        environment = truth["whole_recording_environment"]
        truth[f"{environment}_reference_verified"] = True
    return truth, refs


def validate_field(document: Mapping[str, Any]) -> dict[str, Any]:
    """Return an independent, deep-copied session or raise ValueError.

    Missing references are not fabricated; a bounded reference is not a full
    recording reference. This is structural verification of evidence claims,
    not independent physical verification of calibration or observations.
    Input and chronological event order are left untouched.
    """
    raw = _mapping(document, "field session")
    forbidden_top = {"truth", "gt", "groundtruth", "ground_truth", "engine_result",
                     "engine_output", "reference_distance_m", "reference_steps"}
    for key in raw:
        if re.sub(r"[^a-z0-9]", "", key.casefold()) in {
                re.sub(r"[^a-z0-9]", "", k) for k in forbidden_top}:
            raise ValueError(f"Raw field JSON cannot supply truth or engine output ({key})")
    for field in ("dataset_id", "session_id", "recording_id", "group_id", "device_id"):
        _text(raw.get(field), field)
    if raw["dataset_id"].casefold() in HISTORICAL_IDS:
        raise ValueError("Historical dataset identity is ineligible for field_evaluation")
    if raw.get("participant_id") is not None:
        _text(raw["participant_id"], "participant_id")
    for key, expected in (("schema_version", SCHEMA_VERSION),
                          ("evaluation_domain", EVALUATION_DOMAIN),
                          ("designation", FIELD_DESIGNATION)):
        if raw.get(key) != expected:
            raise ValueError(f"{key} must be {expected}")
    if raw.get("platform") not in PLATFORMS:
        raise ValueError("platform must be ios or android")
    if raw.get("activity") not in ACTIVITIES:
        raise ValueError("activity must be walking, running or cycling")
    duration = _integer(raw.get("recording_duration_ms"), "recording_duration_ms")
    provenance = _mapping(raw.get("sensor_provenance"), "sensor_provenance")
    for field in ("capture_software", "recording_evidence_id"):
        _text(provenance.get(field), f"sensor_provenance.{field}")
    if provenance.get("clock_domain") != "recording_elapsed_ms":
        raise ValueError("sensor_provenance.clock_domain must be recording_elapsed_ms")
    _check_tree(raw, "field session")
    _check_tree(provenance, "sensor_provenance", engine=True)
    _check_channels(raw, raw["device_id"], raw["platform"])
    _check_tree(raw["channels"], "channels", engine=True)
    _check_events(raw, duration)
    truth, refs = _derive_truth(raw, duration)
    result = deepcopy(raw)
    result["truth"] = truth
    result["reference_provenance"] = {
        name: {"observer_id": ref["observer_id"],
               "evidence_id": ref["evidence_id"],
               "measurement_method": ref["measurement_method"]}
        for name, ref in refs.items()
    }
    return result


def _no_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON key {key!r}")
        result[key] = value
    return result


def _no_nonfinite_constant(value: str) -> None:
    raise ValueError(f"Invalid nonfinite JSON constant {value}")


def import_field(path: Path) -> dict[str, Any]:
    """Read one field-v1 JSON object and validate its independent references.

    Duplicate keys, NaN/Infinity, and oracle fields are rejected. Only
    ``pathlib.Path`` is accepted; no implicit conversions, files are read-only.
    """
    if not isinstance(path, Path):
        raise TypeError("path must be pathlib.Path")
    raw = json.loads(path.read_text(encoding="utf-8"),
                     object_pairs_hook=_no_duplicate_keys,
                     parse_constant=_no_nonfinite_constant)
    return validate_field(raw)
