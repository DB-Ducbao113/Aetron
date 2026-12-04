"""Run pinned Oak on full recordings and on the fixed Aetron 10 s partition."""

import argparse
import hashlib
import json
import subprocess
import sys
from collections import defaultdict
from pathlib import Path
from statistics import fmean, median
from time import perf_counter


AUTHOR = "45fb41038bd46c25d9e6a4442aa74fa03b501317"
P0_SHA256 = "e6ef56c2a3ab1eb580919907c1ff6804f4a203b97334976993a8efc3fc50964b"


def replay(args):
    with args.p0_fixture.open("rb") as source:
        if hashlib.file_digest(source, "sha256").hexdigest() != P0_SHA256:
            raise ValueError("Expected the frozen 509-trial P0 fixture")
    checkout = args.author_checkout.resolve()
    git = ["git", "-C", str(checkout)]
    if subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip() != AUTHOR:
        raise ValueError(f"Expected author revision {AUTHOR}")
    if subprocess.check_output([*git, "status", "--porcelain", "--", "src"]):
        raise ValueError("Expected unmodified author source")
    sys.path.insert(0, str(checkout / "src"))
    import numpy as np
    from forest.oak.base import find_walking, preprocess_bout

    with args.p0_fixture.open() as source, args.output.open("w") as output:
        for index, line in enumerate(source):
            row = json.loads(line)
            times, x, y, z = np.asarray(row["samples"]).T
            if np.any(np.diff(times) <= 0):
                raise ValueError(f"Non-increasing capture time in row {index}")
            started = perf_counter()
            _, magnitude = preprocess_bout((times - times[0]) / 1e6, x, y, z)
            preprocess_s = perf_counter() - started
            if not magnitude.size:
                raise ValueError(f"No complete epoch in row {index}")
            started = perf_counter()
            full = find_walking(magnitude)
            full_s = perf_counter() - started
            started = perf_counter()
            split = np.concatenate([
                find_walking(magnitude[offset:offset + 100])
                for offset in range(0, magnitude.size, 100)
            ])
            split_s = perf_counter() - started
            if full.shape != split.shape:
                raise ValueError(f"Different time supports in row {index}")
            full_sum = float(full.sum())
            split_sum = float(split.sum())
            result = {
                "index": index,
                "cohort": row["dataset"],
                "truth": row["truth"],
                "frozen_author_10s": row["author"],
                "full_fractional": full_sum,
                "split_fractional": split_sum,
                "full_round": round(full_sum),
                "full_truncate": int(full_sum),
                "split_round": round(split_sum),
                "epochs": full.size,
                "changed_epochs": int(np.count_nonzero(full != split)),
                "changed_first_10_epochs": int(np.count_nonzero(full[:10] != split[:10])),
                "duration_us": int(times[-1] - times[0]),
                "preprocess_s": preprocess_s,
                "full_s": full_s,
                "split_s": split_s,
            }
            output.write(json.dumps(result) + "\n")

    # Exercise the same continuous burst as the deterministic Dart fixture.
    t = np.arange(1501) / 100
    z = 9.80665 * (1 + np.where((t >= 8) & (t < 12), 0.25 * np.sin(2 * np.pi * 1.8 * (t - 8)), 0))
    _, magnitude = preprocess_bout(t, np.zeros_like(t), np.zeros_like(t), z)
    full = float(find_walking(magnitude).sum())
    split = float(find_walking(magnitude[:100]).sum() + find_walking(magnitude[100:]).sum())
    if not np.isclose(full, 7.4, rtol=0, atol=1e-10) or split != 0:
        raise ValueError("Unexpected author result on the fixed split witness")
    print(json.dumps({"boundary_witness_full_fractional": full, "boundary_witness_split_fractional": split}))


