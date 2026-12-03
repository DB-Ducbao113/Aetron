"""Normalize the exposed multisource screening cohort without estimator outputs."""

import argparse
from bisect import bisect_right
from collections import Counter
import csv
from decimal import Decimal
from hashlib import sha256 as digest
import json
import math
from pathlib import Path
import re

from dataset import sha256
from multisport import distance, running
from shl_score import ACTIVITY, ENVIRONMENT, reference_at


def load(path):
    return json.loads(path.read_text())


def rows(path):
    with path.open(newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def key_order(key):
    return digest(("GLOBAL-SCREEN-v1|" + key).encode()).hexdigest()


def cases(path):
    with path.open() as f:
        for line in f:
            yield json.loads(line)


def motion(ts, raw=None, linear=None, gyro=None, mag=None, p=None):
    return [ts, "imu", raw, linear, gyro, mag, p]


def gps(t, lat, lon, accuracy, speed=None, heading=None, alt=None, sacc=None, hacc=None):
    return [t, "gps", float(lat), float(lon), float(accuracy), speed, heading, alt, sacc, hacc]


def number(value):
    if value is None or value == "":
        return None
    value = float(value)
    return value if math.isfinite(value) else None


def workout(key, mode, events, *, capture_states=False):
    events.sort(key=lambda e: e[0])
    origin = events[0][0]
    return {"id": key, "activity": mode, "capture_states": capture_states,
            "end_us": events[-1][0] - origin, "events": [[e[0] - origin, *e[1:]] for e in events]}


def p_length(points):
    return sum(distance(a, b) for a, b in zip(points, points[1:]))


def coordinates(ref, start, end):
    keys = [t for t in sorted(ref) if start <= t <= end]
    path = [ref[t] for t in keys]
    return p_length(path) if len(path) >= 2 else None


def rtk_cases(root, dataset, role):
    for i, trace in enumerate(sorted(root.glob("*/*/raw_gps.csv")), 1):
        key = f"{dataset}/{i:02d}"
        truth = {int(r.get("time_ms", r.get("timestamp_ms"))) * 1000:
                 [float(r["latitude"]), float(r["longitude"])] for r in rows(trace.with_name("truth.csv"))
                 if r.get("quality", r.get("role")) == role}
        fixes = []
        for r in rows(trace):
            t = int(r.get("time_ms", r.get("timestamp_ms"))) * 1000
            fixes.append(gps(t, r["latitude"], r["longitude"], r["accuracy"], number(r.get("speed")),
                             number(r.get("heading", r.get("bearing"))), number(r.get("altitude")),
                             number(r.get("speed_accuracy")), number(r.get("bearing_accuracy"))))
        times = set(truth) & {f[0] for f in fixes}
        best, current = [], []
        for t in sorted(times):
            if current and t != current[-1] + 1_000_000:
                if len(current) > len(best):
                    best = current
                current = []
            current.append(t)
        best = max((best, current), key=len)
        if len(best) < 61:
            raise ValueError(f"Reference window is too short: {key}")
        start, end = best[0], best[-1]
        yield workout(key, "Walking", [f for f in fixes if start <= f[0] <= end]), {
            "dataset": dataset, "group": trace.parent.name if dataset == "TuWienWalk" else "0423_PM",
            "distance_m": coordinates(truth, start, end),
            "rtk": {t - start: truth[t] for t in best},
        }


def hervanta(path):
    targeted = [row for row in load(path) if row["stationary"] and row["case"].endswith("/60s")]
    for i, row in enumerate(targeted, 1):
        events = [gps(t * 1000, f["latitude"], f["longitude"], f["accuracy"], f["speed"],
                      sacc=number(f.get("speed_accuracy"))) for t, f in row["fixes"]]
        yield workout(f"Hervanta/{i:02d}", "Walking", events), {
            "dataset": "Hervanta", "group": "tripod", "distance_m": 0, "steps": 0, "stationary": True,
        }


def uliss(root, membership):
    for item in load(membership)["membership"]:
        name, who = item["session"], item["participant_group"]
        base = root / "Geoloc_ds022023" / who / name
        window = item["windows"][0]
        start = window["start_gps_tow_us"] - 10_000_000
        end = window["end_gps_tow_us"] + 5_000_000
        fixes = [gps(int(r["tow_ms"]) * 1000, r["latitude"], r["longitude"], r["horizontal_accuracy_m"])
                 for r in rows(root / "nav_pvt" / f"{name}.csv")
                 if start <= int(r["tow_ms"]) * 1000 <= end]
        start, end = fixes[0][0], fixes[-1][0]
        streams = {"acceleration": "raw", "rotation": "gyro", "magnetic": "mag"}
        events = list(fixes)
        for filename, field in streams.items():
            for r in rows(base / "raw_measurement" / f"{filename}.csv"):
                t = int(r["tow"]) * 1_000_000 + int(r["nano"]) // 1000
                if start <= t <= end:
                    events.append(motion(t, **{field: [float(r[k]) for k in ("x", "y", "z")]}))
        ref = [(int(Decimal(r["tow"]) * 1_000_000), float(r["pos_x"]), float(r["pos_y"]))
               for r in rows(base / "ground_truth" / "gt_trajectory.csv")]
        stamps = [r[0] for r in ref]
        if not stamps[0] <= start < end <= stamps[-1]:
            raise ValueError(f"ULISS reference lacks the whole screen window: {name}")
        points = [ref[bisect_right(stamps, t) - 1][1:] for t in range(start, end + 1, 1_000_000)]
        strides = [r for r in rows(base / "ground_truth" / "stride_instants.csv")
                   if start < int(Decimal(r["stride_time"]) * 1_000_000) <= end]
        yield workout(f"ULISS/{name}", "Walking", events), {
            "dataset": "ULISS", "group": who, "distance_m": sum(math.dist(a, b) for a, b in zip(points, points[1:])),
            "stride_intervals": len(strides), "reference_kind": "1 Hz foot trajectory chord length",
        }


def shake(root, mode, all_trials=False):
    records = rows(root / "metadata.csv")
    for posture in ("standing", "sitting"):
        phones = {"GTI9505", "XT1032"} if all_trials else {"GTI9505"}
        eligible = [r for r in records if r["device_Model"] in phones and r["experimentalPosture"] == posture]
        selected = {}
        for row in sorted(eligible, key=lambda r: key_order(r["file_Name"])):
            selected.setdefault(row["subject_ID"], row)
        trials = sorted(eligible, key=lambda r: r["file_Name"]) if all_trials else list(selected.values())[:6]
        for i, row in enumerate(trials, 1):
            values = [(int(c[0]) * 1000, list(map(float, c[1:4])))
                      for line in (root / "acceleration" / row["file_Name"]).read_text().splitlines() if (c := line.split())]
            yield workout(f"ShakeUnlock/{posture}/{i:02d}", mode,
                          [motion(t, raw=v) for t, v in values]), {
                "dataset": "ShakeUnlock", "group": "subject-" + digest(row["subject_ID"].encode()).hexdigest()[:10],
                "distance_m": 0, "steps": 0, "stationary": True, "posture": posture,
            }


def oxford(root):
    for i, path in enumerate(sorted((root / "validation").glob("*.csv")), 1):
        with path.open() as f:
            data = list(csv.reader(f))
        events, counter, truth = [], None, []
        for row in data:
            t = int(row[0]) // 1000
            events.append(motion(t, raw=list(map(float, row[1:4]))))
            # Author archive column 7 is the actual Android hardware counter.
            if row[6] and row[6] != counter:
                counter = row[6]
                events.append([t, "steps", int(counter), None])
            if row[5]:
                truth.append(int(row[5]))
        yield workout(f"OxfordWPD/{i:02d}", "Walking", events), {
            "dataset": "OxfordWPD", "group": path.name.split("_")[0],
            "steps": truth[-1] - truth[0] if truth else None,
        }


def walking_subset(source, wheel):
    observed = {r["id"]: r for r in cases(source)}
    groups = load(wheel)["tracks"]
    for tier, n in (("integrated", 7), ("partial", 3)):
        by_group = {}
        for row in sorted((r for r in groups if r["cohort"] == tier), key=lambda r: key_order(r["track"])):
            by_group.setdefault(row["participant"], row)
        for row in list(by_group.values())[:n]:
            yield observed[row["track"]], {"dataset": "Caramaschi", "tier": tier,
                                          "group": str(row["participant"]), "distance_m": row["reference_m"],
                                          "timed_walk_m": row["timed_walk_m"]}


def running_subset(data):
    shl = data / "shl_2018"
    labels = load(shl / "replay-manifest.json")["jobs"]
    support = {}
    for job in labels:
        participant = job["group"].split("-")[0]
        for i, (start, end) in enumerate(job["windows"], 1):
            positive = Counter()
            for t in range(start + 11_000, end, 1000):
                k = reference_at(job["labels"], t)
                if k in ENVIRONMENT:
                    positive["iod:inside" if ENVIRONMENT[k] else "iod:outside"] += 1
                if ACTIVITY.get(k) == "still":
                    positive["still"] += 1
            support[f"{job['id']}-{i:02d}"] = (positive, participant, end - start, job, start, end)
    selected = set()
    # Entire frozen windows; no Aetron outcome enters the rule.
    for metric in ("iod:inside", "iod:outside", "still", None):
        for participant in sorted({row[1] for row in support.values()}):
            offered = [k for k, row in support.items() if row[1] == participant and
                       (metric is None or row[0][metric] > 0)]
            if offered:
                selected.add(min(offered, key=lambda k: (support[k][2], key_order(k))))
    for path in sorted((shl / "shards").glob("shl-*.jsonl")):
        if not any(k.startswith(path.stem + "-") for k in selected):
            continue
        for track in cases(path):
            if track["id"] in selected:
                _, group, _, job, start, end = support[track["id"]]
                yield track, {"dataset": "SHL", "group": group, "shl": {"start": start, "end": end,
                              "labels": job["labels"]}}
    _, oxiod, _ = running(data / "oxiod_running_2_0", None)
    for track in sorted(oxiod, key=lambda r: (r["end_us"], r["id"]))[:2]:
        yield track, {"dataset": "OxIOD", "group": "recording-not-independent"}


def cycling_cases(source, rtk, prior):
    refs = load(rtk)
    masks = load(prior)["withheld_cycling_reference_epochs_ms"]
    for track in cases(source):
        k = track["id"].removeprefix("masked/")
        ref = refs[k]
        points = list(ref["ref"].values())
        dropped = masks[k] if track["id"].startswith("masked/") else []
        yield track, {"dataset": "TuWienBike", "tier": k.split("/")[0] + ("_masked" if dropped else "_native"),
                      "group": k.split("/")[1], "distance_m": p_length(points),
                      "rtk": {ref["pairs"][t]: ref["ref"][t] for t in ref["pairs"] if int(t) not in dropped},
                      "masked_rtk": {ref["pairs"][str(t)]: ref["ref"][str(t)] for t in dropped}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("output", "data", "walking", "wheel", "cycling", "rtk", "prior", "hervanta"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    data = args.data
    combined = {
        "walking": (walking_subset(args.walking, args.wheel),
                    rtk_cases(data / "tu_wien_scientific", "TuWienWalk", "GNSSPhaseMeasuredRTK"),
                    rtk_cases(data / "pedroam/normalized_0423_pm", "PedROAM", "PedRoamRigGnssIns"),
                    hervanta(args.hervanta),
                    uliss(data / "uliss_zcbiib", Path("docs/research/wp14_uliss_membership_20261201.json")),
                    shake(data / "shakeunlock_2014", "Walking"), oxford(data / "oxford_wpd_validation_20261118")),
        "running": (running_subset(data), shake(data / "shakeunlock_2014", "Running")),
        "cycling": (cycling_cases(args.cycling, args.rtk, args.prior),),
    }
    manifest = {}
    for mode, sources in combined.items():
        target = args.output / f"{mode}.jsonl"
        scores = {}
        with target.open("w") as out:
            for source in sources:
                for track, score in source:
                    if not track["events"] or track["id"] in scores:
                        raise ValueError(f"Empty events or duplicate replay ID: {track['id']}")
                    scores[track["id"]] = score
                    out.write(json.dumps(track, separators=(",", ":"), allow_nan=False) + "\n")
        truth = args.output / f"{mode}-reference.json"
        truth.write_text(json.dumps(scores, allow_nan=False))
        manifest[mode] = {"input_sha256": sha256(target), "reference_sha256": sha256(truth),
                          "windows": dict(Counter(item["dataset"] for item in scores.values())),
                          "ids_sha256": digest("\n".join(scores).encode()).hexdigest()}
    (args.output / "input_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(manifest)


if __name__ == "__main__":
    main()
