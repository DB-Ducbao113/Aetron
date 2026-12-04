"""Audit the FDA publisher's public sample separately from the Synapse cohort."""

import argparse
from bisect import bisect_left
from collections import defaultdict
import csv
from decimal import Decimal
from hashlib import sha256
import json
from math import hypot, isfinite
from pathlib import Path, PurePosixPath
import re
from zipfile import ZipFile

from fda_walking_reference import ContactFrame, prepare_reference_intervals

REVISION = "1bc52d3d3c23b5bf61dc912efb92dd9566a1fab8"
SAMPLE_DIGEST = "27f5bf94debf486b3028a1b139dde86994710efe37f6f678ddd72588733180aa"
PUBLISHER = "https://github.com/dbp-osel/wearables-for-gait-synchronized-smartphone-imu-and-walkway-data"
SECOND_FRAMES = 100
FRAME_US = 10_000
SECOND_US = 1_000_000
SHIFT_FRAMES = 10
MIN_SECONDS = 3
OAK_GRID_US = 100_000
MAX_PHONE_GAP_US = 20_000
ROLES = {
    "observation": r"iPhone10/AccelerometerUncalibrated\.csv",
    "phone_reference_clock": r"IMU_iPhone10/[^/]+\.txt",
    "bilateral_contacts": r"Walkway/[^/]+ - Contact\.txt",
    "plate_pass_support": r"Walkway/[^/]+ - Sensors\.txt",
}


def asset_roles(archive, placement):
    files = {}
    for item in archive.infolist():
        member = PurePosixPath(item.filename)
        if f"iOS{placement}_ANDROID" not in item.filename or item.is_dir():
            continue
        prefix = ("SAMPLERAWDATA", "DATA", "DATA", "Subject05")
        if member.parts[:4] != prefix or member.parts[5] != "Deg_0":
            raise ValueError("Unexpected sample acquisition")
        for role, pattern in ROLES.items():
            if re.fullmatch(pattern, "/".join(member.parts[-2:])):
                if role in files:
                    raise ValueError(f"Duplicate {placement} {role}")
                files[role] = item
    if files.keys() != ROLES.keys():
        raise ValueError(f"Missing required sample role for {placement}")
    return files


def rows(payload):
    return csv.DictReader(payload.decode("utf-8-sig").splitlines()[9:], delimiter=";")


def frame(row):
    position = Decimal(row["Time (sec.)"]) * SECOND_FRAMES
    if position != position.to_integral_value() or position < 0:
        raise ValueError("Expected a native 100 Hz plate frame")
    return int(position)


def contact_bit(value):
    bit = Decimal(value)
    if bit not in (0, 1):
        raise ValueError("Expected a measured binary contact")
    return int(bit)


