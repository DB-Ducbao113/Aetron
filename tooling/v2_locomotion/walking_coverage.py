"""Read-only coverage and custody checks. Never reads protected sensor blobs."""

import hashlib
import json
import platform
import subprocess
from collections import Counter
from pathlib import Path

import joblib
import numpy as np
import scipy
import sklearn

from .p17_faithful_reproduction import HOP_N, PURITY_THRESHOLD, SAMPLE_HZ, WINDOW_N
from .run_empirical_dev_val import _read_citius_csv, _read_citius_gt_binary

REPORT = Path("docs/research/v2_locomotion")
DATA = Path("tooling/data")
SPLITS = DATA / "v2_datasets"
CITIUS = SPLITS / "citius_dev_val/DATA"
SHAKE = DATA / "shakeunlock_2014"


def load_json(name):
    return json.loads((REPORT / name).read_text(encoding="utf-8"))


def git(repository, *args):
    return subprocess.check_output(["git", "-C", str(repository), *args])


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def recording_windows(directory):
    channel_paths = {
        channel: list(directory.glob(f"*@{channel}.csv"))
        for channel in ("main_ACC", "main_GYRO", "GTBinary")
    }
    missing = [channel for channel, paths in channel_paths.items() if not paths]
    if missing:
        return {"excluded": "Missing " + ", ".join(missing)}
    if any(len(paths) != 1 for paths in channel_paths.values()):
        raise ValueError(f"Ambiguous channels in {directory}")
    acc, _ = _read_citius_csv(channel_paths["main_ACC"][0])
    gyro, _ = _read_citius_csv(channel_paths["main_GYRO"][0])
    reference, labels = _read_citius_gt_binary(channel_paths["GTBinary"][0])
    counts = dict(acc=len(acc), gyro=len(gyro), gt_binary=len(reference))
    if len(acc) < WINDOW_N or len(gyro) < 50 or len(reference) < 50:
        return {"sample_counts": counts, "excluded": "Below loader sample minimum (250 ACC, 50 GYRO, 50 GTBinary)"}
    span = acc[-1] - acc[0]
    scale = (1e9 if span > 1e8 else 1e3) if span > 1e6 else 1
    start = max(acc[0], gyro[0], reference[0]) / scale
    stop = min(acc[-1], gyro[-1], reference[-1]) / scale
    if stop - start < WINDOW_N / SAMPLE_HZ:
        return {"sample_counts": counts, "overlap_seconds": stop - start,
                "excluded": "Shared ACC/GYRO/GTBinary overlap below 2.5 seconds"}
    grid = np.arange(start, stop, 1 / SAMPLE_HZ, dtype=np.float64)
    if len(grid) < WINDOW_N:
        return {"sample_counts": counts, "excluded": "Fewer than 250 shared grid points"}
    labels = np.interp(grid, reference / scale, labels) >= 0.5
    fractions = np.array([labels[i:i + WINDOW_N].mean()
                          for i in range(0, len(grid) - WINDOW_N + 1, HOP_N)])
    pure = np.maximum(fractions, 1 - fractions) >= PURITY_THRESHOLD
    return {"all_windows": len(fractions), "pure75_windows": int(pure.sum()),
            "pure75_nonwalking": int((pure & (fractions < 0.5)).sum())}


