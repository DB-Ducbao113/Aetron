"""Prepare a sealed, metadata-only FDA Walking custodian handoff."""

import argparse
import hashlib
import json
from collections import defaultdict
from pathlib import Path
import re

from check_independent_custody_metadata import RESEARCH, require


RAW_FILE_ROLES = {
    "raw_iphone_accelerometer": r"iPhone10/AccelerometerUncalibrated\.csv",
    "raw_android_accelerometer": r"SamsungGalaxyS22/AccelerometerUncalibrated\.csv",
    "iphone_reference_imu": r"IMU_iPhone10/[^/]+\.txt",
    "android_reference_imu": r"IMU_SamsungGalaxyS22/[^/]+\.txt",
    "walkway_contact": r"Walkway/[^/]+-\s*contact\s*\.txt",
    "walkway_sensors": r"Walkway/[^/]+-\s*sensors\s*\.txt",
}
PLACEMENTS = {"iOSback_ANDROIDthigh": "back", "iOSthigh_ANDROIDback": "thigh"}


def asset_version(asset):
    entity, version = asset
    require(re.fullmatch(r"syn\d+", entity) and type(version) is int and version > 0,
            "Invalid Synapse asset version")
    return entity, version


def classify_files(raw_files):
    roles = {}
    for path, asset in raw_files.items():
        matches = [role for role, pattern in RAW_FILE_ROLES.items()
                   if re.fullmatch(pattern, path, re.IGNORECASE)]
        require(len(matches) == 1 and matches[0] not in roles, f"Unexpected or duplicate raw file role: {path}")
        asset_version(asset)
        roles[matches[0]] = asset
    return roles


def prepare_handoff(receipt, freeze):
    """Separate public accession references by information role without fetching assets."""
    require(receipt["sensor_payloads_opened"] == 0, "Expected a metadata-only receipt")
    observations, references, blocked = [], [], []
    acquisition_ids, raw_asset_ids = set(), set()
    aligned_records, group_membership = [], defaultdict(list)
    for group in receipt["groups"]:
        participant = group["participant_group"]
        acquisition = group["acquisition_folder"]
        placement = PLACEMENTS[group["placement_pair"]]
        orientation = group["orientation_deg"]
        offerings = group["aligned_offerings"]
        require(re.fullmatch(r"syn\d+", acquisition) and acquisition not in acquisition_ids,
                "Invalid or duplicate FDA acquisition folder")
        acquisition_ids.add(acquisition)
        require(offerings and set(offerings) <= {"straight", "curve"}, "Unexpected FDA task")
        for task, asset in offerings.items():
            entity, version = asset_version(asset)
            group_membership[participant].append(f"{entity}@{version}")
            aligned_records.append({
                "source_entity": entity, "version": version, "participant_group": participant,
                "ios_placement": placement, "orientation_deg": orientation, "bout": task,
            })
        roles = classify_files(group["raw_files"])
        for entity, _ in roles.values():
            require(entity not in raw_asset_ids, f"Raw asset reuse across roles or acquisitions: {entity}")
            raw_asset_ids.add(entity)
        shared = {"acquisition_folder": acquisition, "participant_group": participant}
        missing_roles = set(RAW_FILE_ROLES) - roles.keys()
        if missing_roles:
            require(missing_roles == {"walkway_sensors"}
                    and group.get("missing_raw_files") == ["Walkway Sensors.txt"],
                    "Unexpected missing raw file role")
            blocked.append({**shared, "aligned_offerings": offerings,
                            "reason": "missing_walkway_sensors_metadata"})
            continue
        require(not group.get("missing_raw_files"), "Receipt contradicts resolved raw file roles")
        iphone = roles.pop("raw_iphone_accelerometer")
        observations.append({**shared, "raw_iphone_accelerometer": iphone})
        references.append({**shared, "aligned_offerings": offerings, "raw_support_files": roles})

    canonical = json.dumps(sorted(aligned_records, key=lambda row: row["source_entity"]),
                           sort_keys=True, separators=(",", ":")).encode()
    require(
        {key: sorted(ids) for key, ids in group_membership.items()} == freeze["participant_to_entity_versions"]
        and len(aligned_records) == freeze["source_entity_versions"]
        and len(group_membership) == freeze["publisher_participant_groups"]
        and hashlib.sha256(canonical).hexdigest() == freeze["canonical_source_metadata_sha256"],
        "FDA offer does not match the frozen membership and strata",
    )
    return observations, references, blocked


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("metadata_receipt", type=Path)
    parser.add_argument("--output", required=True, type=Path, help="New file in a custodian-controlled directory")
    args = parser.parse_args()
    closure = json.loads((RESEARCH / "closure_independent_membership_20261203.json").read_text())
    metadata = args.metadata_receipt.read_bytes()
    observations, references, blocked = prepare_handoff(
        json.loads(metadata), closure["fda_gait_walking_component_candidate"],
    )
    summary = {
        "metadata_complete_groups": len(observations),
        "metadata_blocked_groups": len(blocked),
        "metadata_complete_aligned_offerings": sum(len(row["aligned_offerings"]) for row in references),
        "metadata_blocked_aligned_offerings": sum(len(row["aligned_offerings"]) for row in blocked),
        "approved_members": 0, "payloads_opened": 0, "masks_generated": 0, "scores_generated": 0,
    }
    package = {
        "protocol_id": closure["protocol_id"],
        "status": "PUBLIC_METADATA_ONLY_NOT_AUTHORIZED",
        "source_receipt_sha256": hashlib.sha256(metadata).hexdigest(),
        "custodian_observation_source_plan": observations,
        "custodian_reference_source_plan": references,
        "metadata_blocked_acquisitions": blocked,
        "summary": summary,
    }
    data = (json.dumps(package, indent=2, sort_keys=True) + "\n").encode()
    with args.output.open("xb") as output:
        output.write(data)
    print(json.dumps({**summary, "handoff_sha256": hashlib.sha256(data).hexdigest()}, indent=2))


if __name__ == "__main__":
    main()
