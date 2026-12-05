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
from pathlib import Path
import sys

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


AUDITORS = {
    "Caramaschi": audit_caramaschi,
    "CIOD": audit_ciod,
    "HAR-PMD": lambda d: audit_iod_epochs(d / ASSETS["HAR-PMD"], 52),
    "ADVIO": lambda d: audit_iod_epochs(d / ASSETS["ADVIO"], 8),
    "SHL": audit_shl,
    "TU Wien Walking": audit_tu_wien_walking,
    "TU Wien Cycling": audit_tu_wien_cycling,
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