def citius_receipt():
    manifest = load_json("CITIUS_SPLIT_CUSTODY_MANIFEST_20261202.json")
    repository = SPLITS / "citius_walking_recognition"
    revision = git(repository, "rev-parse", "HEAD").decode().strip()
    assert revision == manifest["pinned_git_commit"]
    by_recording = {}
    for entry in git(repository, "ls-tree", "-rz", revision, "DATA").decode().split("\0"):
        if not entry:
            continue
        metadata, path = entry.split("\t")
        directory, filename = path.removeprefix("DATA/").rsplit("/", 1)
        by_recording.setdefault(directory, {})[filename] = metadata.split()[2]
    assert len(by_recording) == 142
    known_users = set()
    receipts = {}
    matched_files = []
    mismatches = []
    absent = Counter()
    for name, split in manifest["splits"].items():
        records = split["recordings"]
        users = {rec.split("/")[1] for rec in records}
        assert users == set(split["participants"]) and len(users) == split["participant_count"]
        assert not (known_users & users)
        known_users.update(users)
        expanded = {rec: [leaf for leaf in by_recording
                          if leaf == rec or leaf.startswith(rec + "/")] for rec in records}
        leaves = [leaf for group in expanded.values() for leaf in group]
        assert len(leaves) == len(set(leaves))
        assert set(leaves) == {leaf for leaf in by_recording if leaf.split("/")[1] in users}
        files = sum(len(by_recording[rec]) for rec in leaves)
        assert files == split["file_count"] and len(records) == split["recording_count"]
        if name == "protected_z3":
            assert len(leaves) == len(records)
            receipts[name] = {"participants": len(users), "recordings": len(records),
                              "tree_entries": files, "payload_files_read": 0}
            continue
        loaded = {}
        excluded = {}
        matched = 0
        for rec in leaves:
            directory = CITIUS / rec.replace(":", "_")
            expected = {k.replace(":", "_"): (k, v) for k, v in by_recording[rec].items()}
            available = {path.name: path for path in directory.iterdir() if path.is_file()} if directory.exists() else {}
            for name_in_cache, (upstream, oid) in expected.items():
                path = available.get(name_in_cache)
                if path is None:
                    absent[upstream.split("@")[-1]] += 1
                    continue
                blob = path.read_bytes()
                observed = hashlib.sha1(f"blob {len(blob)}\0".encode() + blob).hexdigest()
                if oid == observed:
                    matched_files.append(f"{rec}/{upstream}\t{hashlib.sha256(blob).hexdigest()}")
                    matched += 1
                else:
                    mismatches.append({"file": f"{rec}/{upstream}", "status": "Git blob mismatch"})
        for rec in records:
            directory = CITIUS / rec.replace(":", "_")
            if rec not in by_recording:
                child_count = len(expanded[rec])
                excluded[rec] = {"excluded": "Manifest entry is a parent directory. "
                                 "The nonrecursive loader found no immediate sensor files.",
                                 "nested_recording_count": child_count,
                                 "nested_recording_directories": sorted(expanded[rec])}
                continue
            result = recording_windows(directory)
            (excluded if "excluded" in result else loaded)[rec] = result
        receipts[name] = {
            "participants_offered": len(users), "recordings_offered": len(records),
            "canonical_recording_directories": len(leaves),
            "participants_loaded": len({rec.split("/")[1] for rec in loaded}),
            "recordings_loaded": len(loaded), "recordings_all_window_eligible": len(loaded),
            "recordings_pure75_eligible": sum(row["pure75_windows"] > 0 for row in loaded.values()),
            "recordings_excluded": len(excluded), "offered_source_files": files,
            "cached_files_matching_pinned_git_blob": matched,
            "all_windows": sum(row["all_windows"] for row in loaded.values()),
            "pure75_windows": sum(row["pure75_windows"] for row in loaded.values()),
            "pure75_nonwalking": sum(row["pure75_nonwalking"] for row in loaded.values()),
            "exclusions": excluded,
        }
    protected_users = set(manifest["splits"]["protected_z3"]["participants"])
    assert not any(path.name in protected_users for path in CITIUS.glob("*/*"))
    aggregate = "\n".join(sorted(matched_files)) + "\n"
    return {"revision": revision, "splits": receipts,
            "matching_file_sha256_index_digest": hashlib.sha256(aggregate.encode()).hexdigest(),
            "source_files_absent_in_scoped_cache_by_suffix": dict(sorted(absent.items())),
            "cache_git_blob_mismatches": mismatches}


def verify_files(root_paths, fingerprints):
    result = {}
    for name, expected in fingerprints.items():
        path = root_paths / expected.get("path", name)
        observed = {"bytes": path.stat().st_size, "sha256": sha256(path)}
        assert observed == {k: expected[k] for k in observed}, f"Fingerprint mismatch: {name}"
        result[name] = observed
    return result


def main():
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    motion = load_json("MOTIONSENSE_SPLIT_CUSTODY_MANIFEST_20261202.json")
    motion_root = SPLITS / "motionsense"
    motion_rev = git(motion_root, "rev-parse", "HEAD").decode().strip()
    assert motion_rev == motion["pinned_git_commit"]
    freeze = load_json("v2_manifest_20261202.json")
    shake_inputs = ("acceleration.7z", "metadata.csv", "gyroscope.7z", "metadata_gyroscope.csv")
    receipt = {
        "citius": citius_receipt(),
        "motionsense": {"revision": motion_rev, "archives": verify_files(
            motion_root / "data", motion["archive_checksums"]), "archive_members_opened": 0},
        "shakeunlock": {name: {"bytes": (SHAKE / name).stat().st_size,
                              "sha256": sha256(SHAKE / name)} for name in shake_inputs},
        "versions": dict(python=platform.python_version(), numpy=np.__version__,
                         scipy=scipy.__version__, sklearn=sklearn.__version__, joblib=joblib.__version__),
        "frozen_models": verify_files(Path("."), freeze["frozen_model_hashes"]),
        "scoring_source_sha256": {name: sha256(Path(__file__).with_name(name)) for name in
                                  ("run_empirical_dev_val.py", "p17_faithful_reproduction.py")},
    }
    baseline = json.loads(Path("docs/research/p0_evidence_20261130.json").read_text(encoding="utf-8"))
    for name in shake_inputs[:2]:
        assert receipt["shakeunlock"][name] == baseline["input_files"][f"tooling/data/shakeunlock_2014/{name}"]
    assert receipt["versions"] == dict(python="3.11.15", numpy="2.4.6", scipy="1.17.1",
                                       sklearn="1.9.1", joblib="1.6.0")
    for name, digest in receipt["scoring_source_sha256"].items():
        assert digest == freeze["artifact_fingerprints"][f"tooling/v2_locomotion/{name}"]
    oxford = DATA / "oxford_wpd_validation_20261118/validation"
    prior_oxford = next(tree for tree in baseline["input_trees"] if tree["path"] == oxford.as_posix())
    oxford_files = sorted(oxford.glob("*.csv"))
    oxford_index = "".join(f"{sha256(path)}  {path.relative_to(oxford).as_posix()}\n"
                           for path in oxford_files)
    oxford_digest = hashlib.sha256(oxford_index.encode()).hexdigest()
    assert oxford_digest == prior_oxford["tree_sha256"] and len(oxford_files) == prior_oxford["files"]
    receipt["oxford_wpd"] = {"accelerometer_only_csv_files": len(oxford_files),
                             "tree_sha256": oxford_digest, "compatible_with_frozen_models": False}
    args.output.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
