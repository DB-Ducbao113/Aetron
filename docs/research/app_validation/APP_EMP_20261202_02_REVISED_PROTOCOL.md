# Revised Executable Offline Empirical Protocol — `APP-EMP-20261202-02` (AV-07)

**Date:** 2026-12-02 · **Status:** **AWAITING SCIENTIFIC SUPERVISOR APPROVAL — NOT EXECUTED**  
**Supersedes:** `APP-EMP-20261202-01` (broad draft)  
**Frozen scientific runtime:** `6579d87ca5a98b16307905926d09b44c44c75d19` (unchanged)  
**Dataset Provisioning & Checksum Receipts:** [dataset_provisioning_receipts_20261202.json](dataset_provisioning_receipts_20261202.json)  
**Test-Only Adapters (Synthetic Smoke Verified):** [`offline_replay_adapter.py`](../../../tooling/verification/app_validation/offline_replay_adapter.py) · [`test_offline_replay_adapter.py`](../../../tooling/verification/app_validation/test_offline_replay_adapter.py)

> **Governance Law:** All cohorts below are **EXPOSED** public datasets (`Z3/G06` remains **BLOCKED**). Every replay is a **partial-input offline replay** and is NEVER claimed as complete real-world iPhone validation. Unavailable sensor channels and reference labels are NEVER fabricated. **Zero new empirical scoring has been executed prior to supervisor approval.**

---

## Cohort 1 — TU Wien Walking RTK (`TU_WIEN_WALK`, CC BY 4.0)

| Field | Exact Specification |
|---|---|
| **Exact files & acquisition groups** | 10 device-route pairs across 5 repeated routes (`dataset_31..35`) on 2 paired phones (`Pixel_7_Pro`, `Pixel_9a`): `Pixel_7_Pro/dataset_31..35`, `Pixel_9a/dataset_31..35`. Grouped by recording day/route + paired phone/Leica rig. |
| **Dataset version & checksum** | DOI `10.48436/y6gxm-6mg51` v1 (`collected_data.zip`, `650,971,340` bytes); publisher MD5 `45f3edeb907137409a3eb4847c6f01ed` (SHA-256 recorded in `dataset_provisioning_receipts_20261202.json`). Historical normalized tree SHA-256 `7147dbfe266f8d3d2dbb16c2930040243b7a48cce95fde1bbaad8f6269662228`. |
| **Available sensor channels** | Android GNSS latitude, longitude, horizontal accuracy, speed, bearing/course. **Unavailable:** iOS Core Location metadata, IMU, steps, barometer, indoor/outdoor labels. |
| **Capture timestamps** | Phone GNSS fix timestamps paired against 1 Hz Leica RTK trajectory timestamps. |
| **Reference measurement** | 1 Hz Leica phase-RTK reference trajectory (`GNSSPhaseMeasuredRTK`, `GPS_REPLAY_INCLUDE_CODE_RTK=false`). Ground truth is evaluation-only. |
| **Actual production entry point** | `lib/features/workout/presentation/screens/record/record_providers.dart` (`_onPosition` → P01 `StreamingTrajectoryPreprocessor` → P02 `AdaptiveGnssCorrectionEngine` → `ExtendedKalmanFilter` → `_applyAcceptedGpsSegment`) via `tooling/benchmark/gps_saved_distance_replay_test.dart` (`FLOWFIT_DEBUG_LOCATION=false`). |
| **Finalization & persistence path** | `WorkoutSessionFinalizer` → local Isar snapshot contract (`LocalWorkout`, `MeasurementCoveragePartitionBuilder`). |
| **Worker path** | `backend/supabase/functions/deterministic-finalize-worker/index.ts` (`reconcileClientResearch`) via `tooling/benchmark/gps_saved_distance_worker.ts`. |
| **Primary metric** | Route-total distance AE, APE, MAE, RMSE, signed bias, multi-trial MAPE (and separate worker custody delta). |
| **Denominator & coverage** | `10` device-route pairs (`1,535` matched distance-replay epochs; `2,694` P01/P02 phase epochs). Retain `n_offered`, `n_evaluated`, `n_ape_eligible`, `n_excluded_zero_reference`, `n_incompatible`, `n_unavailable`. |
| **Missing-input policy** | Steps, cadence, step length, Auto-Pause, IOD, and calories remain `UNAVAILABLE` / `NOT_TESTED`; zero channels fabricated. |
| **Acceptance criteria** | Project-specific multi-trial distance MAPE `< 5.0%` (descriptive position RMSE; exact `0.0 m` client-to-worker custody delta). |
| **Expected runtime restrictions** | Exposed development/regression cohort (`Z3/G06 BLOCKED`); Android GNSS ≠ iPhone Core Location; `EC-P6-03` raw GPS provenance remains `FAIL`. |
| **Exact runnable command** | *(Pre-execution after approval: extract/normalize `tooling/data/tu_wien_walking_raw/collected_data.zip` into `tooling/data/tu_wien_scientific` matching tree SHA-256 `7147dbfe...`, then run)* `GPS_REPLAY_DATA=tooling/data/tu_wien_scientific GPS_REPLAY_ACTIVITY=walking GPS_REPLAY_REFERENCE_ROLE=GNSSPhaseMeasuredRTK GPS_REPLAY_INCLUDE_CODE_RTK=false GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/tu_wien_walk.json" flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false tooling/benchmark/gps_saved_distance_replay_test.dart && deno run --allow-read="$out" tooling/benchmark/gps_saved_distance_worker.ts "$out/tu_wien_walk.json"` |

