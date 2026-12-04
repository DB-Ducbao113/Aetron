# Final unified application benchmark preparation

Prepared on 2026-12-03 at `2b36e7e`. The post-selection harness is ready for the selected application build. The current development comparison retains 203 Caramaschi Walking workouts, 88 SHL Running workouts and 28 TU Wien Cycling workouts. The published archive proves 319 host control matches at `b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a`. No new app replay, device run or database run was performed for this preparation. [Control parity receipt](architecture_factorial_application_control_20261203.json) · [Mixed replay receipt and manifests](final_integrated_system_results.json) · [Frozen factorial protocol](ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md)

## Run after selection closes

Use a new output directory and a clean checkout at the commit integrating the three selected runtime profiles. Set `PRIMARY` to the frozen primary archive, `SELECTION` to its final factorial score report, `CONTROL_APP` to the archived mixed application control, `SELECTED_APP` to the fresh output directory, `APP_WORKTREE` to the clean checkout, `APP_SHA` to its full SHA and `RTK_REFERENCE` to the pinned Cycling RTK reference. Use absolute local paths for the archives and worktree.

```sh
(
set -eu
bench=tooling/verification/integrated_benchmark
research=docs/research

# Preflight checks the pinned matrix and all three complete selection rows.
PYTHONPATH="$bench" python3 - "$PRIMARY" "$SELECTION" <<'PY'
import sys
from pathlib import Path
from architecture_factorial import registered
from architecture_factorial_application import selected_profiles
from exhaustive_primary import load

primary, selection = map(Path, sys.argv[1:])
print(selected_profiles(registered(primary), load(selection)))
PY

mkdir "$SELECTED_APP"
for file in input_manifest.json sensor-input.jsonl reference.json; do
  ln -s "$CONTROL_APP/$file" "$SELECTED_APP/$file"
done
python3 "$bench/final_replay.py" run "$SELECTED_APP" "$APP_WORKTREE" "$APP_SHA" \
  --manifest "$research/final_integrated_system_input_manifest.json"
python3 "$bench/architecture_factorial_application.py" "$PRIMARY" "$SELECTED_APP" \
  "$SELECTED_APP/final-primary-report.json" --runtime "$APP_SHA" \
  --selection "$SELECTION" --baseline-app "$CONTROL_APP" --rtk-source "$RTK_REFERENCE"
)
```

