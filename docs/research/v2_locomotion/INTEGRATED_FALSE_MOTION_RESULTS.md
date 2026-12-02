# Integrated False-Motion & Production-Seam Verification Results (Stage D)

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
