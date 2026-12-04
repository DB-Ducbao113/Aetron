"""Build a blind MotionSense input and score fixed Oak outputs against task labels."""

import argparse
from collections import Counter
import csv
import hashlib
import io
import itertools
import json
import math
from pathlib import Path
import secrets
from statistics import median
import zipfile

ROOT = Path(__file__).resolve().parents[3]
CUSTODY = ROOT / "docs/research/v2_locomotion/MOTIONSENSE_SPLIT_CUSTODY_MANIFEST_20261202.json"
TRIALS = {"dws": (1, 2, 11), "ups": (3, 4, 12), "wlk": (7, 8, 15),
          "jog": (9, 16), "sit": (5, 13), "std": (6, 14)}
SECOND = 1_000_000
SAMPLE = 20_000
BOUT = 10 * SECOND
CHANNELS = [f"{axis}.{dim}" for axis in ("gravity", "userAcceleration") for dim in "xyz"]
ARCHIVE = "A_DeviceMotion_data.zip"


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, allow_nan=False) + "\n")


def read_acceleration(raw):
    rows = csv.DictReader(io.StringIO(raw.decode("utf-8")))
    columns = rows.fieldnames or []
    if not columns or columns[0] not in ("", "index") or not set(CHANNELS).issubset(columns):
        raise ValueError("unsupported_columns")
    samples = []
    for i, row in enumerate(rows):
        if row[columns[0]] != str(i):
            raise ValueError("nominal_index_not_contiguous_from_zero")
        try:
            motion = [float(row[channel]) for channel in CHANNELS]
        except (TypeError, ValueError):
            raise ValueError("invalid_acceleration") from None
        if not all(map(math.isfinite, motion)):
            raise ValueError("invalid_acceleration")
        samples.append([i * SAMPLE, *((motion[j] + motion[j + 3]) * 9.80665 for j in range(3))])
    if not samples:
        raise ValueError("empty_recording")
    return samples


def prepare(archive, output):
    source = json.loads(CUSTODY.read_text())
    expected = source["archive_checksums"][ARCHIVE]
    if archive.stat().st_size != expected["bytes"] or sha256(archive) != expected["sha256"]:
        raise ValueError("MotionSense DeviceMotion archive does not match the frozen source")
    cohorts = [set(split["participants"]) for split in source["splits"].values()]
    if len(set.union(*cohorts)) != sum(map(len, cohorts)) or set.union(*cohorts) != set(range(1, 25)):
        raise ValueError("MotionSense source split is incomplete or overlaps")
    participants = source["splits"]["protected_z3"]["participants"]
    output.mkdir(parents=True, mode=0o700, exist_ok=True)
    observations = output / "observations.jsonl"
    references = output / "references.json"
    identifier_salt = output / "identifier-salt.txt"
    if not identifier_salt.exists():
        identifier_salt.write_text(secrets.token_hex(32) + "\n")
    salt = identifier_salt.read_text().strip()
    offered = []
    for who, (activity, trials) in itertools.product(participants, TRIALS.items()):
        for trial in trials:
            name = f"A_DeviceMotion_data/{activity}_{trial}/sub_{who}.csv"
            uid = hashlib.sha256(f"{salt}:{name}".encode()).hexdigest()[:24]
            offered.append((uid, who, activity, trial, name))
    records = {}
    with zipfile.ZipFile(archive) as stored, observations.open("w") as blind:
        member_paths = Counter(stored.namelist())
        for uid, who, activity, trial, name in sorted(offered):
            ref = {"participant": who, "activity": activity, "trial": trial, "source_member": name}
            if uid in records or member_paths[name] > 1:
                raise ValueError("Duplicate blinded identifier or source member")
            records[uid] = ref
            if member_paths[name] == 0:
                ref["exclusion"] = "missing_source_recording"
                continue
            raw = stored.read(name)
            ref["source_member_sha256"] = hashlib.sha256(raw).hexdigest()
            try:
                samples = read_acceleration(raw)
            except ValueError as error:
                ref["exclusion"] = str(error)
                continue
            last_sample = samples[-1][0]
            ref.update(sample_count=len(samples), last_sample_us=last_sample,
                       complete_bouts=last_sample // BOUT,
                       partial_tail_us=last_sample % BOUT)
            blind.write(json.dumps({"id": uid, "samples": samples}, separators=(",", ":")) + "\n")
    write_json(references, {"source_commit": source["pinned_git_commit"], "records": records,
                            "mask_rule": "interior complete 10 s bouts, first and last full bouts omitted"})
    write_json(output / "manifest.json", {
        "source_commit": source["pinned_git_commit"], "archive": expected, "participants": participants,
        "participant_split_sha256": sha256(CUSTODY), "observation_sha256": sha256(observations),
        "reference_sha256": sha256(references), "expected_records": len(records),
        "reserved_payload_records_read": sum("source_member_sha256" in ref for ref in records.values()),
        "exclusions": dict(Counter(ref["exclusion"] for ref in records.values() if "exclusion" in ref)),
    })