def audit_plate(contacts, sensors, phone, ref_imu):
    by_frame = {}
    for row in rows(contacts):
        tick = frame(row)
        if tick != len(by_frame):
            raise ValueError("Missing or nonmonotonic contact frame")
        by_frame[tick] = tuple(contact_bit(row[f"{side} Foot Contact"]) for side in ("Left", "Right"))

    pass_frames = defaultdict(set)
    starts = {}
    for row in rows(sensors):
        foot, pass_id = row["Foot"], row["Pass"]
        if foot not in ("Left", "Right") or not pass_id:
            continue
        tick = frame(row)
        if tick not in by_frame or tick == 0:
            raise ValueError("Sensor event lacks an observed contact frame and predecessor")
        p = int(pass_id)
        pass_frames[p].add(tick)
        key = p, foot, int(row["Foot Count"]), int(row["Footfall"])
        starts[key] = min(tick, starts.get(key, tick))

    phone_samples, offset_us = alignment(phone, ref_imu)
    passes = []
    observations = []
    last_pass_end = -1
    for pass_id, ticks in sorted(pass_frames.items()):
        start, end = min(ticks), max(ticks)
        if start <= last_pass_end:
            raise ValueError("Overlapping or nonmonotonic plate passes")
        last_pass_end = end
        for index, side in enumerate(("Left", "Right")):
            binary_rises = [tick for tick in range(start, end + 1)
                            if by_frame[tick - 1][index] == 0 and by_frame[tick][index] == 1]
            first_sensor_ticks = sorted(tick for (p, foot, _, _), tick in starts.items()
                                        if (p, foot) == (pass_id, side))
            if not binary_rises or binary_rises != first_sensor_ticks:
                raise ValueError(f"Plate contact and sensor onset disagree for pass {pass_id} {side}")
        # Only frames tied to a demonstrated pass are assigned. A frame absent
        # from Sensors breaks conservative support, even if Contact reports zero.
        intervals = prepare_reference_intervals(
            ContactFrame(tick + 1, *by_frame[tick], str(pass_id))
            for tick in sorted(ticks)
        )
        support = replay_support(intervals, by_frame, phone_samples, offset_us)
        if support["status"] == "eligible":
            observations.append((pass_id, support.pop("samples")))
        passes.append({
            "pass": pass_id,
            "first_and_last_contact_support_frames": [start, end],
            "finite_pass_replay": support,
            "sensor_blank_frames_within_pass": end - start + 1 - len(ticks),
            "reference_intervals": [
                {"start_frame": item.start_frame - 1,
                 "end_frame_exclusive": item.end_frame_exclusive - 1,
                 "left_steps": item.left_steps,
                 "right_steps": item.right_steps}
                for item in intervals
            ],
        })
    if not passes:
        raise ValueError("No supported plate passes")
    return passes, observations


def alignment(phone, ref_imu):
    samples = [
        (round(Decimal(row["seconds_elapsed"]) * SECOND_US),
         *(-9.80665 * float(row[axis]) for axis in ("x", "y", "z")))
        for row in csv.DictReader(phone.decode("utf-8-sig").splitlines())
    ]
    if any(b[0] <= a[0] for a, b in zip(samples, samples[1:])):
        raise ValueError("Nonmonotonic phone acceleration clock")
    if not all(isfinite(value) for sample in samples for value in sample[1:]):
        raise ValueError("Nonfinite phone acceleration")

    imu = list(csv.DictReader(ref_imu.decode("utf-8-sig").splitlines()[4:]))
    ids = [int(row["PacketCounter"]) for row in imu]
    if any((b - a) % 65536 != 1 for a, b in zip(ids, ids[1:])):
        raise ValueError("Gapped Xsens packet clock")
    norm = [hypot(*(float(row[key]) for key in ("Acc_X", "Acc_Y", "Acc_Z"))) for row in imu]
    imu_peak = max(range(len(norm)), key=norm.__getitem__)
    phone_peak = max(samples, key=lambda sample: hypot(*sample[1:]))[0]
    return samples, phone_peak - imu_peak * FRAME_US


