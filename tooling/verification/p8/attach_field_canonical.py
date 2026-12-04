"""Attach a qualified disposable canonical readback to a private field export."""

import argparse
from ipaddress import IPv4Address, IPv4Network
from pathlib import Path
import re
from urllib.parse import urlsplit

from p8_evidence import digest, read_json, write_new


def private_origin(value):
    if not isinstance(value, str):
        return False
    try:
        origin = urlsplit(value)
        address = IPv4Address(origin.hostname)
        return (
            origin.scheme in {"http", "https"} and not origin.path and not origin.query
            and not origin.fragment and origin.username is None
            and (origin.port is None or origin.port > 0)
            and any(address in IPv4Network(network) for network in
                    ("127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))
        )
    except ValueError:
        return False


def attach_canonical(export, source, backend_receipt, worker_source):
    original = read_json(export / "client.json")
    raw = read_json(export / "raw.json")
    backend = read_json(backend_receipt)
    row = read_json(source)
    client_sha = digest(export / "client.json")
    worker_sha = digest(worker_source)
    if (
        original.get("origin") != "field_client_before_sync"
        or raw.get("origin") != "field_isar_raw_observations"
        or raw.get("client_sha256") != client_sha
    ):
        raise ValueError("Original client and raw field exports do not match")
    if (
        backend.get("environment") != "disposable_local"
        or not private_origin(original.get("supabase_origin"))
        or backend.get("supabase_origin") != original.get("supabase_origin")
        or backend.get("supabase_origin") != raw.get("supabase_origin")
        or backend.get("worker_source_sha256") != worker_sha
        or not re.fullmatch(r"[0-9]{12}", str(backend.get("migration_version", "")))
    ):
        raise ValueError("Disposable backend receipt or worker pin does not match")
    claim = original.get("client_research_result_json")
    if (
        not isinstance(claim, dict) or claim.get("version") != 1
        or row.get("id") != original.get("workout_id")
        or row.get("id") != raw.get("workout_id")
        or row.get("id") != claim.get("session_id")
        or row.get("user_id") != original.get("user_id")
        or row.get("user_id") != raw.get("user_id")
        or row.get("activity_type") != claim.get("activity_type")
        or row.get("mode") != claim.get("mode")
        or row.get("processing_status") != "client_finalized"
        or type(row.get("metrics_version")) is not int
        or row["metrics_version"] < 2
        or row.get("client_research_result_json") != claim
    ):
        raise ValueError("Canonical readback and original workout identity or claim differ")
    write_new(export / "canonical.json", {
        "export_version": 1,
        "origin": "field_disposable_server_canonical",
        "workout_id": row["id"],
        "user_id": row["user_id"],
        "client_sha256": client_sha,
        "raw_sha256": digest(export / "raw.json"),
        "readback_sha256": digest(source),
        "backend": backend,
        "canonical_result": {
            key: value for key, value in row.items() if key != "client_research_result_json"
        },
    })


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path, help="Private folder containing client.json and raw.json")
    parser.add_argument("row", type=Path, help="One authorized disposable workout row in JSON")
    parser.add_argument("backend_receipt", type=Path, help="Disposable migration and worker receipt")
    parser.add_argument("worker_source", type=Path, help="Pinned worker entry point used by the disposable fixture")
    args = parser.parse_args()
    attach_canonical(args.export, args.row, args.backend_receipt, args.worker_source)
