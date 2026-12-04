"""Audit inactive factors against the frozen roster and complete result rows."""

import argparse
from collections import Counter, defaultdict
import gzip
from hashlib import sha256
from itertools import combinations
import json
from pathlib import Path

from exhaustive_primary import EXPERIMENT_RUNTIME, PRIMARY, RESEARCH, digest, load
from exhaustive_run import registry, source_hash


IGNORED_COMPARISON_FIELDS = {"configuration_id", "host_record_save_us"}
PROOF_ADAPTER_SHA256 = "61e7295f2b7e808b9d9a0642798b73c3df88fdf505bf9cff0f7649f90b410374"
RULES = {
    "walking_length_without_height": ("walking", "length", {}),
    "running_length_without_height": ("running", "length", {}),
    "running_cadence_without_native_steps": ("running", "cadence", {}),
    "running_lane_without_native_steps": ("running", "lane", {}),
    "walking_native_cadence": ("walking", "cadence", {"detector": "native"}),
    "walking_oxford_cadence": ("walking", "cadence", {"detector": "oxford"}),
    "walking_streaming_oxford_cadence": ("walking", "cadence", {"detector": "oxford_stream"}),
}


def cohort_facts(path, manifest, expected):
    sensor_digest, ids, facts = sha256(), [], Counter()
    with path.open("rb") as stream:
        for line in stream:
            sensor_digest.update(line)
            row = json.loads(line)
            ids.append(row["id"])
            facts["workouts_with_profile_height"] += row.get("height_cm") is not None
            facts["workouts_with_step_samples"] += any(event[1] == "steps" for event in row["events"])
    if (sensor_digest.hexdigest() != manifest["input_sha256"]
            or sha256("\n".join(ids).encode()).hexdigest() != manifest["ids_sha256"]
            or len(ids) != expected or len(set(ids)) != expected):
        raise ValueError(f"Input roster differs from the freeze: {path}")
    return dict(facts), set(ids)


def equivalence_groups(rows, excluded, condition):
    groups = defaultdict(list)
    for cell in rows:
        if all(cell[key] == value for key, value in condition.items()):
            key = tuple(sorted((key, value) for key, value in cell.items() if key not in excluded | {"id"}))
            groups[key].append(cell["id"])
    return list(groups.values())


def row_fingerprints(row):
    return {
        field: sha256(json.dumps(value, sort_keys=True, allow_nan=False, separators=(",", ":")).encode()).hexdigest()
        for field, value in row.items() if field not in IGNORED_COMPARISON_FIELDS
    }


def row_evidence(row):
    client, worker = row.get("client"), row.get("worker")
    terminal = (isinstance(client, dict) and client.get("storage") == "isar_readback"
                and isinstance(worker, dict) and bool(worker)
                and not row.get("failure") and not row.get("worker_failure"))
    return terminal, row_fingerprints(row)


def paired_receipts(receipts, wanted, cases):
    observations = {}
    for path, receipt in receipts:
        needed = {cell["id"] for cell in receipt["batch"]} & wanted
        if not needed:
            continue
        raw_path = path.with_suffix(".jsonl.gz")
        if digest(raw_path) != receipt["compressed_output_sha256"]:
            raise ValueError(f"Compressed receipt checksum differs: {path}")
        raw_digest = sha256()
        data = {uid: {} for uid in needed}
        with gzip.open(raw_path, "rb") as raw:
            for line in raw:
                raw_digest.update(line)
                row = json.loads(line)
                uid, workout = row["configuration_id"], row["id"]
                if uid in needed:
                    if workout in data[uid]:
                        raise ValueError(f"Duplicate paired workout: {path}")
                    data[uid][workout] = row_evidence(row)
        if (raw_digest.hexdigest() != receipt["host_result_sha256"]
                or any(set(group) != cases for group in data.values())):
            raise ValueError(f"Raw checksum or paired roster differs: {path}")
        observations.update(data)
    return observations


def pair_evidence(pairs, observed):
    result = []
    for left, right in pairs:
        differences = Counter()
        terminal_failures = 0
        for workout, (left_terminal, first) in observed[left].items():
            right_terminal, second = observed[right][workout]
            terminal_failures += not (left_terminal and right_terminal)
            differences.update(field for field in first.keys() | second.keys()
                               if first.get(field) != second.get(field))
        result.append({"left": left, "right": right, "matched_workouts": len(observed[left]),
                       "workouts_without_terminal_outputs": terminal_failures,
                       "differing_fields": dict(sorted(differences.items()))})
    return result


