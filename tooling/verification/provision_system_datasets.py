#!/usr/bin/env python3
"""Acquire unassigned public Zenodo candidates. No extraction, scoring or holdout approval."""
import argparse
import collections
import hashlib
import json
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "docs/research/SYSTEM_DATASET_PREPARATION.json"
DATA = ROOT / "tooling/data/adaptive_tracking_candidates"
RECORDS = {
    "IPIN2021_TRACK3": "5948678",
    "IPIN2023_TRACK3": "8362205",
    "IPIN2025_TRACK3": "17087349",
    "IDOL_CMU": "4484093",
    "TAMPERE_NANTES_2024": "12566912",
}
OPEN_LICENSES = {"cc-by-4.0", "cc-by-3.0", "cc0-1.0", "cc-by-sa-4.0"}
UA = {"User-Agent": "Aetron-Dataset-Provisioner/1.0"}

def request(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120)

def fetch_metadata(record):
    with request("https://zenodo.org/api/records/" + record) as response:
        return json.load(response)

def hashes(path):
    md5, sha = hashlib.md5(), hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            md5.update(chunk)
            sha.update(chunk)
    return {"size_bytes": path.stat().st_size, "md5": md5.hexdigest(), "sha256": sha.hexdigest()}

def verified(path, size, md5):
    result = hashes(path)
    if result["size_bytes"] != size or result["md5"] != md5:
        raise ValueError("File differs from publisher size or MD5: " + path.name)
    return result

def archive_inventory(path):
    with zipfile.ZipFile(path) as z:
        entries = [i for i in z.infolist() if not i.is_dir()]
        return {"members": len(entries),
                "extensions": dict(collections.Counter(Path(i.filename).suffix.lower() or "(none)" for i in entries)),
                "uncompressed_bytes": sum(i.file_size for i in entries),
                "encrypted_members": sum(bool(i.flag_bits & 1) for i in entries)}
    # Central-directory metadata only. No protected observations or labels are read.

def check_ignored(path):
    if not path.resolve().is_relative_to(DATA.resolve()):
        raise ValueError("Destination escapes data root")
    proc = subprocess.run(["git", "check-ignore", "-q", str(path)], cwd=ROOT)
    if proc.returncode:
        raise ValueError("Refusing to write non-ignored path: " + str(path))

def provision(candidate, metadata, download):
    dataset_id = candidate["id"]
    record = RECORDS[dataset_id]
    if str(metadata.get("id")) != record:
        raise ValueError("Publisher record ID mismatch")
    info = metadata.get("metadata", {})
    license_data = info.get("license") or {}
    license_id = license_data.get("id", "") if isinstance(license_data, dict) else str(license_data)
    license_id = license_id.lower()
    result = {"id": dataset_id, "record": record, "doi": info.get("doi"),
              "license": license_id, "files": [], "role": "unassigned",
              "ground_truth_verified": False, "replay_verified": False,
              "independent_eligible": False, "scoring_executed": False}
    if license_id not in OPEN_LICENSES or metadata.get("metadata", {}).get("access_right") != "open":
        result["status"] = "RIGHTS_OR_ACCESS_REVIEW_REQUIRED"
        return result
    pins = {item["name"]: item.get("publisher_md5")
            for item in ([candidate["archive"]] if "archive" in candidate else candidate.get("archives", []))}
    files = [f for f in metadata.get("files", []) if f["key"].lower().endswith(".zip")]
    if pins:
        files = [f for f in files if f["key"] in pins]
        if set(pins) != {f["key"] for f in files}:
            raise ValueError("Registered archive missing from publisher record")
    if not files:
        result["status"] = "NO_ZIP_ARCHIVE"
        return result
    for f in files:
        name, size = f["key"], int(f["size"])
        checksum = f.get("checksum", "")
        if Path(name).name != name or not checksum.startswith("md5:"):
            raise ValueError("Unsafe archive name or missing publisher MD5")
        md5 = checksum.split(":", 1)[1].lower()
        if pins.get(name) and pins[name].lower() != md5:
            raise ValueError("Catalogue and current publisher checksum differ: " + name)
        dest = DATA / dataset_id / name
        entry = {"name": name, "publisher_md5": md5, "size_bytes": size,
                 "path": str(dest.relative_to(ROOT)), "status": "METADATA_ONLY"}
        if dest.exists():
            entry.update(verified(dest, size, md5))
            entry["inventory"] = archive_inventory(dest)
            entry["status"] = "ARCHIVE_VERIFIED"
        elif download:
            check_ignored(dest)
            dest.parent.mkdir(parents=True, exist_ok=True)
            if shutil.disk_usage(dest.parent).free < size:
                raise OSError("Insufficient disk space for " + name)
            partial = dest.with_suffix(dest.suffix + ".part")
            check_ignored(partial)
            url = "https://zenodo.org/api/records/" + record + "/files/" + urllib.parse.quote(name, safe="") + "/content"
            try:
                with request(url) as source, partial.open("wb") as target:
                    shutil.copyfileobj(source, target, length=1024 * 1024)
                entry.update(verified(partial, size, md5))
                entry["inventory"] = archive_inventory(partial)
                partial.replace(dest)
            except BaseException:
                partial.unlink(missing_ok=True)
                raise
            entry["status"] = "ARCHIVE_VERIFIED"
        result["files"].append(entry)
    result["status"] = ("ARCHIVES_VERIFIED_SCHEMA_PENDING" if all(f["status"] == "ARCHIVE_VERIFIED" for f in result["files"]) else "METADATA_VERIFIED")
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset", nargs="+", choices=sorted(RECORDS), default=["IPIN2021_TRACK3", "IDOL_CMU"])
    parser.add_argument("--download", action="store_true", help="Acquire public unassigned candidate archives, not approved protected holdouts")
    args = parser.parse_args()
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    candidates = {d["id"]: d for d in catalog["new_or_gap_candidates"]}
    out = DATA / "provisioning_receipt.json"
    check_ignored(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    results = []
    failed = False
    for ident in args.dataset:
        try:
            item = provision(candidates[ident], fetch_metadata(RECORDS[ident]), args.download)
        except Exception as exc:
            item = {"id": ident, "status": "BLOCKED", "error": str(exc),
                    "independent_eligible": False, "scoring_executed": False}
        results.append(item)
        print(ident + ": " + item["status"], flush=True)
        if item["status"] not in {"METADATA_VERIFIED", "ARCHIVES_VERIFIED_SCHEMA_PENDING"}:
            failed = True
    receipt = {"schema_version": 1, "scoring_executed": False,
               "existing_data_directories": sorted(p.name for p in (ROOT / "tooling/data").iterdir() if p.is_dir()),
               "datasets": results}
    tmp = out.with_suffix(".tmp")
    check_ignored(tmp)
    tmp.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    tmp.replace(out)
    print(out)
    return int(failed)

if __name__ == "__main__":
    sys.exit(main())
