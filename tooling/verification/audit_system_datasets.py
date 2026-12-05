#!/usr/bin/env python3
"""Audit existing local research cohorts without rerunning or scoring an engine.

Every count is tied to an observed file and a narrowly defined evaluation unit.
The registry remains conservative: missing data, checksums or truth prevent READY.
"""

import argparse
from collections import Counter
import csv
import hashlib
import json
import math
from pathlib import Path
import sys
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "docs/research/SYSTEM_DATASET_PREPARATION.json"
IB = ROOT / "tooling/verification/integrated_benchmark"
CIOD_MD5 = "c44eb2fee44d853fed9c8b0f4ba1c42b"

# Paths denote actual historical local assets, not independent evaluation approval.
ASSETS = {
    "Caramaschi": "caramaschi_dryad_2024/Data.zip",
    "TU Wien Walking": "tu_wien_scientific",
    "TU Wien Cycling": "tu_wien_scenarios_20261117/bike_fix_reference_source.zip",
    "CiTIUS": None,
    "SHL": "shl_2018/replay-manifest.json",
    "OxIOD Running": "oxiod_running_2_0/Oxford Inertial Odometry Dataset/running/data1",
    "ShakeUnlock": "shakeunlock_2014",
    "ULISS": "uliss_zcbiib",
    "PedROAM": "pedroam",
    "Hervanta": "grenier_hervanta_20261130/hervanta-selected.zip",
    "Oxford WPD": "oxford_wpd_validation_20261118/validation",
    "Cambridge": "brajdic_harle_2013",
    "PedEval": None,
    "CIOD": "ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv",
    "HAR-PMD": "har_pmd/public_iod_epochs.csv",
    "ADVIO": "advio/public_iod_epochs.csv",
    "HAPT": "hapt",
    "STAGA": "staga",
    "SnapperGPS": "snappergps_cycling_20261119",
    "SLEDataset2": "sle_research_2026",
    "RBDS": "rbds_research_2026",
    "Xu author": "xu_step_counting_20261118",
    "MotionSense": None,
    "Seattle": "newson_krumm_seattle",
    "Verisense": None,
    "OpenShoe": None,
    "SignAlign": None,
}


def digest(path, algorithm="sha256"):
    h = hashlib.new(algorithm)
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def ready(units, unit, metrics, **details):
    return {"status": "READY_SCOPED_EXPOSED", "valid_units": units,
            "unit": unit, "eligible_metrics": metrics,
            "split": "historical_exposed_development", **details}


def audit_caramaschi(data):
    sys.path.insert(0, str(IB))
    from dataset import audit_archive
    base = data / "caramaschi_dryad_2024"
    result = audit_archive(base / "Data.zip", base / "README.md")
    full = result["cohorts"].get("integrated", 0)
    partial = result["cohorts"].get("partial", 0)
    if len(result["tracks"]) != 203 or full + partial != 203:
        raise ValueError("Caramaschi cohort failed expected membership")
    if any(not (row["reference_m"] and row["reference_m"] > 0) for row in result["tracks"]):
        raise ValueError("Caramaschi wheel reference missing")
    return ready(203, "measured_walk_tracks", ["walking_distance_mae", "walking_distance_mape"],
                 integrated_input_tracks=full, partial_input_tracks=partial,
                 reference="independent trundle wheel", participants=19,
                 source_sha256=result["archive_sha256"],
                 version="Dryad v6", limitation="Full event replay only on integrated tracks")


def audit_ciod(data):
    file = data / ASSETS["CIOD"]
    actual_md5 = digest(file, "md5")
    if actual_md5 != CIOD_MD5:
        raise ValueError("CIOD differs from publisher MD5")
    counters, flags, n = Counter(), Counter(), 0
    with file.open(newline="", encoding="utf-8-sig") as stream:
        rows = csv.DictReader(stream)
        if rows.fieldnames != ["RSRP", "RSRQ", "Light", "Mag", "Acc",
                               "Sound", "Proximity", "Daytime", "New_Recording", "IO"]:
            raise ValueError("CIOD schema mismatch")
        for row in rows:
            counters[row["IO"]] += 1
            flags[row["New_Recording"]] += 1
            n += 1
    if n != 1473287 or flags["1"] != 84 or not {"0.0", "1.0"} <= counters.keys():
        raise ValueError("CIOD labels or recording boundaries disagree with publisher audit")
    return ready(85, "recordings", ["environment_accuracy", "macro_f1", "iod_precision_recall"],
                 labeled_rows=n, label_counts=dict(counters),
                 source_md5=actual_md5, source_sha256=digest(file),
                 reference="author indoor/outdoor label",
                 limitation="No physical timestamps or doorway-event truth; offline feature classifier only")


