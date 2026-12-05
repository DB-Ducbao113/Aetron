"""Verify a paired B8 development replay using the unchanged registered scorers.

Usage: python3 agent_b_joint_score.py CONTROL CANDIDATE OUTPUT.json --control-sha SHA --candidate-sha SHA
Raw archives remain local; this exports aggregate evidence and changed IDs only.
"""
import argparse
from collections import Counter, defaultdict
from hashlib import sha256
import json
from pathlib import Path
from statistics import mean
import math

from final_score import measure, cohort_stats, same

INPUT_SHA = "a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac"
REFERENCE_SHA = "1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff"
EXPECTED = {mode: ("accepted_gnss", "fritschCarlsonS2") for mode in ("walking", "running", "cycling")}


def digest(path):
    result = sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            result.update(block)
    return result.hexdigest()


def rows(path):
    result = {}
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            if row["id"] in result:
                raise ValueError(f"Duplicate output ID: {row['id']}")
            result[row["id"]] = row
    return result


def archive_summary(path, records):
    result = {}
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            key = row["id"]
            if key in result:
                raise ValueError(f"Duplicate Isar archive ID: {key}")
            assert key in records
            assert {k: v for k, v in row.items() if k != "worker_input"} == {
                k: v for k, v in records[key].items() if k != "worker"
            }, f"Archive/output linkage differs: {key}"
            raw = row["worker_input"]
            claim = raw["workout"]["client_research_result_json"]
            result[row["id"]] = {
                "gps_live_m": claim["audit"]["gps_live_distance_m"],
                "raw_sha256": sha256(json.dumps(
                    [raw["rawGpsPoints"], raw["rawStepIntervals"]],
                    sort_keys=True, separators=(",", ":"), allow_nan=False,
                ).encode()).hexdigest(),
            }
    assert result.keys() == records.keys()
    return result


def arm(path, expected_runtime):
    receipt = json.loads((path / "post-receipt.json").read_text())
    assert receipt["runtime_sha"] == expected_runtime, "Runtime pin differs"
    assert receipt["debug_location"] is False
    assert receipt["debug_mock_playback"] is False
    assert receipt["observation_only_probes"] is True
    manifest = json.loads((path / "input_manifest.json").read_text())
    assert receipt["input_sha256"] == manifest["input_sha256"] == INPUT_SHA
    assert digest(path / "sensor-input.jsonl") == INPUT_SHA
    assert digest(path / "reference.json") == manifest["reference_sha256"] == REFERENCE_SHA
    assert digest(path / "post-results.jsonl") == receipt["host_result_sha256"]
    assert receipt["application_defaults"] is True
    assert receipt["worker_gps_transport"] == "identical_postgres_sample_keys_v1"
    records = rows(path / "post-results.jsonl")
    references = json.loads((path / "reference.json").read_text())
    assert records.keys() == references.keys() and len(records) == 1752
    cohorts = defaultdict(list)
    for key, row in records.items():
        assert row.get("worker") and not row.get("failure") and not row.get("worker_failure"), key
        assert row["client"]["storage"] == "isar_readback", key
        difference = row["client"]["distance_m"] - row["worker"]["distance_m"]
        assert row["worker"]["equal_at_mm"] == (abs(difference) <= .001), key
        mode = key.split("/")[0]
        scored = measure(row, references[key], mode, None, None, EXPECTED)
        assert scored["correct_selection"], key
        # Parity is evaluated below against this paired control, not against
        # the older factorial runs used by the historical CLI entry point.
        scored["parity_scope"] = "B8_paired_current_controller"
        cohorts[mode, scored["cohort"]].append(scored)
    metrics = {}
    for (mode, cohort), members in cohorts.items():
        outcome = cohort_stats(members)
        errors = [math.sqrt(square) for row in members for square in row["position"].values()]
        sorted_errors = sorted(errors)
        outcome["position_all"] = ({
            "n": len(errors), "mae_m": mean(errors),
            "rmse_m": math.sqrt(mean(e * e for e in errors)),
            "p95_m": sorted_errors[math.ceil(.95 * len(errors)) - 1],
            "max_m": sorted_errors[-1],
        } if errors else None)
        metrics.setdefault(mode, {})[cohort] = outcome
    for mode in EXPECTED:
        assert sum(c["reconstruction_counts"].get("fritschCarlsonS2", 0)
                   for c in metrics[mode].values()) > 0, mode
    return records, archive_summary(path / "post-client.jsonl", records), {
        "receipt": receipt, "client_archive_sha256": digest(path / "post-client.jsonl"),
        "cohorts": metrics,
    }


