# Aetron — source-derived architecture map

**Scope:** `integration/final-system-rc`, reviewed 2026-12-08 against
`f46b4b108f959c2d564caa05ee1b261fa0780a61` and the incremental
refactor recorded in `CLEAN_CODE_ARCHITECTURE_AUDIT.md`. The diagrams describe
implemented components and data ownership. They do not assert that an
experimental path or production deployment has been validated.

## System context

```mermaid
flowchart LR
  U[Workout user] --> A[Aetron mobile app]
  S[Phone GNSS and motion sensors] --> A
  A --> P[(On-device Isar and profile cache)]
  A <-->|Auth and sync| C[Supabase services]
  C --> D[(PostgreSQL workout and raw evidence)]
  D --> W[Deterministic and route workers]
  W --> D
```

The operating system provides GNSS and native step observations; the app runs
local measurement and offline storage. The cloud stores remote session records,
raw evidence and worker results. A standalone map-matching service is **not**
part of the verified production path.

Field RC4 adds a small native verification seam:
`ios/Runner/AetronPedometerDriver.swift` provides Core Motion observations
to the existing `AetronStepSensorPlugin` Method/Event Channels. A generation
guard prevents queued callbacks from a canceled session from reaching a later
subscriber. Six simulator XCTest cases cover the boundary; actual iPhone
background execution and sensor availability require field trials.

## Container and composition boundaries

```mermaid
flowchart TB
  subgraph App[Flutter mobile process]
    UI[Presentation screens and widgets]
    PR[Riverpod composition and recording controller]
    SC[Scientific sensor and workout services]
    RE[Repository and local/remote adapters]
    LO[(Isar local evidence)]
    UI --> PR --> SC
    PR --> RE --> LO
  end
  subgraph Cloud[Supabase backend]
    AU[Auth and API]
    DB[(PostgreSQL)]
    JO[Processing job dispatcher]
    DF[Deterministic finalizer]
    RC[Route correction fallback]
    AU --> DB
    DB --> JO --> DF --> DB
    JO --> RC --> DB
  end
  RE --> AU
```

Entry and composition roots: `lib/main.dart`, `lib/app/app.dart`,
`lib/core/providers/app_providers.dart`,
`lib/features/workout/providers/workout_providers_infra.dart`,
`lib/features/workout/presentation/screens/record/record_providers.dart`.
Feature presentation remains responsible for some direct Supabase Auth actions:
see the audit's dependency-inversion exceptions.

## Recording component diagram

```mermaid
flowchart TD
  P[Record provider] --> G[LocationTrackingService]
  P --> N[StepTrackingService and sensor adapters]
  G --> V[GPS validation and tracking engine]
  N --> M[Motion and step accounting]
  V --> L[AdaptiveDistanceLedger]
  M --> L
  L --> F[WorkoutSessionFinalizer]
  F --> R[WorkoutRepositoryImpl]
  R --> I[(LocalDB / Isar)]
  R --> X[Remote workout and raw data sources]
  V --> DR[Display route smoothing]
  DR --> MAP[Flutter map UI]
```

The principal code anchors are
`lib/core/services/location_tracking_service.dart`,
`lib/core/services/sensor/`,
`lib/features/workout/domain/services/workout_tracking_engine.dart`,
`lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart`,
`lib/features/workout/presentation/screens/record/workout_session_finalizer.dart`,
`lib/features/workout/data/repositories/workout_repository_impl.dart`, and
`lib/features/workout/data/local/local_db.dart`.

## Actual static dependency graphs

The following **complete generated graphs** were created from the AST source
inventory after the refactors, including import, export, part and conditional
directive edges. Node labels are modules/providers; arrows mean the **source
depends on the target**, not runtime sensor flow.

* [Complete module dependency graph](architecture/module_dependencies.mmd)
* [Complete Riverpod provider-reference graph](architecture/provider_dependencies.mmd)

The raw inventories, with path and line metadata for every observed directive,
are generated at `build/architecture-audit/dependency_graph.json` and
`build/architecture-audit/provider_graph.json` by:

```sh
python3 tooling/architecture/run_checks.py
```

Provider links are static `ref.read` and `ref.watch` observations. They are
not a complete runtime dependency trace and do not prove disposal behavior.
Generated `.g.dart` and `.freezed.dart` files are excluded from complexity
metrics to prevent source-generation inflation.

## Recording lifecycle

```mermaid
stateDiagram-v2
  [*] --> idle
  idle --> initializing: start
  initializing --> active: acquire and activate
  active --> paused: manual or automatic pause
  paused --> active: resume
  active --> stopping: stop
  paused --> stopping: stop
  stopping --> finished: finalize and persist
  initializing --> error: startup failure
  active --> error: unrecoverable failure
  error --> idle: reset
```

The state enum and transition helpers live in
`workout_session_state.dart` and `workout_session_lifecycle.dart`;
`record_providers.dart` orchestrates sensors, finalization, and persistence.
The graph shows the intended major transitions; it is not a proof that every
failure callback is exhaustively handled on both mobile operating systems.

## Scientific measurement pipeline and invariants

