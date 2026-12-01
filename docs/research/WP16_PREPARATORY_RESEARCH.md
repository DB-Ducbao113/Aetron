# WP-16 Result Validation, Persistence & Reconciliation — Preparatory Research Report

**Date:** 2026-12-01  
**Author Role:** Agent C — WP-16 Persistence, Validation & Reconciliation Preparatory Research Lead  
**Repository & Branch:** `DB-Ducbao113/Aetron`, branch `ekf`  
**Branch HEAD (reconciled):** `6ad09ef2d0eba42214f240f11ff2a903d0e2c173` (supervisor verdict §5.15 accepting restricted P5 closure and authorizing P6 research/fixed baseline checks; code audited identically at `dc59883a5697b4ad0aa61350bed90cf98bcf5303`)  
**Integrated Runtime Code Pin (WP-14):** `965f9c10da79d72a75ccc040bd2b8f1cb9772a81` (`git diff 965f9c1..6ad09ef -- lib/ ios/ backend/` empty)  
**Prior Supervisor Verdict Pins:** `6901c429a8fdd2f4b8d49a563d09f78db70f03c0` (§5.13), `6ad09ef2d0eba42214f240f11ff2a903d0e2c173` (§5.15)  
**Authorization Scope:** Preparatory research, source verification, read-only end-to-end audit, reconciliation contract design, and WP-16 G04 protocol preparation ONLY under §5.15. Zero production code, schema, worker, test, or CI modifications are performed in this report. P6 production/contract changes remain gated pending supervisor review of the joint WP-15/WP-16 contract and WP-16 G04 protocol.

---

## 1. Scope, P5 Handoff & Runtime Pin

### 1.1 Baseline Governance & WP-16 Charter

WP-16 (*Result Validation & Persistence*) is defined across the pinned project authorities:

