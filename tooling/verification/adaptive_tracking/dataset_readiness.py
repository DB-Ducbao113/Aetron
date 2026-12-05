#!/usr/bin/env python3
"""Conservative, read-only inventory of *joint* adaptive replay evidence.

This is not a benchmark, dataset converter, model fit, or ground-truth importer.
Only source observations in the same recorded session can qualify for a full
replay. Truth/reference data are inspected for availability, never surfaced as
runtime features. A patch, normalized profile or a correlated phone copy cannot
replace an absent sensor. All inspected sources are exposed development inputs.
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import math
from pathlib import Path
from zipfile import BadZipFile, ZipFile


FIELDS = (
    "device_identity", "physical_session_group", "true_capture_time",
    "gps_coordinates", "gps_uncertainty_m", "magnetic_1s_epoch_means",
    "android_type_step_counter", "independent_reference_metres",
    "independent_reference_steps",
)
ALLOWED = {"observed", "derived_candidate", "reference_only", "unavailable"}
GPS_REQUIRED = ("device_identity", "physical_session_group", "true_capture_time",
                "gps_coordinates", "gps_uncertainty_m", "magnetic_1s_epoch_means",
                "independent_reference_metres")
PEDESTRIAN_REQUIRED = GPS_REQUIRED + ("android_type_step_counter",
                                   "independent_reference_steps")


def entry(state: str, evidence: str) -> dict[str, str]:
    if state not in ALLOWED or not evidence:
        raise ValueError("Invalid evidence state")
    return {"state": state, "evidence": evidence}


def empty_signals() -> dict[str, dict[str, str]]:
    return {key: entry("unavailable", "not present in verified source channels")
            for key in FIELDS}


def read_csv_header(path: Path) -> set[str]:
    with path.open(newline="", encoding="utf-8-sig") as source:
        row = next(csv.reader(source), [])
    return set(row)


def has_columns(path: Path, columns: set[str]) -> bool:
    return path.is_file() and columns <= read_csv_header(path)


def finite_positive(value: str | None) -> bool:
    try:
        number = float(value)
    except (TypeError, ValueError):
        return False
    return math.isfinite(number) and number > 0


def valid_gps_row(row: dict[str, str]) -> bool:
    """A source capture and its receipt, not a CSV column name alone."""
    try:
        capture, receipt = int(row["time_ms"]), int(row["logger_time_ms"])
        latitude, longitude = float(row["latitude"]), float(row["longitude"])
    except (TypeError, ValueError, KeyError):
        return False
    return (capture > 0 and receipt >= capture and
            math.isfinite(latitude) and -90 <= latitude <= 90 and
            math.isfinite(longitude) and -180 <= longitude <= 180 and
            finite_positive(row.get("accuracy")))


def assess(signals: dict, mode: str, *, joint_observations: bool,
           verified_source: bool) -> dict:
    """Compute only evidence eligibility, never algorithm accuracy/independence.

    Inputs must be actual same-session source observations; evaluator-only truth
    must stay off the engine feed. Cycling excludes pedestrian step authority.
    """
    if mode not in ("walking", "running", "cycling"):
        raise ValueError("Unsupported activity mode")
    required = GPS_REQUIRED if mode == "cycling" else PEDESTRIAN_REQUIRED
    missing = [name for name in required
               if signals.get(name, {}).get("state") != "observed"]
    if not verified_source:
        missing.append("source_bytes_not_verified")
    if not joint_observations:
        missing.append("no_same_session_joint_observation_contract")
    return {"mode": mode, "full_pipeline_replay": "ELIGIBLE_INPUTS_ONLY" if not missing
            else "BLOCKED", "missing_or_unproven": missing,
            "independent_evaluation": "NOT_APPROVED"}


def result(name: str, paths: list[str], scope: list[str], modes: tuple[str, ...],
           signals: dict, *, present: bool, observation: str,
           grouping: str, notes: str, joint: bool = False) -> dict:
    # A source is not independently ready merely because files exist.
    for key in FIELDS:
        if key not in signals:
            raise ValueError(f"Missing signal audit field: {key}")
    return {"dataset": name, "paths": paths, "source_bytes_checked": present,
            "evidence_scope": "historical_exposed_development",
            "observations": observation, "grouping_boundary": grouping,
            "signals": signals, "component_only": scope if present else [],
            "full_replay": [assess(signals, mode, joint_observations=joint,
                                   verified_source=present) for mode in modes],
            "notes": notes}


def caramaschi(root: Path) -> dict:
    rel = "caramaschi_dryad_2024/Data.zip"
    signals = empty_signals()
    found = False
    groups = set()
    devices = set()
    path = root / rel
    if path.is_file():
        try:
            with ZipFile(path) as archive:
                with archive.open("data/metadata_tracks.csv") as source:
                    rows = list(csv.DictReader(io.TextIOWrapper(source, encoding="utf-8-sig")))
                necessary = {"subject", "testName", "device", "distanceReference"}
                if rows and all(necessary <= row.keys() and
                                finite_positive(row["distanceReference"]) for row in rows):
                    groups = {(row["subject"], row["testName"]) for row in rows}
                    devices = {row["device"] for row in rows if row["device"]}
                    positions = next((name for name in archive.namelist()
                                      if name.endswith("/positions.csv")), None)
                    if positions:
                        with archive.open(positions) as source:
                            header = set(next(csv.reader(io.TextIOWrapper(
                                source, encoding="utf-8-sig")), []))
                        found = {"ms", "latitude", "longitude", "confInterval"} <= header
        except (BadZipFile, KeyError, OSError, UnicodeError, ValueError):
            found = False
    if found:
        signals.update(device_identity=entry("observed", f"{len(devices)} device labels in publisher metadata"),
                       physical_session_group=entry("observed", f"{len(groups)} subject/testName groups; subject is split boundary"),
                       gps_coordinates=entry("observed", "positions.csv latitude/longitude"),
                       gps_uncertainty_m=entry("observed", "positions.csv confInterval (phone-reported)"),
                       independent_reference_metres=entry("observed", "metadata_tracks.csv trundle-wheel distanceReference; evaluator-only"),
                       true_capture_time=entry("derived_candidate", "positions.csv relative ms; original capture-clock attribution not verified"))
    return result("Caramaschi Dryad v6", [rel], ["walking GPS/distance component"],
                  ("walking",), signals, present=found,
                  observation="original walking GPS, motion and iOS pedometer aggregate streams",
                  grouping="subject before train/test; testName is a recording, not an independent participant",
                  notes="No raw Android counter, observed magnetic 1 Hz means or independently counted footfalls.")


def tu_wien_walk(root: Path) -> dict:
    rel = "tu_wien_scientific"
    signals = empty_signals()
    pairs = []
    for phone in sorted((root / rel).glob("*/*/raw_gps.csv")):
        truth = phone.with_name("truth.csv")
        if has_columns(phone, {"time_ms", "logger_time_ms", "latitude", "longitude", "accuracy"}) and \
                has_columns(truth, {"time_ms", "latitude", "longitude", "quality"}):
            with phone.open(newline="") as src:
                observations = [row for row in csv.DictReader(src) if valid_gps_row(row)]
            with truth.open(newline="") as src:
                rtk_times = {int(row["time_ms"]) for row in csv.DictReader(src)
                             if row.get("quality") == "GNSSPhaseMeasuredRTK" and
                             row.get("time_ms", "").isdigit()}
            paired = {int(row["time_ms"]) for row in observations} & rtk_times
            # A single coincident, possibly corrupted fix is not a paired path.
            if len(paired) >= 61:
                pairs.append(phone)
    found = bool(pairs)
    if found:
        devices = {path.parent.parent.name for path in pairs}
        outings = {path.parent.name for path in pairs}
        signals.update(device_identity=entry("observed", f"{len(devices)} device folders"),
                       physical_session_group=entry("observed", f"{len(outings)} shared dataset outing IDs; phone copies stay grouped"),
                       true_capture_time=entry("observed", "raw_gps time_ms distinct from logger_time_ms receipt"),
                       gps_coordinates=entry("observed", "raw_gps latitude/longitude"),
                       gps_uncertainty_m=entry("observed", "raw_gps accuracy column"),
                       independent_reference_metres=entry("observed", "truth.csv GNSSPhaseMeasuredRTK coordinates, evaluator-only"))
    return result("TU Wien Walking", [rel], ["walking paired GPS/phase RTK"],
                  ("walking",), signals, present=found,
                  observation="recorded phone fixes paired with physically measured RTK",
                  grouping="dataset outing is shared across phones; never split duplicated walks by phone",
                  notes="No synchronous magnetometer, Android TYPE_STEP_COUNTER or independently counted walking steps.")


def tu_wien_cycle(root: Path) -> dict:
    rel = "tu_wien_scenarios_20261117/bike_fix_reference_source.zip"
    signals = empty_signals()
    found = False
    rides = set()
    devices = set()
    path = root / rel
    if path.is_file():
        try:
            with ZipFile(path) as archive:
                names = archive.namelist()
                fixes = [name for name in names if "/gnss_log_" in name and name.endswith(".txt")]
                refs = {name.split("/")[1] for name in names if name.endswith("/RTK_points.txt")}
                rides = {name.split("/")[1] for name in fixes} & refs
                devices = {name.split("/")[2] for name in fixes if name.split("/")[1] in rides}
                valid_fix = valid_mag = False
                if fixes:
                    # An actual observed GNSS fix and three-axis magnetometer
                    # sample are required, not a GNSS logger filename/header.
                    with archive.open(fixes[0]) as log:
                        for raw in log:
                            if raw.startswith(b"Fix,"):
                                fields = raw.decode("utf-8").strip().split(",")
                                if len(fields) > 8 and fields[1] == "GPS":
                                    valid_fix |= (finite_positive(fields[6]) and
                                                  -90 <= float(fields[2]) <= 90 and
                                                  -180 <= float(fields[3]) <= 180 and
                                                  int(fields[8]) > 0)
                            elif raw.startswith(b"UncalMag,"):
                                fields = raw.decode("utf-8").strip().split(",")
                                if len(fields) >= 7:
                                    try:
                                        valid_mag |= (int(fields[1]) > 0 and
                                                      all(math.isfinite(float(v))
                                                          for v in fields[3:6]))
                                    except ValueError:
                                        pass
                            if valid_fix and valid_mag:
                                break
                found = bool(rides and devices and valid_fix and valid_mag and
                             all(archive.getinfo(name).file_size > 0 for name in fixes))
        except (BadZipFile, OSError, ValueError):
            pass
    if found:
        signals.update(device_identity=entry("observed", f"{len(devices)} device folder labels"),
                       physical_session_group=entry("observed", f"{len(rides)} shared ride IDs; reference tiers/phone copies correlated"),
                       gps_coordinates=entry("observed", "sampled raw Fix,GPS latitude/longitude validated; remaining fixes not replayed"),
                       gps_uncertainty_m=entry("observed", "sampled raw Fix,GPS AccuracyMeters positive; per-ride coverage not replayed"),
                       true_capture_time=entry("observed", "sampled Fix GPS UnixTimeMillis and UncalMag utcTimeMillis captured in source"),
                       magnetic_1s_epoch_means=entry("derived_candidate", "sampled original UncalMag 3-axis vectors with capture UTC and bias fields; epoch mean not yet derived"),
                       independent_reference_metres=entry("observed", "RTK_points.txt, evaluator-only phase/quality filtered"))
    return result("TU Wien Cycling", [rel], ["cycling GNSS/RTK component; parser validation required"],
                  ("cycling",), signals, present=found,
                  observation="GNSS logs and correlated RTK reference tiers",
                  grouping="ride dataset ID; all phone views and reference tiers share one physical ride",
                  notes="Raw UncalMag vectors exist, but no validated causal 1 Hz magnetic epoch means;"
                        " RTK tier quality and independent transition times remain separate. Cycling does not use step distance.")


def shl(root: Path) -> dict:
    rel = "shl_2018/replay-manifest.json"
    signals = empty_signals()
    path = root / rel
    found = False
    jobs = []
    if path.is_file():
        try:
            manifest = json.loads(path.read_text(encoding="utf-8"))
            jobs = manifest["jobs"]
            found = bool(jobs) and all((root / "shl_2018/shards" /
                                        (job["id"] + ".jsonl")).stat().st_size > 0
                                       and job.get("windows") and job.get("group")
                                       for job in jobs)
        except (OSError, ValueError, KeyError, TypeError):
            pass
    if found:
        groups = {job["group"] for job in jobs}
        # Inspect actual sample bytes, not just a checked-in manifest's booleans.
        exemplar = root / "shl_2018/shards/shl-010.jsonl"
        try:
            with exemplar.open(encoding="utf-8") as stream:
                sample = json.loads(stream.readline())
            events = sample["events"]
            gps = any(len(event) > 4 and event[1] == "gps" and
                      finite_positive(str(event[4])) for event in events)
            mag = any(event[1] == "imu" and len(event) > 5 and
                      isinstance(event[5], list) and len(event[5]) == 3
                      for event in events)
            found = gps and mag and isinstance(sample.get("base_utc_ms"), int)
        except (OSError, ValueError, KeyError, TypeError):
            found = False
    if found:
        signals.update(device_identity=entry("derived_candidate", "placement/device channel not guaranteed by shard group alone"),
                       physical_session_group=entry("derived_candidate", f"{len(groups)} replay-manifest groups; physical cross-device session ID not independently authenticated"),
                       true_capture_time=entry("observed", "sample verified base_utc_ms + source event microsecond offsets"),
                       gps_coordinates=entry("observed", "sample verified GPS fixes in shard shl-010; other windows not fully audited"),
                       gps_uncertainty_m=entry("observed", "sample verified GPS horizontal accuracy in shl-010; per-window coverage unverified"),
                       magnetic_1s_epoch_means=entry("derived_candidate", "raw timestamped 3-axis magnetic samples can be aggregated; not precomputed observed 1 Hz means"))
    return result("SHL Running", [rel, "shl_2018/shards"],
                  ["running activity/context labels", "raw IMU+GNSS temporal component where jointly present"],
                  ("running",), signals, present=found,
                  observation="captured IMU/magnetic vectors and intermittent phone GPS in original labeled windows",
                  grouping="User/person and recording, with correlated placements/windows held together",
                  notes="No native Android counter, independently surveyed running metres or manual steps."
                        " Any derived 1 Hz magnetic means require a causal transform and coverage audit.")


def iod(root: Path, name: str, rel: str) -> dict:
    signals = empty_signals()
    path = root / rel
    required = ({"RSRP", "Mag", "New_Recording", "IO"} if name == "CIOD" else
                {"recording", "second", "mag", "label"})
    found = has_columns(path, required)
    if found:
        signals["physical_session_group"] = entry("derived_candidate",
                                                  "recording IDs/context; physical synchronized sessions not certified")
        if name == "CIOD":
            signals["magnetic_1s_epoch_means"] = entry("unavailable", "Mag scalar lacks captured one-second epoch clock")
        else:
            signals["magnetic_1s_epoch_means"] = entry("derived_candidate",
                                                       "normalized 'mag' at relative second; source 1-second mean provenance not verified")
    return result(name, [rel], ["exposed indoor/outdoor classification on available features"],
                  ("walking", "running"), signals, present=found,
                  observation="derived/normalized scene features and context labels, not live workout sensor events",
                  grouping="recording/cluster or venue as appropriate; avoid row-wise split",
                  notes="Missing source capture/receipt clocks, joint GNSS uncertainty and Android counters."
                        " Labels never become runtime sensor channels.")


def oxford(root: Path) -> dict:
    rel = "oxford_wpd_validation_20261118/validation"
    signals = empty_signals()
    files = sorted((root / rel).glob("*.csv"))
    found = bool(files)
    observed_hardware = 0
    if found:
        for path in files:
            with path.open(newline="") as src:
                count = 0
                minimum = maximum = None
                for row in csv.reader(src):
                    if len(row) != 7:
                        found = False
                        break
                    if row[6]:
                        value = int(row[6])
                        minimum = value if minimum is None else min(minimum, value)
                        maximum = value if maximum is None else max(maximum, value)
                    count += 1
                if not found or count == 0:
                    found = False
                    break
                observed_hardware += int(minimum is not None and maximum > minimum)
    if found:
        signals.update(device_identity=entry("derived_candidate", "author file labels identify placements/users, not Android device build custody"),
                       physical_session_group=entry("observed", f"{len(files)} author trace files, two reported participants"),
                       true_capture_time=entry("derived_candidate", "source monotonic IMU timestamp, hardware step counter capture span unverified"),
                       android_type_step_counter=entry("derived_candidate", f"{observed_hardware}/{len(files)} changing author hardware columns; TYPE_STEP_COUNTER platform provenance unverified"),
                       independent_reference_steps=entry("reference_only", "author reference-device counts; not independently witnessed manual/video footfalls"))
    return result("Oxford WPD", [rel], ["walking step counter/reference-device component"],
                  ("walking",), signals, present=found,
                  observation="IMU and optional author hardware counter alongside a reference device",
                  grouping="participant first; multiple placements/traces correlated",
                  notes="No independent wheel metres, phone GNSS uncertainty or magnetic epoch means."
                        " Hardware count is not promoted to verified Android TYPE_STEP_COUNTER.")


def audit(data_root: Path) -> dict:
    if not data_root.is_dir():
        raise FileNotFoundError(f"Dataset directory missing: {data_root}")
    sources = [caramaschi(data_root), tu_wien_walk(data_root),
               tu_wien_cycle(data_root), shl(data_root),
               iod(data_root, "CIOD", "ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv"),
               iod(data_root, "HAR-PMD", "har_pmd/public_iod_epochs.csv"),
               iod(data_root, "ADVIO", "advio/public_iod_epochs.csv"),
               oxford(data_root)]
    decisions = [decision for source in sources for decision in source["full_replay"]]
    return {"schema": "aetron.adaptive_dataset_replay_readiness.v1",
            "scope": "actual local sources; inspected only; historical exposed development",
            "policy": "No synthetic substitution, truth leakage, cross-session stitching, or independent eligibility upgrade",
            "dataset_count_inspected": len(sources),
            "full_replay_input_candidates": sum(d["full_pipeline_replay"] == "ELIGIBLE_INPUTS_ONLY"
                                                for d in decisions),
            "independent_full_pipeline_ready": False,
            "sources": sources}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    here = Path(__file__).resolve().parents[3]
    default = here / "tooling/data"
    if not default.exists():
        default = here.parent / "tooling/data"  # isolated worker worktrees
    parser.add_argument("--data-root", type=Path, default=default)
    parser.add_argument("--output", type=Path, help="Optional explicit output JSON file; no data is changed")
    args = parser.parse_args()
    report = audit(args.data_root)
    payload = json.dumps(report, indent=2, ensure_ascii=False, allow_nan=False) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(payload, encoding="utf-8")
    else:
        print(payload, end="")


if __name__ == "__main__":
    main()
