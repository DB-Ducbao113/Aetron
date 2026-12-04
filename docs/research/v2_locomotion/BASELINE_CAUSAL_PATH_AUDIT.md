# Baseline Causal Path Audit — AETRON V1 (`6579d87`)

- **Audited Runtime Pin:** `6579d87ca5a98b16307905926d09b44c44c75d19` (runtime-identical to `ekf` `ca18f524b72b4911fe390758a5cc2c425835e168`)
- **Method:** Direct source inspection of all 13 target files plus direct glue services (`step_tracking_service.dart`, `workout_sensor_controller.dart`, `workout_session_finalizer.dart`, `cadence_calculator_service.dart`, `environment_detector.dart`). No assumptions made without exact `file:line` verification.

---

## 1. Executive Summary of Causal Paths

| # | Downstream Effect | Causal Verdict | Exact Guard / Condition |
|---|---|---|---|
| 1 | **Raw step count** | **DIRECT** (Walk/Run) · **BLOCKED** (Cycling) | `ForestOakStepDetector` (`forest_oak_step_detector.dart:29-133`) and `XuRunningStepDetector` (`xu_running_step_detector.dart:45-133`) increment `_count` directly (`research_walking_step_sensor_adapter.dart:147`). Cycling never starts step tracking (`record_providers.dart:724`). |
| 2 | **Authoritative step count** | **DIRECT** (Walk/Run IMU) · **CONDITIONAL** (OS fallback) · **BLOCKED** (Cycling) | `StepTrackingService` spike filter (`>5` steps & `>4.5` st/s) **explicitly exempts** `forestOak`, `oxfordWpd`, and `xuRunning` (`step_tracking_service.dart:408-424`). `WorkoutSessionNotifier._onStepUpdate` has **NO `StepMotionGate`** and `stationaryLock` does **NOT** gate `state.stepCount` (`record_providers.dart:1834, 1849`) or `bufferRawStepInterval` (`:1884`). |
| 3 | **Cadence** | **DIRECT** (live `currentCadenceSpm`) · **NO PATH** (persisted `avgCadenceSpm` & coverage) | Forest Oak passes `nativeCadenceStepsPerSec` (`research_walking_step_sensor_adapter.dart:161`), prioritized directly (`<=270` spm) in `CadenceCalculatorService.computeInstantCadence` (`cadence_calculator_service.dart:67-74`). Xu uses 6 s window (`>=1.5 s`, `<=270` spm). Persisted `avgCadenceSpm` is hardcoded `0` (`record_providers.dart:1872`) and coverage cadence is `unavailable` (`workout_session_finalizer.dart:686-688`). |
| 4 | **GPS fallback activation** | **CONDITIONAL** (Walk/Run) · **BLOCKED** (Cycling & fresh stationary GPS lock) | Triggered via **Path A** (`WorkoutTrackingEngine.evaluateStepUpdate`: `sessionSteps >= 8 && secondsSinceGps >= 12`, `workout_tracking_engine.dart:621-627`) or **Path B** (`EnvironmentClassifier.addStepDelta`: GPS silent `>= 8 s && >= 10` steps, `environment_detector.dart:84-131, 168-175`), both gated by `!_hasFreshStationaryDistanceEvidence` (`accuracy > 0 && speed == 0 && speedAccuracy > 0` within `< 5 s`, `workout_tracking_engine.dart:146-168`). |
| 5 | **Step-derived distance** | **CONDITIONAL** (`gpsFallbackActive` or `!requiresGps`, and no fresh stationary GPS lock) · **BLOCKED** (active GPS lane & Cycling) | `_onStepUpdate` (`record_providers.dart:1894-1914`) calls `_updateIndoorDistanceFromSteps` only when `(!requiresGps || state.gpsFallbackActive)` and `!_hasFreshStationaryDistanceEvidence`. Once in `step_fallback`, each false step adds `delta * strideLengthMeters` (`workout_tracking_engine.dart:655`) to `distanceMeters` & `stepDistanceMeters` (`record_providers.dart:1980-1991`) and sets `_allowOfflineReconstruction = false` (`:1955`). |
| 6 | **Supported moving time** | **CONDITIONAL** (Forest Oak in `step_fallback` lane ONLY) · **NO PATH** (Xu Running / OS pedometer) | `_onStepUpdate` (`record_providers.dart:1798-1827`) forwards `motionIntervals` only for `forestOak && !stationaryLock`. `WorkoutMotionAccounting._addOakSupport` (`workout_motion_accounting.dart:373-379`) rejects any epoch where `lane != 'step_fallback'`. Xu Running never emits `motionIntervals`. |
| 7 | **Auto-Pause** | **CONDITIONAL** (`step_fallback` lane only) · **NO PATH** (`gps` lane) | In `step_fallback`, `_updateIndoorDistanceFromSteps` updates `_lastStepTime = now` and clears `isAutoPaused: false` (`record_providers.dart:1979, 1998`), preventing auto-pause during continuous shaking. In `gps` lane, UI ticker forces `isAutoPaused = false` (`:2364, 2371`). |
| 8 | **MET selection** | **BLOCKED BY GUARD** (versioned `coverage_version: 1`) · **CONDITIONAL** (legacy unversioned only) | Live (`record_providers.dart:1227-1241`), finalizer (`workout_session_finalizer.dart:243-274`), and worker (`deterministic-finalize-worker/index.ts:1195-1217`) require `DistanceTimeAlignment.alignedGpsEdges` (`stepDistanceMeters == 0`, `oak.isEmpty`, `matchesGpsDistanceKm`). False steps **cannot** select a MET; **however**, if they add `stepDistanceMeters > 0` during a real GPS workout, they **destroy** `alignedGpsEdges` and force `metCodeUsed = null`. |
| 9 | **Workout calories** | **BLOCKED BY GUARD** (versioned — **with destructive zeroing side effect**) · **CONDITIONAL** (legacy unversioned) | False steps **cannot inflate** versioned (`coverage_version: 1`) calories. **Critical V1 vulnerability:** if false steps trigger `step_fallback` during a GPS outage and add `stepDistanceMeters > 0`, they break `alignedGpsEdges` and **collapse valid GPS workout calories to `0` (`unavailable`)**. Legacy `legacy_absent` worker rows (`deterministic-finalize-worker/index.ts:598-606, 983-989`) can still compute calories from unaligned distance/time. |
| 10 | **Saved workout & canonical worker** | **DIRECT** (`steps`, `raw_step_intervals`) · **CONDITIONAL** (`distance_km`, `moving_time_sec`, `avg_speed_kmh`, `coverage`, `workout_validity_status`) · **BLOCKED** (versioned `calories_kcal`) | Finalizer saves `state.distanceMeters / 1000.0` (which includes `stepDistanceMeters`). Worker preserves client distance for `recorded_gps_distance` (`:878-931`) or `live_step_distance_only` (`:932-1014`), marks `"unverified"` on step-only/fallback, propagates false step distance into `avg_speed_kmh` (`:1221-1228`), and zeroes versioned `calories_kcal` whenever `audit.step_distance_m !== 0`. |

