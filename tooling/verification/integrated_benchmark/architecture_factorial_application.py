"""Compare the unified application defaults with frozen primary configurations."""

import argparse
from collections import Counter, defaultdict
import gzip
from hashlib import sha256
import json
from pathlib import Path

from application_paired import compare_applications
from architecture_factorial import MANIFEST, PROTOCOL, registered
from exhaustive_primary import CURRENT_APPLICATION, EXPERIMENT_RUNTIME, RESEARCH, digest, load
from exhaustive_reuse import ReuseStore
from exhaustive_run import registry, source_hash
from exhaustive_score import atomic_json, cohort, compress_scores, cycling_support
from final_score import differences


def records(path):
    with path.open("rb") as stream:
        yield from map(json.loads, stream)


def sensor_stamp(record):
    return sha256(json.dumps(record, separators=(",", ":"), sort_keys=True).encode()).hexdigest()


def verify_input(primary, app, receipt, manifest, refs):
    source = app / "sensor-input.jsonl"
    labels = app / "reference.json"
    if (manifest != load(app / "input_manifest.json") or digest(source) != manifest["input_sha256"]
            or receipt["input_sha256"] != manifest["input_sha256"]
            or digest(labels) != manifest["reference_sha256"]):
        raise ValueError("Unified application inputs differ from the frozen mixed cohort")

    local_manifest = load(primary / "input_manifest.json")
    app_refs = load(labels)
    expected = {}
    for mode, truth in refs.items():
        path = primary / f"{mode}.jsonl"
        if digest(path) != local_manifest[mode]["input_sha256"]:
            raise ValueError(f"Primary sensor stream differs: {mode}")
        seen = set()
        for row in records(path):
            uid = row["id"]
            key = f"{mode}/{uid}"
            if uid in seen or app_refs.get(key) != truth[uid]:
                raise ValueError(f"Duplicate input or inconsistent reference: {mode}")
            seen.add(uid)
            expected[key] = sensor_stamp(row)
        if seen != truth.keys():
            raise ValueError(f"Incomplete primary sensor roster: {mode}")

    primary_keys = set(expected)
    for row in records(source):
        key = row["id"]
        if key in primary_keys:
            if key not in expected:
                raise ValueError("Duplicate primary workout in mixed application input")
            delimited_mode, uid = key.split("/", 1)
            if delimited_mode != row.get("activity", "Walking").lower():
                raise ValueError("Incorrect application activity routing")
            row["id"] = uid
            if sensor_stamp(row) != expected.pop(key):
                raise ValueError("Application replay changed a primary sensor workout")
    if expected:
        raise ValueError("Application input lacks frozen primary workouts")


def experimental_rows(primary, mode, uid, expected_workouts):
    cells = {c["id"]: c for c in registry(primary, mode)}
    alias = primary / "reuse" / mode / f"{uid}.json"
    if alias.exists():
        store = ReuseStore(primary, mode, cells)
        proof = store.validated({uid})[uid]
        physical_uid = proof["donor_configuration_id"]
        donor = store.physical[physical_uid]
        rows = store.inspect_batch(donor, {physical_uid})[physical_uid]
        provenance = {"exact_reuse": proof}
    else:
        candidates = [(path, receipt) for path in (primary / "receipts" / mode).glob("*.json")
                      if cells[uid] in (receipt := load(path))["batch"]]
        if len(candidates) != 1:
            raise ValueError(f"Expected one frozen physical configuration receipt: {uid}")
        path, proof = candidates[0]
        archive = path.with_suffix(".jsonl.gz")
        if (proof["runtime_sha"] != EXPERIMENT_RUNTIME or proof["adapter_sha256"] != source_hash()
                or proof["input_sha256"] != load(primary / "input_manifest.json")[mode]["input_sha256"]
                or proof["compressed_output_sha256"] != digest(archive)):
            raise ValueError(f"Experimental receipt differs from the freeze: {uid}")
        with gzip.open(archive, "rt") as stream:
            rows = [row for row in map(json.loads, stream) if row["configuration_id"] == uid]
        provenance = {"experimental_receipt_sha256": digest(path)}
    indexed = {row["id"]: row for row in rows}
    if len(indexed) != len(rows) or indexed.keys() != expected_workouts:
        raise ValueError(f"Incomplete primary experimental replay: {uid}")
    return cells[uid], indexed, provenance


