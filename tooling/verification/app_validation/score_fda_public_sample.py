"""Score both frozen Oak runtime outputs on the public FDA finite-pass masks."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
from statistics import mean


def load_predictions(path):
    predictions = {}
    for line in path.read_text().splitlines():
        row = json.loads(line)
        if (row["id"] in predictions or type(row["steps"]) is not int
                or row["steps"] < 0 or type(row["observed_end_us"]) is not int):
            raise ValueError("Duplicate prediction or invalid step count or clock")
        predictions[row["id"]] = row
    return predictions


def metrics(items):
    return {
        "passes": len(items),
        "duration_seconds": sum(r["duration_seconds"] for r in items),
        "reference_steps": sum(r["reference_steps"] for r in items),
        "candidate_steps": sum(r["candidate_steps"] for r in items),
        "control_steps": sum(r["control_steps"] for r in items),
        "candidate_pass_mae_steps": mean(abs(r["candidate_error"]) for r in items),
        "control_pass_mae_steps": mean(abs(r["control_error"]) for r in items),
        "candidate_mean_signed_steps": mean(r["candidate_error"] for r in items),
        "control_mean_signed_steps": mean(r["control_error"] for r in items),
        "mean_paired_absolute_loss_difference": mean(
            abs(r["candidate_error"]) - abs(r["control_error"]) for r in items
        ),
    }


def score(manifest, candidate, control):
    results = []
    expected = set()
    placements = manifest["placements"]
    for name, placement in placements.items():
        for item in placement["passes"]:
            frozen = item["finite_pass_replay"]
            if frozen["status"] != "eligible":
                continue
            identifier = f"{name}/{item['pass']}"
            expected.add(identifier)
            estimate, baseline = candidate[identifier], control[identifier]
            expected_end = frozen["source_observed_end_us"] - frozen["source_start_us"]
            if estimate["observed_end_us"] != expected_end or baseline["observed_end_us"] != expected_end:
                raise ValueError("Prediction clock does not match the frozen observation interval")
            truth = frozen["reference_left_steps"] + frozen["reference_right_steps"]
            if (truth != frozen["reference_total_steps_min_over_clock_shifts"]
                    or truth != frozen["reference_total_steps_max_over_clock_shifts"]):
                raise ValueError("Reference total not stable on the frozen clock sensitivity")
            results.append({
                "id": identifier,
                "placement": name,
                "duration_seconds": frozen["duration_seconds"],
                "reference_steps": truth,
                "candidate_steps": estimate["steps"],
                "control_steps": baseline["steps"],
                "candidate_error": estimate["steps"] - truth,
                "control_error": baseline["steps"] - truth,
            })
    if set(candidate) != expected or set(control) != expected:
        raise ValueError("Predictions differ from the frozen eligible membership")
    return {
        "participant_groups": manifest["participant_groups"],
        "offered_passes": sum(len(placement["passes"]) for placement in placements.values()),
        "full_10s_reference_intervals": manifest["full_10s_reference_intervals"],
        "participant_summary": metrics(results),
        "placement_summaries": {
            placement: metrics([r for r in results if r["placement"] == placement])
            for placement in placements
        },
        "per_pass_results": results,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("reference", "candidate", "control"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    manifest = json.loads(args.reference.read_text())
    result = score(manifest, load_predictions(args.candidate), load_predictions(args.control))
    receipt = {key: sha256(getattr(args, key).read_bytes()).hexdigest()
               for key in ("reference", "candidate", "control")}
    print(json.dumps({**result, "input_sha256": receipt}, indent=2))


if __name__ == "__main__":
    main()