def audit_iod_epochs(path, expected_recordings):
    labels, recordings, clocks = Counter(), set(), {}
    with path.open(newline="", encoding="utf-8-sig") as source:
        reader = csv.DictReader(source)
        required = {"recording", "label", "second", "light", "mag", "acc"}
        if not required <= set(reader.fieldnames or []):
            raise ValueError("IOD normalized epoch schema incomplete")
        for row in reader:
            label, group = row["label"], row["recording"]
            if label not in {"indoor", "outdoor"} or not group:
                raise ValueError("IOD label is missing or unsupported")
            stamp = int(row["second"])
            if stamp < 0 or (group in clocks and stamp < clocks[group]):
                raise ValueError("IOD epoch clock reverses")
            clocks[group] = stamp
            recordings.add(group)
            labels[label] += 1
    if len(recordings) != expected_recordings or not all(labels.values()) or len(labels) != 2:
        raise ValueError("IOD recordings or class support mismatch")
    return ready(len(recordings), "recordings", ["environment_accuracy", "macro_f1", "iod_precision_recall"],
                 labeled_rows=sum(labels.values()), label_counts=dict(labels),
                 normalized_source_sha256=digest(path),
                 reference="existing annotated scene/route context",
                 limitation="Normalized epochs; not complete asynchronous phone workout or measured transition truth")


def audit_shl(data):
    folder = data / "shl_2018"
    jobs = json.loads((folder / "replay-manifest.json").read_text())["jobs"]
    total = 0
    shard_hashes = {}
    for job in jobs:
        shard = folder / "shards" / (job["id"] + ".jsonl")
        if not shard.is_file():
            raise ValueError("Missing SHL replay shard: " + job["id"])
        with shard.open("rb") as stream:
            head = stream.read(1024)
            if shard.stat().st_size < 4096 or (b'"events":' not in head or
                                                   job["id"].encode() not in head):
                raise ValueError("Malformed SHL shard header or missing observations: " + job["id"])
        shard_hashes[shard.name] = digest(shard)
        if not job.get("labels") or not job.get("windows"):
            raise ValueError("Missing SHL source labels/windows")
        for start, end in job["windows"]:
            if end <= start:
                raise ValueError("Invalid SHL window")
            total += 1
    if len(jobs) != 54 or total != 88:
        raise ValueError("Unexpected SHL eligible running windows")
    return ready(total, "labeled_running_windows",
                 ["environment_accuracy", "macro_f1", "iod_precision_recall"],
                 source_recordings=len(jobs), reference="SHL activity/environment annotation",
                 local_shard_sha256=shard_hashes,
                 limitation="No independent distance, native steps or transition instant ground truth")


def audit_tu_wien_walking(data):
    roots = sorted((data / "tu_wien_scientific").glob("*/*"))
    pairs = 0
    file_sha256 = {}
    for root in roots:
        fix, truth = root / "raw_gps.csv", root / "truth.csv"
        if not fix.exists() or not truth.exists():
            continue
        with fix.open(newline="") as f, truth.open(newline="") as t:
            obs, ref = list(csv.DictReader(f)), list(csv.DictReader(t))
        if len(obs) < 2 or len(ref) < 2:
            continue
        if not {"time_ms", "latitude", "longitude", "accuracy"} <= obs[0].keys():
            raise ValueError("TU Wien smartphone fix schema mismatch")
        if not {"time_ms", "latitude", "longitude", "quality"} <= ref[0].keys():
            raise ValueError("TU Wien independent RTK schema mismatch")
        measured = {int(x["time_ms"]) for x in ref
                    if x["quality"] == "GNSSPhaseMeasuredRTK"}
        paired = measured & {int(x["time_ms"]) for x in obs}
        # Exclude code-only/navigated rows, even when the timestamp matches.
        if len(paired) < 61:
            continue
        file_sha256[str(fix.relative_to(data))] = digest(fix)
        file_sha256[str(truth.relative_to(data))] = digest(truth)
        pairs += 1
    if pairs != 10:
        raise ValueError("Unexpected matched TU Wien walking phone/reference sessions")
    return ready(pairs, "paired_phone_rtk_windows",
                 ["walking_distance_mae", "walking_distance_mape"],
                 reference="independent phase RTK trajectory",
                 local_file_sha256=file_sha256,
                 limitation="Exposed 10 phone windows, no native pedometer or independent steps")


