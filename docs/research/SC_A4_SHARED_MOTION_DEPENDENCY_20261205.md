# Aetron — `SC-A4` Shared Motion Dependency Closure (`WP-07`, `WP-09`, `WP-10`, `WP-11`, `WP-12`, `WP-14`)

**Date:** 2026-12-05  
**Owner:** Agent A (claiming shared-file implementation ownership for `SC-A4`, coordinated with Agent B's `SC-B3` `WP-12` platform-motion contract at `fa73536` / `59b5738`).  
**Executable source evaluated:** `fa735368f82cff585f20645918f6b305e7409467` (synced cleanly at `59b5738`).  
**System Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`** · **`G08 = FAIL`** · **Benchmark 1B:** `SEALED` (`0` payloads opened) · **Benchmark 2:** `NOT TESTED` · **`main` / Production:** Untouched.

---

## 1. Purpose & Evaluation Criteria

Evaluate whether the newly integrated Apple `CMMotionActivity` observations (`ios/Runner/AetronMotionActivityPlugin.swift`, `lib/features/workout/domain/services/motion_activity_evidence_service.dart`) are suitable and causally compatible for:
1. **`WP-09`** false-motion step suppression (interaction with **`WP-07`** Walking / **`WP-08`** Running counts),
2. **`WP-12`** full stillness & Auto-Pause transitions (beyond prospective contiguous GNSS edges),
3. **`WP-10`** cadence & **`WP-11`** step-based distance accounting, and
4. **`WP-14`** `step_fallback` activation, pause/resume lifecycle, and `78ed461` GNSS recovery.

Suitability is assessed strictly on **official source semantics, available inputs, temporal validity, causal alignment, and functional compatibility** — without inventing thresholds, confidence cutoffs, expiries, weights, or missing observations, and without requiring retrospective benchmark superiority.

---

## 2. Official Source Semantics & Integrated Contract (`fa73536`)

- **Official Apple documentation:** [CMMotionActivity](https://developer.apple.com/documentation/coremotion/cmmotionactivity), [startActivityUpdates(to:withHandler:)](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/startactivityupdates(to:withhandler:)), [authorizationStatus()](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/authorizationstatus()).
- **What the platform actually delivers:** Change-driven best-effort boolean activity flags (`stationary`, `walking`, `running`, `cycling`, `automotive`, `unknown`), coarse ordinal `confidence` (`0` low, `1` medium, `2` high), `startDate`, and app-captured `received_time_us` / `app_received_time_us`. Flags are **not mutually exclusive** (e.g., `stationary + automotive` is a stopped vehicle; `stationary + locomotion` is conflicting). Apple does not publish internal classifier weights, transition latency distributions, slow-walking sensitivity, or stationary-shake specificity.
- **Native foreground constraint in `AetronMotionActivityPlugin.swift`:**
  - Registers `UIApplication.willResignActiveNotification` to immediately `invalidate("inactive")`, increment `generation`, and call `manager.stopActivityUpdates()`.
  - Restarts updates on `UIApplication.didBecomeActiveNotification` only if `UIApplication.shared.applicationState == .active`, `isActivityAvailable()`, and `authorizationStatus() != .denied && .restricted`.
  - Deliberately performs **zero** suspended-history backfill (`queryActivityStarting(from:to:to:withHandler:)`) and **zero** Aetron confidence cutoff or rate/expiry filtering.
- **Dart `MotionActivityEvidenceService.evidenceForEdge`:** Returns `stationary` **only** when `available == true`, `!unknown`, `!(stationary && (walking || running || cycling))`, `stationary == true`, `hasGap == false`, `start != null`, `end > start`, `!start.isBefore(current.receivedAt)`, and `!start.isBefore(_deliveredAt!)`. Unknown, all-false, conflicting `stationary + locomotion`, `stream_error`, `stream_done`, `inactive`, denied, and unsupported states return `unavailable`.

---

## 3. Cross-Group Suitability & Functional Compatibility Decisions

| Target Scope | Suitability Evaluation (Source, Temporal, Causal, Functional) | `SC-A4` Decision | Preserved Locks & Remaining Genuine Blockers |
|---|---|---|---|
| **Group A / C: Prospective Contiguous Admitted GNSS Edges (`WP-05` / `WP-12`)** | Eligible at integrated `fa73536` scope: contiguous GNSS fixes both start and end in active foreground at/after native receipt and Dart delivery, with `hasGap == false` and no `78ed461` recovery overlap. No invented threshold required because Apple's raw boolean state applies directly on contiguous foreground spans (`record_providers.dart` `_applyAcceptedGpsSegment`). | **`LOCKED_SELECTION`** at scoped foreground contiguous GNSS-edge contract (`fa73536`, [WP12_PLATFORM_MOTION_CONTRACT_20261205.md](WP12_PLATFORM_MOTION_CONTRACT_20261205.md)). | GNSS-edge physical stationary specificity/sensitivity remains Benchmark 2 `DEVICE_EVIDENCE`; legacy `GnssStillnessService` (`12.01`) and offline Android/no-native fallback remain `UNSOURCED — interim`. |
| **Group B: `WP-09` False-Motion Step Suppression & `WP-07`/`WP-08` Step Counts** | **INELIGIBLE.** 1) **Temporal & causal mismatch:** Forest Oak (`WP-07`) emits indivisible `10 s` bout step batches (`motionIntervals`) and native `CMPedometer` / Android `TYPE_STEP_COUNTER` (`WP-08` / OS fallback) emit delayed cumulative batches whose steps occur before or across foreground `CMMotionActivity` state transitions. 2) **Foreground-only discontinuity:** Background/pocket/locked-screen workouts invalidate `CMMotionActivity` (`inactive`), creating asymmetric step rules. 3) **No stationary-shake / slow-walk guarantee without invented tuning:** Filtering `CMMotionActivity.stationary` on `confidence` (`0/1/2`) or dwell would violate Binding Source-Fidelity by inventing unsourced parameters; unfiltered suppression risks dropping genuine slow walking or delayed batches. 4) **Sensor absence:** Offline host datasets (`ShakeUnlock`, `OxfordWPD`, `Cambridge`, `PedEval`) and Android provide no `CMMotionActivity`. | **REJECTED for `WP-09` step suppression.** Keep `WP-07` (`ForestOakStepDetector` + OS fallback) and `WP-08` (`CMPedometer` / `TYPE_STEP_COUNTER`) canonical step authority untouched. | **`G08 = FAIL` retained openly** (`77/290` sitting = `986` steps, `78/290` standing = `976` steps on `ShakeUnlock`). Screened third-party no-GNSS IMU replacements (`Robust SmartStep`, `ADI AN-2554`, `Khedr & El-Sheimy 2017`) remain `BLOCKED`; Apple `CMPedometer` native stationary suppression remains `OPEN_SELECTION` / `DEVICE_EVIDENCE` (Benchmark 2). |
| **Group B: `WP-10` Cadence & `WP-11` Step Distance** | **INELIGIBLE for native-activity override.** `WP-10` instantaneous cadence (`60 * steps / dt_sec`, `currentCadence * 60`, `computeInstantCadenceOrNull`) and `WP-11` indoor/outage distance (`pratama_2012_eq3` / `apple_cmpedometer_distance` / `unavailable`, `0 m` Cycling) operate strictly on admitted step intervals, owner height/sex priors, or `CMPedometerData.distance`. Overriding them with change-driven `CMMotionActivity.stationary` would corrupt delayed batch distance accounting or mix uncalibrated foreground cues into measurement contracts. | **REJECTED for `WP-10` / `WP-11` override.** Preserve all locked Group B arithmetic and exclusivity rules unchanged. | Existing `WP-10` interim window/burst findings (`10.02`, `10.03`) and physical `CMPedometerData.distance` (`DEVICE_EVIDENCE`) remain open under their recorded scopes. |
| **Group A / C: Full `WP-12` Auto-Pause & `WP-14` `step_fallback` / `78ed461` Recovery** | **INELIGIBLE.** 1) **Auto-Pause:** Outdoor GNSS workouts intentionally never set `isAutoPaused = true` (`record_providers.dart`), while `step_fallback` Auto-Pause relies on engineering quiet/stall timers (`3 s` / `8 s` and Oak interval quiet logic). Using foreground-only `CMMotionActivity.stationary` to trigger `isAutoPaused` fails when the screen locks (`inactive`), risks false pauses on slow walking (`confidence == 0`), and would require invented hysteresis/timeout rules. 2) **`step_fallback` & `78ed461` recovery:** `evidenceForEdge` already abstains when `hasGap || recoveringFromSteps || shouldBreakRouteForDisplay`, and `_onEnvironmentChanged` / `pauseWorkout` / `resumeWorkout` must not allow stale `stationary` cues to block outage fallback transitions or leak across pause/resume. | **REJECTED for Auto-Pause / `step_fallback` gating.** Preserve `fa73536` runtime unmodified (zero extra runtime suppression added to `record_providers.dart`). | Pause stops `_motionActivity` and resume restarts it cleanly while awaiting fresh evidence; full scientific stillness & Auto-Pause (`WP-12.01`) remain `OPEN_SELECTION` (`BLOCKED` against incompatible `StopFinder`/`STAGA`/`POSMIT` dwell models). |

---

## 4. Verification Summary (`SC-A4`)

- Cross-component contract verification implemented in [sc_a4_shared_motion_dependency_test.dart](../../test/sc_a4_shared_motion_dependency_test.dart):
  1. `pauseWorkout()` cancels `com.aetron.app/motion_activity`, `resumeWorkout()` restarts it, post-resume pre-receipt GNSS edges remain credited, prospective contiguous post-resume stationary edges are suppressed, and `78ed461` recovery / gap edges abstain.
  2. Active `CMMotionActivity(stationary: true, confidence: 0)` never suppresses slow Walking `ForestOak` steps, `pratama_2012_eq3` distance (`0.72625 m/step` at `175 cm` male), `WP-10` cadence, or triggers `isAutoPaused`.
  3. Active `CMMotionActivity(stationary: true, confidence: 2)` never suppresses delayed Running `iosCoreMotion` steps or `deltaSteps == 0` `apple_cmpedometer_distance` ticks or triggers `isAutoPaused`.
  4. Overlapping `stationary + walking`, `unknown`, and `available: false` (`inactive`) clear/abstain cleanly so subsequent contiguous GNSS edges credit Haversine meters.
- **Outcome:** `SC-A4` resolves the shared Group A/B/C motion dependency without inventing scientific parameters or weakening locked Group B contracts, unblocking **`SC-A3`** for one coordinated Benchmark 1A characterization on the pinned integrated codebase.
