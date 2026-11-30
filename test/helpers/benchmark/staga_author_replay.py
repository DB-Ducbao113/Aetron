"""Run Spang et al.'s Stop & Go Classifier on the original STAGA CSV."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import numpy as np
import pandas as pd

PAPER_ERA = "8cb9b70694e353e6bad6e78c46cdb5c20d27e51d"
PUBLISHED_CSV_SHA256 = "7a712216959121a31c3cbd144e5b389a2303be34f97491bada3f12eaaf9105df"


def metrics(expected, predicted):
    tp = int(np.count_nonzero(expected & predicted))
    fp = int(np.count_nonzero(~expected & predicted))
    fn = int(np.count_nonzero(expected & ~predicted))
    tn = int(np.count_nonzero(~expected & ~predicted))
    return {
        "tp": tp, "fp": fp, "fn": fn, "tn": tn,
        "precision": tp / (tp + fp),
        "recall": tp / (tp + fn),
        "f1": 2 * tp / (2 * tp + fp + fn),
        "balanced_accuracy": (tp / (tp + fn) + tn / (tn + fp)) / 2,
    }


def score_intervals(gps_times, intervals):
    # Count every source epoch, including coordinates that the engine
    # deduplicates. A source sample at the first epoch of a trip is moving.
    predicted = np.zeros(len(gps_times), dtype=bool)
    for start, stop in intervals[["start", "stop"]].itertuples(index=False):
        first, last = gps_times.searchsorted([start, stop], side="left")
        predicted[first:last] = True
    return predicted


def compare_hervanta(path, classifier_class):
    """Check the unmodified author classifier on the Supabase replay windows."""
    from pyproj import Transformer

    sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "backend/tests"))
    from hervanta_gps_cases import hervanta_cases

    transform = Transformer.from_crs(4326, 3035, always_xy=True)
    grace = pd.Timedelta(seconds=5)
    for name, reference_stationary, fixes in hervanta_cases(path):
        times = pd.to_datetime([t for t, _ in fixes], unit="ms", utc=True).tz_convert("Europe/Berlin")
        frame = pd.DataFrame(fields for _, fields in fixes)
        x, y = transform.transform(frame.longitude, frame.latitude)
        classifier = classifier_class()
        outcome = {"case": name, "reference_stationary": reference_stationary}
        if len(set(zip(x, y))) < classifier.max_window_size:
            outcome.update(whole_workout_stop=None, reason="too_few_unique_fixes")
        else:
            stops = classifier.read(times, x, y).run()
            outcome.update(
                stop_intervals=len(stops),
                whole_workout_stop=any(
                    start <= times[0] + grace and end >= times[-1] - grace
                    for start, end in stops[["start", "stop"]].itertuples(index=False)
                ),
            )
        print(json.dumps(outcome), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("author_checkout", type=Path)
    parser.add_argument("staga_csv", type=Path, nargs="?")
    parser.add_argument("--hervanta-zip", type=Path)
    parser.add_argument("--revision", default=PAPER_ERA)
    parser.add_argument("--motion", action="store_true")
    parser.add_argument("--comparison-slice", action="store_true")
    args = parser.parse_args()
    if (args.staga_csv is None) == (args.hervanta_zip is None):
        parser.error("Provide either STAGA CSV or --hervanta-zip")
    if args.hervanta_zip is not None and (args.motion or args.comparison_slice):
        parser.error("--motion and --comparison-slice require STAGA CSV")
    git = subprocess.check_output(
        ["git", "-C", str(args.author_checkout), "rev-parse", "HEAD"],
        text=True,
    ).strip()
    if git != args.revision:
        raise ValueError(f"Expected author revision {args.revision}, got {git}")
    source = (args.author_checkout / "StopGoClassifier.py").read_bytes()
    original = subprocess.check_output(
        ["git", "-C", str(args.author_checkout), "show", f"{git}:StopGoClassifier.py"]
    )
    if source != original:
        raise ValueError("Author classifier source was modified")
    sys.path.insert(0, str(args.author_checkout.resolve()))
    from StopGoClassifier import StopGoClassifier

    if args.hervanta_zip is not None:
        compare_hervanta(args.hervanta_zip, StopGoClassifier)
        return
    if hashlib.sha256(args.staga_csv.read_bytes()).hexdigest() != PUBLISHED_CSV_SHA256:
        raise ValueError("Unexpected STAGA CSV content")

    data = pd.read_csv(args.staga_csv)
    if args.comparison_slice:
        data = data.iloc[20000:40000].reset_index(drop=True)
    gps_times = pd.to_datetime(data.ts, utc=True).dt.tz_convert("Europe/Berlin")
    truth = data.diary_label.eq("stop").to_numpy()
    classifier = StopGoClassifier()
    classifier.read(gps_times, data.x, data.y, data.motion_score if args.motion else None)
    stops = classifier.run()
    samples = classifier.samples_df
    predictions = score_intervals(gps_times, stops)
    print(json.dumps({
        "author_revision": git,
        "motion_score": args.motion,
        "total_gps_samples": len(data),
        "author_sample_classifications": len(samples),
        "classified_stop_intervals": len(stops),
        "minimum_stop_seconds": classifier.settings["MIN_STOP_INTERVAL"],
        "before_merge_present_samples": metrics(truth[samples.index], samples.is_stop.to_numpy()),
        "after_merge_all_samples": metrics(truth, predictions),
    }))


if __name__ == "__main__":
    main()
