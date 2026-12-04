# Walking false-motion and production-seam results

## Matched ShakeUnlock replay

The authors' 2014 acceleration and gyroscope downloads were provisioned locally and paired by subject, trial, phone, hand and posture. Acceleration archive and metadata hashes match the earlier Oak baseline. The [custody receipt](walking_coverage_receipt_20261202.json) records all four hashes. ShakeUnlock supplies a structural zero step reference for sitting or standing while shaking, and no genuine shake-to-walk transitions. The 580 trials are exposed diagnostic data from 29 participants. [Authors' download page](https://usmile.at/downloads#shakeunlock)

Each arm received the same raw phone accelerometer recording through the actual `ResearchWalkingStepSensorAdapter`. The standalone `ForestOakStepDetector` was also observed. The production adapter flushes and resets Oak on sufficiently long raw input gaps, which explains why standalone and adapter results can differ. Counts below use the production adapter comparator. The test gate accepts the entire adapter delta only when every reported moving interval is fully supported by available Walking evidence. It does not divide a rounded count across intervals. Missing or unsupported evidence remains UNKNOWN.

| Posture | Arm | Raw standalone steps | Authorized steps | False-positive trials | False steps/min | Step-derived distance | Supported moving time |
|---|---|---:|---:|---:|---:|---:|---:|
| Sitting | Oak adapter | 1,314 | 1,149 | 90/290 | 9.758 | 804.3 m | 586.685 s |
| Sitting | Primary SVM | 1,314 | 0 | 0/290 | 0.000 | 0.0 m | 0.000 s |
| Sitting | Secondary RF-40 | 1,314 | 12 | 2/290 | 0.102 | 8.4 m | 6.000 s |
| Standing | Oak adapter | 1,312 | 1,208 | **97/290** | 11.957 | 845.6 m | 611.491 s |
| Standing | Primary SVM | 1,312 | 6 | **1/290** | 0.059 | 4.2 m | 2.906 s |
| Standing | Secondary RF-40 | 1,312 | 25 | **3/290** | 0.247 | 17.5 m | 12.717 s |

Rates use the sum of observed ACC durations from first to last timestamp (117.7454 sitting minutes, 101.0306 standing minutes). On trials with at least one candidate window, the same matched comparison gives sitting 72/258, 0/258 and 2/258, and standing 86/259, 1/259 and 3/259. Sixty phone trials lacked gyro files (30 per posture). Another three paired trials produced zero usable windows. Missing and stale support, discontinuities and startup account for **53.07% sitting** and **44.92% standing** UNKNOWN time, or **47.45%** and **36.33%** after the first 3.5 s. Of the Oak positive batches, 65/94 sitting and 62/105 standing contained some UNKNOWN support. Both candidates met the standing positive-trial target of at most 24/290 in this test, and both still authorized false steps and false step-derived distance.

The test invoked the actual no-fix fallback decision using each authorized count. Standing fallback triggers were 66/290 for the Oak adapter, 0/290 for the SVM and 1/290 for RF-40. Sitting triggers were 64/290, 0/290 and 0/290. The distance and moving-time columns come from the production tracking engine and motion accounting, with a 0.70 m fixture stride in a separate step-owned lane. The frozen finalizer saved the listed distances. None of the inertial-only arms had MET eligibility or reported calories as available. Its stored numeric kcal field was 0 for every arm. UNKNOWN contributed zero confirmed stationary time across the groups. Existing GNSS finalizer tests independently preserved eligible GPS-edge distance and nonzero computed calories on Walking fixtures.

## Local persistence

Seven selected outputs from the matched replay were saved in a temporary Windows Isar database through `LocalDB.saveSession`. After the database was closed and reopened, steps, distance, moving time, stored calories and coverage JSON matched the finalized values in all seven.

## Engineering limitation: no-raw-interval worker reconciliation

The local replay passed client payloads from those seven Isar readbacks to the worker's canonical metrics function with no GPS points or raw step intervals. The worker returned zero distance for all five cases with positive step-derived distance in Isar. That included both CiTIUS examples, each stored with 16 steps, 11.2 m and 9 moving seconds, and both ShakeUnlock residual-positive examples, each with 6 steps and 4.2 m. Steps, moving time, and numeric calories were preserved in all seven cases. This limitation is documented separately from the Walking adoption decision. The evidence covers this local replay configuration. Hosted queueing, reconciliation with synchronized raw intervals, and cloud readback remain unverified. [Observed worker receipt](walking_worker_receipt_20261202.json)

## Genuine Walking and transition evidence

The CiTIUS combined foot peak annotations were compared to the same 10 s completed Oak bouts in all arms. Each selected bout has continuous Oak input without an adapter gap reset, lies entirely within the binary reference, remains Walking over the bout and contains at least one timestamp-qualified step peak. Twenty-three of 81 recordings failed the step-reference screening. Fifty-eight passed the timestamp and label checks, and 47 of those supplied suitable bouts. Zero full sessions had reference coverage across the entire replay. CiTIUS reference peak/valley timestamps outside the diagnostic checks and unsupported bouts were excluded. [CiTIUS dataset](https://citius.gal/en/research/datasets/walking-recognition-dataset/)

| Split | Qualified recordings / bouts | Foot-reference steps | Oak steps / MAE | Primary SVM steps / MAE | Secondary RF-40 steps / MAE |
|---|---:|---:|---:|---:|---:|
| Development | 40 / 176 | 2,952 | 2,488 / 3.07 | 2,052 / 5.41 | 1,952 / 5.93 |
| Validation | 7 / 52 | 833 | 720 / 2.60 | 614 / 4.63 | 612 / 4.67 |

In Validation, SVM and RF-40 retained 85.28% and 85.00% of Oak's estimated steps, or 73.71% and 73.47% of the foot reference counts. MAE increased by 2.04 and 2.08 steps per 10 s bout, approximately 79% and 80%. The detector outputs aggregate counts, so individual genuine-step recall remains unavailable. These adverse results block adoption and provide no basis to claim the preregistered slow-Walking retention guard. Oxford WPD is acceleration-only. Oxford, Cambridge, PedEval and a dedicated slow-Walking comparison lack a compatible authorized input/reference pair in this round.

Transition-out spillover measures the intersection of Oak motion intervals with annotated non-walking time immediately after Walking ends, up to the next Walking onset or reference end. In the subset with valid references, Development had 246 such transitions and 152.339 / 29.846 / 31.191 s spillover for Oak / SVM / RF-40. Validation had 35 transitions and 6.283 / 4.605 / 5.308 s. Oak's aggregate batch counts do not identify individual false steps across these transitions. Real shake-to-walk recovery latency and physical iPhone timing remain **BLOCKED**.

## Parity and reproducibility

The test verified Python-to-Dart scores and labels on 11,450 eligible feature vectors. The maximum absolute model score error was below `7.0e-14`. Fifteen windows from three recordings tested Dart feature extraction fed by the Dart port of the Python preprocessing core, covering the ACCQ and local Madgwick paths. Maximum absolute feature error was below `2.4e-13` and core preprocessing error below `1.1e-13`. Python performed raw timestamp alignment for the diagnostic. These checks leave raw live Flutter sensor alignment and iPhone availability unverified. [Machine-readable results](walking_oak_results_20261202.json)

Run from the repository root with the pinned Python environment, existing Flutter SDK and ignored datasets.

```powershell
tooling\.venv_v2\Scripts\python.exe -m tooling.v2_locomotion.walking_coverage docs/research/v2_locomotion/walking_coverage_receipt_20261202.json
tooling\.venv_v2\Scripts\python.exe -m tooling.v2_locomotion.walking_oak_fixture tooling/data/v2_walking_replay
$env:AETRON_V2_WALKING_REPLAY = 'tooling/data/v2_walking_replay'
$env:AETRON_V2_WALKING_ISAR = (Join-Path $env:LOCALAPPDATA 'Pub/Cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/windows/isar.dll')
tooling\flutter_sdk\flutter\bin\flutter.bat test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false test/research/v2_locomotion/walking_oak_replay_test.dart
tooling\.venv_v2\Scripts\python.exe -m tooling.v2_locomotion.summarize_walking_oak tooling/data/v2_walking_replay docs/research/v2_locomotion/walking_oak_results_20261202.json
npm.cmd exec --yes --package=deno@2.9.6 -- deno run --no-lock --config backend/deno.json --allow-env --allow-read=tooling/data/v2_walking_replay/worker_inputs.json --allow-write=docs/research/v2_locomotion/walking_worker_receipt_20261202.json test/research/v2_locomotion/replay_walking_worker.ts tooling/data/v2_walking_replay/worker_inputs.json docs/research/v2_locomotion/walking_worker_receipt_20261202.json
```

## Historical S01–S14 submission evidence

- **Real Flutter Production-Seam Execution Status:** **`13/13 PASS` (Compiled & Executed Live on Flutter `3.50.1` / Dart `3.14.0`)**
- **Python S01–S14 Deterministic Smoke Status:** **`7/7 PASS` (`SYNTHETIC_ENGINEERING_CHECK` — NOT empirical human-motion evidence; NOT Z2 production evidence)**
- **Machine-Readable Smoke Output:** `docs/research/v2_locomotion/deterministic_smoke_results_20261202.json`

---

## 1. Actual Flutter Production-Seam Execution Receipt (V2-03 & Stage D)

- **SDK:** `Flutter 3.50.1 • channel stable • Dart 3.14.0` (`tooling/flutter_sdk/flutter/bin/flutter.bat`)
- **Command Executed:**
  ```powershell
  tooling\flutter_sdk\flutter\bin\flutter.bat test test/research/v2_locomotion/v2_locomotion_authorization_test.dart test/stationary_step_gating_test.dart test/workout_motion_accounting_test.dart --reporter expanded
  ```
- **Observed Result:** **`00:01 +13: All tests passed!`** (Exit code `0`, `0` production files modified in `lib/`, `ios/`, `backend/`, `pubspec.lock` unchanged).
- **Real Frozen Production Seams Verified Live:**
  1. **`S01` (`XuRunningStepDetector` + `WorkoutTrackingEngine.evaluateStepUpdate`):** Confirmed frozen V1 `XuRunningStepDetector` emits `> 50` false stationary steps on seed-42 quiet noise and activates `gpsFallbackActive = true` (`B0`), whereas V2 authorization blocks both authoritative steps (`0`) and GPS fallback (`false`).
  2. **`S11` (`WorkoutMotionAccounting` + `WorkoutMetricsCalculator.computeCaloriesWithProvenance`):** Confirmed clean GPS walking (`15.0 m` over `10,000 ms`) passes `snapClean.matchesGpsDistanceKm(15.0 / 1000.0) == true` and yields valid Compendium `metCode != null` and `unroundedKcal > 0`. Confirmed injecting a false Oak interval in `step_fallback` populates `MovingSupportSource.oakEstimatedPositiveIntervals`, breaking `alignedGpsEdges` and collapsing `metCode` to `null` and `unroundedKcal` to `0.0`.
  3. **`S12, S13, S14 & V2-05` (`WorkoutTrackingEngine.supportsStepFallback`, `StepMotionGate`, `ForestOakStepDetector`):** Confirmed instance `supportsStepFallback('Cycling') == false`, walking-only `C1/C2/C3` blocked for `Running`, stale classification (`age = 5.0 s > 3.0 s`) expired to `UNKNOWN`, and `B1` `StepMotionGate` 5-step bout rule.
  4. **V1 Regression Guards:** All `10` existing tests in `test/stationary_step_gating_test.dart` and `test/workout_motion_accounting_test.dart` passed alongside V2.

---

## 2. V2-01 Per-Event & Matched-Interval Synthetic S01–S14 Results (`SYNTHETIC_ENGINEERING_CHECK`)

> **Important Scope Notice:** Per V2-01 & V2-03, these Python replay outputs verify causal authorization math and per-event attribution (no net-total cancellation). They are **NOT** empirical human-motion evidence and **NOT** Z2 production evidence. Unavailable calories are explicitly `null` (`unavailable`), never confirmed physiological `0.0`.

| Scenario | Cand | Raw | Auth | TP | FP (Per-Event) | Missed | Spillover | Step m | GNSS m | Cal Avail / kcal | Aligned GPS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| **S01** Stationary quiet (Run) | `B0` | 29 | 29 | 0 | **29** | 0 | 0 | 23.1 | 0.0 | `unavailable` / `null` | False |
| **S01** Stationary quiet (Run) | `C3` / `C5` | 29 | **0** | 0 | **0** | 0 | 0 | **0.0** | 0.0 | `unavailable` / `null` | False |
| **S02** Standing shake (Walk) | `B0` | 33 | 33 | 0 | **33** | 0 | 0 | 18.7 | 0.0 | `unavailable` / `null` | False |
| **S02** Standing shake (Walk) | `C3` / `C5` | 33 | **0** | 0 | **0** | 0 | 0 | **0.0** | 0.0 | `unavailable` / `null` | False |
| **S03** Sitting shake (Run) | `B0` | 22 | 22 | 0 | **22** | 0 | 0 | 15.8 | 0.0 | `unavailable` / `null` | False |
| **S03** Sitting shake (Run) | `C3` / `C5` | 22 | **0** | 0 | **0** | 0 | 0 | **0.0** | 0.0 | `unavailable` / `null` | False |
| **S04** Stationary GPS drift | `B0` / `C3` / `C5` | 0 | 0 | 0 | 0 | 0 | 0 | **0.0** | 9.0 | `available` / `1.089` | True |
| **S05** Slow Walking (66 spm) | `C3` / `C5` | 20 | 18 / 19 | 18 / 19 | 0 / 0 | 2 / 1 | 0 / 0 | 13.0 / 13.7 | 0.0 | `unavailable` / `null` | False |
| **S06** Normal Walking (GPS) | `C3` / `C5` | 34 | 30 / 31 | 30 / 31 | 0 / 0 | 4 / 3 | 0 / 0 | 0.0 | 27.0 | `available` / **`1.361`** | **True** |
| **S07** Running (2.8 Hz, GPS) | `C3` (Walk-only) | 53 | **0** | 0 | 0 | 53 | 0 | 0.0 | 60.0 | `available` / `3.811` | True |
| **S08** Shake → Walk | `C3` / `C5` | 40 | 24 / 22 | 24 / 22 | **0 / 0** | 1 / 3 | **0 / 0** | 17.3 / 15.8 | 0.0 | `unavailable` / `null` | False |
| **S09** Walk → Shake *(Adverse Preserved)* | `C3` / `C5` | 40 | 19 / 17 | 15 / 16 | **4 / 1** | 4 / 3 | **4 / 1** | 13.7 / 12.2 | 0.0 | `unavailable` / `null` | False |
| **S10** Indoor Walking (no GNSS) | `C3` / `C5` | 32 | 28 / 29 | 28 / 29 | 0 / 0 | 4 / 3 | 0 / 0 | 20.2 / 20.9 | 0.0 | `unavailable` / `null` | False |
| **S11** GNSS Outage (shake) *(Adverse Preserved)* | `B0` | 56 | 56 | 30 | **26** | 0 | 26 | **5.0** | 25.6 | `unavailable` / **`null`** | **False** |
| **S11** GNSS Outage (shake) *(Adverse Preserved)* | `C3` / `C5` | 56 | 28 / 24 | 25 / 24 | **3 / 0** | 5 / 6 | **3 / 0** | **0.0** | 25.6 | `available` / **`1.293`** | **True** |
| **S12** Cycling + vibration | `B0` / `C3` / `C5` | 0 | 0 | 0 | 0 | 0 | 0 | **0.0** | 120.0 | `available` / **`2.644`** | True |
| **S13** Manual Pause & Resume | `C3` / `C5` | 27 | 23 / 24 | 23 / 24 | 0 / 0 | 4 / 3 | 0 / 0 | 0.0 | 20.2 | `available` / **`1.021`** | True |
| **S14** Missing Gyroscope | `C3` / `C5` | 34 | **0** | 0 | 0 | 34 | 0 | **0.0** | 0.0 | `unavailable` / `null` | False |
