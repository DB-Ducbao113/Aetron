"""Recheck the protected cohort registrations using publisher metadata only."""

import hashlib
import json
import re
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import Request, urlopen

RESEARCH = Path(__file__).resolve().parents[3] / "docs" / "research"
SYNAPSE = "https://repo-prod.prod.sagebase.org/repo/v1"
CITIUS = "https://gitlab.citius.gal/api/v4/projects/1369"
CASES = re.compile(r"(S\d{3})_iOS(back|thigh)_ANDROID(back|thigh)_(\d+)deg_(curve|straight)\.csv")
FDA_CODE_REV = "1bc52d3d3c23b5bf61dc912efb92dd9566a1fab8"
FDA_CODE_HASH = "ec9ef1099108865aa76d9b9cb47710f27cfb7810614867469511ce7e667744f4"


def read(url, request=None):
    kwargs = ({"data": json.dumps(request).encode(), "headers": {"Content-Type": "application/json"}}
              if request is not None else {})
    with urlopen(Request(url, **kwargs), timeout=15) as response:
        body = response.read(262145)
    if len(body) > 262144:
        raise ValueError(f"Unexpectedly large metadata response from {url}")
    return body


def require(condition, problem):
    if not condition:
        raise ValueError(problem)


def check_fda(source):
    folder = source["aligned_file_source"]
    require(json.loads(read(f"{SYNAPSE}/entity/{folder}"))["etag"] == source["folder_metadata_etag"],
            "FDA folder metadata changed")
    for key, etag in source["publisher_metadata_snapshots"].items():
        wiki = key.split("_")[-2]
        meta = json.loads(read(f"{SYNAPSE}/entity/{source['synapse_project']}/wiki/{wiki}"))
        require(meta["etag"] == etag, f"FDA wiki changed: {wiki}")
        if wiki == "623160":
            for clause in ("must register for a Synapse account", "may not be redistributed"):
                require(clause in meta["markdown"], "FDA access terms changed")
    request = {"parentId": folder, "includeTypes": ["file"], "sortBy": "NAME", "sortDirection": "ASC",
               "includeTotalChildCount": True}
    records, groups, pages = [], {}, 0
    while True:
        response = json.loads(read(f"{SYNAPSE}/entity/children", request))
        pages += 1
        for entry in response["page"]:
            subject, ios, android, degree, bout = CASES.fullmatch(entry["name"]).groups()
            require(ios != android, "FDA placement pairing changed")
            entity, version = entry["id"], entry["versionNumber"]
            records.append({"source_entity": entity, "version": version, "participant_group": subject,
                            "ios_placement": ios, "orientation_deg": int(degree), "bout": bout})
            groups.setdefault(subject, []).append(f"{entity}@{version}")
        if not response.get("nextPageToken"):
            break
        request["nextPageToken"] = response["nextPageToken"]
        require(pages <= source["source_entity_versions"], "FDA listing pagination did not finish")
    canonical = json.dumps(sorted(records, key=lambda row: row["source_entity"]),
                           sort_keys=True, separators=(",", ":")).encode()
    require(hashlib.sha256(canonical).hexdigest() == source["canonical_source_metadata_sha256"],
            "FDA roster or stratum metadata changed")
    require({key: sorted(ids) for key, ids in groups.items()} == source["participant_to_entity_versions"],
            "FDA participant membership changed")
    url = ("https://raw.githubusercontent.com/dbp-osel/wearables-for-gait-synchronized-smartphone-imu-and-walkway-data/"
           f"{FDA_CODE_REV}/Sync_All_Data.m")
    require(hashlib.sha256(read(url)).hexdigest() == FDA_CODE_HASH, "FDA alignment code changed")
    return {"listing_pages": pages, "versioned_file_entities": len(records), "participant_groups": len(groups)}