def audit_tu_wien_cycling(data):
    sys.path.insert(0, str(IB))
    from multisport import cycling
    archive = data / ASSETS["TU Wien Cycling"]
    catalog = ROOT / "docs/research/integrated_cycling_archive_members_20261203.json"
    manifest, _, _ = cycling(archive, catalog)
    valid = [row for row in manifest["tracks"] if row["cohort"] == "scored"]
    if manifest["verified_members"] != 14 or len(valid) != 14:
        raise ValueError("TU Wien cycling subset or reference pairing incomplete")
    if any(row.get("reference_m", 0) <= 0 for row in valid):
        raise ValueError("TU Wien cycling measured reference missing")
    return ready(len(valid), "paired_reference_tier_views",
                 ["cycling_distance_mae", "cycling_distance_mape"],
                 phone_recordings=10, independent_rides=4,
                 source_sha256=manifest["archive_sha256"],
                 reference="independent phase or phase+code RTK trajectory",
                 limitation="Two correlated reference tiers per phone; 14 views are not 14 independent rides")


def audit_oxford_wpd(data):
    """Verify publisher-pinned raw input and separately annotated reference counts."""
    base = data / "oxford_wpd_validation_20261118"
    manifest = json.loads((base / "manifest.json").read_text(encoding="utf-8"))
    source_sha256 = {}
    for entry in manifest["files"]:
        source = base / entry["path"]
        if not source.is_file() or source.stat().st_size != entry["bytes"]:
            raise ValueError("Oxford publisher roster/size mismatch: " + entry["path"])
        actual = digest(source)
        if actual != entry["sha256"]:
            raise ValueError("Oxford publisher SHA-256 mismatch: " + entry["path"])
        source_sha256[entry["path"]] = actual
    paths = sorted((base / "validation").glob("*.csv"))
    if len(paths) != 12 or len({str(p.relative_to(base)) for p in paths} & source_sha256.keys()) != 12:
        raise ValueError("Oxford 12-session validation roster incomplete")
    valid = 0
    hardware_observed = 0
    device_groups = set()
    repeated_timestamps = 0
    for path in paths:
        previous_ns = -1
        reference = []
        hardware = []
        count = 0
        with path.open(newline="", encoding="utf-8") as file:
            for row in csv.reader(file):
                if len(row) != 7:
                    raise ValueError("Oxford 7-column source schema mismatch: " + path.name)
                timestamp = int(row[0])
                accel = [float(value) for value in row[1:4]]
                if timestamp < previous_ns or not all(math.isfinite(v) for v in accel):
                    raise ValueError("Oxford invalid clock/acceleration: " + path.name)
                repeated_timestamps += int(timestamp == previous_ns)
                previous_ns = timestamp
                if row[5]:
                    reference.append(int(row[5]))
                if row[6]:
                    hardware.append(int(row[6]))
                count += 1
        if count < 100 or len(reference) < 2 or min(reference) < 0:
            raise ValueError("Oxford reference counts missing: " + path.name)
        if any(a > b for a, b in zip(reference, reference[1:])):
            raise ValueError("Oxford reference count goes backwards: " + path.name)
        if reference[-1] <= reference[0]:
            raise ValueError("Oxford reference has no counted steps: " + path.name)
        if hardware and max(hardware) - min(hardware) > 0:
            if any(a > b for a, b in zip(hardware, hardware[1:])):
                raise ValueError("Oxford hardware counter decreases: " + path.name)
            hardware_observed += 1
        device_groups.add(path.name.split("_")[0])
        valid += 1
    if len(device_groups) != 2 or hardware_observed != 6:
        raise ValueError("Oxford authors' participant/hardware support changed")
    return ready(valid, "author_annotated_walking_traces",
                 ["walking_step_count_error_against_reference_device"],
                 source_revision=manifest["commit"], source_license="CC BY 4.0",
                 source_sha256=source_sha256, participant_groups=len(device_groups),
                 hardware_counter_traces=hardware_observed,
                 repeated_timestamps=repeated_timestamps,
                 reference="author ground-truth-device count (column 6), evaluator only",
                 limitation="Only 6/12 Android hardware columns have changing counts; not iOS native pedometer accuracy")


