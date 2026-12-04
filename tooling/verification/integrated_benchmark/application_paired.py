"""Compare the selected and control applications on common development support."""

from collections import defaultdict

from exhaustive_effects import group_f1, group_values
from global_score import contrast_summary


def compare_applications(mode, baseline, selected):
    """Return selected-minus-control changes using the frozen cluster keys."""
    control = {row["id"]: row for row in sorted(baseline, key=lambda row: row["id"])}
    candidate = {row["id"]: row for row in selected}
    if len(control) != len(baseline) or len(candidate) != len(selected) or control.keys() != candidate.keys():
        raise ValueError("Application comparison requires one row per identical primary workout")
    paired = (control, candidate)
    tiers = {}
    for uid, row in control.items():
        other = candidate[uid]
        if (row["cohort"], row["group"]) != (other["cohort"], other["group"]):
            raise ValueError("Application comparison cohort or cluster differs")
        tier = tiers.setdefault(row["cohort"], {
            "paired_workouts": 0, "common_distance_workouts": 0,
            "common_classification_workouts": 0,
            "common_reference_epochs": dict.fromkeys(("position", "speed", "reconstructed"), 0),
            "effects": {},
        })
        tier["paired_workouts"] += 1
        tier["common_distance_workouts"] += row["distance_error"] is not None and other["distance_error"] is not None
        tier["common_classification_workouts"] += row["classified"] is not None and other["classified"] is not None
        for key in tier["common_reference_epochs"]:
            tier["common_reference_epochs"][key] += len(row[key].keys() & other[key].keys())

    measured = {metric: group_values(paired, metric) for metric in
                ("distance_absolute", "position_mse", "reconstruction_mse", "speed_mae")}
    measured.update({task + "_f1": group_f1(paired, task) for task in
                     ("gps_stationary", "iod_indoor", "terminal_moving")})
    for metric, grouped in measured.items():
        changes = defaultdict(list)
        for tier, (before, after) in grouped:
            changes[tier].append(after - before)
        for tier, deltas in changes.items():
            tiers[tier]["effects"][metric] = contrast_summary(deltas)
    unit = {"walking": "participant", "running": "participant", "cycling": "ride_dataset"}[mode]
    return {"cluster_unit": unit, "direction": "selected_minus_control", "tiers": tiers}