def replay_support(intervals, by_frame, phone_samples, offset_us):
    timestamps = [sample[0] for sample in phone_samples]
    support = None
    for item in intervals:
        # prepare_reference_intervals stores positive frame IDs. Retain the
        # observed predecessor and every frame under each tested clock shift.
        start_frame = item.start_frame - 1
        end_frame = item.end_frame_exclusive - 1
        earliest_us = (start_frame + SHIFT_FRAMES) * FRAME_US + offset_us
        latest_us = (end_frame - SHIFT_FRAMES) * FRAME_US + offset_us
        first = bisect_left(timestamps, earliest_us)
        if first == len(timestamps):
            continue
        start_us = timestamps[first]
        seconds = (latest_us - start_us) // SECOND_US
        if seconds < MIN_SECONDS:
            continue
        end_us = start_us + seconds * SECOND_US
        last = bisect_left(timestamps, end_us)
        observed_us = timestamps[first:last]
        last_grid = end_us - OAK_GRID_US
        if observed_us[-1] <= last_grid or any(
            b - a > MAX_PHONE_GAP_US for a, b in zip(observed_us, observed_us[1:])
        ):
            continue
        support = (first, last, start_us, end_us, seconds)
        break
    if support is None:
        return {"status": "insufficient_contiguous_sensor_or_plate_coverage"}

    first, last, start_us, end_us, seconds = support
    nominal_frame = (start_us - offset_us + FRAME_US - 1) // FRAME_US
    counts_by_shift = []
    for shift in range(-SHIFT_FRAMES, SHIFT_FRAMES + 1):
        lo = nominal_frame + shift
        hi = lo + seconds * SECOND_FRAMES
        counts = tuple(
            sum(by_frame[tick - 1][side] == 0 and by_frame[tick][side] == 1
                for tick in range(lo, hi))
            for side in range(2)
        )
        counts_by_shift.append(counts)

    left, right = counts_by_shift[SHIFT_FRAMES]
    response = {
        "source_start_us": start_us,
        "source_end_us_exclusive": end_us,
        "source_observed_end_us": timestamps[last - 1],
        "nominal_plate_start_frame": nominal_frame,
        "duration_seconds": seconds,
        "reference_left_steps": left,
        "reference_right_steps": right,
        "reference_total_steps_min_over_clock_shifts": min(map(sum, counts_by_shift)),
        "reference_total_steps_max_over_clock_shifts": max(map(sum, counts_by_shift)),
    }
    if len(set(map(sum, counts_by_shift))) > 1:
        return {**response, "status": "unstable_count_under_clock_shift"}
    return {
        **response,
        "status": "eligible",
        "samples": [(timestamp - start_us, x, y, z)
                    for timestamp, x, y, z in phone_samples[first:last]],
    }


def prepare(sample):
    digest = sha256(sample.read_bytes()).hexdigest()
    if digest != SAMPLE_DIGEST:
        raise ValueError("Publisher sample bytes differ from the registered archive")
    result, observations = {}, []
    with ZipFile(sample) as archive:
        if archive.testzip() is not None:
            raise ValueError("Publisher sample contains a corrupt member")
        for placement in ("back", "thigh"):
            files = asset_roles(archive, placement)
            payloads = {role: archive.read(item) for role, item in files.items()}
            passes, inputs = audit_plate(payloads["bilateral_contacts"], payloads["plate_pass_support"],
                                         payloads["observation"], payloads["phone_reference_clock"])
            observations += [{"id": f"{placement}/{pass_id}", "samples": samples}
                             for pass_id, samples in inputs]
            result[placement] = {
                "assets": {
                    role: {"member": item.filename, "sha256": sha256(payloads[role]).hexdigest()}
                    for role, item in files.items()
                },
                "passes": passes,
            }

    intervals = [segment for lane in result.values() for candidate in lane["passes"]
                 for segment in candidate["reference_intervals"]]
    return {
        "source": f"{PUBLISHER}/blob/{REVISION}/SAMPLERAWDATA.zip",
        "revision": REVISION,
        "archive_sha256": digest,
        "source_role": "public_sample_reference_feasibility",
        "finite_pass_sensitivity_shift_frames": [-SHIFT_FRAMES, SHIFT_FRAMES],
        "finite_pass_minimum_seconds": MIN_SECONDS,
        "clock_shift_is_a_sensitivity_range": True,
        "participant_groups": 1,
        "orientation_degrees": 0,
        "frame_rate_hz": SECOND_FRAMES,
        "plate_time_origin": "native contact export frame 0",
        "full_10s_reference_intervals": sum(row["end_frame_exclusive"] - row["start_frame"] >= 1000
                                             for row in intervals),
        "placements": result,
    }, observations


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sample", type=Path)
    parser.add_argument("--observations", type=Path, help="New private label-free JSONL")
    args = parser.parse_args()
    manifest, observations = prepare(args.sample)
    if args.observations:
        with args.observations.open("x") as output:
            for row in observations:
                output.write(json.dumps(row, separators=(",", ":")) + "\n")
    print(json.dumps(manifest, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
