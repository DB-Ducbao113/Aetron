#!/usr/bin/env python3
"""Read-only eligibility audit for AETRON's causal temporal environment rules.

This is deliberately an audit, not a threshold search or an evaluation.
The selected classifier requires ten consecutive, physically captured 1-Hz
magnetic epoch means plus reported GPS accuracy and independently labeled
development sessions. A magnetic magnitude is not a ten-epoch variance, and
GPS accuracy forwarded from an earlier fix is not a fresh measurement.

Input inventory is limited to three previously exposed development source
paths and optional explicitly provided AETRON session JSONL files. This tool
does not access protected benchmark fixtures, write data, interpolate times,
make up channels, score classification, or issue thresholds.
"""

from __future__ import annotations

import argparse
from collections import Counter
import csv
from datetime import datetime, timedelta, timezone
import json
import math
from pathlib import Path
from typing import Any


PROJECT = Path(__file__).resolve().parents[3]
# These are the real names imported by calibrate_environment.py and the
# registered development dataset receipt; none implies temporal eligibility.
SOURCES = (
    (
        "CIOD",
        "ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv",
        (
            "no_physical_capture_timestamps",
            "no_reported_gps_accuracy",
            "magnetic_scalar_not_ten_real_one_second_epoch_means",
        ),
    ),
    (
        "HAR-PMD",
        "har_pmd/public_iod_epochs.csv",
        (
            "no_original_reported_gps_accuracy",
            "normalized_epoch_time_requires_original_clock_provenance",
        ),
    ),
    (
        "ADVIO",
        "advio/public_iod_epochs.csv",
        (
            "normalized_gps_accuracy_carries_previous_fix_up_to_five_seconds",
            "original_per_fix_timestamps_not_retained_in_normalized_csv",
            "venue_label_not_observer_timed_transition_truth",
        ),
    ),
)

MAX_ROWS = 100_000  # Operational read cap, not an algorithmic threshold.


def _finite_positive(value: Any) -> bool:
    return (
        isinstance(value, (int, float))
        and not isinstance(value, bool)
        and math.isfinite(value)
        and value > 0
    )


def _iso_aware(value: Any) -> datetime | None:
    if not isinstance(value, str):
        return None
    try:
        instant = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return instant if instant.tzinfo is not None else None


def _csv_sample(path: Path, limit: int = 1000) -> dict[str, Any]:
    """Inspect only the header and a bounded preview; never claim row coverage."""
    try:
        with path.open(newline="", encoding="utf-8-sig") as handle:
            reader = csv.DictReader(handle)
            columns = reader.fieldnames or []
            observed = Counter()
            count = 0
            for row in reader:
                count += 1
                for column in ("mag", "Mag", "gps_accuracy", "timestamp", "second"):
                    if column in row and row[column] not in (None, ""):
                        observed[column] += 1
                if count >= limit:
                    break
        return {
            "columns": columns,
            "sampled_rows": count,
            "nonempty_sample_fields": dict(sorted(observed.items())),
            "sample_limit": limit,
        }
    except (OSError, UnicodeError, csv.Error) as exc:
        return {"read_error": type(exc).__name__}


def audit_public_sources(data_root: Path) -> list[dict[str, Any]]:
    """A source-specific physics audit, regardless of what column names claim."""
    inventory = []
    for name, relative, reasons in SOURCES:
        source = data_root / relative
        row: dict[str, Any] = {
            "source": name,
            "relative_path": relative,
            "present": source.is_file(),
            "eligible": False,
            "blockers": list(reasons),
        }
        if not row["present"]:
            row["blockers"].insert(0, "input_file_not_available_in_selected_data_root")
        else:
            row["sample"] = _csv_sample(source)
        inventory.append(row)
    return inventory


