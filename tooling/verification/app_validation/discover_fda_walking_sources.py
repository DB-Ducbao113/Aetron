"""Map frozen FDA Walking offers to public raw source file metadata only."""

import argparse
from collections import Counter
import concurrent.futures
import hashlib
import json
from pathlib import Path
import re

from check_independent_custody_metadata import CASES, RESEARCH, SYNAPSE, read, require


RAW_ROOT = "syn51723171"
PHONES = ("iPhone10", "SamsungGalaxyS22")
REFERENCE_IMUS = ("IMU_iPhone10", "IMU_SamsungGalaxyS22")
WALKWAY_FILE_TYPES = ("Contact", "Sensors")


def children(parent):
    request = {
        "parentId": parent,
        "includeTypes": ["file", "folder"],
        "sortBy": "NAME",
        "sortDirection": "ASC",
        "includeTotalChildCount": True,
    }
    members = {}
    while True:
        page = json.loads(read(f"{SYNAPSE}/entity/children", request))
        for entry in page["page"]:
            name = entry["name"]
            require(name not in members, f"Duplicate child name in {parent}: {name}")
            members[name] = (entry["id"], entry["versionNumber"])
        token = page.get("nextPageToken")
        if not token:
            require(len(members) == page["totalChildCount"], f"Incomplete directory: {parent}")
            return members
        request["nextPageToken"] = token


def raw_acquisitions(subject):
    folder_name, (subject_id, _) = subject
    match = re.fullmatch(r"Subject(\d{3})", folder_name)
    require(match is not None, f"Unknown FDA subject folder: {folder_name}")
    participant = f"S{match[1]}"
    acquisitions = {}
    for placement, (placement_id, _) in children(subject_id).items():
        for orientation, (orientation_id, _) in children(placement_id).items():
            match = re.fullmatch(r"Deg_(\d+)", orientation)
            require(match is not None, f"Unknown FDA orientation: {orientation}")
            acquisitions[(participant, placement, int(match[1]))] = orientation_id
    return acquisitions


def offered_acquisitions(fda):
    acquisitions = {}
    groups = {}
    for name, (entity, version) in children(fda["aligned_file_source"]).items():
        match = CASES.fullmatch(name)
        require(match is not None, f"Unknown FDA aligned file name: {name}")
        participant, ios, android, orientation, task = match.groups()
        key = (participant, f"iOS{ios}_ANDROID{android}", int(orientation))
        acquisitions.setdefault(key, {})[task] = [entity, version]
        groups.setdefault(participant, []).append(f"{entity}@{version}")
    require(
        {key: sorted(versions) for key, versions in groups.items()}
        == fda["participant_to_entity_versions"],
        "FDA aligned offer membership differs from the freeze",
    )
    records = [
        {"source_entity": entity, "version": version, "participant_group": participant,
         "ios_placement": placement.removeprefix("iOS").split("_", 1)[0],
         "orientation_deg": orientation, "bout": task}
        for (participant, placement, orientation), offers in acquisitions.items()
        for task, (entity, version) in offers.items()
    ]
    canonical = json.dumps(sorted(records, key=lambda row: row["source_entity"]),
                           sort_keys=True, separators=(",", ":")).encode()
    require(hashlib.sha256(canonical).hexdigest() == fda["canonical_source_metadata_sha256"],
            "FDA aligned offer placement or task differs from the freeze")
    return acquisitions


def source_metadata(entry):
    key, orientation_id, aligned = entry
    participant, placement, orientation = key
    record = {
        "participant_group": participant,
        "placement_pair": placement,
        "orientation_deg": orientation,
        "acquisition_folder": orientation_id,
        "aligned_offerings": aligned,
    }
    if orientation_id is None:
        return {**record, "metadata_error": "No corresponding raw acquisition directory"}
    try:
        folders = children(orientation_id)
        raw_files = {}
        for phone in PHONES:
            file = "AccelerometerUncalibrated.csv"
            raw_files[f"{phone}/{file}"] = children(folders[phone][0])[file]
        for imu in REFERENCE_IMUS:
            [(file, asset)] = children(folders[imu][0]).items()
            raw_files[f"{imu}/{file}"] = asset
        walkway = children(folders["Walkway"][0])
        missing = []
        for file_type in WALKWAY_FILE_TYPES:
            suffix = re.compile(rf"-\s*{file_type}\s*\.txt$", re.IGNORECASE)
            matches = [(name, asset) for name, asset in walkway.items() if suffix.search(name)]
            if not matches:
                missing.append(f"Walkway {file_type}.txt")
                continue
            [(file, asset)] = matches
            raw_files[f"Walkway/{file}"] = asset
        require(all(isinstance(version, int) and version > 0 for _, version in raw_files.values()),
                f"Missing raw file version in {orientation_id}")
    except (KeyError, ValueError) as exc:
        return {**record, "metadata_error": str(exc)}
    if missing:
        record["missing_raw_files"] = missing
    return {**record, "raw_files": raw_files}


def discover(fda):
    subjects = children(RAW_ROOT)
    offers = offered_acquisitions(fda)
    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
        raw = {
            key: directory
            for acquisitions in pool.map(raw_acquisitions, subjects.items())
            for key, directory in acquisitions.items()
        }
        request = [(key, raw.get(key), aligned) for key, aligned in sorted(offers.items())]
        groups = list(pool.map(source_metadata, request))
    complete = [group for group in groups if "raw_files" in group and not group.get("missing_raw_files")]
    return {
        "raw_subject_count": len(subjects),
        "raw_orientation_folder_count": len(raw),
        "aligned_offerings": sum(map(len, offers.values())),
        "offered_acquisition_groups": len(offers),
        "raw_metadata_complete_groups": len(complete),
        "raw_metadata_incomplete_groups": len(groups) - len(complete),
        "aligned_offerings_with_complete_raw_metadata": sum(len(group["aligned_offerings"]) for group in complete),
        "raw_file_versions_identified": sum(len(group.get("raw_files", {})) for group in groups),
        "known_missing_raw_files": dict(Counter(
            file for group in groups for file in group.get("missing_raw_files", [])
        )),
        "sensor_payloads_opened": 0,
        "groups": groups,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="Local metadata receipt path")
    output = parser.parse_args().output
    fda = json.loads((RESEARCH / "closure_independent_membership_20261203.json").read_text())[
        "fda_gait_walking_component_candidate"
    ]
    report = discover(fda)
    data = (json.dumps(report, indent=2, sort_keys=True) + "\n").encode()
    with output.open("xb") as receipt:
        receipt.write(data)
    print(json.dumps({
        **{key: value for key, value in report.items() if key != "groups"},
        "receipt_sha256": hashlib.sha256(data).hexdigest(),
    }, indent=2))
    incomplete = [group for group in report["groups"]
                  if group.get("missing_raw_files") or "metadata_error" in group]
    require(
        len(incomplete) <= 9 and all(
            group["participant_group"] == "S004"
            and group.get("missing_raw_files") == ["Walkway Sensors.txt"]
            for group in incomplete
        ),
        "Unexpected FDA source coverage gaps; inspect the receipt",
    )


if __name__ == "__main__":
    main()
