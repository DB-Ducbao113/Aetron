#!/usr/bin/env python3
"""Acquire unassigned public Zenodo candidates. No extraction, scoring or holdout approval."""
import argparse
import collections
from datetime import date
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
# ExtraSensory is served by its author, not Zenodo. No publisher SHA/MD5 is
# published for these files; record the absence rather than inventing one.
EXTRASENSORY_FILES = {
    "ExtraSensory.per_uuid_features_labels.zip": (
        "https://extrasensory.ucsd.edu/data/primary_data_files/ExtraSensory.per_uuid_features_labels.zip", 225374973),
    "cv5Folds.zip": ("https://extrasensory.ucsd.edu/data/cv5Folds.zip", 10803),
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

def provision_extrasensory(download):
    result = {"id": "EXTRASENSORY", "source": "https://extrasensory.ucsd.edu/",
              "license": "public_download_and_use_with_original_paper_citation",
              "redistribution_rights": "not_verified", "role": "development_candidate_unassigned",
              "ground_truth_verified": False, "replay_verified": False,
              "independent_eligible": False, "scoring_executed": False, "files": []}
    for name, (url, pinned_size) in EXTRASENSORY_FILES.items():
        head = urllib.request.Request(url, headers=UA, method="HEAD")
        with urllib.request.urlopen(head, timeout=30) as response:
            advertised_size = int(response.headers.get("Content-Length", 0))
            etag = response.headers.get("ETag")
            modified = response.headers.get("Last-Modified")
        if advertised_size != pinned_size:
            raise ValueError("ExtraSensory publisher byte size changed: " + name)
        dest = DATA / "EXTRASENSORY" / name
        entry = {"name": name, "url": url, "publisher_size_bytes": pinned_size,
                 "publisher_md5": None, "publisher_sha256": None, "publisher_etag": etag,
                 "publisher_last_modified": modified,
                 "path": str(dest.relative_to(ROOT)), "status": "METADATA_ONLY"}
        if not dest.exists() and download:
            check_ignored(dest)
            dest.parent.mkdir(parents=True, exist_ok=True)
            if shutil.disk_usage(dest.parent).free < pinned_size:
                raise OSError("Insufficient disk space for " + name)
            partial = dest.with_suffix(dest.suffix + ".part")
            check_ignored(partial)
            current = partial.stat().st_size if partial.exists() else 0
            if current >= pinned_size:
                if current != pinned_size:
                    raise ValueError("Oversize partial ExtraSensory download: " + name)
            else:
                headers = dict(UA)
                if current:
                    headers["Range"] = f"bytes={current}-"
                with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=120) as source:
                    if current and (source.status != 206 or
                                    not source.headers.get("Content-Range", "").startswith(
                                        f"bytes {current}-")):
                        raise ValueError("Publisher cannot safely resume from verified offset")
                    with partial.open("ab" if current else "xb") as target:
                        shutil.copyfileobj(source, target, length=1024 * 1024)
            if partial.stat().st_size != pinned_size:
                raise ValueError("Incomplete ExtraSensory download: " + name)
            with zipfile.ZipFile(partial) as archive:
                if archive.testzip() is not None:
                    raise ValueError("ZIP member CRC mismatch: " + name)
            partial.replace(dest)
        if dest.exists():
            if dest.stat().st_size != pinned_size:
                raise ValueError("ExtraSensory local byte size mismatch: " + name)
            entry.update(hashes(dest))
            with zipfile.ZipFile(dest) as archive:
                if archive.testzip() is not None:
                    raise ValueError("ExtraSensory ZIP CRC mismatch: " + name)
            entry["inventory"] = archive_inventory(dest)
            entry["status"] = "LOCAL_SHA256_AND_ZIP_CRC_VERIFIED"
        result["files"].append(entry)
    result["status"] = ("ARCHIVES_VERIFIED_SELF_HASH_SCHEMA_PENDING"
                        if all(x["status"] == "LOCAL_SHA256_AND_ZIP_CRC_VERIFIED" for x in result["files"])
                        else "METADATA_VERIFIED_UNPINNED_HASH")
    return result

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
    parser.add_argument("--dataset", nargs="+", choices=sorted([*RECORDS, "EXTRASENSORY"]), default=["IPIN2021_TRACK3", "IDOL_CMU"])
    parser.add_argument("--download", action="store_true", help="Acquire public unassigned candidate archives, not approved protected holdouts")
    parser.add_argument("--update-registry", action="store_true", help="Copy verified provenance/status to the candidate registry without promoting eligibility")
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
            item = (provision_extrasensory(args.download) if ident == "EXTRASENSORY"
                    else provision(candidates[ident], fetch_metadata(RECORDS[ident]), args.download))
        except Exception as exc:
            item = {"id": ident, "status": "BLOCKED", "error": str(exc),
                    "independent_eligible": False, "scoring_executed": False}
        results.append(item)
        print(ident + ": " + item["status"], flush=True)
        if item["status"] not in {"METADATA_VERIFIED", "ARCHIVES_VERIFIED_SCHEMA_PENDING",
                                  "METADATA_VERIFIED_UNPINNED_HASH",
                                  "ARCHIVES_VERIFIED_SELF_HASH_SCHEMA_PENDING"}:
            failed = True
    receipt = {"schema_version": 1, "scoring_executed": False,
               "existing_data_directories": sorted(p.name for p in (ROOT / "tooling/data").iterdir() if p.is_dir()),
               "datasets": results}
    tmp = out.with_suffix(".tmp")
    check_ignored(tmp)
    tmp.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    tmp.replace(out)
    if args.update_registry:
        for item in results:
            candidate = candidates[item["id"]]
            candidate["acquisition_audit"] = {
                "checked_utc_date": date.today().isoformat(),
                "status": item["status"],
                "record": item.get("record"),
                "doi": item.get("doi"),
                "license": item.get("license"),
                "ground_truth_verified": False,
                "replay_verified": False,
                "independent_eligible": False,
                "files": [{k: f.get(k) for k in (
                    "name", "size_bytes", "publisher_size_bytes", "publisher_md5",
                    "publisher_sha256", "sha256", "status", "publisher_etag",
                    "publisher_last_modified")} for f in item.get("files", [])],
            }
            # Publisher metadata is useful but not equivalent to file-level
            # reference integrity or full application replay admission.
            if item["status"] == "BLOCKED":
                candidate["acquisition_audit"]["error"] = item.get("error")
        CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
    print(out)
    return int(failed)

if __name__ == "__main__":
    sys.exit(main())