def audit_shakeunlock(data):
    """Verify observed trial files and author posture labels; infer no step truth."""
    base = data / "shakeunlock_2014"
    metadata = base / "metadata.csv"
    candidates = []
    with metadata.open(newline="", encoding="utf-8") as source:
        reader = csv.DictReader(source)
        if not {"file_Name", "subject_ID", "device_Model", "experimentalPosture"} <= set(reader.fieldnames or []):
            raise ValueError("ShakeUnlock metadata contract missing")
        for row in reader:
            if row["device_Model"] in {"GTI9505", "XT1032"} and (
                    row["experimentalPosture"] in {"standing", "sitting"}):
                candidates.append(row)
    if len(candidates) != 580 or len({x["file_Name"] for x in candidates}) != 580:
        raise ValueError("ShakeUnlock historical 580-trial roster incomplete")
    sha = hashlib.sha256()
    label_counts = Counter()
    participants = set()
    repeated_timestamps = 0
    excluded = []
    for item in sorted(candidates, key=lambda x: x["file_Name"]):
        path = base / "acceleration" / item["file_Name"]
        if not path.is_file():
            raise ValueError("ShakeUnlock source log missing: " + path.name)
        previous = -1
        count = 0
        reversed_timestamps = 0
        with path.open(encoding="utf-8") as file:
            for line in file:
                values = line.split()
                if len(values) != 4:
                    raise ValueError("ShakeUnlock 4-column accelerometer schema mismatch")
                stamp = int(values[0])
                vector = [float(n) for n in values[1:]]
                if not all(math.isfinite(v) for v in vector):
                    raise ValueError("ShakeUnlock nonfinite accelerometer sample: " + path.name)
                reversed_timestamps += int(stamp < previous)
                repeated_timestamps += int(stamp == previous)
                previous = stamp
                count += 1
        if count < 20:
            raise ValueError("ShakeUnlock insufficient observed samples: " + path.name)
        sha.update((item["file_Name"] + ":" + digest(path) + "\n").encode())
        if reversed_timestamps:
            excluded.append({"file": path.name,
                             "reason": "nonmonotonic_author_timestamp",
                             "reversals": reversed_timestamps})
            continue
        label_counts[item["experimentalPosture"]] += 1
        participants.add(item["subject_ID"])
    if len(excluded) != 1 or sum(label_counts.values()) != 579:
        raise ValueError("ShakeUnlock expected 579 valid and one nonmonotonic excluded trial")
    return {
        "status": "SCHEMA_VERIFIED_RIGHTS_PENDING",
        "valid_units": sum(label_counts.values()),
        "unit": "observed_posture_labeled_trials",
        "eligible_metrics": ["false_gait_posture_stress_diagnostic"],
        "split": "historical_exposed_development",
        "publisher_url": "https://usmile.at/downloads",
        "license": "not_explicitly_specified_on_publisher_page",
        "redistribution_approved": False,
        "label_counts": dict(label_counts),
        "participant_groups": len(participants),
        "repeated_timestamps": repeated_timestamps,
        "excluded_trials": excluded,
        "metadata_sha256": digest(metadata),
        "ordered_file_hash_manifest_sha256": sha.hexdigest(),
        "reference": "original author sitting/standing posture metadata",
        "limitation": "No independently counted step truth or GNSS; public download and citation requested, but redistribution license unspecified",
    }