def selected_profiles(scopes, selection):
    if selection is None:
        return {mode: scope["control"] for mode, scope in scopes.items()}
    if selection["protocol"] != PROTOCOL or selection["registration_sha256"] != digest(MANIFEST):
        raise ValueError("Selection does not match the frozen factorial registry")
    profiles = {}
    for mode, scope in scopes.items():
        selected = selection["modes"][mode]
        profile = selected["development_selection"]
        if (selected["blockers"] or selected["pending_cells"] or selected["execution_failures"]
                or (mode != "cycling" and (selected["dependency_signals"] or selected["expansion_signals"]))
                or profile is None
                or selected["physical_results"] + selected["exact_reused_results"] != len(scope["configurations"])
                or not selected["ranking"] or selected["ranking"][0]["configuration_id"] != profile["id"]):
            raise ValueError(f"No eligible integrated selection for {mode}")
        if profile["id"] not in scope["configurations"]:
            raise ValueError(f"Selected cell lies outside the frozen design: {profile['id']}")
        profiles[mode] = profile["id"]
    return profiles


def verified_replay(app, runtime, published, *, archived=False):
    receipt = load(app / "post-receipt.json")
    result = app / "post-results.jsonl"
    if (receipt["runtime_sha"] != runtime or not receipt["application_defaults"]
            or not receipt["observation_only_probes"] or receipt["debug_location"]
            or receipt["debug_mock_playback"]
            or load(app / "input_manifest.json") != published["input_manifest"]
            or receipt["input_sha256"] != published["input_manifest"]["input_sha256"]
            or receipt["host_result_sha256"] != digest(result)):
        raise ValueError("Application replay receipt differs from the intended runtime or result")
    if archived and (runtime != CURRENT_APPLICATION or published["receipt"] != receipt):
        raise ValueError("Application control differs from the archived baseline")
    return receipt, result


def primary_results(path, refs):
    seen = set()
    for row in records(path):
        mode, uid = row["id"].split("/", 1)
        if mode not in refs:
            raise ValueError(f"Unknown activity in application replay: {mode}")
        if uid in refs[mode]:
            if (mode, uid) in seen:
                raise ValueError(f"Duplicate primary application result in {mode}")
            seen.add((mode, uid))
            row["id"] = uid
            yield mode, row
    if len(seen) != sum(map(len, refs.values())):
        raise ValueError("Application result lacks frozen primary workouts")


def score_application_row(row, mode, refs, subject, speeds):
    uid = row["id"]
    score = compress_scores(row, refs[mode][uid], subject, speeds.get(uid, {}) if mode == "cycling" else {})
    if not (score["has_terminal"] and score["isar"]):
        raise ValueError(f"Missing terminal application custody in {mode}")
    if score["integrity"] in ("unsupported_step_authority", "unsupported_step_source"):
        raise ValueError(f"Application step authority differs from the frozen policy in {mode}")
    return score