---

## Cohort 2 — TU Wien Cycling RTK (`TU_WIEN_CYCLE`, CC BY 4.0)

| Field | Exact Specification |
|---|---|
| **Exact files & acquisition groups** | 10 device-route pairs across 4 rides (`dataset_04..07`) on 3 phones: `Google Pixel 7 Pro/dataset_04..07`, `Google Pixel 9 Pro/dataset_05..07`, `Xiaomi 15T Pro/dataset_05..07`. Grouped by ride/date + paired rig. |
| **Dataset version & checksum** | DOI `10.48436/0g1we-dm372` (`datasets.zip`, `423,569,796` bytes); publisher MD5 `5436ed4db6b21d10347bd4c10158ea9e` (verified in `dataset_provisioning_receipts_20261202.json`). |
| **Available sensor channels** | Android GNSS latitude, longitude, accuracy, speed, course. **Unavailable:** IMU, steps, barometer, iOS Core Location. |
| **Capture timestamps** | Phone GNSS timestamps paired with Leica RTK timestamps. |
| **Reference measurement** | Leica phase+code RTK primary (`10` routes) AND phase-only RTK sensitivity stratum (`4/10` routes reported separately). |
| **Actual production entry point** | Same GNSS production path as Cohort 1 with `GPS_REPLAY_ACTIVITY=cycling` (`supportsStepFallback == false`; zero pedestrian distance invariant). |
| **Finalization & persistence path** | `WorkoutSessionFinalizer` → `LocalWorkout` + `step_distance_m == 0.0` guard. |
| **Worker path** | `deterministic-finalize-worker/index.ts` via `tooling/benchmark/gps_saved_distance_worker.ts`. |
| **Primary metric** | Route-total distance AE, APE, MAE, RMSE, signed bias, multi-trial MAPE; Cycling zero-pedestrian-distance invariant (`step_distance_m == 0`). |
| **Denominator & coverage** | `10` pairs (phase+code RTK) and `4/10` pairs (phase-only RTK stratum); `2,113` matched position epochs. |
| **Missing-input policy** | Steps/cadence/IOD/calories `NOT_APPLICABLE` or `UNAVAILABLE`; zero channels fabricated. |
| **Acceptance criteria** | Project-specific multi-trial distance MAPE `< 5.0%`; exact `step_distance_m == 0.0`; exact client-to-worker custody delta `0.0 m`. |
| **Expected runtime restrictions** | Exposed cohort (`Z3/G06 BLOCKED`); phase-only support drops to `4/10` routes; Android GNSS ≠ iPhone. |
| **Exact runnable command** | *(Pre-execution after approval: extract/normalize `tooling/data/tu_wien_cycling_raw/datasets.zip` into `tooling/data/tu_wien_scenarios_20261117/bike_latest`, then run)* `GPS_REPLAY_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest GPS_REPLAY_ACTIVITY=cycling GPS_REPLAY_REFERENCE_ROLE=GNSSPhaseMeasuredRTK GPS_REPLAY_INCLUDE_CODE_RTK=true GPS_REPLAY_COMPARE_VARIANTS=false GPS_REPLAY_RESULT="$out/tu_wien_cycle.json" flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false tooling/benchmark/gps_saved_distance_replay_test.dart && deno run --allow-read="$out" tooling/benchmark/gps_saved_distance_worker.ts "$out/tu_wien_cycle.json"` |

---

## Cohort 3 — Oxford Walking WPD (`OXFORD_WPD_VALIDATION`, CC BY 4.0)

