# Aetron — controlled physical field data collection protocol

Status: **READY FOR OWNER-CONTROLLED DIAGNOSTIC COLLECTION ONLY**, subject to
installed build identity, working account, permissions, private QA backend and
test-run readiness. This is not a declaration of scientific accuracy.

## 1. Preflight and provenance

Use the separately installed **Aetron Field RC**
(`com.aetron.app.fieldrc`), never the production Aetron application. Confirm
the build number and the signed source revision from
`docs/integration/FINAL_FULL_SYSTEM_AUDIT.md`, not from the HEAD of a
documentation-only commit. Preserve the exact app version for each trial.
Do not uninstall apps, reset Isar, migrate unrelated data or change account
halfway through a session.

Before leaving the laboratory/network, verify:

- Device: physical iPhone 15 Pro Max; record iOS version, exact build,
  device model, power/battery state, location settings and motion permission.
- Sign in to the **existing Field QA account** while on the same LAN as the
  isolated Mac backend. Record the account's opaque owner UUID in a private
  notebook. Never record the password in the study spreadsheet.
- Use Precise Location and allow the application the permissions it actually
  requests. Record whether background location and Motion & Fitness were
  granted; do not silently assume them.
- Confirm `http://192.168.1.185:57321/auth/v1/health` is reachable from
  the **iPhone's current LAN**, and that the Mac/QA backend and signed
  workers are operating. This address is private RFC1918 LAN space; it
  **will not automatically work on cellular data or outside that LAN**.
- Profile metadata currently includes synthetic height/weight. Enter the
  correct values before interpreting stride length or calories. Otherwise
  label those derived metrics **UNSUPPORTED FOR ACCURACY**.
- Record whether the app can display existing History while the LAN is off.
  Offline auth may retain an already cached session, but first-time login,
  refreshed tokens and remote-only profile dependencies are network-dependent.

For every session keep two evidence families separate: **phone-origin raw
observations and computed metrics**, and **independent human/reference
observations**. Do not use displayed route length or backend-processed
distance as the reference distance.

## 2. Diagnostic smoke before scientific trials

Create one clearly labeled **DIAGNOSTIC SMOKE — EXCLUDE FROM SCIENTIFIC
ACCURACY** workout on a safe short route while connected to the QA backend.
Start → observe native step count/GPS status → Pause → Resume → Stop →
confirm in local History. Capture the workout UUID, time window, raw GPS
count, step intervals, pending/uploaded status and backend processing verdict.
Verify that the record stays in History after the app is closed and reopened.
If any data is missing, stop acceptance and preserve the unsynced phone
container and backend evidence for investigation.

The owner must physically perform this diagnostic; automated simulator GPS
and synthetic HTTP workouts are separate evidence classes.

## 3. Trial matrix

| Trial | Actual movement and conditions | Independent reference and observations |
| --- | --- | --- |
| W01/W02 | Outdoor walking, straight path and corners | Measuring wheel over exactly the same start/end route, independent step tally |
| R01/R02 | Outdoor running, steady pace and turns | Same route measuring wheel, timed segment markers, independently observed running |
| C01/C02 | Actual bicycle cycling, curves and stops | Measuring-wheel route distance; record GPS reception and bicycle motion; do not substitute a car or motorcycle |
| IW01 | Indoor walking with GNSS not relied upon | Measured indoor corridor length and traversals, independent steps |
| IR01 | Indoor running | Measured treadmill/circuit reference with documented limitations; independent steps |
| ST01 | Stationary phone and stationary wearer | Reference distance 0 m; note elapsed, reported motion and spurious GPS drift |
| OG01 | Outdoor safe GNSS obstruction then recovery | Mark entry/exit times and route wheel distance; do not bridge missing fixes artificially |
| PR01 | Pause and resume in an outdoor route | Wheel distance for moving portions, observed pause lengths and any in-pause movement |
| BG01 | Normal screen lock / background / reopen | Observed wall-clock times, source counts, process state, recoverability and OS settings |
| OFF01 | Begin authenticated recording on LAN, leave backend connectivity, return | Preserve original local record and unsynced raw counts; verify exact remote ack after LAN restored |
| LG01 | Extended recording duration on real phone | Observe memory, battery before/after, thermal behavior and persistence growth; no unmeasured resource claims |