def audit(primary, app, runtime, rtk_source, selection=None, baseline_app=None):
    scopes = registered(primary)
    profiles = selected_profiles(scopes, selection)
    published = load(RESEARCH / "final_integrated_system_results.json")
    receipt, result = verified_replay(app, runtime, published, archived=selection is None)
    refs, provenance, subject, experimental = {}, {}, {}, {}
    for mode, scope in scopes.items():
        path = primary / f"{mode}-reference.json"
        if digest(path) != load(primary / "input_manifest.json")[mode]["reference_sha256"]:
            raise ValueError(f"Primary reference differs: {mode}")
        refs[mode] = load(path)
        uid = profiles[mode]
        subject[mode], experimental[mode], provenance[mode] = experimental_rows(primary, mode, uid, refs[mode].keys())
        if selection is not None and subject[mode] != selection["modes"][mode]["development_selection"]:
            raise ValueError(f"Selected cell differs from historical registration: {uid}")

    verify_input(primary, app, receipt, published["input_manifest"], refs)
    speeds = cycling_support(rtk_source, refs["cycling"])
    coverage, changes = defaultdict(lambda: defaultdict(list)), defaultdict(Counter)
    equal = Counter()
    for mode, row in primary_results(result, refs):
        score = score_application_row(row, mode, refs, subject[mode], speeds)
        varied = differences(row, experimental[mode][row["id"]])
        changes[mode].update(varied)
        equal[mode] += not varied
        coverage[mode][score["cohort"]].append(score)
    report = {"runtime_sha": runtime, "application_result_sha256": receipt["host_result_sha256"],
            "factorial_registry_sha256": digest(MANIFEST), "scope": "exposed_primary_development",
            "role": "selected_application" if selection is not None else "application_control",
            "modes": {m: {"configuration_id": subject[m]["id"], **provenance[m], "workouts": len(refs[m]),
                          "parity_workouts": equal[m], "different_fields": dict(changes[m]),
                          "tiers": {name: cohort(rows) for name, rows in sorted(coverage[m].items())}}
                      for m in scopes}}
    for mode in scopes:
        scores = [row for tier in coverage[mode].values() for row in tier]
        report["modes"][mode]["custody"] = {
            "isar_readback_workouts": sum(row["isar"] for row in scores),
            "offline_deno_agreement_1mm_workouts": sum(row["agreed"] is True for row in scores),
            "reconciliation_reasons": dict(Counter(row["reconciliation"] or "unavailable" for row in scores)),
            "integrity_findings": dict(Counter(row["integrity"] for row in scores if row["integrity"])),
            "postgresql_round_trip": "NOT_RUN",
        }
    if baseline_app is not None:
        control_receipt, control_result = verified_replay(baseline_app, CURRENT_APPLICATION, published, archived=True)
        baseline = defaultdict(list)
        for mode, row in primary_results(control_result, refs):
            baseline[mode].append(score_application_row(row, mode, refs, {"mode": mode}, speeds))
        report["baseline_application"] = {
            "runtime_sha": CURRENT_APPLICATION, "application_result_sha256": control_receipt["host_result_sha256"],
            "configuration_ids": {mode: scope["control"] for mode, scope in scopes.items()},
        }
        for mode in scopes:
            scores = [row for tier in coverage[mode].values() for row in tier]
            report["modes"][mode]["paired_against_control"] = compare_applications(mode, baseline[mode], scores)
            control_tiers = defaultdict(list)
            for row in baseline[mode]:
                control_tiers[row["cohort"]].append(row)
            report["modes"][mode]["control_tiers"] = {
                name: cohort(rows) for name, rows in sorted(control_tiers.items())
            }
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    parser.add_argument("application", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rtk-source", type=Path, required=True)
    parser.add_argument("--runtime", default=CURRENT_APPLICATION)
    parser.add_argument("--selection", type=Path, help="Complete architecture factorial scoring report")
    parser.add_argument("--baseline-app", type=Path, help="Archived mixed-activity application control")
    args = parser.parse_args()
    report = audit(args.primary, args.application, args.runtime, args.rtk_source,
                   selection=load(args.selection) if args.selection else None, baseline_app=args.baseline_app)
    atomic_json(args.output, report)
    for activity, mode in report["modes"].items():
        print(activity, mode["parity_workouts"], mode["workouts"], mode["different_fields"])
    if any(mode["different_fields"] for mode in report["modes"].values()):
        raise SystemExit("Application diverges from the replayed integrated configurations")