| Field | Exact Specification |
|---|---|
| **Exact files & acquisition groups** | 12 validation CSV traces (`user1_*`, `user2_*` across 6 placements: `armband`, `backpocket`, `bag`, `frontpocket`, `hand`, `neckpouch`) in `tooling/data/oxford_wpd_validation_20261118/validation/`. Grouped by participant (`user1`, `user2`) and placement. |
| **Dataset version & checksum** | GitHub `Oxford-step-counter/DataSet` pinned commit `922cc0d8511a7189f7a667d173c21e9472729603` (CC BY 4.0); exact per-file SHA-256 and sorted `tree_sha256` recorded in `dataset_provisioning_receipts_20261202.json`. |
| **Available sensor channels** | Smartphone triaxial accelerometer (Samsung S6). **Unavailable:** GNSS, barometer, iOS Core Motion `CMPedometer`. |
| **Capture timestamps** | Per-sample accelerometer millisecond timestamps with annotated step event timestamps. |
| **Reference measurement** | Annotated reference step counts per trace (evaluation-only). |
| **Actual production entry point** | `lib/core/services/sensor/forest_oak_step_detector.dart` → `ResearchWalkingStepSensorAdapter` (`lib/core/services/sensor/research_walking_step_sensor_adapter.dart`). |
| **Finalization & persistence path** | Host adapter step accumulation → `offline_replay_adapter.adapt_oxford_step_replay` → `app_validation_eval.py` v2 (full-workout matched interval). |
| **Worker path** | N/A for IMU-only partial-input replay (explicitly reported as `PARTIAL_OBSERVED` / no cloud worker). |
| **Primary metric** | Full-trace Walking step count AE, APE, MAE, RMSE, signed bias, MAPE (`steps_controlled_walking` vs `steps_descriptive`). |
| **Denominator & coverage** | `12` validation CSVs (`2` participants × `6` placements). |
| **Missing-input policy** | GNSS distance, speed, pace, IOD, and calories remain `UNAVAILABLE`; zero GNSS fabricated. |
| **Acceptance criteria** | Project-specific `< 5.0%` MAPE for controlled walking stratum; descriptive reporting per placement. |
| **Expected runtime restrictions** | Exposed cohort (`Z3/G06 BLOCKED`); Android Samsung S6 (only 2 users) ≠ iPhone; Forest Oak 10 s batch delivery boundary. |
| **Exact runnable command** | `AETRON_OXFORD_TRACES=tooling/data/oxford_wpd_validation_20261118/validation flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false test/oxford_reference_step_detector_test.dart` |

---

## Cohort 4 — Clemson PedEval (`PEDEVAL_CLEMSON`) — **EXCLUDED / BLOCKED**

- **Disposition:** **EXCLUDED from `APP-EMP-20261202-02`** per AV-07 instruction (*"PedEval, only if dataset rights and custody are resolved"*).
- **Reason:** Release terms/data rights require explicit author confirmation, and the original source ZIP is unavailable for independent checksum verification (`60,801` local vs `60,805` paper event count discrepancy).

---

## Cohort 5 — ShakeUnlock Stationary Negative Controls (`SHAKEUNLOCK_2014`) — **CONDITIONAL ON OWNER LOCAL PROVISIONING**

| Field | Exact Specification |
|---|---|
| **Exact files & acquisition groups** | `580` phone accelerometer trials (`290` standing + `290` seated across `29` participants) when locally provisioned by owner into `tooling/data/shakeunlock_2014/`. Grouped by participant (`29` groups) and posture. |
| **Dataset version & checksum** | Source `https://usmile.at/downloads` (2014 release). Not auto-downloaded because redistribution permission is unverified; owner local archive must match `wp09_shake_membership_20261201.json` digests before execution. |
| **Available sensor channels** | Smartphone triaxial accelerometer & gyroscope. **Unavailable:** GNSS, genuine walking transitions. |
| **Capture timestamps** | Per-trial IMU sample timeline. |
| **Reference measurement** | Structurally `0` locomotor steps (`reference_steps = 0`; APE strictly omitted). |
| **Actual production entry point** | `ForestOakStepDetector` + `ResearchWalkingStepSensorAdapter` (Walking) and `XuRunningStepDetector` (Running) via `tooling/benchmark/shake_step_detectors_test.dart`. |
| **Finalization & persistence path** | Host detector count output → `offline_replay_adapter.adapt_shakeunlock_stationary_replay` → `app_validation_eval.py` v2 (`stationary_interval`). |
| **Worker path** | N/A (IMU-only stationary negative control). |
| **Primary metric** | False step count (`steps`), false-step rate (`steps/min`), and fraction of positive nuisance trials (`n_positive / 290` per posture). |
| **Denominator & coverage** | `290` standing + `290` seated = `580` phone trials (`29` participants). |
| **Missing-input policy** | GNSS distance, speed, pace, Auto-Pause, IOD `UNAVAILABLE`; `APE` strictly omitted (`reference_zero`). |
| **Acceptance criteria** | Descriptive nuisance false-step reporting; preserve all positive nuisance counts (no silent suppression without genuine slow-walk retention tests). |
| **Expected runtime restrictions** | Exposed cohort (`Z3/G06 BLOCKED`); known high false-step rate on shipping Xu (`579/580`) and Oak (`97/290` standing) preserved. |
| **Exact runnable command** | `AETRON_SHAKE_DATA=tooling/data/shakeunlock_2014 flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false tooling/benchmark/shake_step_detectors_test.dart` |