def audit(root):
    plan = load(RESEARCH / "exhaustive_execution_plan.json")
    if (digest(root / "matrix/index.json") != plan["matrix_index_sha256"]
            or digest(root / "input_manifest.json") != plan["input_manifest_sha256"]
            or plan["experimental_runtime"] != EXPERIMENT_RUNTIME):
        raise ValueError("Registry, input manifest or runtime differs from the freeze")
    manifest = load(root / "input_manifest.json")
    adapter = source_hash()
    if adapter != PROOF_ADAPTER_SHA256:
        raise ValueError("Replay adapter differs from the one covered by the inactivity proof")
    modes = {}
    for mode, (_, expected) in PRIMARY.items():
        facts, cases = cohort_facts(root / f"{mode}.jsonl", manifest[mode], expected)
        rows = list(registry(root, mode))
        registered = {cell["id"]: cell for cell in rows}
        if list(registered) != [f"ex-{mode[0]}-{n:05d}" for n in range(len(rows))]:
            raise ValueError(f"Registry IDs are not unique and complete for {mode}")
        receipts, physical = [], set()
        for path in sorted((root / "receipts" / mode).glob("*.json")):
            receipt = load(path)
            if (receipt["adapter_sha256"] != adapter or receipt["runtime_sha"] != EXPERIMENT_RUNTIME
                    or receipt["input_sha256"] != manifest[mode]["input_sha256"]):
                raise ValueError(f"Receipt identity differs: {path}")
            for cell in receipt["batch"]:
                uid = cell["id"]
                if uid in physical or registered.get(uid) != cell:
                    raise ValueError(f"Receipt configuration differs: {path}")
                physical.add(uid)
            receipts.append((path, receipt))
        assessments, pairs_by_rule = {}, {}
        rules = {name: (axis, condition) for name, (activity, axis, condition) in RULES.items()
                 if mode == activity}
        for name, (axis, condition) in {**rules, "legacy_quality": ("quality", {"preprocess": "legacy"}),
                                        **({"walking_lane": ("lane", {})} if mode == "walking" else {})}.items():
            groups = equivalence_groups(rows, {axis}, condition)
            pairs_by_rule[name] = [pair for group in groups
                                   for pair in combinations(sorted(physical.intersection(group)), 2)]
            assessments[name] = {"registered_rows": sum(map(len, groups)), "groups": len(groups),
                                 "axis": axis, "condition": condition}
        wanted = {uid for pairs in pairs_by_rule.values() for pair in pairs for uid in pair}
        observed = paired_receipts(receipts, wanted, cases)
        attested = set()
        for name, pairs in pairs_by_rule.items():
            evidence = pair_evidence(pairs, observed)
            item = assessments[name]
            item["physical_pair_evidence"] = evidence
            if name in {"walking_lane", "legacy_quality"}:
                item["status"] = "DISTINCT"
            elif (item["axis"] == "length" and facts["workouts_with_profile_height"]
                  or mode == "running" and facts["workouts_with_step_samples"]):
                item["status"] = "INPUT_PRECONDITION_FAILED"
            elif any(entry["differing_fields"] or entry["workouts_without_terminal_outputs"] for entry in evidence):
                item["status"] = "PARITY_FAILED"
            elif not evidence:
                item["status"] = "PAIRED_EVIDENCE_PENDING"
            else:
                item["status"] = "STRUCTURAL_AND_ARCHIVED_PARITY"
                attested.add(name)
        keys = set()
        for cell in rows:
            excluded = {axis for name, (axis, cond) in rules.items()
                        if name in attested and all(cell[k] == v for k, v in cond.items())}
            keys.add(tuple(sorted((k, v) for k, v in cell.items() if k not in excluded | {"id"})))
        modes[mode] = {"registered": len(rows), "workouts_per_configuration": expected,
                       "physical_configuration_receipt_ids_at_capture": len(physical), "input_facts": facts,
                       "candidate_groups_with_archived_parity": len(keys), "rules": assessments}
    if sum(mode["registered"] for mode in modes.values()) != 105120:
        raise ValueError("Incomplete configuration census")
    return {"runtime": EXPERIMENT_RUNTIME, "adapter_sha256": adapter,
            "input_manifest_sha256": plan["input_manifest_sha256"], "matrix_index_sha256": plan["matrix_index_sha256"],
            "excluded_from_pair_comparison": sorted(IGNORED_COMPARISON_FIELDS),
            "parity_scope": "Matched physical receipt rows only. Other receipt IDs are catalogued without pair parity.",
            "raw_isar_and_worker_input_archived": False,
            "exact_reused_configurations": 0, "modes": modes}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.primary), indent=2, ensure_ascii=False, sort_keys=True))