The owner chooses safe route lengths according to environment and physical
ability. Do not invent a fixed distance, accuracy tolerance, permission
setting or movement label. A session with unsuitable conditions remains
diagnostic rather than having its raw evidence trimmed to resemble a pass.

## 4. Exact capture procedure

1. Record a private session ID, actual activity, date/time, planned route,
   build revision and reference apparatus/method. Start the reference
   measurement and phone workout at synchronized observable markers.
2. During recording note transitions, stationary periods, turns, sensor
   interruptions, start/resume/pause/stop markers and any OS suspension.
   Use safe environmental obstruction for GNSS outage; avoid hazardous
   deliberate device interference.
3. Record complete start/end timestamps, wall-clock duration and moving
   segments. Independently tally steps and route distance where applicable.
   Record the reference's uncertainty and potential systematic errors.
4. Stop and finalize once. Capture exact workout UUID, local database
   preservation, measured distance, moving time, duration, steps, cadence,
   average/max speed, pace, supported calories, lap/split metrics,
   measurement coverage and route polyline.
5. Inspect local History and restart the app. Confirm the same workout
   remains visible. Keep the phone's local unsynced evidence intact until
   remote acknowledgement is proven.
6. On an offline trial, record the moment the local QA origin became
   unavailable. Do **not** expect remote upload over cellular merely because
   the phone has Internet. After returning to LAN, verify the health endpoint,
   app connection state, pending queue, upload and eventually backend state.
7. Confirm raw GPS and step observations on backend have the same
   workout/owner and exact identity/count/capture-span as the local source.
   Preserve rejected or absent readings in the audit notes; do not infer
   or generate missing observations.
8. Await the actual signed-worker completion or record `Pending` honestly.
   Compare revision/finalization nonce and eligibility/credited metrics
   without modifying the recorded measurements.

## 5. Session evidence schema (private storage)

| Field | Required meaning |
| --- | --- |
| `trial_id` / `workout_id` | Unique diagnostic label and actual workout UUID |
| `build_commit` / `source_fingerprint` | Exact runtime identity, not current document HEAD |
| `device` / `os_version` / `permissions` | Physical device, sensor settings and whether locked/background |
| `activity_ground_truth` | Human-observed walking/running/cycling/indoor/stationary label |
| `reference_method`, `reference_m`, `uncertainty_m` | Independent measurement, unit, uncertainty and notes |
| `start_utc`, `stop_utc`, `pauses_utc` | Source and human markers separately, all in UTC |
| `recorded_metrics` | Distance, moving time, pace, speed, steps, cadence, laps, supported calories |
| `raw_gps_count_local`, `raw_step_count_local` | Local custody counts and capture span |
| `raw_gps_count_remote`, `raw_step_count_remote` | Remote counts and exact acknowledgements |
| `sample_identity`, `capture_vs_receipt_timestamps` | IDs, ordering and provenance; preserve duplicates if originally captured |
| `measurement_coverage` / `source_breaks` | Valid/invalid/unavailable sections and rationale |
| `route_display` | Geometry for visualization, distinctly labeled from measurement truth |
| `processing_revision` / `processing_status` | Pending, completed, failed, stale revisions and worker status |
| `eligibility` / `credited_metrics` | Verdict separately from recorded workout history |
| `sync_failures` / `retries` | Network events, recovery, counts and eventual consistency |
| `battery_start_end` / `resource_trace` | Measurements when available; otherwise `NOT MEASURED` |

No personally identifying GPS path, email, token, screenshot or Isar file
belongs in public Git. Store originals in a private, access-controlled
trial archive with checksums; copy to analysis rather than mutate originals.

## 6. Diagnostic export and scientific replay

### Field Evaluation UI (introduced after RC6)

