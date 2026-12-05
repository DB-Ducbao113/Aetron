# Aetron — Agent A Motion, Cadence, Step Length & Step-Source Improvement Report (2026-12-05)

**Scope:** WP-07 Walking Step Detection, WP-08 Running Step Detection, WP-09 False Motion Detection, WP-10 Cadence, WP-11 Step Length & Step-Based Distance, and step-source portions of WP-14 Sensor Orchestration.  
**Development status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`** (`main` untouched; Benchmark 1B protected `0` payloads opened; Benchmark 2 `NOT TESTED`).  
**Baseline & Checkpoints:** Started from `origin/ekf` (`b75a668` / `e04df1e`); `A0` board setup `21b024f`; `A1` evaluation `95a972a`; `A2–A6` runtime fixes & contract tests merged cleanly with Agent B (`B1`/`B3`/`B5`/`B7`) at `a7841f7`.

---

## 1. Per-Scope Disposition Summary

| Work Package | Scope | Status | Verified Artifact / Receipt | Open Blockers / Evidence Scope |
|---|---|---|---|---|
| WP-07 / WP-09 (`A1`) | Walking step detection & nuisance suppression | **BLOCKED (G08 FAIL)** | [wp0709_a1_motion_evaluation_20261205.json](wp0709_a1_motion_evaluation_20261205.json) | ShakeUnlock nuisance (`77/290` sitting = `986`, `78/290` standing = `976`); Patterson 2020 & Rowlands 2022 rejected; SmartStep/ADI/Khedr blocked; native OS pedometer `DEVICE_EVIDENCE`. |
| WP-08 (`A2`) | Running native step authority & Xu observational isolation | **VERIFIED / INTEGRATED** | [wp08_running_native_contract_test.dart](../../test/wp08_running_native_contract_test.dart) | Native OS owns canonical steps across resets, delayed batches, equal timestamps, pause/resume & stop; Xu remains observational only; iPhone physical validation pending (Benchmark 2). |
| WP-10 (`A3`) | Cadence calculation, unavailable vs zero separation & `270 spm` fix | **SELECTED / INTEGRATED** | [wp10_a3_cadence_evaluation_20261205.json](wp10_a3_cadence_evaluation_20261205.json) · [wp10_a3_cadence_contract_test.dart](../../test/wp10_a3_cadence_contract_test.dart) | `computeInstantCadenceOrNull` distinguishes warm-up `null` unavailable from measured `0`; removes false-zero `270 spm` cap; physical free-living/burst validation `DEVICE_EVIDENCE` (`10.02`, `10.03`). |
| WP-11 (`A4`) | Step length, step distance & iOS `CMPedometerData.distance` pipeline | **SELECTED / INTEGRATED** | [wp11_a4_step_distance_evaluation_20261205.json](wp11_a4_step_distance_evaluation_20261205.json) · [wp11_d2_step_length_contract_test.dart](../../test/wp11_d2_step_length_contract_test.dart) | Retains Pratama Eq. (3) + fixed Apple `CMPedometerData.distance` + explicit `unavailable` (`0 m`). Fixes 3 native distance pipeline defects (`_startFallback`, `rawDelta==0`, Walking aux listener). |
| WP-14 (`A5`) | Step-source orchestration, fallback/recovery `78ed461`, profile ownership | **VERIFIED / INTEGRATED** | [wp14_a5_step_orchestration_test.dart](../../test/wp14_a5_step_orchestration_test.dart) | Preserves `78ed461` monotonic GNSS recovery, owner isolation, late async `setUserProfile`, pause/resume, and terminal finalizer/audit parity. |

---

## 2. Detailed Evidence & Changes

### 2.1 `A1` — Walking Step Detection & False Motion (`WP-07` / `WP-09`)
- Audited the full Forest-to-Record cascade on `ShakeUnlock` (`n=290` sitting, `n=290` standing): Forest Oak full-bout (`110/290`, `1,532` steps) -> 10 s split-core (`112/290`, `1,312` steps) -> `ResearchWalkingStepSensorAdapter` gap-reset/flush (`97/290`, `1,208` steps) -> `Record` (`9f6a36e`, `78/290` standing = `976` steps, `77/290` sitting = `986` steps, `0` false distance meters after D2).
- Evaluated permissive-license (`MIT`/`Apache-2.0`) published Verisense detectors (exact fixed parameters from `wadpac/GGIR` / `Verisense-Toolbox`) on matched Benchmark 1A `sensor-input.jsonl` inputs:
  - **Patterson et al. (2020)** `(3, 5, 15, -0.5, 4, 4, 0.001, 1.2)`: **REJECTED** — `86/290` sitting (`431` steps, `3.660/min`) and `83/290` standing (`513` steps, `5.078/min`), while severely degrading genuine Walking step-count MAE on `OxfordWPD` (`77.833` vs `24.0`), `Cambridge` (`36.966` vs `18.436`), and `PedEval` (`140.478` vs `77.389`).
  - **Rowlands et al. (2022)** `(4, 4, 20, -1.0, 4, 4, 0.01, 1.25)`: **REJECTED** — `260/290` sitting (`2,479` steps, `21.054/min`) and `246/290` standing (`2,298` steps, `22.746/min`), with worse `Cambridge` (`33.530`) and `PedEval` (`97.489`) MAE.
- **Dispositions preserved:** `Robust SmartStep` remains **BLOCKED** (AGPL-3.0/GPLv3/ONNX license, unverified CoreML/ONNX runtime, no gyro in 3-axis datasets; `CMMotionManager.startDeviceMotionUpdates` 100 Hz calibrated 6-axis acquisition is technically feasible without fabricated calibration); `ADI AN-2554` & `Khedr 2017` remain **BLOCKED**; Native OS Pedometer remains `DEVICE_EVIDENCE` requiring physical iPhone Benchmark 2 testing. **`G08 = FAIL` is retained.**

### 2.2 `A2` — Running Step Detection (`WP-08`)
- Confirmed native OS Running authority via `ResearchWalkingStepSensorAdapter(running: true, preferOperatingSystem: true)`:
  - Native counters (`iosCoreMotion` / `androidStepCounter`) govern canonical `activeSessionSteps` and bypass the `4.5 steps/s` legacy unbatched burst gate.
  - Hardware counter resets/reboots preserve cumulative session steps; equal-timestamp increments and delayed batches are admitted; pause/resume cleanly subtracts paused deltas.
  - `XuRunningStepDetector` remains strictly observational (`observedXuSteps`, `deltaSteps == 0`), never crediting canonical Workout steps.
- Contract coverage added in [wp08_running_native_contract_test.dart](../../test/wp08_running_native_contract_test.dart).

### 2.3 `A3` — Cadence (`WP-10`)
- **`lib/core/services/cadence_calculator_service.dart`:**
  - Added `computeInstantCadenceOrNull(...)`, cleanly distinguishing genuinely **unavailable** states (`null`: initial single sample, warm-up window `< 1.5 s`, pause, or sensor stale `> 15 s`) from measured **zero** (`0`: CoreMotion `currentCadence == 0.0`, active span `>= 1.5 s` with `0` steps, or inactivity `> 4 s`).
  - Removed the arbitrary `270 spm` clamp that previously replaced valid high-rate count-window cadence (`> 270 spm`) with `0` (retaining `kMaxCadenceSpm` strictly as a legacy diagnostic benchmark field).
  - Kept `_windowQueue` minimum 2-entry pruning so delayed OS step batches arriving `> 6 s` apart still compute a valid count/time rate over their observed interval; classified `6 s` smoothing window, `1.5 s` warm-up abstention span, and `4 s` zero-transition timeout explicitly as **measurement-affecting interim observation rules (`UNSOURCED — interim`, Finding `10.02`, `EVIDENCE_GAP`)** rather than pure engineering policy, while keeping `kSensorStaleThreshold` (`15 s`), `_kEmitThrottleMs` (`300 ms`), and inactive diagnostic `kMaxCadenceSpm` (`270.0`) distinct as publication/liveness or diagnostic rules.
- **`lib/core/services/step_tracking_service.dart`:**
  - Added `_hasInstantCadence` wired into `isCadenceAvailable` and reset on start/pause/resume/stop, so warm-up emits `isCadenceAvailable: false` while measured stationary zero emits `isCadenceAvailable: true`.
- **Empirical benchmark verification:** External `wp10_cadence_selection_test.dart` passed `14/14` (`OxfordWPD` 12 Walking tracks: `oak_whole_record` MAE `7.226 spm`, Android paired whole-record MAE `0.998 spm`; `Xu` 5 flat-running trials: MAE `2.023 spm`); new contract tests in [wp10_a3_cadence_contract_test.dart](../../test/wp10_a3_cadence_contract_test.dart) passed `4/4`.

### 2.4 `A4` & `A5` — Step Length, iOS `CMPedometerData.distance` Fixes & Orchestration (`WP-11` / `WP-14`)
- **Component evaluation ([wp11_a4_step_distance_evaluation_20261205.json](wp11_a4_step_distance_evaluation_20261205.json) · [wp11_caramaschi_ios_native_distance_audit_20261205.json](wp11_caramaschi_ios_native_distance_audit_20261205.json)):**
  - Re-verified `SLEDataset2` (`n=114`) & `RBDS` (`n=84`) from [wp11_method_selection_receipt.json](wp11_method_selection_receipt.json) and evaluated **Brajdić & Harle (2013)** (`27` subjects, `132` traces, `77` step-ground-truth runs, `46` simultaneous dual-phone runs) plus **Caramaschi (2024)** (`203` tracks across `19` subjects: `77` iOS with `steps.csv` distance, `126` Android without, `0` participant height/sex metadata).
  - Audited all `77` Caramaschi iOS tracks (`9,792` `steps.csv` rows): `0` negative/regressing distances, `0` receipt-time (`ms`) regressions (`1` `endDate` regression on `0_8` row 1 ignored by Aetron's arrival-clock delta tracker), `47` real CoreMotion ticks with `delta_steps == 0 & delta_distance > 0` (confirming `A4 BUG-2` empirically), and `77/77` non-zero row-0 distance baselines (`2.46–14.40 m`, median `7.60 m`) on `steps == 1`. Because author docs mark `steps.csv:distance` as `"(not to consider)"`, `52/77` lack `motion.csv`, all `77` omit `currentCadence`, and baseline subtraction increases whole-track error vs trundle wheel (`37.126 -> 42.463 m` MAE), those 77 tracks serve strictly as non-canonical input-semantics diagnostics and do **not** alter Benchmark 1A or substitute for Benchmark 2 physical accuracy (`NOT TESTED`).
  - Across `45` simultaneous dual-phone Brajdić runs, acceleration magnitude excursion varies **1.989x median** (**2.989x max**) between carry placements (`Handheld_using` `6.194 m/s²` vs `Trousers_front_pocket` `14.646 m/s²`), demonstrating why unfitted Weinberg/Scarlett/Kim acceleration-amplitude formulas violate carry-mode invariance. **Pratama Eq. (3)** (`0.415*H` male, `0.413*H` female) exhibits `0.0%` placement sensitivity and stays selected; Tian Eq. (9) remains non-adoptable in live runtime because `ForestOak` (`10 s` bouts) and batched OS pedometers lack per-step `Δt` event timestamps.
- **Three concrete iOS `CMPedometerData.distance` pipeline bugs fixed:**
  1. `ResearchWalkingStepSensorAdapter._startFallback` now forwards `nativeDistanceMeters: sample.nativeDistanceMeters` (previously dropped on all Running and OS-fallback Walking sessions).
  2. `ResearchWalkingStepSensorAdapter.startStream` (Walking Forest Oak `!running && !preferOperatingSystem`) now starts an auxiliary native distance listener only when `fallback.checkStatus().isDistanceAvailable == true`, preserving `StepSensorSource.forestOak` and monotonic `_emit` timestamps without changing host/Android behavior when `isDistanceAvailable == false`.
  3. `StepTrackingService._onSensorSample` (`rawDelta == 0`) + `Record` (`_onStepUpdate`) now forward positive `nativeDistanceDeltaMeters` when GNSS does not own distance, while skipping zero-step auxiliary native distance ticks whenever `pratama_2012_eq3` already owns Walking distance (preventing double-counting).

---

## 3. Verification Summary (`A6` / Merge Pin `a7841f7`)

| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze --no-pub` | **0 issues** |
| Native iOS plugin syntax | `xcrun swiftc -parse ios/Runner/AetronStepSensorPlugin.swift` | **exit 0** |
| Standard Flutter test suite | `flutter test --no-pub --exclude-tags external-data --concurrency=2` | **1,059 passed, 6 skipped (`external-data`), 0 failed** |
| External WP-10 cadence dataset test | `flutter test --no-pub test/wp10_cadence_selection_test.dart` (with `AETRON_OXFORD_DATA` & `AETRON_XU_DATA`) | **14 passed, 0 failed** |
| Supabase Edge Function suite | `cd backend/supabase/functions && deno test --allow-read --allow-env .` | **155 passed, 0 failed** |
