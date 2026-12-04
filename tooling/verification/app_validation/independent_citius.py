"""Prepare private CiTIUS inputs and score the frozen Oak component replay."""

import argparse
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
import csv
from datetime import time
from hashlib import sha256
import json
from math import isfinite
from pathlib import Path
from statistics import mean

SECOND = 1_000_000
BOUT = 10 * SECOND
GUARD = 250_000
ROLES = ("main_ACC", "GTBinary", "GT", "leftFoot_ACC", "rightFoot_ACC",
         "leftFoot_GT", "rightFoot_GT")


def stamp(text):
    t = time.fromisoformat(text)
    if t.tzinfo is not None:
        raise ValueError("unexpected clock offset")
    return ((t.hour * 60 + t.minute) * 60 + t.second) * SECOND + t.microsecond


def table(file):
    with file.open(encoding="utf-8-sig", newline="") as source:
        return list(csv.DictReader(source, skipinitialspace=True))


def acceleration(file):
    rows = [(int(row["local_timestamp"]), stamp(row["global_time"]),
             *(float(row["acc_" + axis]) for axis in "xyz")) for row in table(file)]
    reversed_rows = sum(b[0] < a[0] for a, b in zip(rows, rows[1:]))
    rows = sorted(set(rows))
    clean = []
    for local, wall, *xyz in rows:
        if not all(map(isfinite, xyz)):
            raise ValueError("nonfinite acceleration")
        if clean and (local <= clean[-1][0] or wall < clean[-1][1]):
            raise ValueError("conflicting or incompatible capture and label clocks")
        if not clean or wall > clean[-1][1]:
            clean.append((local, wall, *xyz))
    if not clean:
        raise ValueError("empty acceleration")
    return [(wall, *xyz) for _, wall, *xyz in clean], reversed_rows


def activity(file):
    rows = [(stamp(r["global_time"]), int(r["state"])) for r in table(file)]
    if (any(s not in (0, 1) for _, s in rows)
            or any(a[0] >= b[0] for a, b in zip(rows, rows[1:]))):
        raise ValueError("invalid binary reference chronology or state")
    return rows


def contacts(file):
    rows = [(stamp(r["global_time_peak"]), stamp(r["global_time_valley"]))
            for r in table(file)]
    if len({p for p, _ in rows}) != len(rows) or any(not 0 <= v - p < SECOND for p, v in rows):
        raise ValueError("duplicate peaks or invalid peak-valley pair")
    return sorted(rows)


def bracketing_indices(ticks, start, end):
    first = bisect_right(ticks, start) - 1
    last = bisect_left(ticks, end)
    if first < 0 or last == len(ticks) or any(
        ticks[i + 1] - ticks[i] > GUARD for i in range(first, last)
    ):
        return None
    return first, last


def stable_label(labels, ticks, start, end):
    support = bracketing_indices(ticks, start - GUARD, end + GUARD)
    if support:
        first, last = support
        states = {labels[i][1] for i in range(first, last + 1)}
        if len(states) == 1:
            return states.pop()
    return None


def candidate_independent_bouts(ticks):
    if not ticks:
        return
    start = previous = ticks[0]
    for tick in ticks:
        if tick - previous > GUARD:
            start = tick
        if tick >= start + BOUT:
            yield start
            start += BOUT
        previous = tick