In a Field build containing the Field Evaluation implementation, open the
usual Record activity. Before the countdown, enter the trial ID, observed
scenario, route ID, independently measured reference metres and optional
reference steps. For a stationary or phone-shaking test enter 0 m. Record
the reference method, device placement and other conditions in Notes.
The diagnostic-only action leaves references absent rather than inventing
zero. Do not use synthetic workouts in the physical study.

During an active workout tap **Mark indoor** at the first observed indoor
segment and **Mark outdoor** at the actual doorway crossing (and vice versa).
The tap's wall-clock UTC timestamp is written to the append-only per-workout
journal; no stopwatch is required. Markers annotate evidence only. The
canonical Record environment/source and IOD sample/prediction timestamps
are distinct streams. Tap the initial label even on a single-environment
route. Do not use the displayed prediction to decide the actual label.

After Finish & save session, use **Export field results** on Summary or
History Details. Enter counted reference steps after the workout if known,
otherwise leave it blank. Save the JSON privately. The export includes the
original immutable client result, current local row and raw GPS/step rows
with acknowledgement flags, IOD snapshots and exact marker events,
canonical environment/source/status events, and the remote workout row
when the private QA service is reachable. Re-export after sync/processing
to obtain a later backend snapshot; do not count two exports of the same
workout as two trials. A remote row alone does not prove exact raw identity
custody. The existing owner-scoped remote diagnostic command below remains
the additional check.

Original journals and exports remain in the Field Documents directory,
under `field-benchmark/evaluation/`. Export failures do not erase the
workout. An interrupted journal or missing IOD sample evidence is reported
as incomplete; cycling intentionally has no IOD session. These files are
private research evidence, not public Git artifacts.

For a descriptive report, place **one export per workout** in a private
directory and run:

```sh
python3 tooling/verification/integrated_benchmark/system_benchmark/field_trial_report.py \
  /private/trials/field-*.json --output /private/trials/report.json
```

The report groups by platform, activity, scenario and source revision,
separates simulated/incomplete/observer-reported records, computes signed
error, MAE, RMSE and MAPE (undefined at zero reference), and preserves
matched, missed and already-target-before-marker transitions separately.
Latency uses actual decision timestamps, not sample indexes. Human
reaction delay and wall-clock uncertainty remain limitations; the report
does not certify independent references or scientific acceptance.

### Independent remote and replay evidence

The existing reference workflow is
`tooling/verification/app_validation/FIELD_TRIAL_WORKFLOW.md`.
Generate a read-only, owner/workout-scoped export query:

```sh
python3 tooling/verification/app_validation/outdoor_trial.py sql \
  --workout-id WORKOUT_UUID --owner-id OWNER_UUID
```

Run the SELECT only against the authorized **QA backend** and save the
complete raw CSV privately. Compare its row count to the local custody
count and keep the complete original capture time span.

```sh
python3 tooling/verification/app_validation/outdoor_trial.py prepare \
  --csv /private/trials/W01.csv --workout-id WORKOUT_UUID \
  --actual-activity walking --split final \
  --reference-m MEASURED_METRES \
  --output /private/trials/walking/W01
```

Change the label only for verified running/cycling trials. The output
preserves raw CSV and its SHA-256. Existing replay tools may compare
methods on identical observation streams; this is **component replay**
and cannot substitute for the actual native pedometer, environment
switcher, lifecycle and client/server evidence chain.

## 7. Stop criteria and verdicts

**Stop and preserve evidence** if a workout disappears locally, raw samples
are silently discarded before acknowledgement, a stale account receives
another owner's data, invalid evidence produces verified credit, a sensor
stream continues unexpectedly after cancellation, or finalization cannot
produce a recoverable record.

Diagnosis may continue only within a preserved, isolated QA session.
Do not call a workout PASS solely because the map looks plausible.
Scientific acceptance requires independent distance/steps/scene references
and explicit analyses of bias, error distribution, coverage, latency and
the limitations of the reference method. No pass threshold is asserted
without an agreed scientific acceptance criterion.

Controlled collection remains distinct from production release approval.