---

## 2. Historical `StepMotionGate` Audit (`step_motion_gate.dart`)

- **Production Status:** **COMPLETELY UNUSED IN PRODUCTION.** Zero references anywhere in `lib/` outside `lib/features/workout/domain/services/step_motion_gate.dart`.
- **Mechanism (`:39-180`):** 5-step bout rule (`kMinBoutSteps = 5`, `kMaxBoutBuildGap = 2200 ms`, `kActiveBoutTimeout = 3500 ms`, `kGpsDisplacementGrace = 3500 ms`).
- **Why Insufficient Alone (WP-09 Evidence):** Continuous rhythmic shaking easily exceeds 5 steps within 2.2 s — on ShakeUnlock (`n=580`), `StepMotionGate` reduces Xu sitting false rate only from `61.46 → 60.91 steps/min` (`288/290` still positive) and standing from `71.42 → 70.68 steps/min` (`289/290` still positive).

---

## 3. iOS Sensor Bridge Audit (`ios/Runner/AetronStepSensorPlugin.swift`)

1. **No `CMMotionActivityManager`:** Only `CMPedometer` (`:6`) is used. No activity flags or confidence levels are read or bridged.
2. **Confirmed Permission-Path Mismatch:**
   - Dart caller `NativeStepSensorAdapter.startStream()` (`lib/core/services/sensor/native_step_sensor_adapter.dart:82-89`) calls `invokeMethod<bool>('requestPermission')` when `checkStatus().hasPermission == false`.
   - Swift handler `AetronStepSensorPlugin.handle(_:result:)` (`ios/Runner/AetronStepSensorPlugin.swift:26-95`) implements only `checkStatus`, `startTracking`, `stopTracking`, `queryHistoricalSteps` — `"requestPermission"` hits `FlutterMethodNotImplemented`, causing `CompositeStepSensorAdapter` (`composite_step_sensor_adapter.dart:72-78`) to silently fall back to `PedometerStepSensorAdapter`.
3. **Timestamps & Reboot Offset:** Computes `dateOfLastReboot = Date(timeIntervalSince1970: timeNow - systemUptime)` (`:116-121`), sensitive to wall-clock/NTP drift; emits `data.endDate` as `timestampMs` (`:138`).
4. **Background & Watchdog Handover:** `Info.plist:89-93` declares `UIBackgroundModes: [location, processing]` and `NSMotionUsageDescription` (`:56-57`). If `sensors_plus` throttles in background, `ResearchWalkingStepSensorAdapter` trips its 2 s watchdog (`:185-191`) and hands over to `CompositeStepSensorAdapter` (`CMPedometer`).
5. **Research-Only Boundary:** No production Swift/Dart bridge edits are made under Research V2.