| Authority Document | Exact Scope & Acceptance Mandate for WP-16 |
|---|---|
| [MASTER_RESEARCH_PLAN.md](MASTER_RESEARCH_PLAN.md) (§8, B06 WP-16 L753–759; B07 L779; B09 P6 L855–859) | Trace end-to-end `Record → finalizer → Summary/History → sync → worker`; establish canonical metrics ownership and audit separation; verify retries/idempotency, offline/reconnect, partial outage, pause/end flush; verify mode-specific km/kcal persistence policy; verify Google Encoded Polyline precision parity; characterize `Verified` false accepts/rejects where labeled; separate local QA from hosted production deployment; **never conflate persistence consistency with measurement accuracy**. Deliverable: *Result Integrity & Validation Report*. |
| [P0_ACCEPTANCE_TOLERANCES_20261201.md](P0_ACCEPTANCE_TOLERANCES_20261201.md) (WP-16 row L34, Gate row L57) | **FIXED:** byte-identical Google Encoded Polyline at matching precision, decoded coordinate error bounded by half the selected quantization step per axis (subject to reference rounding); exact accepted client/worker distance and kcal at contractual precision. **N/A:** empirical original-paper reproduction for storage/`Verified` policy (Google encoding is specification parity; optional map matching requires a distinct gate). **BLOCKED:** independent labeled `Verified` error estimates (false accepts/rejects) and two required iPhone database fixture checks (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`). **PROVISIONAL:** Record→Summary→local durability and offline/retry/sync/worker latency budgets separating client vs transport costs. **Invariants:** exactly one committed record per idempotent transaction, no silent metric substitution or loss of acknowledged data, audit label kept strictly distinct from measurement accuracy. |
| [RESEARCH_EXECUTION_STATUS.md](RESEARCH_EXECUTION_STATUS.md) (§3 L65, §4 RISK-06/09 L78/L81, §§5.10–5.14 L333–442) | Reuse 24/24 primary + 4/4 Cycling-sensitivity saved-client km custody and 53 passing Deno tests. Retain global G08 **FAIL** (1 confirmed Xu stationary defect + 3 unavailable iPhone DB/archive fixture checks). Preserve Z3 **BLOCKED** (zero eligible protected groups). |

### 1.2 Mandatory WP-14 → WP-16 Handoff Requirements

From [WP14_TARGETED_CLOSURE_20261201.md](WP14_TARGETED_CLOSURE_20261201.md) (L16–28, L81) and [RESEARCH_EXECUTION_STATUS.md](RESEARCH_EXECUTION_STATUS.md) (§5.11 L357, L367; §5.13 L401–409; §5.14 L437–441), WP-16 inherits five explicit handoff obligations:

1. **Three unresolved pure step-only worker rejections (`20/23` exact distance, `23/23` time/count):** `W14-counter-order-walking` (`5.278465 m → 0 m`), `W14-counter-order-running` (`8.494139 m → 0 m`), and `W14-wall-reversal-walking` (`4.524398 m → 0 m`) are rejected with `mixed_or_step_claim_not_corroborated_archive_preserved`, while claim-stripped replay returns the nonzero client fallback distance despite `server_raw_distance_km = 0`. WP-16 must verify client claim identity/custody, worker selection/rejection reason, available coverage, and source ownership **before** proposing any reconciliation change, and preserve all three rejections as permanent regression cases.
2. **Distinction between reported-but-unverified data and canonical validation status during retry/sync:** Keep client archived claim (`client_research_result_json`), canonical server columns (`workout_sessions.distance_km`, `calories_kcal`, etc.), and independent raw audit (`server_raw_distance_km`, `workout_segment_audits`) strictly separate across offline retries, sync acknowledgements, and UI reads.
3. **EC-14A `_future_at_receipt` raw provenance (`88a6de8`):** Active future GPS fixes are archived to `raw_gps_points` with `_future_at_receipt` appended to `device_source` (retaining any `recovery` marker). The worker currently parses timestamps and `recovery` markers without excluding `_future_at_receipt` rows. WP-16 must document this boundary explicitly and avoid claiming worker exclusion unless an approved contract carries receipt-eligibility rules.
4. **Coordination with WP-15 partial moving-time / unknown-coverage schema:** Current persistence stores only scalar `duration_sec` and `moving_time_sec`. Zero supported moving seconds (e.g., aggregate-only Oak updates) or clock-rejected support intervals cannot be silently conflated with confirmed stationarity or zero physiological energy, nor silently replaced by `duration_sec` in UI presentation.
5. **Known-defective Running fallback & Cycling invariant:** Running step-distance authority remains restricted as a known-defective baseline (shipping Xu stationary defect unresolved; Streaming Xu candidate DEFERRED). Cycling retains an absolute zero pedestrian step/distance invariant across client, local DB, sync, and worker.

---

## 2. End-to-End Trace: Record → Finalizer → Local DB → Summary → History → Cloud Sync → Supabase Worker

All line numbers and symbols below were verified directly against the repository at `dc59883` (runtime code pin `965f9c1`).

### 2.1 Stage-by-Stage Architectural & Authority Audit

#### Stage 1 — Record (Live Ingestion, Accounting & Checkpointing)
- **Files:**
  - [record_providers.dart](../../lib/features/workout/presentation/screens/record/record_providers.dart) (`stopWorkout` L806–982, `_syncSessionRemoteInBackground` L984–1048, `_onStepUpdate` L1638–1769, `_updateIndoorDistanceFromSteps` L1808–1855, `_startTicker` L2152–2234, `_persistCheckpoint` L2350–2433)
  - [workout_recording_coordinator.dart](../../lib/features/workout/presentation/screens/record/workout_recording_coordinator.dart) (`_persistRaw` L82–97, `drainLocalWrites` L102–118, `createRemoteWorkoutShell` L145–172, `bufferRawGpsPoint` L174–217, `bufferRawStepInterval` L219–254, `flushPendingRawTracking` L295–434, `flushForFinalization` L439–452, `enqueueProcessingForSession` L499–535, `enqueueRouteCorrectionForSession` L537–573)
  - [workout_motion_accounting.dart](../../lib/features/workout/presentation/screens/record/workout_motion_accounting.dart) (L4–80)
  - [workout_session_lifecycle.dart](../../lib/features/workout/presentation/screens/record/workout_session_lifecycle.dart) (`RecordingPersistence<T>` L6–54)
- **Data & Precision:**
  - Live state accumulates double-precision `distanceMeters`, `gpsDistanceMeters`, `stepDistanceMeters`, integer `durationSeconds` (stopwatch whole seconds), integer `movingTimeSeconds` (`_movingMicroseconds ~/ 1_000_000` at `workout_motion_accounting.dart` L12–13, clamped to `elapsedSec`), integer `stepCount`, integer `caloriesBurned`, `List<WorkoutLapSplit>`, and `List<List<LatLng>>` (`smoothedRouteSegments` / `routeSegments`).
  - Raw GPS samples are persisted asynchronously to Isar (`LocalGPSPoint`) and buffered in memory (`_pendingRawGpsPoints`, flush threshold 24 rows or 5 s timer at `workout_recording_coordinator.dart` L57–59). Negative `speed`/`accuracy`/`heading` are normalized to `null` (L187–189), while `altitude` is passed verbatim (including Geolocator zero-fill for invalid iOS altitude).
  - Raw step intervals (`LocalStepInterval`, flush threshold 6 rows or 5 s timer) synthesize `[intervalStart, intervalEnd]` from `_lastRawStepIntervalEnd ?? startedAt` and `observationTime ?? DateTime.now()` (L227–232) — **custody/publication boundaries only, not physical gait intervals**.
  - Checkpoints execute every 5 s (L2345) and on pause via serialized `RecordingPersistence.checkpoint` (L16–35), tagging `routeMatchMetricsJson` with `'recording_checkpoint': true` (L2415) and setting `enableTrajectoryReconstruction: false` (L2402).
  - On `stopWorkout()` (L806–982): (1) flushes pending Forest Oak walking steps (L822–827), (2) seals `_persistence.seal()` (L828) and freezes `_frozenStopState` + `_stopRequestedAt` (L843–844), (3) verifies recording owner matches `currentUserIdProvider` (L861–865), (4) freezes idempotent `WorkoutSessionFinalization` (L879–906), (5) drains all pending Isar raw writes via `drainLocalWrites()` (L911) — any unrecovered write failure throws `StateError` and transitions to `RecordingState.error` (`recording_save_failed`) without navigating to Summary (L969–978), (6) persists finalized `LocalWorkout(isSynced: false)` via `_persistence.saveFinal` (L912–914), (7) unregisters active recording ID (L915), (8) optimistically inserts into `workoutListProvider` (L918–920), (9) transitions to `RecordingState.finished` (L928–942), and (10) launches unawaited `_syncSessionRemoteInBackground` (L958–966).

#### Stage 2 — Finalizer (Metric Policy Selection, Audit Packaging & Display Reconstruction)
- **Files:**
  - [workout_session_finalizer.dart](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) (`finalize` L39–366, `_encodeRouteSegments` L374–384, `_encodeReconstructedSegments` L386–408)
  - [polyline_compression_service.dart](../../lib/features/workout/domain/services/polyline_compression_service.dart) (L45–222 — **not called during Finalizer**, called only during confirmed remote cache hydration in `LocalWorkout.cacheConfirmedFilteredRoute`)
  - [workout_processing_contract.dart](../../lib/features/workout/domain/constants/workout_processing_contract.dart) (L1–44)
- **Distance & Calorie Authority Policies (`workout_session_finalizer.dart` L149–220):**
  1. `rawGpsPositions.isNotEmpty && activity ∈ {walking, running, cycling}` (L151–158): `distanceKm = state.distanceMeters / 1000.0`, `policy = 'recorded_gps_distance'`, `resolvedCalories = distanceKm > 0 ? state.caloriesBurned : 0` (L205–206).
  2. `state.stepDistanceMeters > 0` (no raw GPS, L159–170): `distanceKm = (gpsMeters + state.stepDistanceMeters) / 1000.0`, `policy = gpsMeters > 0 ? 'segmented_gps_plus_step_distance' : 'live_step_distance_only'`. Note: when `rawGpsPositions.isNotEmpty`, Branch 1 always captures mixed GPS+step sessions first; Branch 2 triggers when `rawGpsPositions.isEmpty && state.stepDistanceMeters > 0` (pure step-only workouts).
  3. `state.adaptiveStepCount > 0 && state.trackingMode == 'indoor'` (L171–179): `live_accumulated_adaptive_{run|walk}_steps`.
  4. Outdoor batch preprocessing/AEKF fallback (L180–193) and legacy raw-valid fallback (L194–197).
  - For non-`recorded_gps_distance` branches, calories are recalculated via `WorkoutMetricsCalculator.computeCaloriesKcal` using `movingDurationSec: movingTimeSec` (L207–220).
  - `finalSteps = activity == 'cycling' ? 0 : max(0, state.stepCount)` (L223–225).
  - `scientific_result_version: 1` is stamped only when `state.status` is `stopping` or `finished` (L235–237), preventing checkpoints from producing a v1 client claim.
  - `raw_gps_fix_count` deduplicates `rawGpsPositions` by `(timestamp.microsecondsSinceEpoch, latitude, longitude)` (L265–274) to match the Postgres upsert conflict key (`workout_id, timestamp, latitude, longitude`), while `raw_gps_observation_count` records the full raw list length (L264).
  - P03 trajectory reconstruction (`matchedRouteJson`, `reconstructed_pchip`/`reconstructed_linear`) is enabled only when `rawGpsPositions.length >= 2`, outdoor, zero step distance/adaptive steps, single segment, and non-synthetic (L65–72, L102–127) — strictly display-only; it never enters `distanceKm`.

#### Stage 3 — Local Database (Exact Isar vs SQLite Ownership Split)
- **Files:**
  - **Isar:** [local_db.dart](../../lib/features/workout/data/local/local_db.dart) (L16–1036), [local_workout.dart](../../lib/features/workout/data/local/schema/local_workout.dart) (L10–229), [local_gps_point.dart](../../lib/features/workout/data/local/schema/local_gps_point.dart) (L5–26), [local_step_interval.dart](../../lib/features/workout/data/local/schema/local_step_interval.dart) (L6–29)
  - **SQLite (`sqflite`):** [database_helper.dart](../../lib/core/storage/database_helper.dart) (L4–135), [pending_workout_sync_store.dart](../../lib/features/workout/data/local/pending_workout_sync_store.dart) (L4–198)
- **Exact Ownership Split (Zero Dual-Write of Workouts):**
  - **Isar (`default.isar`, `relaxedDurability: false` at `local_db.dart` L99/132/286/351):** Sole local owner of all workout records and raw tracking telemetry via 3 collections:
    1. `LocalWorkout` (`@Index(unique: true, replace: true) sessionId`, `isSynced` flag, full double precision `distanceKm`/`avgSpeedKmh`/`caloriesKcal`, UTC timestamps, JSON strings for `lapSplitsJson`, `gpsAnalysisJson`, `filteredRouteJson`, `matchedRouteJson`, `routeMatchMetricsJson`).
    2. `LocalGPSPoint` (`@Index() sessionId`, `timestamp`, `latitude`, `longitude`, nullable `altitude`/`speed`/`accuracy`/`heading`/`deviceSource`, `confidence`, `isSynced`).
    3. `LocalStepInterval` (`@Index() sessionId`, `intervalStart`, `intervalEnd`, `stepsCount`, `deviceSource`, `isSynced`).
  - **SQLite (`fitness_app.db`, schema v6 at `database_helper.dart` L22):** Owns ONLY:
    1. `user_profile` (L30–43) — anthropometric profile cache (`weight_kg`, `height_cm`, `gender`, etc.).
    2. `pending_workout_sync_operations` (L117–133) — durable tombstone retry queue exclusively for `delete_session` and `delete_all` with bounded exponential backoff (`30 s` → `3600 s`, `pending_workout_sync_store.dart` L90–94).
    - Legacy SQLite `workouts` and `gps_tracks` tables were explicitly dropped in migration v4 (`database_helper.dart` L72–75).
- **Potential Cross-Store Divergence Risks:**
  1. **No cross-store ACID transaction** between Isar (`LocalWorkout` / raw tables) and SQLite (`pending_workout_sync_operations`): a crash after enqueuing a SQLite tombstone (`deleteSession` L256) and before local Isar deletion (`_flushPendingDeletions` L401) is safely masked by `_withoutPendingDeletions` (L416–432) and retried on next sync, **but** if `LocalDB.deleteWorkout` succeeds and remote delete fails, the local record is gone while the tombstone stays queued until remote delete succeeds (correct tombstone behavior). Conversely, pending **uploads** live purely in Isar (`isSynced == false`) without SQLite retry backoff metadata (`attempt_count`, `next_attempt_at`), so upload retries have no durable failure history or exponential backoff.
  2. **Isar recovery fallback to cloud-only mode:** If `default.isar` fails to open with a recoverable error (`collection id`, `schema`, `corrupt`, `illegalarg`, `local_db.dart` L216–222), `_recoverDamagedCache` renames the file to `default.isar.recovery-<ts>.bak`, recreates `default.isar`, and attempts scratch-copy salvage via `restoreReadableBackup` (L337–379) into an empty destination. Unreadable backups preserve raw bytes on disk; a second failure sets `_terminalOpenFailure = true` (L258, L304), silently degrading reads to empty lists and throwing on writes until restart.
  3. **Snapshot guard in `LocalDB.saveSession` (`local_db.dart` L396–421):** Rejects cross-account UUID collision (L402–404), older `endedAt` or checkpoint overwriting finalized row (L405–409), and `isSynced = true` acknowledgement whose payload diverges from the local unsynced snapshot (`!existing.sameSnapshot(workout)`, L410–414).

#### Stage 4 — Summary Screen (Post-Stop Immediate Presentation)
- **Files:**
  - [record_screen.dart](../../lib/features/workout/presentation/screens/record/record_screen.dart) (L590–623)
  - [workout_summary_screen.dart](../../lib/features/workout/presentation/screens/summary/workout_summary_screen.dart) (L45–257)
  - [kinetic_summary_hero_distance.dart](../../lib/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart) (L9–170)
- **Data & Precision:**
  - `RecordScreen` pushes `WorkoutSummaryScreen` immediately on `RecordingState.finished`, passing **in-memory `finalState` fields** derived directly from `finalization.session` (`record_providers.dart` L929–942: `distanceMeters = finalization.session.distanceKm * 1000`, `stepCount`, `caloriesBurned`, `avgSpeedKmh`, `gpsAnalysis`, `lapSplits`, `routeSegments`).
  - Summary converts `distanceKm = distanceMeters / 1000` (L129) and formats to 2 decimal places (`toStringAsFixed(2)` at `kinetic_summary_hero_distance.dart` L149).
  - **Audit Finding 1 (Silent `validityFlag` drop in Summary Hero):** `WorkoutSummaryScreen` passes `validityFlag: gpsAnalysis.validityFlag` to `KineticSummaryHeroDistance` (L194), which declares `final WorkoutValidityFlag validityFlag` (L13, default `verified` L21), **but never reads or renders `widget.validityFlag` in `build()`** (L99–169).
  - **Authority:** At Summary navigation time, metrics reflect the **unverified client finalization**; cloud upload and worker reconciliation have not completed yet.

#### Stage 5 — History & Details Screens (Local/Remote Merge & Display Divergences)
- **Files:**
  - [workout_providers.dart](../../lib/features/workout/presentation/providers/workout_providers.dart) (`WorkoutList` L25–419, `workout` L440–458, `WorkoutRoutePresentation` L460–513, `workoutRoutePresentationProvider` L515–580, `todayStatsProvider` L693–713, `recoverableInterruptedSessionProvider` L717–742)
  - [calendar_screen.dart](../../lib/features/history/presentation/screens/calendar_screen.dart) (L44–200)
  - [kinetic_workout_history_card.dart](../../lib/features/history/presentation/widgets/kinetic_workout_history_card.dart) (L14–230)
  - [workout_details_screen.dart](../../lib/features/workout/presentation/screens/details/workout_details_screen.dart) (L18–229)
  - [kinetic_details_telemetry_list_card.dart](../../lib/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart) (L13–330)
  - [scientific_result_metadata.dart](../../lib/features/workout/domain/services/scientific_result_metadata.dart) (L9–120)
- **Local/Remote Merge Rules:**
  - `WorkoutList.build()` renders Isar local sessions at 0 ms (`getSessionsLocal`), overlays persisted unsynced finalized rows (`_includePersistedPending`, L101–121) and in-memory optimistic inserts (`_pendingLocalSessionsByUser`, L255–298), then triggers non-blocking `_backgroundSyncAndFetch` (`syncPendingData` → `fetchSessionsRemote` → `replaceLocalCache` → merge).
  - `replaceLocalCache` calls `LocalDB.syncRemoteSessions(filtered, forUserId: userId)` with default `authoritativeSnapshot: false` (`workout_repository_impl.dart` L156; `local_db.dart` L594).
  - Inside `LocalDB.syncRemoteSessions` (`local_db.dart` L608–766):
    - Skips zero-metric cloud shells (`durationSec <= 0 && distanceKm <= 0 && steps <= 0`, L611–615).
    - **Protects unsynced local rows:** `if (existing.userId != remote.userId || !existing.isSynced) continue;` (L636).
    - **Server authority on synced rows:** Once `existing.isSynced == true`, remote scalar fields (`distanceKm`, `durationSec`, `movingTimeSec`, `steps`, `avgSpeedKmh`, `caloriesKcal`, `lapSplitsJson`) overwrite local values (L638–652).
    - **Route & analysis preservation before final verdict:** Until `hasFinalServerVerdict` is true (`scientific_server_processing_status == 'client_finalized'` AND (`client_scientific_reconciliation` map OR movement rejection), `scientific_result_metadata.dart` L61–66), empty remote routes/analysis do not clobber local ones (L653–695). Once `hasFinalServerVerdict` is true, `existing.cacheConfirmedFilteredRoute(remote.filteredRouteJson)` compresses display geometry with Precision-6 Polyline if smaller than JSON (L629–631, L687–689).
    - **Important non-deletion caveat:** Because `replaceLocalCache` never passes `authoritativeSnapshot: true`, rows deleted remotely on another device are **not evicted** from Isar during normal refresh (consistent with [LOCAL_STORAGE_RELIABILITY_20261119.md](LOCAL_STORAGE_RELIABILITY_20261119.md) L23).
- **Audit Findings in Presentation (Read-Only Observations for WP-15/16):**
  - **Audit Finding 2 (Moving-time & calorie fabrication on Details screen):** In [kinetic_details_telemetry_list_card.dart](../../lib/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart) L53–58, if `workout.movingTimeSec == 0` (e.g., an Oak step-only workout with unknown motion timing like `W14-counter-order-walking`), `effectiveMovingSec` silently falls back to `totalDurationSec` (or `totalDurationSec - restDurationSec`). Furthermore, L119–121 computes `effectiveCalories = (displayDistanceKm * 62).round()` whenever `!usesRecordedGpsDistance && workout.caloriesKcal <= 0` — fabricating calories for step-only/legacy workouts that legitimately persisted `0 kcal`.
  - **Audit Finding 3 (`distanceKm` vs `displayDistanceKm` split across views):** `HomeScreen` (L96), `todayStatsProvider` (L706), `GoalProviders` (L168), `AchievementsScreen` (L49), `DailyWorkoutList` (L48), `PersonalRecords` (L172), and `RecoveryGuidanceCard` (L29) sum `w.displayDistanceKm` (`scientific_result_metadata.dart` L112–119, which substitutes `gpsAnalysis.validDistanceKm` if `> 0 && !usesRecordedGpsDistance`), whereas `CalendarScreen._computeSummary` (L94), `KineticWorkoutHistoryCard` (L58), and `KineticDetailsTelemetryListCard` (L42) read `workout.distanceKm` directly. For `recorded_gps_distance` sessions they agree; for `live_step_distance_only` or legacy sessions where `validDistanceKm > 0` differs from `distanceKm`, totals can diverge across tabs.

#### Stage 6 — Cloud Sync (Upload Ordering, Retries, Idempotency & Reconnect Triggers)
- **Files:**
  - [workout_repository_impl.dart](../../lib/features/workout/data/repositories/workout_repository_impl.dart) (L48–657)
  - [workout_remote_datasource.dart](../../lib/features/workout/data/datasources/remote/workout_remote_datasource.dart) (L24–325)
  - [raw_tracking_remote_datasource.dart](../../lib/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart) (L15–139)
  - [workout_processing_remote_datasource.dart](../../lib/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart) (L14–200)
  - [connectivity_providers.dart](../../lib/core/providers/connectivity_providers.dart) (L1–41)
- **Exact Upload Ordering & Idempotency:**
  1. **Live recording start:** `createRemoteWorkoutShell` upserts `workout_sessions` with client-generated UUID v4 `id`, `processing_status = 'client_recording'`, `metrics_version = 1` (`workout_remote_datasource.dart` L24–45). Periodic 5 s / threshold flushes upsert chunks of 250 into `raw_gps_points` (`onConflict: 'workout_id,timestamp,latitude,longitude'`, `ignoreDuplicates: true`, `raw_tracking_remote_datasource.dart` L84–91) and `raw_step_intervals` (`onConflict: 'workout_id,interval_start,interval_end'`, `ignoreDuplicates: true`, L93–102). Live route snapshots update `filtered_route_json` at most every 30 s, guarded by `.eq('processing_status', 'client_recording')` (`workout_remote_datasource.dart` L131–150).
  2. **Post-stop background sync (`record_providers.dart` L984–1048):**
     - `saveSessionRemote` upserts finalized header + `filtered_route_json` + `client_research_result_json` (v1) + `processing_status = 'client_finished_pending_processing'`, `metrics_version = 1` (10 s timeout). Note: `saveSession` explicitly strips `gps_analysis`, `matched_route_json`, `route_match_status`, `route_match_confidence`, `route_distance_source`, `matched_distance_km`, `route_match_metrics_json` before upsert (`workout_remote_datasource.dart` L51–59).
     - `flushForFinalization` force-drains in-memory buffers + Isar unsynced GPS/step backlog (2 passes, 15 s timeout). Only if **zero** unsynced raw GPS/step rows remain in memory and Isar does it proceed (L1023–1028).
     - `enqueueProcessingForSession` inserts `deterministic_finalize` into `workout_processing_jobs` (pre-checking existing `queued|running|completed` and catching Postgres `23505` unique violation, `workout_processing_remote_datasource.dart` L53–110).
     - `enqueueRouteCorrectionForSession` inserts `route_correction_finalize` if filtered route has ≥10 points.
     - Marks local `LocalWorkout.isSynced = true` (L1037). Any failure leaves `isSynced = false` and immediately triggers `_retryRemoteSync` → `repo.syncPendingData()`.
  3. **Offline / Reconnect / Foreground Sync (`workout_repository_impl.dart` L279–379):**
     - Triggered by: `WorkoutList.build()`, `appConnectionProvider` `false → true` transition (`workout_providers.dart` L43–47, L86–97), pull-to-refresh / tab switch (`calendar_screen.dart` L125–129; `main_shell.dart` L153), and post-stop retry (`record_providers.dart` L1047).
     - Single-flight guarded by `_isSyncingPendingData` (L27, L282).
     - Execution order: (a) `_flushPendingDeletions` (SQLite due tombstones; if `delete_all` remains pending, abort upload), (b) `LocalDB.claimGuestWorkouts(currentUserId)` (assigns finished `'local_user'` workouts to authenticated user, L298), (c) `_uploadPendingWorkouts` (skips checkpoints, active recordings, pending-delete IDs, and zero-metric shells; performs `saveSessionRemote` → `_syncRawTrackingForSession` in 250-row chunks → `_enqueueDeterministicProcessing` → `_enqueueRouteCorrectionIfNeeded` → snapshot-matched `isSynced = true`), (d) `_syncAllUnsyncedRawTracking` for already-synced workouts that still have unsynced raw rows (L498–523).

#### Stage 7 — Supabase Worker & Authoritative PostgreSQL Schema
- **Files:**
  - [deterministic-finalize-worker/index.ts](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) (L1–1826)
  - [route-correction-worker/index.ts](../../backend/supabase/functions/route-correction-worker/index.ts) (L1–180)
  - Authoritative Migrations:
    - [202604170001_workout_route_matching_phase3.sql](../../backend/supabase/migrations/202604170001_workout_route_matching_phase3.sql)
    - [202604260001_workout_segment_audits.sql](../../backend/supabase/migrations/202604260001_workout_segment_audits.sql)
    - [202607040001_schedule_workout_processing_workers.sql](../../backend/supabase/migrations/202607040001_schedule_workout_processing_workers.sql)
    - [202607040002_raw_tracking_idempotency.sql](../../backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql)
    - [202607040003_stabilize_workout_processing_jobs.sql](../../backend/supabase/migrations/202607040003_stabilize_workout_processing_jobs.sql)
    - [202611180001_scientific_client_result.sql](../../backend/supabase/migrations/202611180001_scientific_client_result.sql)
    - [202611200001_bound_workout_dispatch_and_cron_history.sql](../../backend/supabase/migrations/202611200001_bound_workout_dispatch_and_cron_history.sql)
    - [202611200003_server_authority.sql](../../backend/supabase/migrations/202611200003_server_authority.sql)
    - [202611200004_interrupted_workout_observability.sql](../../backend/supabase/migrations/202611200004_interrupted_workout_observability.sql)
    - [202611200005_route_pending_lifecycle.sql](../../backend/supabase/migrations/202611200005_route_pending_lifecycle.sql)
  - Worker tests: [index_test.ts](../../backend/supabase/functions/deterministic-finalize-worker/index_test.ts) (L1–816), [equal_stamp_anchor_test.ts](../../backend/supabase/functions/deterministic-finalize-worker/equal_stamp_anchor_test.ts) (L1–159).
- **Important Repository Architecture Findings:**
  - **Unused legacy edge functions:** `workouts-start`, `workouts-end`, and `gps-track` edge functions have zero callers in `lib/`. The Flutter client communicates directly with PostgREST tables under RLS + BEFORE triggers, and Postgres `pg_cron` (`* * * * *`) invokes `dispatch_workout_processing_jobs(5)` → `pg_net.http_post` with HMAC-SHA256 (`X-Aetron-Worker-Timestamp`, `X-Aetron-Worker-Signature`, single-use `dispatch_nonce`) to invoke `deterministic-finalize-worker` and `route-correction-worker`.
  - **DDL drift in `backend/database/*.sql`:** The reference SQL files ([workouts.sql](../../backend/database/workouts.sql), [raw_tracking.sql](../../backend/database/raw_tracking.sql), [processing.sql](../../backend/database/processing.sql)) are stale snapshots lacking `client_research_result_json`, route-match columns, unique idempotency indexes, `dispatch_*` columns, `workout_processing_logs.source`, and server-authority triggers/RLS revocations added in `backend/supabase/migrations/20260704*–20261120*`. All WP-16 schema audits must cite `backend/supabase/migrations/*.sql` as authoritative.
  - **Server-authority DB triggers (`202611200003_server_authority.sql`):**
    - `guard_scientific_workout_retry` (L4–70): prevents authenticated clients from mutating `id`/`user_id`, overwriting an existing `client_research_result_json` or finalized `metrics_version >= 2` row (except archiving a late first valid v1 artifact without altering the published verdict), reopening a finished workout (`ended_at != null → null`), or forging server columns (`processing_status`, `metrics_version`, `data_quality_score`, `matched_route_json`, `route_match_metrics_json` stripped to allowlisted live-snapshot keys only).
    - `guard_client_workout_job` (L74–96) & `guard_completed_workout_job_retry` (`202611180001` L48–64): forces client-enqueued jobs to `queued`/zero-attempt state, revokes client `UPDATE`/`DELETE` on `workout_processing_jobs`, and raises `23505` if a completed job already exists.
    - `guard_client_workout_log` (L107–131): stamps `source = 'client'`, allowlists client `event_type`, and revokes `UPDATE`/`DELETE`.
    - Revokes authenticated `DELETE` on `raw_gps_points` and `raw_step_intervals`, and `INSERT`/`UPDATE`/`DELETE` on `workout_segment_audits` (L139–142).
    - `normalize_finalized_route_pending` (`202611200005` L5–62): normalizes `route_match_status = 'pending'` to `'not_requested'` on finalized rows without an active correction job (`route-correction-worker` itself skips scientific rows at L124–135 and has no verified map-matching adapter at L139–150).
  - **Worker execution lifecycle (`deterministic-finalize-worker/index.ts` L134–248):**
    1. Verifies HMAC dispatcher signature (`authorizedWorkoutDispatcher`, L142–149).
    2. Fetches matching queued job (`id`, `workout_id`, `dispatch_nonce`, `attempt_count < 3`, L163–170).
    3. Verifies workout exists and `ended_at != null` (L172–179).
    4. Atomically claims job via optimistic concurrency (`status='queued'`, `attempt_count`, `dispatch_nonce`, incrementing `attempt_count` and clearing `dispatch_nonce`, L180–182, L349–370).
    5. Loads all `raw_gps_points` (ordered `timestamp ASC, id ASC` via 500-row pagination `collectRawPages`, L288–317), all `raw_step_intervals` (`interval_start ASC, id ASC`, L319–334), and `user_profiles` (`weight_kg, gender`, L336–347).
    6. Checks `incompleteRawEvidence` (L189–209, L1056–1079): if `audit.raw_gps_fix_count > rawGpsPoints.length` (`awaiting_raw_gps_upload`) or non-Cycling `claim.steps > sum(rawStepIntervals)` (`awaiting_raw_step_upload`), defers job back to `queued` (or `failed` if `attempt_count >= 3`).
    7. Computes `CanonicalMetrics` (`computeCanonicalMetrics`, L530–758 → `reconcileClientResearch`, L766–1036).
    8. Publishes in strict order: `persistSegmentAudits` (delete+insert per `workout_id`, L462–493) → `insertLog` (`deterministic_finalize_completed`, L220–228) → `persistMetrics` (`processing_status='client_finalized'`, `metrics_version=2`, L403–438) → `completeJob` (L231).

### 2.2 End-to-End Data Flow, Precision & Authority Table

| Stage | Primary Files & Line Ranges | Entity / DTO / Table | Distance / Time / Kcal Representation & Precision | Authority & Mutability |
|---|---|---|---|---|
| **1. Record** | `record_providers.dart` L806–982, L1638–1855, L2152–2433; `workout_recording_coordinator.dart` L82–254; `workout_motion_accounting.dart` L4–80 | `WorkoutSessionState`, `LocalGPSPoint`, `LocalStepInterval` | `distanceMeters` (`double`, full IEEE-754), `durationSeconds` (`int` stopwatch s), `movingTimeSeconds` (`int`, `µs ~/ 1e6`), `caloriesBurned` (`int`), `stepCount` (`int`) | Live client accumulator; raw GPS/step buffered to Isar (`_persistRaw`) + memory. Checkpoints tagged `recording_checkpoint: true`. |
| **2. Finalizer** | `workout_session_finalizer.dart` L39–408 | `WorkoutSessionFinalization` → `WorkoutSession` | `distanceKm = m / 1000.0` (`double`), `avgSpeedKmh` (`double`, unrounded), `caloriesKcal` (`double` from `int`), `filteredRouteJson` (full `double` lat/lng JSON), `matchedRouteJson` (P03 display-only JSON), `routeMatchMetricsJson` (`scientific_result_version: 1`) | Frozen once per stop via `RecordingPersistence.freezeFinalization` (idempotent across retry). |
| **3. Local DB** | `local_db.dart` L384–1035; `local_workout.dart` L10–229; `database_helper.dart` L16–135; `pending_workout_sync_store.dart` L4–198 | Isar: `LocalWorkout`, `LocalGPSPoint`, `LocalStepInterval`; SQLite v6: `user_profile`, `pending_workout_sync_operations` | Isar preserves full `double` fields and UTC timestamps (`relaxedDurability: false`); `filteredRouteJson` compressed with `polyline6:` **only after** `hasFinalServerVerdict` | Isar is authoritative for unsynced workouts (`isSynced == false`). SQLite owns profile + delete tombstones only. |
| **4. Summary** | `record_screen.dart` L590–623; `workout_summary_screen.dart` L45–257; `kinetic_summary_hero_distance.dart` L9–170 | Constructor args from `finalState` | Displays `(distanceMeters / 1000).toStringAsFixed(2)` km; `calories` (`int`); `gpsAnalysis.validityFlag` passed but **not rendered** | Unverified client finalization snapshot; rendered before cloud sync finishes. |
| **5. History / Details** | `workout_providers.dart` L25–580, L693–742; `calendar_screen.dart` L87–186; `kinetic_workout_history_card.dart` L50–82; `kinetic_details_telemetry_list_card.dart` L38–128; `scientific_result_metadata.dart` L9–120 | `List<WorkoutSession>`, `WorkoutRoutePresentation` | History/Details display `workout.distanceKm` (`toStringAsFixed(2)`); Home/Goals/Today/PRs sum `displayDistanceKm`. Details substitutes `totalDurationSec` when `movingTimeSec == 0` and `dist*62` when `!recorded_gps && kcal <= 0` | Local-first render (0 ms); unsynced local rows override remote; synced rows updated by cloud merge (`authoritativeSnapshot: false`). |
| **6. Cloud Sync** | `workout_repository_impl.dart` L48–657; `workout_remote_datasource.dart` L24–325; `raw_tracking_remote_datasource.dart` L15–139; `workout_processing_remote_datasource.dart` L14–200 | `WorkoutSessionModel`, `RawGpsPointPayload`, `RawStepIntervalPayload`, `workout_processing_jobs` | Full `double` `distance_km`, `avg_speed_kmh`, `calories_kcal`; `client_research_result_json` JSONB v1 archive; raw chunks upserted with `ignoreDuplicates: true` | Client submits observations + v1 claim (`metrics_version=1`, `processing_status='client_finished_pending_processing'`). Server triggers strip forged audit fields. |
| **7. Supabase Worker** | `deterministic-finalize-worker/index.ts` L134–1826; `migrations/202607040002`–`202611200005` | `workout_sessions`, `raw_gps_points`, `raw_step_intervals`, `workout_processing_jobs`, `workout_segment_audits`, `workout_processing_logs` | Canonical `distance_km`: full `double` if client claim selected, else `round3(validDistanceM / 1000)`; `avg_speed_kmh`: `round2`; `calories_kcal`: integer `Math.round`; `segment_audits.distance_m`: `round2`; `data_quality_score`: `numeric(5,2)` | Sole authority to publish `processing_status = 'client_finalized'` and `metrics_version = 2`. Preserves immutable `client_research_result_json` archive separately from canonical metrics and raw audit. |

---

## 3. Deep Investigation of the Three Unresolved WP-14 Step-Only Distance Discrepancies

In the WP-14 strict 23-case Record→Worker replay ([wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json), `canonical_worker.strict_23`), the worker matched `duration_sec`, `moving_time_sec`, and `steps` in **23/23** cases and `distance_km` in **20/23** cases. All three distance discrepancies occur exclusively in pure step-only (`live_step_distance_only`) workouts.

### 3.1 Exact Quantitative Inventory of All Five `live_step_distance_only` Cases

Comparing the 3 rejected cases against the 2 accepted pure step-only cases isolates the exact deciding inequalities in `deterministic-finalize-worker/index.ts`:

| Case ID (`strict_23`) | Activity | `duration_sec` | `steps` | `moving_time_sec` | Client Saved `distance_km` (m) | Implied Speed `dist_m / moving_s` | Worker Ceiling `maxExpectedSpeedMs` (L1756–1769) | Canonical Worker `distance_km` (m) | Canonical Reconciliation Reason | Claim-Stripped Replay `distance_km` (m) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---:|
| **`W14-counter-order-walking`** | Walking | 4 s | 7 | **0 s** | 0.005278464727916351 (**5.278465 m**) | `∞` (`raw.movingTimeSec <= 0`) | 3.0 m/s | **0** (**0 m**) | `mixed_or_step_claim_not_corroborated_archive_preserved` | **5.278465 m** |
| **`W14-counter-order-running`** | Running | 4 s | 7 | **1 s** | 0.008494138932305230 (**8.494139 m**) | **8.494139 m/s** (30.58 km/h) | **7.2 m/s** (25.92 km/h) | **0** (**0 m**) | `mixed_or_step_claim_not_corroborated_archive_preserved` | **8.494139 m** |
| **`W14-wall-reversal-walking`** | Walking | 5 s | 6 | **1 s** | 0.004524398338214016 (**4.524398 m**) | **4.524398 m/s** (16.29 km/h) | **3.0 m/s** (10.80 km/h) | **0** (**0 m**) | `mixed_or_step_claim_not_corroborated_archive_preserved` | **4.524398 m** |
| `W14-pause-terminal-walking` *(control: accepted)* | Walking | 8 s | 11 | 4 s | 0.008294730286725695 (8.294730 m) | 2.073683 m/s (7.47 km/h) | 3.0 m/s | 8.294730 m | `client_reported_segmented_distance_unverified` (`selected: true`) | 8.294730 m |
| `W14-oak-terminal-walking` *(control: accepted)* | Walking | 6 s | 8 | 3 s | 0.006032531117618688 (6.032531 m) | 2.010844 m/s (7.24 km/h) | 3.0 m/s | 6.032531 m | `client_reported_segmented_distance_unverified` (`selected: true`) | 6.032531 m |

*(Note: In `W14-counter-order-walking`, `client_step_distance_m` is `5.278464727916352` and `client_distance_km` is `0.005278464727916351` — a 1-ULP IEEE-754 division difference well inside `tolerance = 0.001 km = 1 m` at `index.ts:817, 891`. Raw step intervals count = 2 in all 3 rejected cases, with `rawSteps === record.steps === raw.steps`.)*

### 3.2 Exact TypeScript Branching Trace in `deterministic-finalize-worker/index.ts`

#### Path A — Canonical Execution (with `client_research_result_json` v1 attached)

1. **Indoor Shortcut Bypass (`index.ts` L542–552):**
   ```ts
   const declaredAudit = objectRecord(
     objectRecord(input.workout.client_research_result_json)?.audit,
   );
   const hasScientificGps = input.workout.client_research_result_json != null &&
     (input.rawGpsPoints.length > 0 ||
       declaredAudit?.distance_selection_policy ===
         "segmented_gps_plus_step_distance");
   if (
     input.workout.mode === "indoor" && !hasScientificGps &&
     declaredAudit?.distance_selection_policy !== "live_step_distance_only"
   ) { ... }
   ```
   - For all 5 `live_step_distance_only` cases, `workout.mode === "indoor"`, `rawGpsPoints.length === 0`, so `hasScientificGps === false`, **but** `declaredAudit?.distance_selection_policy === "live_step_distance_only"`, making the third conjunct `false`.
   - Execution therefore **skips** the indoor fallback branch (L549–621) and enters raw GPS processing at L623.

2. **Raw GPS Audit Baseline (`index.ts` L623–690):**
   - `processRawGpsPoints([], activityType)` returns `processedGps.distanceKm = 0`, `filteredRoute = []`, `segmentAudits = []`.
   - At L628–629: because `input.workout.client_research_result_json != null`, `distanceKm = processedGps.distanceKm = 0` (the fallback `fallbackDistanceKm` at L636 is **disabled** whenever a v1 client claim is present).
   - At L641–646 & L1221–1233 (`resolveMovingTimeSec`): because `workout.moving_time_sec != null` and finite `>= 0`, `raw.movingTimeSec = clamp(round(persistedMovingTimeSec), 0, durationSec)` → preserves `0`, `1`, `1` respectively.
   - At L682–687: `workoutValidityStatus = "unverified"`.
   - Calls `reconcileClientResearch(input, raw)` at L692 with `raw.distanceKm = 0` (recorded as `server_raw_distance_km: 0` at L779).

3. **Step-Only Corroboration Gate (`index.ts` L870–904):**
   - Enters `policy === "live_step_distance_only"` (`stepOnly = true`, `gpsDistance = 0`, `rawSteps = resolveSteps(input.rawStepIntervals, 0)`).
   - Evaluates the compound rejection predicate at L880–902:
     - **Case 1 (`W14-counter-order-walking`):** Fails **L887 (`raw.movingTimeSec <= 0`)**.
       - *Upstream Record root cause:* Fixture [wp14_contract_fixture_20261201.json](wp14_contract_fixture_20261201.json) injects `step_dto` events with `source: "oak"` (`active: 5, 5, 3, 7`) and **no `support` motion intervals**. Under `record_providers.dart` L1668–1681 and L2200–2206, Forest Oak step fallback is strictly gated on explicit `update.motionIntervals` (`!oakOwned` blocks the 1 s legacy ticker). Thus Record honestly persists `moving_time_sec = 0` (representing **unknown** motion-time coverage, NOT confirmed zero movement), while still crediting `7` steps and `5.278465 m`. The worker interprets `raw.movingTimeSec <= 0` as zero moving time and rejects the claim.
     - **Case 2 (`W14-counter-order-running`):** Passes L887 (`raw.movingTimeSec = 1`), fails **L888 (`distance * 1000 / raw.movingTimeSec > maxExpectedSpeedMs("running")`)**: `8.494139 / 1 = 8.494139 m/s > 7.2 m/s`.
       - *Upstream Record root cause:* Fixture injects `step_dto` events with `source: "xu"` at `t = 1000 ms` (`active = 5`), `1500 ms` (`5`, rejected), `2000 ms` (`3`, rejected by EC-14B), `3000 ms` (`7`, `+2`), `stop` at `4100 ms` (`duration_sec = 4`). On the first delivery at `1000 ms`, `_lastStepTime` is `null` (`record_providers.dart` L1822–1833), so `computeIndoorStepContribution` returns `instantSpeedKmh = null`, leaving `state.speedKmh = 0`. Hence the 1 s ticker at `1000/2000/3000 ms` sees `_isMoving(0, 'running') == false` and credits `0` moving seconds. Only when `+2` steps arrive at `3000 ms` (`dt = 2.0 s`) does `speedKmh` become positive (`~4.37 km/h`), so the `4000 ms` ticker credits **1 single second** (`[3000 ms, 4000 ms]`) via `_motionAccounting.addMovingTick`. The worker then divides **all 7 steps' distance** (accumulated over 3+ seconds of elapsed time) by that **1 ticker second**, yielding a spurious `8.494 m/s` (> `7.2 m/s`). Additionally, Running step-distance itself remains a known-defective Xu baseline.
     - **Case 3 (`W14-wall-reversal-walking`):** Passes L887 (`raw.movingTimeSec = 1`), fails **L888 (`distance * 1000 / raw.movingTimeSec > maxExpectedSpeedMs("walking")`)**: `4.524398 / 1 = 4.524398 m/s > 3.0 m/s`.
       - *Upstream Record root cause (two compounding mechanisms):*
         1. At `receipt_ms = 2000`, 4 Oak steps arrive with `support: [[0, 1_900_000 µs]]` (`3.016266 m`). `WorkoutMotionAccounting.movingSeconds` (`workout_motion_accounting.dart` L12–13) truncates `1_900_000 ~/ 1_000_000 = 1 s`, discarding `0.9 s` (47.4%) of supported duration.
         2. At `receipt_ms = 2500`, `wall_offset_ms = -2000` shifts the wall clock backward. At `receipt_ms = 3000` (wall clock reads `1000 ms`), 2 more Oak steps arrive with `support: [[1_900_000, 2_900_000]]`. `addOakInterval` (`workout_motion_accounting.dart` L34–37) rejects the interval because `observation.end (2.9 s) > receivedAt (1.0 s)`, keeping `movingTimeSec = 1 s` (marking the interval unknown-motion). However, `_onStepUpdate` (L1684–1768) still admits `delta = 2` steps and adds `1.508133 m` to `stepDistanceMeters` (`total = 4.524398 m`).
         - Dividing total distance (`4.524398 m`, spanning 6 steps) by truncated supported moving seconds (`1 s`, covering only the first 4 steps' integer floor) produces `4.524 m/s > 3.0 m/s`, even though the true implied rate over the `1.9 s` supported interval for the first 4 steps is `1.588 m/s` and over `5 s` elapsed is `0.905 m/s`.
   - All three execute L903: `return mark("mixed_or_step_claim_not_corroborated_archive_preserved")`, returning `raw` (`distanceKm = 0`, `selected = false`, `server_raw_distance_km = 0`, `workout_validity_status = "unverified"`, while preserving `client_research_result_json` untouched in the DB archive).

#### Path B — Why Claim-Stripped Replay (`wp14_record_worker_replay.ts` L20–27) Returns Nonzero Distance

In [wp14_record_worker_replay.ts](../../tooling/benchmark/wp14_record_worker_replay.ts) L20–27, the harness constructs a second invocation `raw` by setting `client_research_result_json: null` and `filtered_route_json: null` while retaining `workout.mode = "indoor"` and `workout.distance_km = <client saved km>`.

When `computeCanonicalMetrics` runs on this claim-stripped input:
- `declaredAudit` (L542–544) is `null`.
- `hasScientificGps` (L545–548) is `false`.
- At L551, `declaredAudit?.distance_selection_policy !== "live_step_distance_only"` evaluates `undefined !== "live_step_distance_only"` → **`true`**!
- Consequently, `input.workout.mode === "indoor" && !hasScientificGps && true` is **`true`**!
- Execution enters the **legacy indoor pass-through branch (L549–621)**:
  - L553: `const indoorDistanceKm = sanitizeNonNegative(input.workout.distance_km);`
  - Returns the client's submitted `workout.distance_km` (`5.278465 m`, `8.494139 m`, `4.524398 m`) verbatim with `distance_provenance: "client_reported_indoor_unreplayed"`, `workout_validity_status: "unverified"`, and **zero** moving-time, speed-ceiling, or step-count checks!

### 3.3 Strict Separation of the Three Estimands & Contract Paradox

This audit proves a concrete **architectural contract paradox** in the current worker:
- **Uninstrumented / legacy indoor client** (`client_research_result_json == null`): bypasses all validation at L549–621 and echoes `workout.distance_km` even when `moving_time_sec == 0` or implied speed exceeds `maxExpectedSpeedMs`.
- **Scientific v1 client** (`client_research_result_json != null`, `policy == "live_step_distance_only"`): routed to L870–904 where missing/partial moving-time coverage causes hard zeroing (`distanceKm = 0`), while `client_research_result_json` preserves the client's nonzero claim.

The three quantities produced in WP-14 evidence represent **three distinct estimands** and must never be conflated:

| Estimand | Exact Source Field | Value in 3 Cases | Scientific & Audit Meaning |
|---|---|---|---|
| **E1 — Client Archived Claim** | `client_research_result_json.distance_km` (and pre-worker `workout.distance_km`) | 5.278465 m / 8.494139 m / 4.524398 m | Client-side scalar step-length sum (`m/step × admitted steps`). Unverified; in Running uses known-defective Xu baseline. |
| **E2 — Canonical Server Decision** | `computeCanonicalMetrics(fullInput).distanceKm` | **0 m / 0 m / 0 m** | Authoritative server output after v1 corroboration gate rejects `movingTimeSec <= 0` or `distance / movingTimeSec > maxExpectedSpeedMs`. `server_raw_distance_km = 0` (zero raw GPS points). |
| **E3 — Claim-Stripped Worker Replay** | `computeCanonicalMetrics({..., client_research_result_json: null}).distanceKm` | 5.278465 m / 8.494139 m / 4.524398 m | Legacy indoor pass-through (`client_reported_indoor_unreplayed`, L549–553). **Neither** raw GPS ground truth **nor** independently verified step distance; merely an unvalidated echo of `workout.distance_km`. |

---

## 4. Measurement Ownership, Coverage & Reconciliation Contract Design (Read-Only Specification)

This section defines a proposed **v2 Result & Coverage Contract** for supervisor review prior to any P6 implementation. **No schema migration, Dart edit, or worker change is implemented here.**

### 4.1 Strict Separation of Three Estimand Namespaces

Every persisted workout record (Isar cache and Supabase `workout_sessions`) must keep three namespaces non-interchangeable:

1. **Client Archived Claim (`client_research_result_json`, immutable once accepted):**
   - Exact frozen client finalization artifact (`version: 2`, backward-compatible with `version: 1` legacy rows).
   - Never overwritten by server reconciliation; preserves client `distance_km`, `calories_kcal`, `steps`, `lap_splits`, `filtered_route`, `reconstructed_route`, `coverage`, and `audit`.
2. **Independent Server Raw Audit (`workout_segment_audits` + `route_match_metrics_json.raw_audit`):**
   - Computed solely from `raw_gps_points` and `raw_step_intervals` without trusting client scalar totals.
   - Always reports `server_raw_gps_distance_km`, `server_raw_step_count`, `server_raw_validity_status`, `equal_time_duplicate_count`, `equal_time_conflict_count`, `recovery_break_count`, and (when carried in v2) `future_at_receipt_gps_count`.
3. **Canonical Published Result (`workout_sessions` top-level scalar columns + `client_scientific_reconciliation`):**
   - Selected deterministically by the server worker (`processing_status = 'client_finalized'`, `metrics_version >= 2`).
   - Always accompanied by explicit `distance_provenance`, `workout_validity_status` (`verified | partial | unverified`), `reconciliation.selected`, `reconciliation.reason`, and `coverage_status`.

### 4.2 Coverage Metadata Contract (Coordinated with WP-15)

To eliminate the conflation of **unknown timing coverage** with **confirmed zero movement** (and prevent sub-second truncation errors like `1.9 s → 1 s`), v2 client artifacts should persist an optional, versioned `coverage` block (with legacy v1 rows explicitly interpreted as `coverage_status: "legacy_unspecified"`):

```json
{
  "coverage_version": 1,
  "elapsed_active_ms": 5000,
  "manual_paused_ms": 0,
  "supported_moving_ms": 1900,
  "confirmed_stationary_ms": 0,
  "unknown_active_ms": 3100,
  "coverage_completeness": "partial",
  "source_attribution": {
    "gps_distance_m": 0.0,
    "gps_supported_ms": 0,
    "step_distance_m": 4.524398338214016,
    "step_supported_distance_m": 3.016265558809344,
    "step_unsupported_distance_m": 1.508132779404672,
    "step_supported_ms": 1900,
    "step_sources_observed": ["forest_oak"],
    "source_overlap_verified": true
  },
  "clock_provenance": {
    "capture_vs_receipt_policy": "strict_no_future_capture",
    "wall_clock_reversal_observed": true,
    "future_at_receipt_gps_count": 0
  }
}
```

**Mandatory Coverage Invariants:**
- `supported_moving_ms + confirmed_stationary_ms + unknown_active_ms == elapsed_active_ms` (exact integer ms partition).
- `unknown_active_ms > 0` implies `coverage_completeness ∈ {"partial", "unknown"}` — UI and worker **must not** present `unknown_active_ms` as rest time, confirmed stationary time, or measured zero physiological energy.
- `raw_gps_points.device_source` retains `_future_at_receipt` (from EC-14A) as raw provenance; the worker must explicitly record `future_at_receipt_gps_count` in raw audit diagnostics and document whether `_future_at_receipt` rows are excluded from raw GPS audit legs (requires supervisor decision — see §4.4).
- `raw_step_intervals` remains documented as **publication-window custody** only, never reinterpreted as true foot-contact intervals.

### 4.3 Mode-Specific Reconciliation Contract

| Mode | Distance Authority | Step & Cadence Ownership | Calorie Policy | Worker Validation Status Ceiling |
|---|---|---|---|---|
| **Walking** | Outdoor GPS: `recorded_gps_distance` when `rawGpsPoints.isNotEmpty`. Pure step-only: `live_step_distance_only` (Oak/OS). Mixed: `recorded_gps_distance` (live GPS + fallback total) or `segmented_gps_plus_step_distance`. | Forest Oak primary (10 s bout + explicit 1 s estimate support intervals); OS pedometer fallback (no capture-level support intervals). | Compendium 2024 MET using supported active moving time; zero distance → 0 kcal; unknown moving coverage must not fabricate `dist * 62` kcal. | Pure raw-GPS without v1 claim: up to `verified`. v1 `recorded_gps_distance`: max `partial` (when raw audit clean & within `1% + 1 m`). Pure step-only / mixed: strictly `unverified` (never `verified`, since step length and overlap are not independently replayed). |
| **Running** | Outdoor GPS: `recorded_gps_distance` when `rawGpsPoints.isNotEmpty`. Pure step-only / fallback: **KNOWN-DEFECTIVE BASELINE ONLY** (Xu stationary noise defect unresolved; Streaming Xu candidate DEFERRED). | Xu detector (known-defective) / OS fallback. No Running step-distance accuracy claim permitted. | Same Compendium 2024 policy. | Same GPS ceiling; Running step-only remains strictly `unverified` and flagged `running_step_baseline_restricted` until WP-08/09 closes Xu defect. |
| **Cycling** | **GNSS-only.** Zero pedestrian step count and zero step-derived distance invariant across Record, Finalizer, LocalDB, Sync, and Worker (`index.ts:538–539, 881`). | `steps == 0`, `step_count_policy == 'not_applicable'`. | Compendium 2024 cycling speed-band MET; zero distance → 0 kcal. | Same GPS ceiling (`verified` only on raw-only clean audit; max `partial` for v1 `recorded_gps_distance`). Any non-zero step claim in Cycling is unconditionally zeroed. |

### 4.4 Reconciliation Policy Options & Trade-Offs Requiring Scientific Supervisor Approval

Before any P6 worker or schema edit, the scientific supervisor must decide among three concrete options for pure step-only reconciliation (and two companion contracts):

| Decision Item | Options & Trade-Offs | Preliminary Research Recommendation |
|---|---|---|
| **D1 — Step-Only Reconciliation Policy** | **Option A (Strict Conservation — Keep Current Gate + Close Legacy Paradox):** Retain `raw.movingTimeSec > 0` and `dist / moving_s <= maxExpectedSpeedMs` for v1 claims; additionally close the legacy indoor pass-through loophole (`index.ts:549–553`) for new clients so claim-stripped replay cannot silently bypass checks. *Pro:* zero risk of accepting inflated step claims. *Con:* legitimate short/partial-support walks (`W14-counter-order-walking`, `W14-wall-reversal-walking`) still zero out on server.<br>**Option B (Coverage-Partitioned Plausibility Bound — v2 Contract):** Keep v1 strict rejection intact for backward compatibility (preserving all 3 WP-14 regression locks on v1 fixtures). For v2 payloads carrying explicit `coverage`: check (i) `step_supported_distance_m / (step_supported_ms / 1000) <= maxExpectedSpeedMs(activity)` when `step_supported_ms > 0`, and (ii) total `distance_m / elapsed_active_s <= maxExpectedSpeedMs(activity)` (never raising `maxExpectedSpeedMs`, never blindly trusting client claims). Mark accepted partial-coverage sessions `workout_validity_status: "unverified"`, `coverage_completeness: "partial" | "unknown"`, `distance_provenance: "client_reported_step_partial_coverage_unverified"`. Running step-only remains explicitly restricted.<br>**Option C (Hard Reject All Uncorroborated Step-Only on Server):** Set canonical `distanceKm = 0` for all `live_step_distance_only` workouts regardless of moving time, displaying archived client estimate separately. *Pro:* purest separation of raw-verified vs unverified. *Con:* breaks user-visible indoor treadmill/step workouts in History unless UI renders archived estimate. | **Recommend Option B for Walking v2** (with Option A backward lock for all v1 payloads + explicit closure of legacy indoor echo ambiguity), while keeping Running step-only restricted under Xu defect. Requires supervisor G04/design approval before any worker edit. |
| **D2 — `_future_at_receipt` Raw GPS Rows in Worker Audit** | **Option 2A (Document-Only — Current Behavior):** Worker continues ordering all `raw_gps_points` by `(timestamp, id)` without excluding `_future_at_receipt`, documenting raw audit vs live admission difference.<br>**Option 2B (Provenance-Aware Audit Exclusion):** Worker retains `_future_at_receipt` rows in `raw_gps_point_count` archive, counts them in `future_at_receipt_gps_count`, and excludes them from audited movement legs (mirroring EC-14A live exclusion while preserving raw custody). | **Recommend Option 2B** only after explicit supervisor approval and a fail-before/pass-after regression on the 6 EC-14A future fixtures, keeping raw archive intact. |
| **D3 — Details UI Fallback & `displayDistanceKm` Consistency** | Fix `KineticDetailsTelemetryListCard` L53–58 (do not substitute `totalDurationSec` for `movingTimeSec == 0` when coverage is unknown) and L119–121 (do not fabricate `dist * 62` kcal), and unify `distanceKm` vs `displayDistanceKm` across tabs. | Coordinate with WP-15; requires owner/supervisor approval since UI presentation changes are currently restricted. |

---

## 5. Audit of Offline Synchronization, Retry, Idempotency, `Verified` Status & Polyline Precision

### 5.1 Offline Synchronization, Retry & Idempotency Audit

Tracing `Record` → `LocalDB` → `WorkoutRepositoryImpl` → `Supabase` reveals strong core durability engineering alongside **six concrete edge-case gaps** that WP-16 must test or bound:

| Mechanism | Verified Implementation (`dc59883` / `965f9c1`) | Audit Verdict & Identified Edge Cases |
|---|---|---|
| **Client-side ID & Snapshot Immutability** | UUID v4 generated at workout start (`_isUuid`, `workout_session_finalizer.dart` L230–232). `RecordingPersistence.freezeFinalization` freezes one final artifact for retry (`record_providers.dart` L879–906). `LocalDB.saveSession` rejects cross-account UUID collision, checkpoint downgrade, and mismatched `isSynced = true` ack (`local_db.dart` L401–419). | **STRONG** on single-device retries. **Gap S1:** Pending uploads in Isar (`isSynced == false`) have no retry-count or backoff persistence (unlike SQLite delete tombstones), so persistent server rejections (e.g., invalid schema or 4xx) retry on every tab switch/reconnect without dead-letter telemetry. |
| **Raw Tracking Deduplication & Ordering** | Postgres unique indexes `idx_raw_gps_points_unique_sample (workout_id, timestamp, latitude, longitude)` and `idx_raw_step_intervals_unique_interval (workout_id, interval_start, interval_end)` (`202607040002`). Client upserts 250-row chunks with `ignoreDuplicates: true` (`raw_tracking_remote_datasource.dart` L84–125). | **STRONG** against duplicate chunk upload. **Gap S2 (Out-of-order timestamp mark bug):** In `workout_recording_coordinator.dart` L329, L355–360, when flushing `_pendingRawGpsPoints` from memory, `maxTimestamp = memoryBatch.last.timestamp`, then `LocalDB.markGpsPointsAsSyncedForSession(workoutId, upToTimestamp: maxTimestamp)` marks ALL Isar points `<= maxTimestamp` as synced. If an earlier point had a later capture timestamp (or an out-of-order point arrived later with an older timestamp while the flush was in flight), `upToTimestamp` can either fail to mark an earlier-in-batch higher timestamp OR prematurely mark an un-uploaded delayed older-timestamp row as synced! (`flushForFinalization` fallback uses exact Isar `id`s at L335/354, which is safe, but live memory flushes use `upToTimestamp`.) |
| **Upload Ordering & `incompleteRawEvidence` Deferral** | `saveSessionRemote` runs BEFORE `flushForFinalization` and BEFORE `enqueueProcessingForSession` (`record_providers.dart` L992–1036; `workout_repository_impl.dart` L358–364). Worker checks `incompleteRawEvidence` (`audit.raw_gps_fix_count > rawGpsPoints.length` or `claim.steps > sum(rawStepIntervals)`, `index.ts:1056–1079`) and defers up to `MAX_ATTEMPTS = 3`. | **STRONG** ordering invariant. **Gap S3 (Late raw upload after completed worker job):** If `LocalWorkout.isSynced` is already `true` and `_syncAllUnsyncedRawTracking` (`workout_repository_impl.dart` L498–523) uploads straggler raw rows later, it does **not** enqueue a re-finalization job — and `guard_completed_workout_job_retry` (`202611180001` L48–64) intentionally blocks re-enqueueing once a job is `completed`. Thus late raw rows are archived but never reflected in an already-completed canonical verdict. **Gap S4 (3-attempt deferral exhaustion during long offline gap):** If a workout header uploads and enqueues a job while raw GPS upload is still incomplete (e.g., partial network drop between `saveSessionRemote` and `flushForFinalization` — prevented in happy path by `if (!drained) throw`, L1026, unless a prior job existed), 3 dispatcher cycles (~2 + 5 + 15 min = 22 min) will exhaust `attempt_count = 3` and permanently `fail` the job. |
| **Server-Side Trigger & Job Idempotency** | `idx_workout_processing_jobs_one_active` (`202607040003` L23–25) prevents concurrent queued/running jobs; `guard_completed_workout_job_retry` prevents re-running completed jobs; `guard_scientific_workout_retry` (`202611200003` L4–70) blocks client overwrites of finalized rows; `dispatch_workout_processing_jobs` (`202611200001` L77, L126–160) uses `pg_try_advisory_xact_lock`, `FOR UPDATE SKIP LOCKED`, single-use `dispatch_nonce`, and HMAC-SHA256. | **STRONG** server-side idempotency and anti-forgery contract. **Gap S5 (Re-finalization non-idempotency on retry failure):** In `index.ts:219–231`, `persistSegmentAudits` (delete+insert) → `insertLog` → `persistMetrics` → `completeJob` are **four separate PostgREST HTTP requests**, not a single SQL transaction. A crash between `persistMetrics` and `completeJob` leaves `workout_sessions` finalized while the job stays `running` until stale recovery (`requeue_stale_workout_processing_jobs` after 10 min) retries it — safe because `persistSegmentAudits` deletes by `workout_id` first and `computeCanonicalMetrics` is deterministic, though it writes a duplicate `deterministic_finalize_completed` log entry. |
| **Multi-Device Deletion Reconciliation** | Delete tombstones stored in SQLite `pending_workout_sync_operations` with exponential backoff (`30 s`–`3600 s`). `replaceLocalCache` calls `LocalDB.syncRemoteSessions(..., authoritativeSnapshot: false)` (`workout_repository_impl.dart` L156). | **SAFE** against accidental local data loss from partial/paginated cloud fetches. **Gap S6:** Workouts deleted on Device B remain indefinitely in Device A's Isar cache because `authoritativeSnapshot` is never enabled in production (`LOCAL_STORAGE_RELIABILITY_20261119.md` L23). |

### 5.2 `Verified` Status Logic, Calibration Gap & Local QA vs Production Scope

#### Exact Conditions Setting `Verified` / `Partial` / `Unverified`

There are **two distinct validity evaluators** (client vs server) with **asymmetric ceilings**:

1. **Client Evaluator (`WorkoutTrackingEngine.analyzeGpsWorkout`, [workout_tracking_engine.dart](../../lib/features/workout/domain/services/workout_tracking_engine.dart) L1009–1058):**
   - `segmentValidityFlag`: `unverified` if `suspiciousRatio > 0.30`; `partial` if `> 0.10`; else `verified`.
   - `gpsGapValidityFlag`: `unverified` if `gapRatio >= 0.35 || gapDurationSec >= 180.0`; `partial` if `gapRatio >= 0.12 || gapDurationSec >= 45.0`; else `verified`.
   - Combined via `_leastReliableValidity` (L1021–1024).
   - **Default Trap:** `WorkoutGpsAnalysis()` defaults `validityFlag = WorkoutValidityFlag.verified` (`workout_session.dart` L86, L206) when JSON is missing or empty!
2. **Server Worker Evaluator (`deterministic-finalize-worker/index.ts`):**
   - **Legacy Indoor Shortcut (L585):** Always `"unverified"`.
   - **Raw GPS Audit Baseline (L682–690):**
     - `"unverified"` if `mode === "indoor" || !hasWorkerRoute || processedGps.distanceKm <= 0 || droppedSegmentCount > 0 || invalidSegmentCount > 0 || suspiciousDistanceRatio > 0.3`.
     - `"partial"` if `suspiciousDistanceRatio > 0.1`.
     - `"verified"` otherwise (ONLY reachable when `client_research_result_json == null` OR reconciliation is not selected and raw audit itself is clean).
   - **v1 `recorded_gps_distance` Reconciled (L841–845, L858):**
     - `"partial"` if `raw_validity !== "unverified"` AND `|client_distance - raw.distanceKm| <= 0.001 + 0.01 * raw.distanceKm`; else `"unverified"`.
     - **Critical Finding:** Under the current v1 client contract, **NO modern mobile workout using `recorded_gps_distance` can EVER achieve `workout_validity_status = "verified"`** on the server — its maximum possible server verdict is `"partial"` (explicitly reflecting `exact_replay: false`, `distance_provenance: "client_recording_unreplayed"`).
   - **v1 `segmented_gps_plus_step_distance` / `live_step_distance_only` (L931):** Always `"unverified"`.
   - **v1 `aekf_filtered_then_preprocessed_clean` (L1023):** Capped at `"partial"`.
   - **Remote Decode Mapping (`workout_remote_datasource.dart` L155–179):** Copies `serverAudit['workout_validity_status']` into `gpsAnalysis.validityFlag` when `processing_status == 'client_finalized'` and `usesRecordedGpsDistance` is true (or forces `unverified` on movement rejection).

#### Persistence Consistency ≠ Measurement Accuracy ≠ `Verified` Calibration

| Outcome Dimension | Current Status at `dc59883` / `965f9c1` | What It Does and Does NOT Prove |
|---|---|---|
| **Persistence Consistency** | **VERIFIED (Scoped):** 24/24 primary + 4/4 Cycling-sensitivity public GPS routes preserve exact `client_saved_m == canonical_m`; 20/23 WP-14 strict replay exact distance (3 step-only rejected); 23/23 time/steps; 53/53 Deno unit tests pass. | Proves deterministic conservation of stored client values through finalizer/worker serialization on tested inputs. Does **NOT** prove distance accuracy vs RTK/ground truth. |
| **Measurement Accuracy** | Owned by WP-02–14 (exposed TU Wien/PedROAM/ULISS/Xu/Oak replays; Z3 **BLOCKED**). | Independent of persistence: a perfectly preserved 10.35 m static drift or Xu false-step distance is 100% consistent and 100% inaccurate. |
| **`Verified` Calibration** | **BLOCKED (L0 / E0):** Zero labeled dataset of ground-truth `acceptable` vs `cheated / corrupted / invalid` workouts exists in the repository to estimate false-accept rate (FAR) or false-reject rate (FRR) of the thresholds (`suspiciousRatio > 0.10/0.30`, `gapRatio >= 0.12/0.35`, `1% + 1 m`, segment speed/pace bounds). | Thresholds are engineering heuristics (with only the Cycling 20 m/s point-outlier bound citing Bergman & Oksanen 2016). No ROC/FAR/FRR claim is permissible until a labeled dataset is registered under G04. |

#### Local QA vs Hosted Production Deployment Scope
- **Local QA verified so far:** Dart unit/widget/Isar tests on macOS host + in-memory Deno `computeCanonicalMetrics` / `incompleteRawEvidence` / `authorizedWorkoutDispatcher` tests (`53/53` passing).
- **NOT verified by local QA (pending hosted/staging & P8):**
  - Supabase Postgres migration execution (`20260704*–20261120*`) + SQL RLS/trigger test suite (`backend/supabase/tests/*.sql` — 6 SQL test files exist, not executed against live Postgres in WP-14 closure).
  - Live `pg_cron` (`dispatch-workout-processing-jobs`) + Vault secrets (`project_url`, `workout_dispatch_secret`) + `pg_net` HTTP dispatch + Edge Function cold start/timeout (`timeout_milliseconds := 5000`).
  - Physical iPhone offline recording, kill/restart checkpoint recovery, and airplane-mode reconnect sync (**P8 scenario F13** on R03 Cycling).

### 5.3 Blocked iPhone Database & Archive Fixtures Audit

Full Flutter suite at `965f9c1` reports **883 passed, 24 skipped, 4 failed** ([wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json), `regression.full`). Excluding the confirmed Xu stationary-noise algorithm defect (`test/xu_running_step_detector_test.dart`), the remaining **3 failures** are WP-16 device/archive fixture checks:

| Failing Test File | Hardcoded Missing External Artifact | Exact Root Cause | Why Retained as BLOCKED (Never Weakened/Deleted) |
|---|---|---|---|
| [test/isar_device_verification_test.dart](../../test/isar_device_verification_test.dart) (L30–32, tag `external-data`) | `/tmp/iphone_post_launch/Documents/default.isar` | Ephemeral macOS `/tmp` extraction from an earlier physical iPhone container pull is absent on the host filesystem; `expect(phoneDb.existsSync(), isTrue)` fails immediately. | Required by P0 acceptance matrix (`P0_ACCEPTANCE_TOLERANCES_20261201.md` L34, L57) and Supervisor Verdict §5.2/§5.11. Deleting or auto-skipping would falsely convert a missing physical-iPhone schema/readback proof into a silent green suite. |
| [test/inspect_live_iphone_test.dart](../../test/inspect_live_iphone_test.dart) (L30–32, tag `external-data`) | `/tmp/iphone_live_check/Documents/default.isar` | Same ephemeral `/tmp` physical iPhone Isar snapshot is absent; `expect(liveDb.existsSync(), isTrue)` fails immediately. | Same governance rule: verifies real iPhone Isar schema IDs, `isSynced` flags, and raw point counts on a physical device file, not synthetic desktop Isar files. |
| [test/inspect_backups_test.dart](../../test/inspect_backups_test.dart) (L30–32, tag `external-data`) | `exports/research_7_sessions/ios_device_backup_20261105` | Private physical iPhone backup directory is intentionally untracked/absent from the Git repository (privacy & size rule: no private raw GPS traces in public Git); `expect(backupDir.existsSync(), isTrue)` fails. | Supervisor §5.11 L383 explicitly ruled: *"empty archive is not a verified backup"*. Preserving the failure transparently keeps real-device salvage evidence visibly **BLOCKED** until physical iPhone P8 validation supplies controlled non-public device files locally. |

*(Companion skipped device tests: [test/iphone_snapshot_reconciliation_test.dart](../../test/iphone_snapshot_reconciliation_test.dart) and [test/iphone_raw_sync_audit_test.dart](../../test/iphone_raw_sync_audit_test.dart) are gated by environment variables and remain in the 24 skipped tests.)*

### 5.4 Google Encoded Polyline Precision & Display-Only Isolation Audit

- **Implementation:** [polyline_compression_service.dart](../../lib/features/workout/domain/services/polyline_compression_service.dart) (L45–222) and sole production caller `LocalWorkout.cacheConfirmedFilteredRoute` / `_decodeCachedFilteredRoute` ([local_workout.dart](../../lib/features/workout/data/local/schema/local_workout.dart) L12–14, L77–145).
- **Specification Verification (Google Maps Platform *Encoded Polyline Algorithm Format*):**
  1. Scales latitude/longitude by $10^p$ (`1e5` default, `1e6` high precision, L180–195) and rounds to nearest integer (`(coord * factor).round()`, L67–68).
  2. Takes signed integer deltas from previous quantized coordinate (starting from `0, 0`, L63–75).
  3. Zigzag encodes signed integers: `num < 0 ? ~(num << 1) : (num << 1)` (L198).
  4. Splits into 5-bit chunks LSB-first, ORing continuation bit `0x20` while remaining value `>= 0x20`, and adds ASCII offset `63` (L199–205).
  5. Official Google reference vector `[(38.5, -120.2), (40.7, -120.95), (43.252, -126.453)]` at precision 5 encodes identically to `_p~iF~ps|U_ulLnnqC_mqNvxq`@` (verified in [polyline_compression_service_test.dart](../../test/polyline_compression_service_test.dart) L9–30).
  6. **Note on Dart `double.round()` tie-breaking vs JS/Python:** Dart `.round()` rounds half away from zero (`0.5 → 1`, `-0.5 → -1`), matching Google's classic `round()` examples; edge-case half-ULP ties at exact $k + 0.5$ should be explicitly tested in G04 when comparing cross-language reference codecs.
- **Precision 5 vs Precision 6 Mathematical Quantization Bounds:**
  - **Precision 5** ($10^{-5}\text{ deg}$): quantization step $\Delta = 10^{-5}\text{ deg} \approx 1.1132\text{ m}$ at equator; max per-axis rounding error $\le \Delta / 2 = 5 \times 10^{-6}\text{ deg} \approx 0.5566\text{ m}$; max 2D Euclidean diagonal error at equator $\le \sqrt{2} \times 0.5566 \approx 0.7871\text{ m}$.
  - **Precision 6** ($10^{-6}\text{ deg}$, `kHighPrecision`, used by `LocalWorkout`): quantization step $\Delta = 10^{-6}\text{ deg} \approx 0.11132\text{ m}$ at equator; max per-axis rounding error $\le \Delta / 2 = 5 \times 10^{-7}\text{ deg} \approx 0.05566\text{ m}$; max 2D diagonal error at equator $\le \sqrt{2} \times 0.05566 \approx 0.07871\text{ m}$ (and smaller at mid-latitudes like Vienna $48.2^\circ\text{N}$, where $\cos(48.2^\circ) \approx 0.6665$ shrinks max 2D error to $\sqrt{1 + 0.6665^2} \times 0.05566 \approx 0.0669\text{ m}$).
  - **Existing P0 Evidence ([P0_BASELINE_REPLAY_20261130.md](P0_BASELINE_REPLAY_20261130.md) L36; [polyline_local_cache_public_benchmark_test.dart](../../test/polyline_local_cache_public_benchmark_test.dart) L11–85):** Across **14 segments / 2,228 points** from TU Wien and PedROAM replays, `LocalWorkout` matched the pinned Google precision-6 reference byte-for-byte with maximum decoded error **0.074 m** (strictly `< 0.0787 m` theoretical equator bound and test assertion `< 0.08 m` at L70) and ~94% storage reduction.
- **Display-Only & Metric Isolation Verification:**
  - `cacheConfirmedFilteredRoute` is invoked **exclusively** inside `LocalDB.syncRemoteSessions` (`local_db.dart` L629–631, L687–689) and **only when `hasFinalServerVerdict` is true**.
  - Pending uploads (`isSynced == false`), `client_research_result_json`, `raw_gps_points`, and server-side `distanceKm`/`lapSplits`/`segmentAudits` **never** pass through Polyline encoding.
  - Per-point metadata segments (`point.length != 2`, e.g., reconstructed points with `interpolated`/`gap_type`) automatically skip compression (`local_workout.dart` L92).
  - Fallback guard: `if (compressed.length < route.length)` prevents size expansion on 1–2 point routes (L105).
  - **Backend Polyline Check:** Zero backend TypeScript files implement or decode Google Polyline; Supabase stores `filtered_route_json` and `matched_route_json` as uncompressed `jsonb`.

---

## 6. WP-16 Evidence Gap Matrix & Proposed G04 Protocol

### 6.1 WP-16 Evidence Gap Matrix

| Dimension | Classification / Status | Evidence Anchor & Remaining Gap |
|---|---|---|
| **Fidelity (L0–L4)** | **L2** (Google Polyline codec), **L3** (Deterministic worker reconciliation & audit heuristics), **L0** (`Verified` threshold calibration) | Polyline matches Google official spec (L2). Worker rules are documented engineering policies (L3), not calibrated classifiers (L0). |
| **Evidence Tier (E0–E6)** | **E4** (deterministic host/Deno contract tests & 24+4 public replay custody), **E0** (`Verified` FAR/FRR & physical iPhone DB/network) | No labeled accept/reject workout dataset; no hosted staging/physical P8 transport trace. |
| **Benchmarks (B01–B08)** | **B01** (Unit/codec/invariants): PASS scoped; **B02** (Deterministic synthetic replay): PASS 20/23 + 3 step-only rejections; **B03** (Original empirical paper): **N/A** (Google spec parity = PASS); **B04** (Public replay custody): PASS 24/24 + 4/4; **B05** (Host integration/Isar/SQLite): PASS scoped; **B06** (Policy sensitivity: claim vs claim-stripped, precision 5 vs 6): READY for G04; **B07** (Latency/durability timing): **PENDING**; **B08** (System 14-scenario iPhone F13): **NOT RUN (P8)**. | Clear separation of passing deterministic custody from blocked empirical calibration and pending device timing. |
| **Gate G01 (Scope/Owner)** | **PASS** | Defined in Master Plan v1.1 WP-16, P0 matrix, and WP-14 handoff. |
| **Gate G02 (Source/Spec)** | **PASS (Scoped)** | Google Polyline spec verified; worker/SQL/Isar/SQLite contracts traced to exact lines at `dc59883`/`965f9c1`. |
| **Gate G03 (As-Built Trace)** | **PASS (Preparatory)** | Full 7-stage trace completed in §2; 3 step-only discrepancies and 6 sync edge cases diagnosed in §§3 & 5. |
| **Gate G04 (Protocol)** | **PROPOSED — AWAITING SUPERVISOR APPROVAL** | Frozen protocol specified in §6.2 below. |
| **Gate G05 (Reproduction)** | **N/A** (empirical) / **PASS** (Google Polyline spec parity) | Optional Newson–Krumm HMM map matching remains disabled and outside WP-16 scope. |
| **Gate G06 (Independent Eval)** | **BLOCKED** | Zero labeled accept/reject workouts for `Verified` FAR/FRR calibration; Z3 protected holdout empty. |
| **Gate G07 (Adoption)** | **NOT RUN** | Gated behind G04 approval, P5 closure, and supervisor decisions D1–D3 (§4.4). |
| **Gate G08 (Runtime/Device)** | **FAIL (Global) / BLOCKED (Device)** | 3 missing iPhone DB/archive fixtures (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`, `inspect_backups_test.dart`); local HTTP/Postgres SQL tests + real transport/restart/F13 pending. |
| **Gate G09 (Traceability)** | **READY (Candidate Rows)** | Proposed `CT-WP16-001`..`CT-WP16-008` in §7 for orchestrator consolidation. |

### 6.2 Proposed Frozen WP-16 G04 Protocol (For Scientific Supervisor Review)

**Protocol ID:** `WP16-G04-v1` (pinned baseline `dc59883` / runtime `965f9c1`; zero production edits authorized until G04 + P5 closure verdicts are recorded).

#### Arm 1 — Deterministic Contract & 3-Case Step-Only Regression Lock (B01/B02, FIXED)
- **Inputs:** Frozen [wp14_contract_fixture_20261201.json](wp14_contract_fixture_20261201.json) (23 Record cases) + 6 EC-14A future-ingress fixtures ([wp14_future_ingress_fixture_20261201.json](wp14_future_ingress_fixture_20261201.json)) + 3 step-service fixtures ([wp14_step_service_fixture_20261201.json](wp14_step_service_fixture_20261201.json)).
- **Checks (exact equality at stored precision):**
  - Lock all 3 v1 step-only rejections (`W14-counter-order-walking`, `W14-counter-order-running`, `W14-wall-reversal-walking`) asserting: `canonical.distanceKm === 0`, `reconciliation.selected === false`, `reconciliation.reason === 'mixed_or_step_claim_not_corroborated_archive_preserved'`, `reconciliation.server_raw_distance_km === 0`, and `client_research_result_json.distance_km` preserved verbatim.
  - Explicitly separate claim-stripped indoor fallback (`client_reported_indoor_unreplayed`) as a distinct diagnostic arm, never scored as raw GPS truth.
  - If Supervisor approves Decision D1 Option B for v2 coverage payloads, add a **separate** v2 fixture arm leaving all v1 regression locks untouched.

#### Arm 2 — Public Route Saved-Distance Custody & Parity (B04, FIXED)
- **Inputs:** Exact pinned 28 routes (24 primary: 10 TU Wien Walking, 10 TU Wien Cycling phase+code, 4 PedROAM; plus 4 Cycling phase-only sensitivity) with SHA-256 preflight matching [wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json) `canonical_worker.pinned_28`.
- **Acceptance:** `24/24` + `4/4` exact `client_saved_m === canonical_m`, exact `steps` and `duration_sec`, `workout_validity_status ∈ {"partial", "unverified"}` (never falsely `"verified"` on unreplayed v1 claims), Cycling `steps === 0`. Report `raw_audit_m` separately as an independent estimand.

#### Arm 3 — Google Encoded Polyline Specification & Display-Only Isolation (B01/B04/B06, FIXED)
- **Inputs:**
  1. Official Google vector `[(38.5, -120.2), (40.7, -120.95), (43.252, -126.453)]` (precision 5) + boundary vectors (empty, 1-point, poles/antimeridian `±90 / ±180`, negative deltas, half-step tie points, precision 5 vs precision 6).
  2. Pinned 14 segments / 2,228 points public replay routes (`test/polyline_local_cache_public_benchmark_test.dart` with pinned Google reference JSON).
- **Acceptance (FIXED):** Byte-identical encoding to Google reference at precision 5 and precision 6; per-axis decode error $\le 0.5 \times 10^{-p}\text{ deg}$ (subject to documented `.round()` tie rule); 2D Haversine error $< 0.079\text{ m}$ at precision 6 (reconfirming `0.074 m` on 2,228 points); zero change to `WorkoutSession.distanceKm`, `caloriesKcal`, `client_research_result_json`, or unconfirmed (`!hasFinalServerVerdict`) cache rows.

#### Arm 4 — Offline Sync, Retry, Idempotency & Edge-Case Harness (B01/B05, FIXED)
- **Scope:** Real temporary macOS Isar (`default.isar`, `relaxedDurability: false`) + real SQLite (`fitness_app.db` v6) + deterministic mock Supabase transport (extending `recording_durability_test.dart`, `workout_repository_sync_ownership_test.dart`, `raw_tracking_upload_lifecycle_test.dart`, `pending_workout_sync_store_test.dart`, `local_db_instance_recovery_test.dart`).
- **New Deterministic Fault-Injection Scenarios to Freeze Before Execution:**
  1. **Out-of-order raw GPS timestamp during live memory flush (Gap S2):** Verify whether `markGpsPointsAsSyncedForSession(upToTimestamp:)` drops or prematurely marks an out-of-order point; document baseline behavior before any fix.
  2. **Partial upload interruption:** `saveSessionRemote` succeeds, raw GPS chunk 2 fails mid-flight, reconnect retries identical chunk 1 + chunk 2 → verify `ignoreDuplicates` idempotency, zero duplicate rows, `enqueueProcessing` runs only after full raw drain, `isSynced` flips `true` only once.
  3. **Duplicate finalize / retry race:** Double `stopWorkout`, concurrent `syncPendingData`, `23505` job-race handling, and cross-account sign-out/sign-in isolation.
  4. **Checkpoint vs Finalized precedence & salvage:** 5 s checkpoint + pause checkpoint → crash simulation → explicit recovery vs discard; corrupted `default.isar` backup preservation & empty-destination salvage.
  5. **Latency instrumentation (B07, PROVISIONAL host-only diagnostic):** Record p50/p95/max wall times for `finalize()`, `drainLocalWrites()`, `LocalDB.saveSession()`, and `cacheConfirmedFilteredRoute()` across 100/1,000/3,000-point synthetic traces (explicitly labeled host macOS timing, not iPhone budgets).

#### Arm 5 — Local HTTP / Deno Worker & PostgreSQL Trigger Integration (B05, FIXED Local QA)
- **Scope:**
  1. Execute full Deno test suite (`deno test` across `backend/supabase/functions/`, baseline 53 tests) plus local HTTP `handleRequest` dispatch tests verifying HMAC-SHA256 auth, `dispatch_nonce` single-use claim, `incompleteRawEvidence` deferral (`awaiting_raw_gps_upload` / `awaiting_raw_step_upload`), and 3-attempt exhaustion.
  2. If local Supabase/Postgres Docker runtime is available in the execution environment, execute all 6 existing SQL verification tests (`backend/supabase/tests/*.sql`: `database_rls_test.sql`, `scientific_client_result_test.sql`, `server_authority_test.sql`, `route_pending_lifecycle_test.sql`, `interrupted_workout_test.sql`, `recovery_verification_test.sql`). If Docker/Supabase CLI is unavailable in the host environment, record this sub-arm explicitly as **BLOCKED (no local Postgres runtime)** rather than fabricating pass counts.

#### Explicitly BLOCKED Items Retained in WP-16 G04
1. **`Verified` FAR/FRR Empirical Calibration (G06):** **BLOCKED** — no labeled dataset of legitimate vs anomalous/cheated workouts exists.
2. **Physical iPhone Isar DB & Backup Fixtures (G08):** **BLOCKED** — `test/isar_device_verification_test.dart`, `test/inspect_live_iphone_test.dart`, and `test/inspect_backups_test.dart` remain failing/blocked pending non-public device pulls (never removed or weakened).
3. **Hosted Supabase Production Dispatch & Physical iPhone Offline/Reconnect (P8 F13):** **BLOCKED / DEFERRED TO P8** — requires deployed Edge Functions, Vault secrets, `pg_cron`, and physical iPhone R03 Cycling F13 outing.

---

## 7. Proposed Citation Matrix Updates (`CT-WP16-*`)

The following candidate rows follow the exact schema of [SCIENTIFIC_CITATION_APPLICATION_MATRIX.md](SCIENTIFIC_CITATION_APPLICATION_MATRIX.md) (§2 & §4) for orchestrator review and consolidation. **This report does not edit `SCIENTIFIC_CITATION_APPLICATION_MATRIX.md` directly.**

All Aetron implementation locators below are pinned at `dc59883a5697b4ad0aa61350bed90cf98bcf5303` (runtime code pin `965f9c10da79d72a75ccc040bd2b8f1cb9772a81`).

| Trace ID | Source & Exact Locator (Verified / Status) | Scientific / Engineering Meaning & Fidelity | Aetron Business Application, Code Pin & Caller | Benchmark, Evidence & Thesis Disposition |
|---|---|---|---|---|
| **CT-WP16-001** | Google Maps Platform, *Encoded Polyline Algorithm Format*, official specification URL `https://developers.google.com/maps/documentation/utilities/polylinealgorithm` (accessed 2026-12-01). Canonical precision-5 vector `[(38.5, -120.2), (40.7, -120.95), (43.252, -126.453)]` → `_p~iF~ps\|U_ulLnnqC_mqNvxq`@`. Thesis bibliography key: **PENDING** (absent from `docs/thesis_overleaf/references.bib`). | Lossy signed-delta 5-bit ASCII(+63) polyline quantization at factor $10^p$. Max per-axis error $\le 0.5 \times 10^{-p}\text{ deg}$ ($\approx 0.0557\text{ m}$/axis, $\le 0.0787\text{ m}$ 2D equator diagonal at $p=6$). **Fidelity: L2** (faithful codec port; `precision = 6` display-cache policy is Aetron engineering). | Compact local cache of server-confirmed display routes ONLY. [`PolylineCompressionService`](../../lib/features/workout/domain/services/polyline_compression_service.dart#L45-L222) called exclusively by [`LocalWorkout.cacheConfirmedFilteredRoute`](../../lib/features/workout/data/local/schema/local_workout.dart#L77-L139) inside [`LocalDB.syncRemoteSessions`](../../lib/features/workout/data/local/local_db.dart#L629-L631) when `hasFinalServerVerdict` is true. Never affects metrics or raw archive. | Y/Y′: official Google vector parity PASS ([test](../../test/polyline_compression_service_test.dart#L9-L30)). Z1/Z2: 14 segments / 2,228 points exact precision-6 match, max error 0.074 m, ~94% reduction ([P0 replay](P0_BASELINE_REPLAY_20261130.md#L36), [benchmark](../../test/polyline_local_cache_public_benchmark_test.dart#L11-L85)). Ch. 3/4 planned (add bibliography key). |
| **CT-WP16-002** | Aetron engineering persistence & local-storage contract (no paper DOI). Tool refs in `references.bib`: `isar2024database` (L453–458), `supabase2024backend` (L460–465). | Strict dual-store ownership separation: Isar (`relaxedDurability: false`) owns workouts + raw GPS/step telemetry; SQLite v6 owns `user_profile` + delete tombstones (`pending_workout_sync_operations`). **Fidelity: L3** (engineering contract). | Crash-resilient offline durability, snapshot-checked sync acknowledgement, and tenant isolation. [`LocalDB`](../../lib/features/workout/data/local/local_db.dart#L16-L1036), [`DatabaseHelper`](../../lib/core/storage/database_helper.dart#L4-L135), [`PendingWorkoutSyncStore`](../../lib/features/workout/data/local/pending_workout_sync_store.dart#L85-L198), [`RecordingPersistence`](../../lib/features/workout/presentation/screens/record/workout_session_lifecycle.dart#L6-L54). | Scoped host Isar/SQLite/sync suites pass ([LOCAL_STORAGE_RELIABILITY_20261119.md](LOCAL_STORAGE_RELIABILITY_20261119.md)). 3 physical iPhone DB/archive tests remain **BLOCKED** (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`, `inspect_backups_test.dart`). Ch. 3/5 system design & limitations (`isar2024database`). |
| **CT-WP16-003** | Aetron engineering recorded-distance ownership & finalizer policy (no paper DOI). Extends CT-WP05-010 and CT-WP14-009. | Separates client archived scientific claim (`client_research_result_json` v1), canonical server result (`workout_sessions`), and independent raw audit (`server_raw_distance_km`, `workout_segment_audits`). **Fidelity: L3** (engineering contract). | Finalizer policy selection (`recorded_gps_distance`, `live_step_distance_only`, `segmented_gps_plus_step_distance`) and worker reconciliation. [`WorkoutSessionFinalizer.finalize`](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart#L149-L366), [`WorkoutRemoteDataSource.buildResearchResult`](../../lib/features/workout/data/datasources/remote/workout_remote_datasource.dart#L77-L107), [`reconcileClientResearch`](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L766-L1036). | 24/24 primary + 4/4 Cycling-sensitivity public GPS routes preserve exact client km (`wp14_closure_evidence_20261201.json`); 20/23 WP-14 strict replay exact distance; 53/53 Deno tests pass. Persistence equality does NOT prove measurement accuracy. Ch. 3/5 engineering. |
| **CT-WP16-004** | Aetron engineering pure step-only reconciliation & legacy indoor pass-through boundary (no paper DOI). Extends CT-WP14-009. | Worker v1 `live_step_distance_only` requires `raw.movingTimeSec > 0` and `dist_m / raw.movingTimeSec <= maxExpectedSpeedMs` (`3.0` walk / `7.2` run m/s), whereas claim-stripped indoor rows enter legacy `client_reported_indoor_unreplayed` pass-through. **Fidelity: L3** (engineering contract; contract paradox documented). | Diagnoses all 3 WP-14 step-only rejections (`W14-counter-order-walking` at L887; `W14-counter-order-running` & `W14-wall-reversal-walking` at L888) vs legacy indoor branch ([`computeCanonicalMetrics` L542–621](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L542-L621), [`reconcileClientResearch` L870–944](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L870-L944)). | Verified in [wp14_closure_evidence_20261201.json](wp14_closure_evidence_20261201.json) (`strict_23` items 6, 13, 22) and [wp14_record_worker_replay.ts](../../tooling/benchmark/wp14_record_worker_replay.ts#L18-L27). Preserved as regression lock pending supervisor decision D1 (§4.4). Ch. 5 limitations. |
| **CT-WP16-005** | Aetron engineering offline sync, idempotency & server-authority database contract (no paper DOI). Tool ref: `supabase2024backend` (`references.bib` L460–465). | Client UUID v4, composite raw dedup keys, single-active-job unique index, completed-job insert guard, BEFORE triggers stripping forged audit fields, and HMAC-SHA256 `dispatch_nonce` job claiming. **Fidelity: L3** (engineering contract). | [`WorkoutRepositoryImpl.syncPendingData`](../../lib/features/workout/data/repositories/workout_repository_impl.dart#L279-L523), [`RawTrackingRemoteDataSource`](../../lib/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart#L84-L125), [`WorkoutProcessingRemoteDataSource`](../../lib/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart#L53-L169), [202607040002](../../backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql), [202611180001](../../backend/supabase/migrations/202611180001_scientific_client_result.sql), [202611200001](../../backend/supabase/migrations/202611200001_bound_workout_dispatch_and_cron_history.sql), [202611200003](../../backend/supabase/migrations/202611200003_server_authority.sql). | Host mock-transport tests pass; live Postgres SQL tests (`backend/supabase/tests/*.sql`), hosted `pg_cron`/`pg_net` dispatch, and P8 physical iPhone F13 offline/reconnect remain pending. Gap S2 (`upToTimestamp` out-of-order sync mark) flagged for G04. Ch. 3/5 (`supabase2024backend`). |
| **CT-WP16-006** | Aetron engineering `Verified` / `Partial` / `Unverified` audit heuristic (no calibration paper DOI; Cycling 20 m/s point-outlier screen cites Bergman & Oksanen 2016, *Trans. GIS* 20(6):848–868, DOI `10.1111/tgis.12192` — metadata/context verified, Wiley full text paywalled; spike-screen cites Gupte et al. 2022, *J. Animal Ecology* 91(2):287–307, DOI `10.1111/1365-2656.13610` — OA verified). | Rule-based segment/gap validity classification (`suspiciousRatio > 0.10/0.30`, `gapRatio >= 0.12/0.35`, `1% + 1 m` reconciliation tolerance). v1 `recorded_gps_distance` capped at `partial`; step-only always `unverified`. **Fidelity: L0** for `Verified` calibration (uncalibrated thresholds). | Client: [`WorkoutTrackingEngine.analyzeGpsWorkout`](../../lib/features/workout/domain/services/workout_tracking_engine.dart#L1009-L1058); Server: [`computeCanonicalMetrics` L682–690](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L682-L690), [`reconcileClientResearch` L841–845, L931, L1023](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L841-L845), [`classifySegmentAudit` L1547–1648](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1547-L1648). | G06 **BLOCKED**: zero labeled accept/reject workouts; FAR/FRR unknown. Audit label strictly separated from measurement accuracy. Ch. 3/5 explicit limitation (no accuracy or anti-cheat efficacy claim). |
| **CT-WP16-007** | Aetron engineering route-matching deferral & P03 display-only archive contract (no paper DOI; optional Newson & Krumm 2009 HMM map matching `10.1145/1653771.1653818` is disabled in production). | Unreplayed P03 reconstruction stays archived in `client_research_result_json`; `route-correction-worker` skips scientific rows and has no verified map-matching adapter (`stub` disabled); DB trigger normalizes stale `pending` status to `not_requested`. **Fidelity: L3** (engineering isolation). | [`route-correction-worker/index.ts` L124–150](../../backend/supabase/functions/route-correction-worker/index.ts#L124-L150), [`normalize_finalized_route_pending`](../../backend/supabase/migrations/202611200005_route_pending_lifecycle.sql#L5-L62), [`persistMetrics` L427–431](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L427-L431). | Worker unit tests verify `reconstructedRouteJson == []` and `routeMatchStatus == 'not_requested'` (`index_test.ts` L597–620). Optional map matching requires a distinct gate outside WP-16. Ch. 3/5 engineering. |
| **CT-WP16-008** | Aetron engineering presentation consistency audit (no paper DOI). Coordinates with WP-15. | Identifies client UI display fallbacks that conflict with explicit unknown-coverage semantics (`movingTimeSec == 0 → totalDurationSec`; `!usesRecordedGpsDistance && kcal <= 0 → dist * 62`; `displayDistanceKm` vs `distanceKm`; unused `validityFlag` in Summary Hero). **Fidelity: L3** (read-only audit finding). | [`KineticDetailsTelemetryListCard` L53–62, L117–122](../../lib/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart#L53-L122), [`WorkoutDistanceDisplay.displayDistanceKm`](../../lib/features/workout/domain/services/scientific_result_metadata.dart#L111-L119), [`KineticSummaryHeroDistance` L13, L99–169](../../lib/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart#L13-L169). | Source-verified at `dc59883`; remediation deferred pending P6 WP-15/16 joint review and owner approval (Decision D3, §4.4). Ch. 5 engineering audit. |
