# Temporal environment classifier: input audit and DEV evaluation gate

**Checkpoint:** 2026-12-05, candidate `aa405a1e385d289e9a362dba0ba0bbaca11bbfbe`.
**Result:** **BLOCKED — no verified compatible joint DEV input in this worktree.**
No temporal calibration, candidate threshold, classification metric, reference
accuracy, field measurement or independent benchmark was run or generated.

The selected
`lib/features/iod/domain/services/temporal_environment_classifier.dart`
expects a variance across **ten consecutive 1-Hz epoch magnetic magnitude
means** (µT²), corroborated by actual Geolocator-reported horizontal accuracy
in metres or a known, observed fix-age outage. Its source-labeled daylight
branch is separate. The registered search would derive magnetic variance
and GPS-accuracy cutoffs from real FIT distributions; it must not fit synthetic
values, copy the earlier magnitude-only cutoffs, or treat missing inputs as
zero. Consult
[`ADAPTIVE_TEMPORAL_CLASSIFIER.md`](ADAPTIVE_TEMPORAL_CLASSIFIER.md),
especially lines 13–27, for the already registered rule and source split.

## Exact blockers

| Development source | Documented availability | Why it cannot fit the selected temporal classifier |
| --- | --- | --- |
| CIOD | Aggregate DEV receipt records 1,046,997 FIT and 224,559 validation rows; original file absent from this worktree | `Mag` is a scalar without independently captured consecutive 1-second epochs, and physical timestamps/GPS accuracy are absent. The old Dart adapter assigns artificial 1-second timestamps and computes *five-row* magnetic variance; these are not compatible. |
| HAR-PMD | Normalized 1-Hz magnetometer means with indoor/outdoor route context; original normalized CSV absent here | The preparation adapter deliberately sets GPS accuracy to `None`; its GPS field is an unavailable channel. It cannot support the joint rule, even if the magnetometer is present. |
| ADVIO | Normalized iPhone magnetometer means and some GPS accuracy, with published venue context; normalized CSV and original route ZIPs absent here | Its normalized `gps_accuracy` is carried forward from the most recent platform-location fix for up to five seconds; the actual source fix capture timestamp is discarded. Venue labels are not independently timed doorway labels. Re-extraction from authenticated raw ZIPs with per-fix timestamps and verified label boundaries would need a new, documented audit before admissibility. |
| AETRON iOS session JSONL | A real acquisition/export pipeline exists; no trial files passed or bundled | `IodRecordEntry` stores epoch mean, snapshot timestamp, GPS-accuracy/fix age, and self- or manually assigned truth, but not a stable `device_key`, externally verified observer-label provenance, or original GPS fix capture timestamp. Such rows alone cannot establish DEV eligibility. |

Evidence: `tooling/verification/adaptive_tracking/calibrate_environment.py`
lines 59–95 (prior magnitude-only input); `test/helpers/iod/prepare_public_iod_epochs.py`
lines 64–105 and 136–179 (HAR/ADVIO acquisition);
`test/helpers/iod/ciod_dataset_adapter.dart` lines 197–208 and 238–260;
`lib/features/iod/domain/models/iod_record_entry.dart` lines 42–130; and
`docs/research/SYSTEM_DATASET_PREPARATION.json` CIOD/HAR-PMD/ADVIO inventory.
The previous `259b13a` magnitude-only search is reported separately in
[`ADAPTIVE_ENVIRONMENT_CALIBRATION.md`](ADAPTIVE_ENVIRONMENT_CALIBRATION.md);
its cutoffs are **not** temporal magnetic-variance cutoffs.

The offline aggregate receipt is retained in
`docs/research/adaptive_environment_development_20261205.json`, but it is
an aggregated report, not a recoverable measured 1-Hz GPS/magnetometer
time series. No physical input logs or protected benchmark paths were used
to generate the present audit.

## Runnable, read-only audit

No external Python dependencies, downloads or source-code modifications:

```sh
python3 -B tooling/verification/adaptive_tracking/temporal_environment_development.py
python3 -B tooling/verification/adaptive_tracking/temporal_environment_development.py --data-root /path/to/exposed/development/tooling/data
python3 -B tooling/verification/adaptive_tracking/temporal_environment_development.py --session-jsonl /path/to/explicit/session.jsonl
python3 -B -m unittest discover -s tooling/verification/adaptive_tracking -p 'test_temporal_environment_development.py' -v
```

Outputs JSON to stdout. It checks only the three documented source paths
under the chosen root, plus explicitly specified session JSONL files.
It samples at most 1,000 CSV rows for a **schema preview**, and scans at most
100,000 JSONL rows per explicitly named session. The cap is an I/O guard,
not a classification parameter. It reports presence, observed channel
counts, timezone-aware epoch timestamps, and structurally consecutive
ten-epoch magnetic windows with at least one physical second between
consecutive timestamps (preventing integer-bucket boundary compression)
and GPS accuracy available at the decision epoch; none of these
observations independently verifies the true
source of a label, an original GPS fix capture, sensor hardware, or split
membership. It never emits calibrated thresholds, F1/accuracy, or eligibility
based on unverified same-file provenance assertions.

### Observed run in this worktree

- All three normalized development CSVs: **absent** at the default
  `tooling/data` paths; the dataset receipt/documentation exist.
- Explicit real iOS session logs: **none provided**.
- `ready_to_fit: false`; `decision: blocked_no_verified_joint_source`.
- `python3 -B -m unittest discover ... -v`: **8 passed**, including
  missing source, misleading normalized columns, artificial structural
  JSONL, gaps/duplicates, compressed epoch timestamps, GPS only at the
  decision epoch, invalid reported accuracy and self-asserted
  provenance. Tests use temporary structural fixtures only; they do not
  constitute research data or calibration.

## Conditions for an actual bounded DEV replay

1. Supply unmodified, source-verified existing recordings with original
   capture time and sensor units, non-synthetic mean of real magnetic
   magnitude samples for each 1-second epoch, and **actual per-fix**
   horizontal accuracy/capture time (including gaps). Keep the raw
   sensor events to reproduce averaging. A cached accuracy value must
   preserve its original fix time and be marked stale rather than a
   new measurement.
2. Establish separately documented, independently observed labels for
   **both Indoor and Outdoor** and immutable session/device/person group
   identifiers. Preserve real transitions and ambiguous regions as
   unknown; do not infer labels from GPS quality or trim difficult sections
   based on classifier predictions. Record hashes and availability per
   platform. Keep protected held-out groups outside fitting.
3. Freeze the registered 10-epoch window, FIT quantile candidate list,
   grouped validation split and metric handling before the first fit.
   Evaluate the **entire joint rule** with Uncertain as a miss,
   per-class confusion/precision/recall/F1, offered-row coverage and
   per-dataset macro results. If the inputs remain insufficient,
   retain the uncalibrated/Uncertain path without inventing a V/G pair.

This assigned checkpoint implements only the **input audit** because these
prerequisites were not met. No independent Field Evaluation or system
benchmark dataset/fixture was accessed, modified, regenerated or scored.