def citius_reserved_tree(pin, protected):
    query = {"ref": pin, "path": "DATA", "recursive": "true", "per_page": 100}
    parent_ids = set(protected["participants"])
    observed_recordings, observed_files = set(), set()
    for page in range(1, 101):
        url = f"{CITIUS}/repository/tree?{urlencode({**query, 'page': page})}"
        entries = json.loads(read(url))
        for item in entries:
            _, *path = item["path"].split("/")
            if len(path) < 2 or path[1] not in parent_ids:
                continue
            if item["type"] == "tree" and len(path) == 4:
                observed_recordings.add("/".join(path))
            elif item["type"] == "blob":
                observed_files.add((item["path"], item["id"]))
        if len(entries) < 100:
            break
    else:
        raise ValueError("CiTIUS tree pagination did not finish")
    require(observed_recordings == set(protected["recordings"]) and len(observed_files) == protected["file_count"],
            "CiTIUS reserved publisher tree differs from the split")
    canonical = json.dumps(sorted(observed_files), separators=(",", ":")).encode()
    return {"reserved_file_entries": len(observed_files), "reserved_git_path_and_blob_sha256": hashlib.sha256(canonical).hexdigest()}


def check_v2(reservations):
    report = {}
    for entry in reservations:
        path, _ = entry["membership"].split("#")
        freeze = json.loads((RESEARCH / path).read_text())
        pin = freeze["pinned_git_commit"]
        splits = freeze["splits"]
        pool = {name: set(split["participants"]) for name, split in splits.items()}
        require(pin == entry["version"] and all(len(pool[name]) == split["participant_count"]
                                                 for name, split in splits.items()), f"V2 source pin or split changed: {path}")
        require(sum(map(len, pool.values())) == len(set.union(*pool.values()))
                and len(pool["protected_z3"]) == entry["participants"], f"V2 split leakage: {path}")
        if freeze["dataset_id"] == "CITIUS_WALKING_RECOGNITION":
            commit = json.loads(read(f"{CITIUS}/repository/commits/{pin}"))
            require(commit["id"] == pin, "CiTIUS publisher commit differs")
            readme = read(f"{CITIUS}/repository/files/README.md/raw?ref={pin}").decode()
            require("Creative Commons Attribution 4.0 International License" in readme, "CiTIUS terms changed")
            protected = splits["protected_z3"]
            require(len(set(protected["recordings"])) == entry["recordings"]
                    and protected["file_count"] == entry["file_entries"], "CiTIUS protected roster changed")
            report[freeze["dataset_id"]] = {"commit": pin, "participant_split_counts": {k: len(v) for k, v in pool.items()},
                                            "reserved_recording_paths": len(protected["recordings"]),
                                            **citius_reserved_tree(pin, protected)}
        elif freeze["dataset_id"] == "MOTIONSENSE":
            tree = json.loads(read(f"https://api.github.com/repos/mmalekzadeh/motion-sense/git/trees/{pin}?recursive=1"))
            require(tree["sha"] == pin and not tree["truncated"], "MotionSense tree identity differs")
            files = {item["path"]: item["sha"] for item in tree["tree"]}
            require(files["LICENSE"] == "9d0b236991758492d90f0fe4931f6aae14dc6a9d", "MotionSense license blob changed")
            report[freeze["dataset_id"]] = {
                "commit": pin, "participant_split_counts": {k: len(v) for k, v in pool.items()},
                "archive_git_blob_ids": {archive: files[f"data/{archive}"] for archive in freeze["archive_checksums"]},
            }
        else:
            raise ValueError(f"Unrecognized reserved dataset: {path}")
    return report


if __name__ == "__main__":
    closure = json.loads((RESEARCH / "closure_independent_membership_20261203.json").read_text())
    require(closure["protected_evaluation"]["approved_exact_members"] == [], "Protected roster was opened")
    print(json.dumps({"fda": check_fda(closure["fda_gait_walking_component_candidate"]),
                      "v2": check_v2(closure["immutable_reserved_metadata"]),
                      "approved_protected_members": 0, "payloads_opened": 0, "scores_generated": 0}, indent=2))