def warmup_change(old, new):
    return (len(old) >= 2 and old[:2] == [[1000000, 0], [2000000, 0]]
            and new == [[1000000, None], [2000000, None], *old[2:]])


def compare(control, candidate, control_sha, candidate_sha):
    assert control_sha != candidate_sha, "Distinct pinned runtime arms required"
    assert len(control_sha) == len(candidate_sha) == 40
    pre, pre_raw, pre_summary = arm(control, control_sha)
    post, post_raw, post_summary = arm(candidate, candidate_sha)
    assert pre.keys() == post.keys() == pre_raw.keys() == post_raw.keys()
    step_diffs, gps_diffs, pure_diffs, custody_diffs = [], [], [], []
    field_counts, changed_ids = Counter(), defaultdict(list)
    cadence_transitions, unexpected, pure = 0, [], 0
    expected_warmup_ids = {f"walking/OxfordWPD/{i:02d}" for i in range(1, 13)}
    for key, a in pre.items():
        b = post[key]
        if a["client"]["steps"] != b["client"]["steps"]:
            step_diffs.append(key)
        if pre_raw[key]["gps_live_m"] != post_raw[key]["gps_live_m"]:
            gps_diffs.append(key)
        if pre_raw[key]["raw_sha256"] != post_raw[key]["raw_sha256"]:
            custody_diffs.append(key)
        # This predicate deliberately includes reported partial GNSS portions;
        # it asserts ownership of positive credited meters, not full coverage.
        if (a["step_distance_m"] == b["step_distance_m"] == 0
                and a["client"]["distance_m"] > 0 and b["client"]["distance_m"] > 0):
            pure += 1
            if a["client"]["distance_m"] != b["client"]["distance_m"]:
                pure_diffs.append(key)
        for name in a.keys() | b.keys():
            if name == "host_record_save_us":
                continue
            if name in a and name in b and same(a[name], b[name]):
                continue
            field_counts[name] += 1
            changed_ids[name].append(key)
            permitted = False
            if name == "cadence_epochs" and key in expected_warmup_ids:
                permitted = warmup_change(a.get(name, []), b.get(name, []))
                if permitted:
                    cadence_transitions += 2
            if not permitted:
                unexpected.append({"id": key, "field": name})
    if (set(changed_ids["cadence_epochs"]) != expected_warmup_ids
            or cadence_transitions != 24):
        unexpected.append({"field": "cadence_epochs", "error": "Expected exact 12 initial two-epoch warmups"})
    mismatch = {name: [k for k, row in rs.items()
                       if k.startswith("walking/") and not row["worker"]["equal_at_mm"]]
                for name, rs in (("control", pre), ("candidate", post))}
    guards = {
        "G-a_steps": {"status": "FAIL" if step_diffs else "PASS", "pairs": len(pre), "mismatches": step_diffs},
        "G-b_credited_GNSS_ownership": {
            "status": "FAIL" if gps_diffs or pure_diffs else "PASS", "positive_GNSS_only_credited_sessions": pure,
            "partial_support_included": True, "distance_diffs": pure_diffs,
            "gps_live_checked": len(pre), "gps_live_diffs": gps_diffs,
        },
        "G-c_boundary_and_custody": {
            "status": "FAIL" if unexpected or custody_diffs else "PASS",
            "field_counts": dict(field_counts), "changed_ids": dict(changed_ids),
            "cadence_zero_to_unknown_epochs": cadence_transitions,
            "unexpected": unexpected, "raw_custody_diffs": custody_diffs,
        },
        "G-d_Walking_worker": {
            "status": "FAIL" if mismatch["candidate"] else "PASS", "sessions": 1044,
            "control_mismatches": mismatch["control"], "candidate_mismatches": mismatch["candidate"],
        },
    }
    return {
        "scope": "B8 paired exposed development; unchanged registered input/reference and scorer functions",
        "control": pre_summary, "candidate": post_summary, "guards": guards,
        "scientific_parameters_changed": False, "protected_payloads_opened": 0,
        "metadata_scope": "Worker export omits energy_provenance and segment audit; B3/B6 metadata corrections rely on focused tests, not full-output equality.",
        "candidate_status": "DEVELOPMENT CANDIDATE — NOT FROZEN",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("control", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--control-sha", required=True)
    parser.add_argument("--candidate-sha", required=True)
    args = parser.parse_args()
    result = compare(args.control, args.candidate, args.control_sha, args.candidate_sha)
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    print(json.dumps(result["guards"], indent=2))
    if any(g["status"] != "PASS" for g in result["guards"].values()):
        raise SystemExit(1)
