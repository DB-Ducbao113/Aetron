# Locked Architecture Audit — Phase 01

**Baseline:** `dev@acd0e2431900ed7a94525ef293946c8971bda105`. Normative references: [`FINAL_TRACKING_ARCHITECTURE.md`](../research/FINAL_TRACKING_ARCHITECTURE.md), [`FINAL_SELECTED_ALGORITHMS.md`](../research/FINAL_SELECTED_ALGORITHMS.md), [`ALGORITHM_AND_CODE_MAP.md`](../research/ALGORITHM_AND_CODE_MAP.md). This is a source-structure audit; no runtime changes or benchmark executions occurred.

## Effective execution graph

```mermaid
flowchart TD
  S[Android / iOS GNSS, native pedometer, motion] --> A[Acquisition, timestamp and GPS admission]
  A --> P[Activity-specific GPS method]
  S --> E[Temporal Indoor / Outdoor / Uncertain advice]
  S --> N[Native step and iOS metre capture]
  E --> R[Shared pedestrian AdaptiveSourceArbiter]
  P --> R
  N --> R
  R --> L[AdaptiveDistanceLedger: exclusive interval credit]
  L --> W[WorkoutSessionNotifier + finalizer]
  W --> I[Local Isar: completed session + raw evidence]
  I --> C[Remote sync and canonical worker]
  I --> U[History, summary, analytics, calendar]
  C --> U
```

Walking GPS: `CaramaschiWalkingFilter`; Running GPS: `AdaptiveIirRunningSpeed`; Cycling GPS uses `WorkoutTrackingEngine.evaluateGpsUpdate` with cycle-specific admission and Haversine, bypassing pedestrian fallback and environment authority. Environment classification advises source eligibility; missing/conflicting evidence maps to `Uncertain`. Fresh suitable GPS remains primary for Walking/Running; iOS captured native metres are preferred when supported, otherwise appropriate native-step distance estimate. The adaptive ledger grants at most one source credit per captured interval; running speed integration must not simultaneously accumulate coordinate distance. These are the required locked architecture contracts.

## Source and responsibility findings

- `record_providers.dart` contains the live `WorkoutSessionNotifier`, sensor subscriptions, timers, fallback orchestration and completion/persistence logic; direct reads confirm selected `GpsSmoothingService.forActivity`, `AdaptiveSourceArbiter` and `AdaptiveDistanceLedger` are constructed in the notifier. This is a functional concentration and maintainability issue, not evidence that architecture is broken.
- `WorkoutRecordingCoordinator` tracks local raw GPS/step writes, retries failed durable writes and gates terminal save on `drainLocalWrites`. `WorkoutSessionNotifier.stop` saves the frozen finalization locally before transitioning to finished and initiating asynchronous remote sync; an uncommitted stop is retained for retry.
- `WorkoutRepositoryImpl` and `LocalDB` provide local and remote persistence. The same UUID must remain stable across Isar, raw uploads and deterministic worker; ownership checks and status transitions require focused checks on retries and account switches.
- Captured native distance and estimated step metres are exclusive. A missing supported scale remains `Unavailable`; do not inject fallback constants or silent zero as measured distance.
- UI display route is separate from authoritative distance. Different geometry must not recalculate canonical totals on Summary or Details.
- **Potential semantic mismatch:** `record_providers.dart` sets `trackingMode=indoor` when motion fallback is active even if the environment hint is Outdoor; `workout_session_finalizer.dart` serializes that mode. Source ownership and physical scene are distinct locked concepts. Reproduce the saved-session meaning before deciding whether a model/label change is required.

## Architecture decisions

| Concern | Audit disposition |
|---|---|
| Shared adaptive pedestrian engine | Preserve; implementation entrypoints present |
| Walking/Running activity-specific GPS methods | Preserve, retain published-vs-adapted coefficient attribution |
| Cycling GPS-only pathway | Preserve, no native step arbitration |
| Three-state environment with abstention | Preserve, verify missing data in physical conditions |
| Source ownership ledger | Preserve; focus on pauses, delayed captures and recovery |
| Canonical local/remote session identity | Preserve; verify retry, auth changes and background sync |
| Full architectural rewrite | Not justified by Phase 01 source evidence |

## Maintainability findings (lead independent static review)

`record_providers.dart` is **2,968 lines**, `record_screen.dart` **1,546 lines** and `workout_recording_coordinator.dart` **785 lines**, measured on this pinned checkout. Concentrated mutable subscriptions/timers and async stop/retry behavior merit targeted decomposition after functional failures are prioritized. The same file also combines UI state, sensor coordination, metric calculation and persistence orchestration. Breaking public state contracts prematurely would increase risk; isolate boundaries only after behavior is characterized. Generated Freezed/Isar `UnsupportedError` stubs are generated code and should not be misclassified as unresolved TODOs.

## Important mismatch against the uploaded pre-thesis

The earlier pre-thesis document describes confidence blending with α=0.34/0.52/0.72, default stride coefficients 0.43H/0.40H and 0.67H/0.62H, and a largely GPS-window-based indoor/outdoor classifier. The locked `dev` source instead selects Caramaschi Walking Kalman, Biernacki-inspired Running IIR, Pratama Walking fallback, Aetron RBDS Running fit and ten-epoch temporal magnetic/GPS rules with `Uncertain`. These are different generations; source and thesis claims must eventually be aligned on `report/thesis` after Phase 01, without rewriting the thesis now.