def describe(values):
    if not values:
        return {"n": 0}
    ordered = sorted(values)
    n = len(ordered)
    return {
        "n": n,
        "min": ordered[0],
        "median": median(ordered),
        "p95_nearest_rank": ordered[(95 * n + 99) // 100 - 1],
        "max": ordered[-1],
    }


def summarize(args):
    with args.author.open() as author, args.delivery.open() as delivery:
        cohorts = defaultdict(list)
        integer_differences = []
        for before_line, after_line in zip(author, delivery, strict=True):
            before, after = json.loads(before_line), json.loads(after_line)
            for field in ("index", "cohort", "truth", "duration_us"):
                if before[field] != after[field]:
                    raise ValueError(f"Author/adapter input mismatch in {field}")
            row = before | after
            cohorts[row["cohort"]].append(row)
            if row["split_round"] != row["core"]:
                integer_differences.append({
                    "index_zero_based": row["index"],
                    "cohort": row["cohort"],
                    "author_10s": row["split_round"],
                    "dart_core": row["core"],
                })
    expected = {"cambridge": 117, "oxford": 12, "pedeval": 90, "shake": 290}
    if {name: len(rows) for name, rows in cohorts.items()} != expected:
        raise ValueError("Unexpected P0 cohort counts")

    methods = ("full_round", "full_truncate", "split_round", "core", "adapter")
    timing_fields = (
        "first_live_positive_since_start_us",
        "live_support_lag_us",
        "terminal_support_lag_us",
        "positive_callback_us",
        "flush_us",
        "callback_max_us",
    )
    panels = {}
    for name, rows in cohorts.items():
        counts = {}
        for method in methods:
            errors = [row[method] - row["truth"] for row in rows]
            counts[method] = {
                "steps": sum(row[method] for row in rows),
                "positive_trials": sum(row[method] > 0 for row in rows),
                "exact_reference_trials": sum(error == 0 for error in errors),
                "mae_steps_per_trial": fmean(abs(error) for error in errors),
                "bias_steps_per_trial": fmean(errors),
            }
        timings = {}
        for field in timing_fields:
            values = []
            for row in rows:
                value = row[field]
                if isinstance(value, list):
                    values.extend(value)
                elif value is not None:
                    values.append(value)
            timings[field] = describe(values)
        panels[name] = {
            "trials": len(rows),
            "truth_steps": sum(row["truth"] for row in rows),
            "full_fractional_steps": sum(row["full_fractional"] for row in rows),
            "split_fractional_steps": sum(row["split_fractional"] for row in rows),
            "counts": counts,
            "full_vs_split_count_differences": sum(r["full_round"] != r["split_round"] for r in rows),
            "full_vs_split_changed_epochs": sum(r["changed_epochs"] for r in rows),
            "trials_with_first_block_epoch_changes_among_longer_bouts": sum(
                r["epochs"] > 10 and r["changed_first_10_epochs"] > 0 for r in rows
            ),
            "trials_with_more_than_10_epochs": sum(r["epochs"] > 10 for r in rows),
            "split_vs_frozen_count_differences": sum(r["split_round"] != r["frozen_author_10s"] for r in rows),
            "core_vs_adapter_count_differences": sum(r["core"] != r["adapter"] for r in rows),
            "duration_us": sum(r["duration_us"] for r in rows),
            "callback_total_us": sum(r["callback_total_us"] for r in rows),
            "sample_callbacks": sum(r["sample_callbacks"] for r in rows),
            "callbacks_over_capture_interval": sum(r["callbacks_over_capture_interval"] for r in rows),
            "python_preprocess_host_s": sum(r["preprocess_s"] for r in rows),
            "python_full_host_s": sum(r["full_s"] for r in rows),
            "python_split_host_s": sum(r["split_s"] for r in rows),
            "first_positive_only_at_terminal_flush": sum(
                r["first_live_positive_since_start_us"] is None
                and r["first_positive_since_start_us"] is not None for r in rows
            ),
            "timings": timings,
        }
    result = {
        "author_commit": AUTHOR,
        "p0_input_sha256": P0_SHA256,
        "cohorts": panels,
        "core_integer_differences": integer_differences,
    }
    args.output.write_text(json.dumps(result, indent=2) + "\n")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(required=True)
    replay_cmd = commands.add_parser("replay")
    replay_cmd.add_argument("author_checkout", type=Path)
    replay_cmd.add_argument("p0_fixture", type=Path)
    replay_cmd.add_argument("output", type=Path)
    replay_cmd.set_defaults(run=replay)
    summary_cmd = commands.add_parser("summarize")
    summary_cmd.add_argument("author", type=Path)
    summary_cmd.add_argument("delivery", type=Path)
    summary_cmd.add_argument("output", type=Path)
    summary_cmd.set_defaults(run=summarize)
    args = cli.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