def write_json(path, obj):
    path.write_text(json.dumps(obj, indent=2, allow_nan=False) + "\n")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def prepare(root, registration):
    split = json.loads(registration.read_text())["splits"]["protected_z3"]
    inventory = json.loads((root / "source-assets.json").read_text())
    files = {Path(r["path"]): r for r in inventory["files"]}
    entries = []
    with (root / "observations.jsonl").open("w") as observations, (root / "references.jsonl").open("w") as references:
        for index, key in enumerate(split["recordings"], 1):
            uid = f"C{index:02}"
            group = key.split("/")[1]
            folder = Path("DATA") / key
            paths = {role: [file for file in files if file.parent == folder and file.stem.endswith("@" + role)]
                     for role in ROLES}
            for members in paths.values():
                for file in members:
                    if digest(root / file) != files[file]["sha256"]:
                        raise ValueError(f"Changed source asset {file}")

            def only(role):
                if len(paths[role]) != 1:
                    raise ValueError(f"{role}: missing or ambiguous file")
                return root / paths[role][0]

            entry = {"id": uid, "participant": group, "source": key,
                     "assets": {role: [files[file]["sha256"] for file in paths[role]] for role in ROLES}}
            rows = []
            try:
                rows, entry["reordered_capture_pairs"] = acceleration(only("main_ACC"))
            except ValueError as exc:
                entry["observation_exclusion"] = str(exc)
            origin = rows[0][0] if rows else 0
            observations.write(json.dumps({"id": uid, "samples":
                [[t - origin, *axes] for t, *axes in rows]}, separators=(",", ":")) + "\n")

            labels = []
            try:
                labels = activity(only("GTBinary"))
            except ValueError as exc:
                entry["binary_reference_exclusion"] = str(exc)
            label_ticks = [t for t, _ in labels]
            bilateral = None
            try:
                left, right = (contacts(only(role)) for role in ("leftFoot_GT", "rightFoot_GT"))
                combined = contacts(only("GT"))
                foot_ticks = [[t for t, *_ in acceleration(only(role))[0]]
                              for role in ("leftFoot_ACC", "rightFoot_ACC")]
                bilateral = (left, right, combined, foot_ticks)
            except ValueError as exc:
                entry["step_reference_exclusion"] = str(exc)

            seconds, counts, traced, exclusions = {}, {}, {}, Counter()
            trace_audit = Counter()
            for start in candidate_independent_bouts([t for t, *_ in rows]):
                end = start + BOUT
                for second in range(start, end, SECOND):
                    label = stable_label(labels, label_ticks, second, second + SECOND)
                    if label is None:
                        exclusions["transition_or_unsupported_binary_second"] += 1
                    else:
                        seconds[str(second - origin)] = label
                if bilateral is None or stable_label(labels, label_ticks, start, end) != 1:
                    exclusions["missing_bilateral_or_nonwalking_bout"] += 1
                    continue
                left, right, combined, foot_ticks = bilateral
                if not all(bracketing_indices(ticks, start - GUARD, end + GUARD) for ticks in foot_ticks):
                    exclusions["foot_capture_gap_or_boundary"] += 1
                    continue
                def near(events):
                    return [(p, v) for p, v in events if start - GUARD <= p < end + GUARD]

                owned = near(combined)
                supporting = Counter(near(left) + near(right))
                safe = bool(owned) and all(start + GUARD <= p < end - GUARD and v < end for p, v in owned)
                if not safe or owned != sorted(supporting.elements()):
                    exclusions["ambiguous_boundary_or_combined_foot_count"] += 1
                else:
                    counts[str(start - origin)] = len(owned)
                unmatched = sum(supporting[event] != 1 for event in owned)
                trace_audit["examined_bouts"] += 1
                trace_audit["unmatched_or_ambiguous_combined_events"] += unmatched
                trace_audit["discarded_leg_candidates"] += sum((supporting - Counter(owned)).values())
                if not safe:
                    trace_audit["unsupported_boundary_or_empty_bouts"] += 1
                elif unmatched:
                    trace_audit["untraceable_bouts_with_stable_boundaries"] += 1
                else:
                    traced[str(start - origin)] = len(owned)
            entry.update(binary_seconds=len(seconds), count_bouts=len(counts), traceable_count_bouts=len(traced),
                         traceable_count_audit=dict(trace_audit), mask_exclusions=dict(exclusions))
            entries.append(entry)
            references.write(json.dumps({"id": uid, "participant": group,
                                        "labels": seconds, "counts": counts, "traceable_counts": traced},
                                       separators=(",", ":")) + "\n")
    write_json(root / "manifest.json", {"publisher_commit": inventory["sha"], "registration_sha256": digest(registration),
               "source_assets_sha256": digest(root / "source-assets.json"), "observation_sha256": digest(root / "observations.jsonl"),
               "reference_sha256": digest(root / "references.jsonl"), "recordings": entries})


def read_lines(path):
    return {r["id"]: r for r in map(json.loads, path.read_text().splitlines())}


