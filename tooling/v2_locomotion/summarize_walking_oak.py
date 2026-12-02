"""Aggregate the observed Dart replay without confusing estimated counts with event recall."""

import argparse
import json
from collections import Counter
from pathlib import Path
from statistics import mean

from .walking_coverage import sha256

ARMS = ("oak_adapter", "p17_transfer_disjoint_svm", "c1_aetron_adapt_rf40")


def arm_summary(rows, matched, bouts, index):
    arm = [row["arms"][index] for row in rows]
    matched_arm = [row["arms"][index] for row in matched]
    is_shake = rows[0]["dataset"].startswith("shake_")
    reference = sum(bout["reference"] for bout in bouts)
    steps = sum(row["steps"] for row in arm)
    bout_steps = sum(bout["steps"][index] for bout in bouts)
    out = {
        "authorized_steps": steps,
        "positive_trials": sum(row["steps"] > 0 for row in arm),
        "positive_trials_on_prediction_eligible_rows": sum(row["steps"] > 0 for row in matched_arm),
        "supported_moving_us": sum(row["moving_us"] for row in arm),
        "confirmed_stationary_ms": sum(row["stationary_ms"] for row in arm),
        "transition_out_spill_us": sum(row["transition_out_spill_us"] or 0 for row in arm) if not is_shake else None,
        "step_distance_m": round(sum(row["step_distance_m"] for row in arm), 6),
        "finalized_distance_m": round(sum(row["finalized_distance_m"] for row in arm), 6),
        "test_no_fix_fallback_triggered_trials": sum(row["gps_fallback_without_a_fix"] for row in arm),
        "calories_available_trials": sum(row["calories_available"] is True for row in arm),
        "met_eligible_trials": sum(row["met_code"] is not None for row in arm),
        "returned_calories_kcal": sum(row["calories_kcal"] for row in arm),
        "pure_walking_bout_steps": bout_steps if bouts else None,
        "pure_walking_estimated_to_reference_count_ratio": bout_steps / reference if bouts else None,
        "pure_walking_bout_mae_steps": mean(abs(bout["steps"][index] - bout["reference"]) for bout in bouts)
        if bouts else None,
    }
    if index:
        active_us = sum(row["elapsed_us"] for row in rows)
        post_start_us = sum(row["after_startup_us"] for row in rows)
        out.update(
            recognition_unknown_fraction=sum(row["unknown_us"][index - 1] for row in rows) / active_us,
            recognition_unknown_fraction_after_3p5s=sum(row["unknown_after_startup_us"][index - 1]
                                                       for row in rows) / post_start_us,
            positive_batches_with_any_unknown=sum(row["oak_positive_batches_with_unknown"][index - 1]
                                                  for row in rows),
        )
    if is_shake:
        out["false_steps_per_min"] = steps / (sum(row["elapsed_us"] for row in rows) / 60_000_000)
        out["false_steps_per_min_on_prediction_eligible_rows"] = (
            sum(row["steps"] for row in matched_arm) / (sum(row["elapsed_us"] for row in matched) / 60_000_000)
        )
    return out


def group_summary(rows):
    matched = [row for row in rows if row["prediction_windows"] > 0]
    bouts = [bout for row in rows for bout in row["pure_walking_bouts"]]
    return {
        "participants": len({row["user"] for row in rows}),
        "trials": len(rows),
        "duration_us": sum(row["elapsed_us"] for row in rows),
        "trials_with_gyro": sum(row["gyro_samples"] > 0 for row in rows),
        "trials_with_at_least_one_prediction": len(matched),
        "raw_standalone_detector_steps": sum(row["raw_oak_steps"] for row in rows),
        "raw_standalone_detector_positive_trials": sum(row["raw_oak_steps"] > 0 for row in rows),
        "standalone_vs_adapter_count_difference_trials": sum(
            row["raw_oak_steps"] != row["arms"][0]["steps"] for row in rows
        ),
        "positive_oak_adapter_batches": sum(row["positive_oak_batches"] for row in rows),
        "pure_walking_bouts": len(bouts),
        "recordings_with_pure_walking_bouts": sum(bool(row["pure_walking_bouts"]) for row in rows),
        "recordings_with_reference_issue": dict(Counter(
            row["step_reference_issue"] for row in rows if row["step_reference_issue"] is not None)),
        "recordings_with_reference_covering_full_replay": sum(row["reference_steps"] is not None for row in rows),
        "pure_walking_reference_steps": sum(bout["reference"] for bout in bouts),
        "walking_to_nonwalking_reference_transitions": sum(row["transition_out_count"] for row in rows),
        "arms": {name: arm_summary(rows, matched, bouts, index) for index, name in enumerate(ARMS)},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result_file = args.work / "results.json"
    rows = json.loads(result_file.read_bytes())
    report = {
        "input_artifact_sha256": {name: sha256(args.work / name) for name in
                                  ("models.json", "records.jsonl", "results.json")},
        "model_prediction_parity_windows": sum(row["prediction_windows"] for row in rows),
        "feature_extraction_parity_windows": sum(row["parity_windows"] for row in rows),
        "max_absolute_parity_error": {metric: max(row[f"max_{metric}_error"] for row in rows)
                                       for metric in ("score", "feature", "preprocess")},
        "shaking_to_walking_recovery": None,
        "individual_step_event_recall": None,
        "groups": {name: group_summary([row for row in rows if row["dataset"] == name])
                   for name in sorted({row["dataset"] for row in rows})},
    }
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
