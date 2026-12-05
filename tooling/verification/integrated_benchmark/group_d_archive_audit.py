"""Reanalyse the exposed Round 1 archive; no inference, input filling or replay."""

import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import subprocess

REPO = Path(__file__).resolve().parents[3]
PIN = "5ce3e8404de5d2a4ab85b13097134c138ec90552"


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def rows(path):
    with path.open() as stream:
        for line in stream:
            yield json.loads(line)


def audit(root):
    published_path = REPO / "docs/research/benchmark_1a_group_a_round1_20261205.json"
    published = json.loads(published_path.read_text())
    proof = published["candidate"]["receipt"]
    manifest = json.loads((root / "input_manifest.json").read_text())
    hashes = {name: sha256(root / name) for name in (
        "post-client.jsonl", "post-results.jsonl", "sensor-input.jsonl", "reference.json")}
    checks = {
        "selected_runtime": proof["runtime_sha"] == PIN,
        "published_results_hash": hashes["post-results.jsonl"] == proof["host_result_sha256"],
        "published_client_hash": hashes["post-client.jsonl"] == published["candidate"]["client_archive_sha256"],
        "published_input_hash": hashes["sensor-input.jsonl"] == proof["input_sha256"],
        "receipt": json.loads((root / "post-receipt.json").read_text()) == proof,
        "reference_hash": hashes["reference.json"] == manifest["reference_sha256"] ==
        "1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff",
    }
    if not all(checks.values()):
        raise ValueError(checks)
    # Product trees, including schema/dependencies, must remain unchanged.
    product = ["lib", "ios", "android", "backend", "packages", "pubspec.yaml", "pubspec.lock"]
    delta = subprocess.check_output(
        ["git", "diff", PIN, "--", *product], cwd=REPO, text=True)
    checks["unchanged_selected_product"] = not delta
    references = json.loads((root / "reference.json").read_text())
    clients = {}
    for row in rows(root / "post-client.jsonl"):
        if row["id"] in clients:
            raise ValueError("Duplicate client ID")
        clients[row["id"]] = row["client"]
    groups = defaultdict(Counter)
    availability = defaultdict(Counter)
    seen = set()
    for row in rows(root / "post-results.jsonl"):
        key = row["id"]
        if key in seen or key not in references:
            raise ValueError("Unexpected or duplicate result ID")
        seen.add(key)
        client, worker = row["client"], row["worker"]
        if client != clients[key]:
            raise ValueError("Published result changed the Isar client")
        mode = key.removeprefix("aux/").split("/")[0]
        count = groups[mode]
        count["sessions"] += 1
        count["isar_readback"] += client["storage"] == "isar_readback"
        count["distance_agreement_1mm"] += abs(client["distance_m"] - worker["distance_m"]) <= 0.001
        for field in ("duration_s", "moving_s", "steps", "calories_kcal"):
            count[field + "_agreement"] += client[field] == worker[field]
        coverage = client["coverage"]
        count["exact_active_partition"] += coverage["elapsed_active_ms"] == sum(
            coverage[field] for field in ("supported_moving_ms", "confirmed_stationary_ms", "unknown_active_ms"))
        for field in ("calories", "distance", "moving_speed", "moving_pace"):
            availability[mode + "/" + field][coverage["metric_availability"][field]] += 1
        availability[mode + "/alignment"][coverage["distance_time_alignment"]] += 1
        count["owner_mass_missing"] += coverage["weight_kg_used"] is None
        count["energy_basis_unavailable"] += coverage["energy_basis"] == "unavailable"
        count["zero_kcal_sentinel"] += client["calories_kcal"] == 0 and coverage["metric_availability"]["calories"] == "unavailable"
        count["confirmed_zero_kcal"] += coverage["metric_availability"]["calories"] == "confirmed_zero"
        count["positive_distance_without_energy"] += client["distance_m"] > 0 and coverage["metric_availability"]["calories"] == "unavailable"
        count["raw_audit_distance_differs_over_1mm"] += abs(
            worker["reconciliation"].get("server_raw_distance_km", worker["distance_m"] / 1000) * 1000 - client["distance_m"]) > 0.001
    checks["complete_unique_roster"] = seen == references.keys() == clients.keys() and len(seen) == 1752
    checks["mode_roster"] = {m: c["sessions"] for m, c in groups.items()} == {"walking": 1044, "running": 680, "cycling": 28}
    for field in ("isar_readback", "distance_agreement_1mm", "duration_s_agreement",
                  "moving_s_agreement", "steps_agreement", "calories_kcal_agreement", "exact_active_partition"):
        checks[field] = all(c[field] == c["sessions"] for c in groups.values())
    if not all(checks.values()):
        raise ValueError(checks)
    return {
        "scope": "Reanalysis of existing development outputs; not a new Benchmark 1A run",
        "runtime_sha": PIN, "published_round1_sha256": sha256(published_path),
        "archive_sha256": hashes, "checks": checks,
        "by_activity": dict(groups), "availability": dict(availability),
        "limitations": [
            "Integer worker time and kcal agreement does not prove exact-ms replay or physiological accuracy.",
            "Archive exports omit full worker coverage, energy provenance and segment audits; use focused contracts for these.",
            "No labeled workout-validity or calorimetry reference; false acceptance/rejection and calorie error unavailable.",
            "Raw-audit/client differences are diagnostics, not proof either is physically correct.",
        ],
        "protected_payloads_opened": 0, "benchmark_1b": "SEALED", "benchmark_2": "NOT TESTED",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_text(json.dumps(audit(args.archive), indent=2, sort_keys=True, allow_nan=False) + "\n")