def audit_aetron_session(path: Path) -> dict[str, Any]:
    """Audit captured 1-Hz rows without trusting their on-device ground truth.

    The existing IodRecordEntry JSONL has no device key, independent labeler
    evidence, original GPS fix capture timestamp, or provenance of native
    location accuracy. Even if its row values look numeric, that is not
    sufficient to use it as independently labeled calibration data.
    """
    outcome: dict[str, Any] = {
        "file": str(path),
        "present": path.is_file(),
        "eligible": False,
        "rows_examined": 0,
        "observed_magnetic_epoch_means": 0,
        "observed_positive_gps_accuracy_with_zero_recorded_fix_age": 0,
        "observed_binary_row_labels": {"indoor": 0, "outdoor": 0},
        "aware_capture_timestamps": 0,
        "structural_ten_epoch_joint_windows": 0,
        "blockers": [],
    }
    if not path.is_file():
        outcome["blockers"].append("session_file_missing")
        return outcome
    missing_device = False
    missing_label_provenance = False
    missing_gps_fix_capture = False
    invalid_rows = 0
    truncated = False
    preceding_bucket: int | None = None
    preceding_capture: datetime | None = None
    preceding_label: str | None = None
    streak = 0
    try:
        with path.open(encoding="utf-8") as handle:
            for line in handle:
                if not line.strip():
                    continue
                if outcome["rows_examined"] >= MAX_ROWS:
                    truncated = True
                    break
                outcome["rows_examined"] += 1
                try:
                    entry = json.loads(line)
                    if not isinstance(entry, dict) or not isinstance(entry.get("snapshot"), dict):
                        raise ValueError("not an IOD session record")
                except (json.JSONDecodeError, ValueError):
                    invalid_rows += 1
                    continue
                snapshot = entry["snapshot"]
                instant = _iso_aware(snapshot.get("timestamp"))
                if instant is not None:
                    outcome["aware_capture_timestamps"] += 1
                mag = snapshot.get("magnetic_magnitude_mean")
                valid_magnetic = (
                    snapshot.get("has_imu_data") is True
                    and isinstance(mag, (int, float))
                    and not isinstance(mag, bool)
                    and math.isfinite(mag)
                    and mag >= 0
                )
                if valid_magnetic:
                    outcome["observed_magnetic_epoch_means"] += 1
                fresh_reported_gps = (
                    snapshot.get("has_gps_fix") is True
                    and _finite_positive(snapshot.get("horizontal_accuracy"))
                    and snapshot.get("gps_fix_age_seconds") == 0
                )
                if fresh_reported_gps:
                    outcome["observed_positive_gps_accuracy_with_zero_recorded_fix_age"] += 1
                label = entry.get("ground_truth")
                if label in ("indoor", "outdoor"):
                    outcome["observed_binary_row_labels"][label] += 1
                # Require a ten-epoch magnetic window and observed GPS
                # quality on the decision epoch; intermediate epochs do not
                # need GPS fixes. This remains transport-shape evidence only,
                # not verification of GPS/label origin.
                bucket = (
                    int(instant.astimezone(timezone.utc).timestamp())
                    if instant is not None
                    else None
                )
                if (
                    bucket is not None
                    and valid_magnetic
                    and label in ("indoor", "outdoor")
                ):
                    streak = (
                        streak + 1
                        if preceding_bucket is not None
                        and bucket == preceding_bucket + 1
                        and preceding_capture is not None
                        and instant - preceding_capture >= timedelta(seconds=1)
                        and preceding_label == label
                        else 1
                    )
                    preceding_bucket, preceding_label = bucket, label
                    preceding_capture = instant
                    if streak >= 10 and fresh_reported_gps:
                        outcome["structural_ten_epoch_joint_windows"] += 1
                else:
                    preceding_bucket, preceding_capture, preceding_label, streak = (
                        None,
                        None,
                        None,
                        0,
                    )
                if not isinstance(entry.get("device_key"), str) or not entry["device_key"].strip():
                    missing_device = True
                # These fields are not currently written by IodRecordEntry.
                if not isinstance(entry.get("independent_label_provenance"), dict):
                    missing_label_provenance = True
                if _iso_aware(entry.get("gps_fix_capture_timestamp")) is None:
                    missing_gps_fix_capture = True
    except (OSError, UnicodeError) as exc:
        outcome["blockers"].append(f"read_error_{type(exc).__name__}")
        return outcome
    if invalid_rows:
        outcome["blockers"].append(f"malformed_rows_{invalid_rows}")
    if truncated:
        outcome["blockers"].append("audit_row_cap_exceeded")
    if missing_device or outcome["rows_examined"] == 0:
        outcome["blockers"].append("missing_device_key_or_empty_session")
    if missing_label_provenance or outcome["rows_examined"] == 0:
        outcome["blockers"].append("missing_independent_label_provenance")
    if missing_gps_fix_capture or outcome["rows_examined"] == 0:
        outcome["blockers"].append("missing_original_gps_fix_capture_timestamp")
    if outcome["aware_capture_timestamps"] < outcome["rows_examined"]:
        outcome["blockers"].append("missing_timezone_aware_epoch_timestamps")
    if outcome["observed_magnetic_epoch_means"] == 0:
        outcome["blockers"].append("no_real_magnetic_epoch_means")
    if outcome["observed_positive_gps_accuracy_with_zero_recorded_fix_age"] == 0:
        outcome["blockers"].append("no_observed_fresh_positive_gps_accuracy")
    if not all(outcome["observed_binary_row_labels"].values()):
        outcome["blockers"].append("requires_both_independently_labeled_classes")
    # Even with asserted metadata, this tool does not independently verify an
    # observer or the original receiver's clock, so it does not authorize fit.
    outcome["blockers"].append("original_sensor_and_label_provenance_requires_external_review")
    return outcome


def audit(data_root: Path, session_logs: list[Path] | None = None) -> dict[str, Any]:
    sources = audit_public_sources(data_root)
    sessions = [audit_aetron_session(p) for p in session_logs or ()]
    return {
        "schema": "aetron.temporal_environment.development_input_audit.v1",
        "mode": "read_only_no_search_no_scores",
        "required": [
            "ten_consecutive_physical_one_second_magnetic_magnitude_means",
            "observed_reported_gps_accuracy_with_original_fix_capture_time",
            "independently_labeled_indoor_and_outdoor_development_sessions",
            "grouped_fit_and_validation_without_protected_samples",
        ],
        "data_root": str(data_root),
        "sources": sources,
        "explicit_aetron_sessions": sessions,
        "ready_to_fit": False,
        "decision": "blocked_no_verified_joint_source",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--data-root",
        type=Path,
        default=PROJECT / "tooling" / "data",
        help="Explicit exposed development data root; protected benchmark roots excluded",
    )
    parser.add_argument(
        "--session-jsonl",
        type=Path,
        action="append",
        default=[],
        help="Optional explicitly provided IOD recording; counts only, no label adoption",
    )
    args = parser.parse_args()
    print(json.dumps(audit(args.data_root, args.session_jsonl), indent=2))


if __name__ == "__main__":
    main()
