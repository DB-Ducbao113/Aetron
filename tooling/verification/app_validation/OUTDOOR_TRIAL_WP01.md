# WP01 — Outdoor GPS data preparation

First, deliberately small increment of `research/final-refinement` from `dev` (e8c2481d00789b6dd8179ec3c0ad777fa013666c). Retain the selected walking/running/cycling processors, P01, arbiter, ledger, Isar and production database unchanged. This tool packages recorded data, not a new GPS algorithm or a completed replay.

## Collect and prepare one workout

Use actual outdoor Walking, Running or Cycling. Measure the identical path with a checked measuring wheel, mark start/end, record device/placement and trial conditions privately, and keep the reference independent of the app's distance. Keep the physical trial (and related recordings) wholly in one split. Motor vehicle recordings are diagnostic only.

From the repository root, generate a SELECT (substitute the UUIDs of your own authorized workout and owner):

```sh
python3 tooling/verification/app_validation/outdoor_trial.py sql --workout-id WORKOUT_UUID --owner-id OWNER_UUID
```

Run the generated SELECT in your authorized Supabase SQL Editor or read-only psql session; it requires access to the existing service-only audit view. Export all result rows as CSV, with headers, without truncation. Confirm the workout finished and its raw upload completed. Keep CSVs under ignored `exports/` or private storage. Do not share identifiers, credentials or coordinates.

Prepare a trial (example distance only; replace with the actual wheel measurement):

```sh
python3 tooling/verification/app_validation/outdoor_trial.py prepare --csv exports/input.csv --workout-id WORKOUT_UUID --actual-activity walking --split development --reference-m 500 --output exports/walking/W01
```

Repeat with running/cycling. For an existing motorcycle recording use `--actual-activity motorcycle --split diagnostic` without `--reference-m`. `final` is for a new physical session withheld from tuning; do not assign a tuned workout to that split.

Output is byte-identical `raw.csv` plus `manifest.json` containing source SHA-256, activity, operator-declared reference, counts, duplicate timestamps, gaps and missing fields. No smoothing, deletion or downsampling occurs. The manifest is not proof of ground-truth accuracy, upload completeness, physical activity or independent split custody. Verify those separately.

## Check

```sh
cd tooling/verification/app_validation
python3 -m unittest -v test_outdoor_trial.py
```

Six synthetic-input tests passed locally when authoring; Flutter/Isar and a live export are not exercised by these tests. Historical data only stores capture timestamp and server ingestion, not true device receipt time or heading accuracy. The SELECT exposes null when these keys are absent; never substitute ingestion time for receipt time. Ordering is by capture timestamp then row ID, not original arrival order.

## Next increment

1. Persist actual receipt timestamp and heading accuracy from the live Position callback through Isar and raw upload, using an additive nullable schema change and compatible local/remote rollout; verify Flutter build, existing-database upgrade and sync/retry before enabling it.
2. Connect these private trials to the existing causal Record replay for all three outdoor activities, preserving timing and gaps. Report total-distance error only when reference is aligned; no position RMSE from a wheel alone. Existing public benchmark results remain supporting evidence.
3. Capture and verify a short pilot workout on a real device before collecting the three evaluation datasets. Indoor/pedometer and adaptive switching remain real-device field tests; do not infer them from GPS-only data.

No production migration, worker dispatch, deployment or algorithm selection is part of this increment.
