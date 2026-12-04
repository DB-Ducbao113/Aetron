# WP-05 — Frozen execution manifest

**Run `WP05-2b75c28-20261201` · frozen before evaluation · approval and executable pin `2b75c282c246f9100769b49591f61375e2a756fc`.** Clean executable tree, including harness and dependency pins. Workspace changes are research documents shared across running streams. Flutter 3.47.1 rev 6655482ec0, Dart 3.13.1 and Deno 2.9.7, arm64 macOS. Release-location flag on Flutter host harness. [Approved scope](RESEARCH_EXECUTION_STATUS.md#55-g04-supervisor-verdicts--wp-0213-2026-12-01)

## Inputs and estimands

All memberships and versions derive from the [P0 holdout manifest](p0_holdout_membership_20261201.json), SHA-256 `553ff8e7232c6815fbbed8a377a36f9e4155fd4056c0539348488e3b94615a53`. Exact approved exposed groups only. Prior to scoring, recorded tree digests verified from sorted `file SHA-256 + two spaces + relative path + LF` rows. Preserve route/date, phone and shared reference groups. The four PedROAM spans are one capture. Hervanta nested windows are within their parent captures.

| Arm | Membership and data hash | Reference and exclusions |
|---|---|---|
| Walking | TU_WIEN_WALK, 10 registered device routes, `7147dbfe266f8d3d2dbb16c2930040243b7a48cce95fde1bbaad8f6269662228` (20 CSVs). | Phase RTK only; exact P0 saved-distance window. |
| Cycling | TU_WIEN_CYCLE, 10 registered device rides, `bf8f3eb97e9fd9478f4fe920e67edbaa2ef1e82b0405b2b33e3e94d9f1644087` (20 CSVs). | Phase+code RTK as P0, with distinct phase-only sensitivity and explicit skipped routes. |
| PedROAM | PEDROAM, `P02/span_01`, `P02/span_02`, `P04/span_01`, `P04/span_02`, `3b17e49822ad6d25340ae66a4b81a95db5302754bb03ba678f1e01e2e803663d` (8 CSVs). | Rig GNSS/INS per matched participant. Prepared valid-truth spans and epoch snaps select history retrospectively. |
| Hervanta | HERVANTA, 3 phone models × full/nested static, 3 full moving controls. Selected archive SHA-256 `e50a2c2ae060e40f64eb177772c5abd50e987223cc4238dcd6f8d6846cbc28a7`; existing derived fixture SHA-256 `7af50c57fa07f08c8910d49bdc07ca3f6ae22808b49fa96852f9a63c707b438d`. | Stationary reference distance zero only. Moving controls lack surveyed distance. Report observed meters and retention qualitatively. |
| Deterministic | Existing `gps_raw_signal_continuity_test.dart` and `workout_recording_architecture_test.dart` fixture literals at the pin. | Keep exact assertions and failure denominators. New conflicting-stamp/clock/worker fixtures withheld pending review. |

Use unchanged `referenceWindow` in [saved harness, lines 19–95](../../tooling/benchmark/gps_saved_distance_replay_test.dart#L19-L95). It selects the longest continuous 1 Hz reference block bookended by phone fixes; requires ≥61 reference epochs and nonzero reference length. Reference motion is counted at all eligible interior RTK epochs including missing phone samples. Normalized input timestamps are UTC milliseconds, with one-second preprocessing in public fixtures; no inferred receipt/background timing; PedROAM source offset and Vienna time/ellipsoid conversions inherit [WP-01 contract](WP01_SENSOR_INPUT_CONTRACT_20261201.md) and [WP-05 source proposal](WP05_G04_20261201.md). Runtime admission receives observations only. Full input count and reference denominators will be preserved along with common-position coverage and prepared-window exclusions.

Frozen comparator arms are raw horizontal chords, Fixed Alpha display-route chords (P01 on/P02 off), and current committed client distance (P01/P02 on), with `course=false` in the replay (actual native course accuracy can still pass the stock metadata branch). Missing speed accuracy and altitude validity stay explicit limitations; derived sentinel handling is runtime/replay policy, with no genuine-zero inference. `GPS_REPLAY_COMPARE_VARIANTS=false` omits P0’s extra PedROAM Cartesian arms for this distance run, with no change to the window, distance estimands or evaluated methods. QSS is withheld because no matched genuine step stream exists here. Hervanta guard off/on uses the pinned condition and supplied genuine speed accuracy, no invented events. Original publication reproduction and protected evaluation excluded.

Primary per-route errors in meters are `estimate − reference` and the absolute value, summarized with equally weighted route means for signed bias and MAE. MAPE is the mean of absolute-percentage errors on nonzero-reference routes only. Static diagnostic reports observed false meters and the exact fraction of zero-meter static windows. Accounting reports exact equality of live/local/worker distances, worker-client selection and raw audit as independent output. Position RMSE is computed only on emitted common support and kept distinct. Report each available denominator and label unobservable per-fix release timing/admission outside the stock harness. No new numerical acceptance thresholds. Desktop processing and P8 latency remain separate.

## Commands and internal artifacts

Local outputs `/tmp/aetron-g04-2b75c28/wp05`. Raw coordinate-bearing replay artifacts stay local. Public evidence will contain derived distances, errors/counters, exact public cohort names and raw-output SHA-256 digests only.

```sh
export PATH="$HOME/development/flutter/bin:$HOME/.deno/bin:$PATH"
out=/tmp/aetron-g04-2b75c28/wp05
f=tooling/benchmark/gps_saved_distance_replay_test.dart
GPS_REPLAY_DATA=tooling/data/tu_wien_scientific GPS_REPLAY_ACTIVITY=walking GPS_REPLAY_REFERENCE_ROLE=GNSSPhaseMeasuredRTK GPS_REPLAY_INCLUDE_CODE_RTK=false GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/walk.json" flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false "$f"
GPS_REPLAY_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest GPS_REPLAY_ACTIVITY=cycling GPS_REPLAY_INCLUDE_CODE_RTK=true GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/cycle.json" env -u GPS_REPLAY_REFERENCE_ROLE flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false "$f"
GPS_REPLAY_DATA=tooling/data/pedroam/normalized_0423_pm GPS_REPLAY_ACTIVITY=walking GPS_REPLAY_REFERENCE_ROLE=PedRoamRigGnssIns GPS_REPLAY_INCLUDE_CODE_RTK=false GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/pedroam.json" flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false "$f"
GPS_REPLAY_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest GPS_REPLAY_ACTIVITY=cycling GPS_REPLAY_REFERENCE_ROLE=GNSSPhaseMeasuredRTK GPS_REPLAY_INCLUDE_CODE_RTK=false GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/cycle_phase_only.json" flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false "$f"
for cohort in walk cycle pedroam cycle_phase_only; do
  deno run --allow-read="$out" tooling/benchmark/gps_saved_distance_worker.ts "$out/$cohort.json" > "$out/$cohort-worker.json"
done
HERVANTA_GPS_FIXES_JSON=/tmp/aetron-p0-149dfb8/hervanta-regenerated.json flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false --plain-name 'Hervanta GPS distance with and without the live stationary guard' tooling/benchmark/gnss_p01_p02_active_replay_test.dart
flutter test --no-pub --concurrency=1 --reporter json --dart-define=FLOWFIT_DEBUG_LOCATION=false test/gps_raw_signal_continuity_test.dart test/workout_recording_architecture_test.dart
```