def metrics(confusion):
    tp, fp, fn, tn = (confusion.get(k, 0) for k in ("tp", "fp", "fn", "tn"))
    return {"tp": tp, "fp": fp, "fn": fn, "tn": tn,
            "precision": tp / (tp + fp) if tp + fp else None,
            "recall": tp / (tp + fn) if tp + fn else None,
            "false_positive_rate": fp / (fp + tn) if fp + tn else None,
            "f1": 2 * tp / (2 * tp + fp + fn) if 2 * tp + fp + fn else None}


def analyze(refs, predictions, common):
    recognition, known, strata = Counter(), Counter(), defaultdict(Counter)
    errors = {"counts": [], "traceable_counts": []}
    for ref in refs.values():
        group = ref["participant"]
        ref_id = ref["id"]
        for start, label in ref["labels"].items():
            value = int(start)
            known["seconds_offered"] += 1
            if value not in common[ref_id]["moving"]:
                continue
            positive = predictions[ref_id]["moving"][value]
            name = (("tp" if label else "fp") if positive else ("fn" if label else "tn"))
            recognition[name] += 1
            strata[group][name] += 1
        for endpoint, results in errors.items():
            for start, count in ref[endpoint].items():
                known[endpoint + "_offered"] += 1
                value = int(start)
                if value in common[ref_id]["counts"]:
                    results.append((group, predictions[ref_id]["counts"][value] - count, count))
    def count_stats(rows):
        return {"bouts": len(rows), "reference_steps": sum(count for _, _, count in rows),
                "predicted_steps": sum(error + count for _, error, count in rows),
                "absolute_error_mean_steps": mean(abs(error) for _, error, _ in rows) if rows else None,
                "signed_error_mean_steps": mean(error for _, error, _ in rows) if rows else None}
    return {"offered": dict(known), "recognition": metrics(recognition),
            "count": count_stats(errors["counts"]), "traceable_count": count_stats(errors["traceable_counts"]),
            "participants": {group: {"recognition": metrics(strata[group]),
                              "count": count_stats([row for row in errors["counts"] if row[0] == group]),
                              "traceable_count": count_stats([row for row in errors["traceable_counts"] if row[0] == group])}
                             for group in sorted({ref["participant"] for ref in refs.values()})}}


def unpack(path):
    data = read_lines(path)
    result = {}
    for key, row in data.items():
        counts, moving = {}, {}
        for bout in row["bouts"]:
            start, end = bout["start_us"], bout["end_us"]
            if end - start != BOUT or start in counts:
                raise ValueError("invalid detector output")
            counts[start] = bout["steps"]
            positive = set(bout["moving_seconds"])
            for second in range(start, end, SECOND):
                moving[second] = second in positive
        result[key] = {"counts": counts, "moving": moving}
    return result


def score(root, current, control, output):
    manifest = json.loads((root / "manifest.json").read_text())
    if digest(root / "references.jsonl") != manifest["reference_sha256"]:
        raise ValueError("changed reference")
    refs = read_lines(root / "references.jsonl")
    a, b = unpack(current), unpack(control)
    if a.keys() != refs.keys() or b.keys() != refs.keys():
        raise ValueError("missing recording output")
    common = {key: {name: a[key][name].keys() & b[key][name].keys() for name in ("counts", "moving")} for key in refs}
    write_json(output, {"manifest_sha256": digest(root / "manifest.json"),
               "prediction_sha256": {"candidate": digest(current), "control": digest(control)},
               "candidate": analyze(refs, a, common), "control": analyze(refs, b, common),
               "different_recordings": sum(a[key] != b[key] for key in refs),
               "recordings": [{"id": row["id"], "participant": row["participant"],
                               "binary_seconds": row["binary_seconds"], "count_bouts": row["count_bouts"],
                               "traceable_count_bouts": row["traceable_count_bouts"],
                               "traceable_count_audit": row["traceable_count_audit"],
                               "mask_exclusions": row["mask_exclusions"]} for row in manifest["recordings"]]})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    p = commands.add_parser("prepare")
    p.add_argument("data", type=Path)
    p.add_argument("registration", type=Path)
    p = commands.add_parser("score")
    for name in ("data", "candidate", "control", "output"):
        p.add_argument(name, type=Path)
    ns = parser.parse_args()
    if ns.mode == "prepare":
        prepare(ns.data, ns.registration)
    else:
        score(ns.data, ns.candidate, ns.control, ns.output)