Stop after any failed command. The checker validates the frozen factorial roster, complete result counts, top eligible configuration for each activity and recorded blockers before reading the app replay. It verifies the candidate replay receipt, both reference manifests, exact primary input membership and normalized sensor rows. It checks the archived comparison arm against the published control receipt and result SHA without rereading the archived sensor stream. Preserve the effective runtime configuration and immutable receipt alongside the report. Primary parity is checked against the selected physical receipt or its approved exact donor. A parity difference leaves a nonzero exit status and a diagnostic report. A successful host result claims exposed development integration only. [Harness](../../tooling/verification/integrated_benchmark/architecture_factorial_application.py) · [Evidence classes and gates](MASTER_RESEARCH_PLAN.md#6-evidence-and-benchmark-protocol)

## Paired accuracy and uncertainty

The paired arm compares the selected app to the archived app control on the same workouts. Native and masked Cycling strata stay separate. For epoch metrics the calculation intersects offered outputs from both arms at the same frozen reference epoch. The report retains common support counts and each arm's ordinary tier coverage so a reduction in available estimates stays visible. Effects are selected minus control. Distance uses absolute error in meters, speed uses absolute error in meters per second, and position and reconstruction use squared error in square meters. The unpaired tier summaries retain RMSE. Running compares stationary, indoor and terminal moving F1 with absent predictions handled by the existing SHL scorer.

Distances and epoch errors are averaged within workouts and then within registration clusters. Classification uses cluster-level confusion counts before computing F1. The independent units are Caramaschi participant, SHL participant and TU Wien ride dataset. The descriptive interval uses a paired cluster bootstrap with 2,000 resamples and seed 20261203. With fewer than five supported clusters the report gives the observed effect and a null interval. This holds separately for each SHL or Cycling tier with the current small cluster counts. Measurements with no matched support have no effect estimate. The existing frozen selection rank remains the decision input, and independent validation retains its separate gate. [Paired calculation](../../tooling/verification/integrated_benchmark/application_paired.py) · [Group construction](../../tooling/verification/integrated_benchmark/global_inputs.py)

## Reconciliation checkpoints

| Layer | Evidence and check |
| --- | --- |
| Native host Isar | `final_replay.py` reads back the final client result and its archived raw observations after save. The checker requires one terminal Isar result per primary workout and compares record metrics, raw counts and projected coverage to the selected receipt. Check unsupported step authority and retain time, step, distance and source differences in the report. |
| Deno deterministic finalizer | The mixed replay feeds the Isar-derived input to the actual worker function. Check canonical meters, elapsed and moving seconds, steps, calories and reconciliation reason relative to the selected receipt. Keep the 1 mm agreement count and any recorded custody findings visible. The six control Walking mismatches are archived observations of the host replay path. |
| PostgreSQL custody | Run the migration-backed SQL regressions against a disposable local database, then snapshot an actual submitted fixture after upload, after duplicate retry and after worker completion. Compare archived client claim, raw observation keys, canonical result, completed job identity and version transitions. The host replay supplies no database delivery or persisted server result, and its report marks this arm `NOT_RUN`. |

Run Deno worker regression tests from the selected runtime checkout alongside the final replay. The existing test files exercise recorded-distance qualification, exact-time conflicts and archive preservation. Keep the PostgreSQL regressions in their separate local boundary. The SQL files roll back their fixture changes.

```sh
deno test --cached-only backend/supabase/functions/deterministic-finalize-worker/index_test.ts \
  backend/supabase/functions/deterministic-finalize-worker/equal_stamp_anchor_test.ts

# Use only a disposable migrated Supabase database on the local development port.
for fixture in scientific_client_result_test.sql server_authority_test.sql; do
  psql -X -h 127.0.0.1 -p 54322 -U postgres -d postgres -v ON_ERROR_STOP=1 \
    -f "backend/supabase/tests/$fixture" || break
done
```

With a scoped fixture UUID from an actual local submission in `WORKOUT_ID`, the existing observability view exposes counts and job outcomes. Pull a read-only snapshot at each checkpoint and require exactly one workout row.

```sh
psql -X -h 127.0.0.1 -p 54322 -U postgres -d postgres -v ON_ERROR_STOP=1 \
  -v workout_id="$WORKOUT_ID" <<'SQL'
BEGIN READ ONLY;
SELECT v.workout_id, v.processing_status, v.metrics_version,
       v.raw_gps_point_count, v.raw_step_interval_count,
       w.client_research_result_json ->> 'distance_km' AS archived_client_km,
       w.distance_km AS canonical_km,
       w.duration_sec, w.moving_time_sec, w.steps, w.calories_kcal,
       (w.route_match_metrics_json::jsonb #>> '{client_scientific_reconciliation,reason}') AS reconciliation_reason,
       v.deterministic_job_id, v.deterministic_job_status, v.deterministic_attempt_count
FROM public.v_workout_processing_status v
JOIN public.workout_sessions w ON w.id = v.workout_id
WHERE v.workout_id = :'workout_id'::uuid;
ROLLBACK;
SQL
```

Raw counts on retry follow the distinct transport keys `(workout_id, timestamp, latitude, longitude)` for GPS and `(workout_id, interval_start, interval_end)` for steps. Keep private key dumps and raw coordinates local. Compare the canonical result to Deno on the **persisted PostgreSQL inputs**, and compare the archived claim to the submitted client result. An authorized canonical correction may legitimately differ from the archived scalar. Hosted worker dispatch, physical-device delivery and held-out accuracy remain separate verification arms. [Worker reconciliation](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) · [SQL observations view](../../backend/supabase/migrations/202607040004_workout_processing_observability.sql) · [Raw deduplication keys](../../backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql)

## Preparation checks

The clean-checkout Python tooling suite passed 63 tests. A lightweight check matched the archived control's recorded receipt and output hash, validated the 319-workout primary result roster, and confirmed that the current incomplete selection is rejected. The fresh Isar replay and Deno scoring run await the final selected build. The PostgreSQL commands remain unexecuted and this checkout has no `psql` executable on its path.