```mermaid
flowchart LR
  GPS[Raw GNSS observations] --> VA[Accuracy / time / motion validation]
  VA --> KF[GNSS correction and AEKF]
  KF --> GE[Accepted movement intervals]
  STEP[Native motion / step observations] --> AR[Motion validation and source arbitration]
  AR --> SE[Step-owned intervals]
  GE --> LE[Exclusive distance ledger]
  SE --> LE
  LE --> ME[Canonical metrics and measurement coverage]
  ME --> PE[Persisted session and raw evidence]
  VA --> VIEW[Display-only route cleanup]
  VIEW --> MAP[Map polylines]
  PE --> EL[Eligibility and achievement credit]
```

**Invariants under test:** GPS and step sources must not claim the same interval
twice; smoothing and map display cannot contribute another distance; eligibility
labels are distinct from recorded distance; missing raw evidence cannot fabricate
server credit. Key tests include
`test/adaptive_distance_accounting_test.dart`,
`test/adaptive_distance_ledger_test.dart`,
`test/scientific_result_integration_test.dart`,
`test/route_rendering_v2_test.dart`,
`test/workout_eligibility_test.dart`, and backend deterministic worker tests.

**Scope qualification:** The normal walking/running/cycling finalizer path
selects recorded distance before the experimental preprocessing fallback.
An optional fallback for unsupported outdoor activity labels still has a
legacy branch that selects processed/filtered route distance. Do not treat
that branch as a validated extension for new activity types until a new
scientific contract and regression are established.

## Persistence and synchronization

```mermaid
flowchart LR
  FIN[Finished WorkoutSession] --> LOCAL[(Isar local session)]
  RAW[GPS points and step intervals] --> LOCAL
  LOCAL --> Q[Pending local sync queue]
  Q --> UP[Raw telemetry batch / workout upsert]
  UP --> PG[(Supabase workout_sessions / raw tables)]
  PG --> JOB[Processing job]
  PG --> FETCH[Remote history fetch]
  FETCH --> MERGE[Owner-scoped local cache reconciliation]
  MERGE --> UI[History / Analytics / Calendar]
```

`WorkoutRepositoryImpl` coordinates client persistence and remote updates;
`WorkoutList` in `workout_providers.dart` merges owner-scoped local and remote
records, preserving unsynced evidence. Tests must cover account transitions,
reconnect, chunk retries, and late responses. The app's local history is the
available offline source. Cloud record status is evaluated separately from
local storage durability.

## Backend processing and authority

```mermaid
flowchart TD
  U[workouts-start / gps-track / workouts-end] --> DB[(Cloud workout and raw tables)]
  DB --> J[workout_processing_jobs]
  J --> DET[deterministic-finalize-worker]
  DET --> SUM[Revision-fenced metrics and eligibility]
  SUM --> DB
  J --> ROUTE[route-correction-worker]
  ROUTE --> FALL[Unmatched fallback only]
  FALL --> DB
  DB --> LOG[processing logs and segment audits]
```

Worker jobs are authorized through the shared dispatch contract and version/
nonce fences. The deterministic finalizer consumes persisted raw evidence and
updates canonical metrics and credit decisions. The route correction worker
reports fallback when there is no verified map-matching adapter; it cannot
award matched confidence by using identity geometry. Sources:
`backend/supabase/functions/deterministic-finalize-worker/`,
`backend/supabase/functions/route-correction-worker/`,
`backend/supabase/functions/_shared/workout_dispatch_auth.ts`,
`backend/supabase/migrations/`.

## State and data ownership

| Artifact / state | Authoritative owner | Consumers and rule |
| --- | --- | --- |
| GNSS fixes, native step observations | Sensor acquisition / raw evidence custody | Scientific pipeline and backend audit; retain raw identity |
| GPS and step interval decisions | Workout engine and source arbiter | Exclusive ledger; no double accounting |
| Live recording state | Record Riverpod controller | Screen subscribes; lifecycle governs transitions |
| Completed local workout | Isar via workout repository | Offline History, Analytics, Calendar and Details |
| Synced workout and processing status | Supabase workout records | Remote merge reconciles with pending local evidence |
| Server eligibility and achievement credit | Deterministic backend and server credit contract | UI renders status; cannot change source distance |
| Displayed route geometry | Route sanitizer / visualization | Map only; never write distance from a display path |
| Profile/body metrics | Profile repository and Supabase account | Calorie/stride inputs with explicit availability |

## Architectural decisions, exceptions and extension points

The project retains Riverpod, feature modules, local-first persistence, a
single workout repository contract, and scientific source arbitration.
Sensor adapters can be extended behind
`lib/core/services/sensor/step_sensor_adapter.dart`; experimental methods
must be validated independently before becoming active runtime dependencies.
New activity types require explicit eligibility, distance, environment and
measurement-contract coverage.

Known exceptions: the 17-node presentation navigation import cycle is pinned
to its **existing exact edges**; direct Supabase Auth actions exist in a limited
set of UI screens; shared UI adapters reference workout domain data. The
source checker permits the pinned import exceptions but rejects expansions.
These facts limit claims of strict Clean Architecture and remain tracked
technical debt. No production architecture is permanently frozen by these
decisions.
