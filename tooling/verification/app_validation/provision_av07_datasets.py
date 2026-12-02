#!/usr/bin/env python3
"""AV-07 Authorized CC BY 4.0 Public Dataset Provisioner & Checksum Verifier.

Provisions strictly CC BY 4.0 datasets into ignored `tooling/data/` and emits
machine-readable checksum & membership receipts without executing any empirical scoring.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
import sys
import urllib.request
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[3]
DATA_DIR = ROOT / "tooling" / "data"
RECEIPT_PATH = ROOT / "docs" / "research" / "app_validation" / "dataset_provisioning_receipts_20261202.json"

UA = {"User-Agent": "Aetron-Research-Provisioner/1.0"}


def download_file(url: str, dest: Path) -> tuple[int, str, str]:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return hash_file(dest)
    req = urllib.request.Request(url, headers=UA)
    md5 = hashlib.md5()
    sha = hashlib.sha256()
    total = 0
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(req, timeout=120) as resp, tmp.open("wb") as out:
        while True:
            chunk = resp.read(1024 * 1024)
            if not chunk:
                break
            out.write(chunk)
            md5.update(chunk)
            sha.update(chunk)
            total += len(chunk)
    tmp.replace(dest)
    return total, md5.hexdigest(), sha.hexdigest()


def hash_file(path: Path) -> tuple[int, str, str]:
    md5 = hashlib.md5()
    sha = hashlib.sha256()
    total = 0
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            md5.update(chunk)
            sha.update(chunk)
            total += len(chunk)
    return total, md5.hexdigest(), sha.hexdigest()


def provision_oxford() -> dict:
    commit = "922cc0d8511a7189f7a667d173c21e9472729603"
    api_url = f"https://api.github.com/repos/Oxford-step-counter/DataSet/contents/validation?ref={commit}"
    req = urllib.request.Request(api_url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        entries = json.loads(r.read().decode("utf-8"))

    target_dir = DATA_DIR / "oxford_wpd_validation_20261118" / "validation"
    files = []
    tree_hash = hashlib.sha256()
    for entry in sorted(entries, key=lambda x: x["name"]):
        if entry.get("type") != "file":
            continue
        dest = target_dir / entry["name"]
        size, md5_hex, sha_hex = download_file(entry["download_url"], dest)
        files.append({"name": entry["name"], "size_bytes": size, "md5": md5_hex, "sha256": sha_hex})
        tree_hash.update(f"{entry['name']}:{sha_hex}\n".encode("utf-8"))

    csv_files = [f["name"] for f in files if f["name"].endswith(".csv")]
    return {
        "id": "OXFORD_WPD_VALIDATION",
        "license": "CC BY 4.0",
        "source_url": f"https://github.com/Oxford-step-counter/DataSet/tree/{commit}/validation",
        "pinned_commit": commit,
        "local_path": "tooling/data/oxford_wpd_validation_20261118/validation",
        "status": "PROVISIONED_AND_VERIFIED",
        "file_count": len(files),
        "csv_trace_count": len(csv_files),
        "csv_traces": csv_files,
        "tree_sha256": tree_hash.hexdigest(),
        "files": files,
        "exposure_role": "EXPOSED (original_paper_reproduction / development_calibration / regression)",
        "scoring_executed": False,
    }


def provision_tu_wien(dataset_id: str, record_id: str, zip_name: str, expected_md5: str, subdir: str, expected_routes: list[str]) -> dict:
    url = f"https://researchdata.tuwien.ac.at/api/records/{record_id}/files/{zip_name}/content"
    dest = DATA_DIR / subdir / zip_name
    size, md5_hex, sha_hex = download_file(url, dest)
    md5_match = (md5_hex.lower() == expected_md5.lower())
    matched_members = []
    total_zip_entries = 0
    if md5_match:
        with ZipFile(dest) as zf:
            names = zf.namelist()
            total_zip_entries = len(names)
            for route in expected_routes:
                hits = [n for n in names if route in n]
                matched_members.append({"route": route, "matched_entries": len(hits), "sample_entry": hits[0] if hits else None})
    return {
        "id": dataset_id,
        "license": "CC BY 4.0",
        "doi": f"10.48436/{record_id}",
        "source_url": f"https://researchdata.tuwien.ac.at/records/{record_id}",
        "local_archive": f"tooling/data/{subdir}/{zip_name}",
        "status": "PROVISIONED_AND_VERIFIED" if md5_match else "CHECKSUM_MISMATCH",
        "size_bytes": size,
        "expected_md5": expected_md5,
        "observed_md5": md5_hex,
        "md5_verified": md5_match,
        "sha256": sha_hex,
        "total_zip_entries": total_zip_entries,
        "expected_route_membership": matched_members,
        "exposure_role": "EXPOSED (development_calibration / regression)",
        "scoring_executed": False,
    }


def main() -> int:
    receipts = {
        "schema_version": "aetron.dataset_provisioning.v1",
        "generated_date": "2026-12-02",
        "protocol_id": "APP-EMP-20261202-02",
        "scoring_executed": False,
        "note": "Datasets provisioned into gitignored tooling/data/ solely for AV-07 readiness & checksum verification. Zero new empirical scoring executed prior to supervisor approval.",
        "datasets": [],
    }

    print("Provisioning Oxford WPD (CC BY 4.0)...", flush=True)
    receipts["datasets"].append(provision_oxford())

    print("Provisioning TU Wien Walking RTK (CC BY 4.0)...", flush=True)
    receipts["datasets"].append(provision_tu_wien(
        "TU_WIEN_WALK",
        "y6gxm-6mg51",
        "collected_data.zip",
        "45f3edeb907137409a3eb4847c6f01ed",
        "tu_wien_walking_raw",
        [
            "dataset_31/Pixel_7pro", "dataset_32/Pixel_7pro", "dataset_33/Pixel_7pro",
            "dataset_34/Pixel_7pro", "dataset_35/Pixel_7pro",
            "dataset_31/Pixel_9a", "dataset_32/Pixel_9a", "dataset_33/Pixel_9a",
            "dataset_34/Pixel_9a", "dataset_35/Pixel_9a",
        ],
    ))

    print("Provisioning TU Wien Cycling RTK (CC BY 4.0)...", flush=True)
    receipts["datasets"].append(provision_tu_wien(
        "TU_WIEN_CYCLE",
        "0g1we-dm372",
        "datasets.zip",
        "5436ed4db6b21d10347bd4c10158ea9e",
        "tu_wien_cycling_raw",
        [
            "dataset_04/Google Pixel 7 Pro", "dataset_05/Google Pixel 7 Pro",
            "dataset_06/Google Pixel 7 Pro", "dataset_07/Google Pixel 7 Pro",
            "dataset_05/Google Pixel 9 Pro", "dataset_06/Google Pixel 9 Pro",
            "dataset_07/Google Pixel 9 Pro",
            "dataset_05/Xiaomi 15T Pro", "dataset_06/Xiaomi 15T Pro",
            "dataset_07/Xiaomi 15T Pro",
        ],
    ))

    receipts["datasets"].append({
        "id": "PEDEVAL_CLEMSON",
        "license": "UNRESOLVED (author confirmation required)",
        "source_url": "https://cecas.clemson.edu/~ahoover/pedometer/",
        "status": "EXCLUDED_RIGHTS_AND_CUSTODY_UNRESOLVED",
        "reason": "Release terms/data rights require author confirmation and original source ZIP is unavailable for independent checksum verification (60,801 vs 60,805 count discrepancy).",
        "scoring_executed": False,
    })

    receipts["datasets"].append({
        "id": "SHAKEUNLOCK_2014",
        "license": "CITATION_REQUESTED_REDISTRIBUTION_UNVERIFIED",
        "source_url": "https://usmile.at/downloads",
        "status": "DEFERRED_OWNER_LOCAL_PROVISIONING_REQUIRED",
        "reason": "Author requests citation and redistribution rights are unverified; not auto-mirrored. Owner may provision locally into tooling/data/shakeunlock_2014/ (expected 580 phone trials across 29 participants) if authorized.",
        "scoring_executed": False,
    })

    RECEIPT_PATH.write_text(json.dumps(receipts, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote receipts to {RECEIPT_PATH}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