def audit_hervanta_archive(data):
    """Admit only three intact author-labeled S1 static smartphone captures.

    Corrupt watch/Xiaomi members stay excluded; never certify the full ZIP.
    """
    archive = data / ASSETS["Hervanta"]
    with ZipFile(archive) as source:
        root = "Android_GNSS_Dataset_Hervanta/"
        readme = source.read(root + "readme.md").decode("utf-8-sig")
        license_text = source.read(root + "LICENSE.txt").decode("utf-8-sig")
        if "S1 - Static acquisition in open-sky environment" not in readme:
            raise ValueError("Hervanta S1 independent stationary description missing")
        if "Creative Commons Attribution 4.0 International Public License" not in license_text:
            raise ValueError("Hervanta license not verified")
        logs = sorted(name for name in source.namelist()
                      if "/S1_static/raw/log_" in name and name.endswith(".txt"))
        if len(logs) != 5:
            raise ValueError("Hervanta static member roster incomplete")
        broken = []
        selected = {}
        for name in logs:
            short = name.rsplit("/", 1)[-1]
            selected_phone = next((phone for phone in
                                  ("GooglePixel7", "OnePlusNord2", "SamsungA52")
                                  if ("log_" + phone + "_") in short), None)
            window = []
            initial = None
            previous = -1
            try:
                with source.open(name) as stream:
                    for row in stream:
                        if not selected_phone or not row.startswith(b"Fix,FLP,"):
                            continue
                        fields = row.decode("utf-8").strip().split(",")
                        if len(fields) < 9:
                            raise ValueError("Hervanta truncated phone fix: " + short)
                        stamp = int(fields[8])
                        if initial is None:
                            initial = stamp
                        if not initial <= stamp <= initial + 60000:
                            continue
                        lat, lon, accuracy = (float(fields[i]) for i in (2, 3, 6))
                        if (stamp < previous or not -90 <= lat <= 90 or
                                not -180 <= lon <= 180 or
                                not math.isfinite(accuracy) or accuracy <= 0):
                            raise ValueError("Hervanta invalid observed FLP field: " + short)
                        previous = stamp
                        window.append(stamp)
                    # Reaching EOF checks that the selected compressed member's CRC matches.
                if selected_phone:
                    if len(window) < 60 or window[-1] - window[0] < 59000:
                        raise ValueError("Hervanta S1 full 60-second phone fix span missing: " + short)
                    selected[selected_phone] = {"member": short,
                                                "member_crc32": source.getinfo(name).CRC,
                                                "observed_fixes_first_60s": len(window)}
            except (BadZipFile, OSError) as error:
                if selected_phone:
                    raise ValueError("Hervanta required static phone member corrupted: " + short) from error
                broken.append(short)
        if len(selected) != 3:
            raise ValueError("Hervanta missing the three primary static phone observations")
    return ready(3, "observed_s1_stationary_phone_60s_windows",
                 ["stationary_false_gps_distance_m"],
                 source_license="CC BY 4.0", reference="author independently stationary S1 open-sky capture scenario",
                 verified_members=selected, excluded_corrupt_members=broken,
                 limitation="Three selected static phones share a stationary-scenario protocol; two other ZIP members are unreadable and cannot be used; no native step or pause truth")


AUDITORS = {
    "Caramaschi": audit_caramaschi,
    "CIOD": audit_ciod,
    "HAR-PMD": lambda d: audit_iod_epochs(d / ASSETS["HAR-PMD"], 52),
    "ADVIO": lambda d: audit_iod_epochs(d / ASSETS["ADVIO"], 8),
    "SHL": audit_shl,
    "TU Wien Walking": audit_tu_wien_walking,
    "TU Wien Cycling": audit_tu_wien_cycling,
    "Oxford WPD": audit_oxford_wpd,
    "ShakeUnlock": audit_shakeunlock,
    "Hervanta": audit_hervanta_archive,
}


def inventory(data):
    results = {}
    for name, relative in ASSETS.items():
        path = data / relative if relative else None
        result = {"status": "NOT_LOCATED", "valid_units": 0,
                  "split": "historical_exposed_development",
                  "source_path": relative, "independent_eligible": False}
        if path is not None and path.exists():
            result["status"] = "PRESENT_UNVERIFIED"
            if name in AUDITORS:
                try:
                    result.update(AUDITORS[name](data))
                except (ValueError, OSError, KeyError, AssertionError) as error:
                    result["status"] = "BLOCKED_VERIFICATION"
                    result["blocker"] = str(error)
        results[name] = result
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--historical-data-root", type=Path, required=True)
    parser.add_argument("--receipt", type=Path, default=ROOT / "tooling/data/adaptive_tracking_candidates/local_inventory_receipt.json")
    parser.add_argument("--update-registry", action="store_true")
    args = parser.parse_args()
    data = args.historical_data_root.resolve()
    if not data.is_dir():
        parser.error("Historical data root does not exist: " + str(data))
    results = inventory(data)
    receipt = {"schema_version": 1, "role": "local_dataset_preparation_only",
               "official_benchmark_executed": False, "dataset_count": len(results),
               "datasets": results}
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.write_text(json.dumps(receipt, indent=2) + "\n")
    if args.update_registry:
        registry = json.loads(REGISTRY.read_text())
        for entry in registry["historical_sources"]:
            entry["local_audit"] = results[entry["dataset"]]
            entry["local_presence"] = results[entry["dataset"]]["status"].lower()
        registry["status"] = "historical_local_audit_completed_new_candidates_unassigned"
        REGISTRY.write_text(json.dumps(registry, ensure_ascii=False, indent=2) + "\n")
    for name, result in results.items():
        print(f"{name}: {result['status']} ({result['valid_units']} {result.get('unit','units')})")
    print(args.receipt)
    return 0


if __name__ == "__main__":
    sys.exit(main())
