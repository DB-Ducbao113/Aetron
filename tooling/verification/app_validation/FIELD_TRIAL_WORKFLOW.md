# Independently measured outdoor trials

Use the existing app, trial packager and GPS replay. Keep private observations
outside the repository. A measuring-wheel result is supplied by the operator;
the tools cannot certify its independence or correctness.

1. Record Walking, Running and Cycling as separate outdoor trials with the
   source-pinned real-sensor build. Measure the same start/end path independently
   with a measuring wheel. Record the phone/OS, build revision, actual activity,
   start/end markers, pauses, wheel reading and reference measurement notes.
   Preserve sensor outages. Count steps independently and label observed scenes
   if those metrics are evaluated. Motorcycle recordings use `diagnostic` only.
2. Retain the phone's local recording until every raw observation has uploaded
   to the isolated backend with the metadata migration. On a phone, use the
   computer's reachable LAN address; `127.0.0.1` addresses the phone itself.
   Sign in while that backend is reachable; recording can stay local outside
   Wi-Fi coverage, then upload after reconnecting before export.
   Production migration and physical trials remain owner-controlled stages.
3. Generate an owner/workout-scoped read-only query:

   ```sh
   python3 tooling/verification/app_validation/outdoor_trial.py sql \
     --workout-id WORKOUT_UUID --owner-id OWNER_UUID
   ```

   Run that SELECT on the authorized backend and download the complete CSV.
   Confirm its row count against the complete workout's raw GPS count and its
   capture span against the recording markers. Do not trim gaps or resample.
4. Package the unchanged CSV and the independently measured distance:

   ```sh
   python3 tooling/verification/app_validation/outdoor_trial.py prepare \
     --csv /private/trials/W01.csv --workout-id WORKOUT_UUID \
     --actual-activity walking --split final --reference-m MEASURED_METRES \
     --output /private/trials/walking/W01
   ```

   Use `running` or `cycling` for the other groups. The destination must be new.
   It contains byte-identical `raw.csv`, its SHA-256 in `manifest.json`, and
   `replay.json`. Put the independently maintained reference notes beside it.
   Keep final trials withheld from parameter selection. For unknown activity
   or motorcycle diagnostics, use `--split diagnostic` without a reference.
5. Run the existing methods against identical observations:

   ```sh
   git rev-parse HEAD > /private/trials/W01-replay-revision.txt
   AETRON_GPS_REPLAY_INPUT=/private/trials/walking/W01/replay.json \
   AETRON_GPS_REPLAY_OUTPUT=/private/trials/W01-comparison.json \
     flutter test --no-pub tooling/benchmark/prefield_gps_replay_test.dart
   ```

   Select the rows whose `input` equals the workout UUID; the same run also
   executes synthetic controls. Compare `estimated_distance_m` and
   `distance_error_m` with `reference_distance_m`, separately by actual activity.
   Percent error is `100 * distance_error_m / reference_distance_m`. The reference
   is never a filter input. No tuning, interpolated observations or replacements.

The comparison covers P01-only, EKF, P01+EKF+P02, December, Cartesian and OneEuro.
It is a capture-ordered GPS component replay, not a reconstruction of original
source arbitration, pedometer/scene events or app lifecycle. The current replay
preserves microsecond capture times and the original timestamp strings in the
export. Missing speed/accuracy/coordinates are reported as incomplete rows;
inspect those counts before interpreting a comparison. Legacy device receipt
time and heading uncertainty remain unknown, never substituted from server
ingestion time. The separate Record tests exercise ownership and lifecycle.

Collection readiness does not establish physical accuracy. Evaluate the wheel,
steps and scene labels only after the owner supplies real measurements.