def read_predictions(path, records):
    predictions = {}
    with path.open() as source:
        for line in source:
            row = json.loads(line)
            uid = row["id"]
            if uid in predictions or uid not in records or "complete_bouts" not in records[uid]:
                raise ValueError("Duplicate or unexpected prediction record")
            bouts = {}
            for bout in row["bouts"]:
                start = bout["start_us"]
                if (start < 0 or start % BOUT or start in bouts
                        or bout["end_us"] != start + BOUT
                        or bout["end_us"] > records[uid]["last_sample_us"]):
                    raise ValueError("Invalid prediction bout support")
                moving = set(bout["moving_seconds"])
                if len(moving) != len(bout["moving_seconds"]) or any(
                    second not in range(start, start + BOUT, SECOND) for second in moving
                ):
                    raise ValueError("Invalid positive-second support")
                bouts[start] = moving
            predictions[uid] = bouts
    return predictions


def rate(numerator, denominator):
    return numerator / denominator if denominator else None


def binary_summary(classes):
    tp = classes["wlk"]["positive"]
    fp = sum(classes[task]["positive"] for task in ("sit", "std"))
    fn = classes["wlk"]["negative"]
    tn = sum(classes[task]["negative"] for task in ("sit", "std"))
    return {"f1": rate(2 * tp, 2 * tp + fp + fn), "precision": rate(tp, tp + fp),
            "recall": rate(tp, tp + fn), "specificity": rate(tn, tn + fp),
            "confusion": {"tp": tp, "fp": fp, "tn": tn, "fn": fn}}


def score_scope(records, predictions, *, interior):
    users = sorted({ref["participant"] for ref in records.values()})
    outcomes = {who: {arm: {task: Counter() for task in TRIALS} for arm in predictions} for who in users}
    differing = Counter()
    for uid, ref in records.items():
        count = ref.get("complete_bouts", 0)
        first, last = (1, count - 1) if interior else (0, count)
        activity = ref["activity"]
        user = outcomes[ref["participant"]]
        for bout in range(first, last):
            start = bout * BOUT
            moving = {arm: values.get(uid, {}).get(start) for arm, values in predictions.items()}
            common = all(positive is not None for positive in moving.values())
            if common:
                differing[activity] += len(set.symmetric_difference(*moving.values()))
            for arm, positive in moving.items():
                task = user[arm][activity]
                task["offered"] += 10
                if positive is not None:
                    task["available"] += 10
                if common:
                    task["positive"] += len(positive)
                    task["negative"] += 10 - len(positive)
    result = {}
    for arm in predictions:
        pooled = {task: sum((user[arm][task] for user in outcomes.values()), Counter()) for task in TRIALS}
        per_user = {}
        for who, user in outcomes.items():
            per_user[who] = {"by_task": {task: render_task(counts) for task, counts in user[arm].items()},
                             "level_walking_vs_sit_stand": binary_summary(user[arm])}
        group_f1 = [x["level_walking_vs_sit_stand"]["f1"] for x in per_user.values()]
        available_f1 = [f1 for f1 in group_f1 if f1 is not None]
        result[arm] = {"by_task": {task: render_task(counts) for task, counts in pooled.items()},
                       "level_walking_vs_sit_stand": binary_summary(pooled),
                       "participant_median_f1": median(available_f1) if available_f1 else None,
                       "by_participant": per_user}
    return {"arms": result, "different_common_bins_by_task": {task: differing[task] for task in TRIALS}}


def render_task(counts):
    common = counts["positive"] + counts["negative"]
    return {"offered_seconds": counts["offered"], "available_seconds": counts["available"],
            "abstained_seconds": counts["offered"] - counts["available"], "common_seconds": common,
            "positive_common_seconds": counts["positive"],
            "positive_common_fraction": rate(counts["positive"], common)}


def score(prepared, candidate, control, output):
    manifest = json.loads((prepared / "manifest.json").read_text())
    for role, name in (("observation", "observations.jsonl"), ("reference", "references.json")):
        if sha256(prepared / name) != manifest[f"{role}_sha256"]:
            raise ValueError(f"Prepared {role} input differs from its custody receipt")
    records = json.loads((prepared / "references.json").read_text())["records"]
    if len(records) != manifest["expected_records"]:
        raise ValueError("Reference membership differs from its receipt")
    arms = {"selected_runtime": candidate, "archived_control": control}
    predictions = {arm: read_predictions(file, records) for arm, file in arms.items()}
    write_json(output, {
        "scope": "descriptive_component_binary_activity_proxy",
        "dataset_and_reference_manifest": manifest,
        "reference_limits": ["scripted task filenames", "nominal 50 Hz sample index",
                             "front-pocket iPhone source; exact hardware not confirmed"],
        "predictions_sha256": {arm: sha256(file) for arm, file in arms.items()},
        "primary_interior_complete_bouts": score_scope(records, predictions, interior=True),
        "sensitivity_all_complete_bouts": score_scope(records, predictions, interior=False),
    })


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    setup = commands.add_parser("prepare")
    setup.add_argument("archive", type=Path)
    setup.add_argument("output", type=Path)
    evaluate = commands.add_parser("score")
    for arg in ("prepared", "candidate", "control", "output"):
        evaluate.add_argument(arg, type=Path)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.archive, args.output)
    else:
        score(args.prepared, args.candidate, args.control, args.output)


if __name__ == "__main__":
    main()
