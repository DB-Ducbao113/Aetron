# Aetron — Clean Code, SOLID and architecture audit

Audit date: 2026-12-08. Canonical product branch: `integration/final-system-rc`.
Audited pre-refactor baseline: `f46b4b108f959c2d564caa05ee1b261fa0780a61`.
Audited final product implementation: `9799bc11` (contains `9b690450`
Flutter refactors), preceded by `825a8bac` architecture tools and
`cb3d44e6` test fixture checkpoint. An additional follow-up test harness
refinement and documentation commit complete this audit; these touch no
production measurement algorithms.
No production deployment or Field RC replacement is authorized by this audit.

## Scope and evidence

The source-inventory tool (`tooling/architecture/run_checks.py`) parsed 324 Dart
source files, excluding 13 generated files and four model weight tables from its
handwritten-file measure (307 measured files, 83,350 token-bearing lines).
It discovered 1,234 internal directive edges, 58 provider declarations, 395
provider references, 634 classes and 2,771 functions. These are automated
structural measurements, not proof of manual review of every file.
The scan covers `lib/`; it does not cover every native, SQL, TypeScript, Flutter
test or generated file. Dart AST decision-complexity is a structural approximation,
not a formally calibrated cognitive-complexity metric.

Source-derived outputs:
`build/architecture-audit/{metrics.json,dependency_graph.json,provider_graph.json,module_dependencies.mmd,provider_dependencies.mmd,source_inventory.json}`.
The complete module and provider Mermaid graphs are also retained at
`docs/integration/architecture/`. Recreate them with
`python3 tooling/architecture/run_checks.py`. See
[the canonical source-derived architecture map](ARCHITECTURE_SOURCE_MAP.md)
for system context, container, component, recording lifecycle, scientific,
sync and backend diagrams with specific source anchors.
The source-controlled architecture checker includes negative tests for
domain/presentation edges, core/screens, shared/feature exceptions, duplicate
providers and provider/import cycles.

## Implemented architecture

Entry points: `lib/main.dart`, `lib/app/app.dart`; alternative experimental
entry points are under `lib/dev/`. Riverpod composes application state and
feature providers. Presentation features under `lib/features/*/presentation`
consume domain contracts and data-backed providers. Workout measurement and
policy reside under `lib/features/workout/domain`; local and remote repositories
under `lib/features/workout/data` coordinate persisted workout records.
Platform, auth and notification integration are concentrated partly in `lib/core`
and partly in feature presentation. Backend execution resides under
`backend/supabase/functions`, with PostgreSQL schema under `backend/database`.

```mermaid
flowchart TD
  P[Flutter UI and Riverpod providers] --> O[Recording orchestration]
  O --> S[Sensor acquisition and validation]
  S --> M[GNSS / AEKF / step measurement]
  M --> L[Canonical distance and evidence ledger]
  L --> F[Session finalizer]
  F --> R[Workout repository]
  R --> I[(Isar local workouts and evidence)]
  R --> C[Supabase upload and synchronization]
  C --> W[Backend finalize and route worker]
  I --> H[History / Analytics / Calendar / Summary]
  W --> C
```

The diagram is a conceptual map of the identified runtime components, not proof
that every arrow executes in every workout mode. The exact source-derived module
and provider import graphs are saved as Mermaid files in the generated artifacts.
The system context is smartphone/OS sensors, local database, authenticated cloud
service, backend workers and workout consumers. The main container boundary
is Flutter versus Supabase/PostgreSQL.

### Recording, measurement and sync ownership

Workout capture and finalization are orchestrated from
`lib/features/workout/presentation/screens/record/record_providers.dart`,
with finalization in
`lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:44`.
`lib/features/workout/domain/services/workout_tracking_engine.dart:138` owns
tracking calculations; `gps_pipeline.dart` owns GPS pipeline state.
`workout_eligibility.dart:127` owns eligibility policy, not recorded distance.
`lib/features/workout/domain/repositories/workout_repository.dart:3`
defines workout persistence operations; its implementation lives under data.
The client retains local workout custody and uploads evidence to Supabase.
Server finalization and route correction use separate backend workers.
Numeric invariance is established only for the tested scenarios; field-device
behavior remains a separate acceptance stage.

## Confirmed findings and prioritized remediation

| Severity | Evidence | Impact / risk | Remediation and effort |
| --- | --- | --- | --- |
| High, fixed | `.github/workflows/ci.yml` invokes `tooling/architecture/run_checks.py`, while the prior `.gitignore:105` ignored `/tooling/*`; none of these scripts was tracked | Clean CI checkouts lacked the invoked command, blocking verification | Allowed and committed the five architecture tool files at `825a8bac`; low |
| High, fixed | Baseline core notification service imported four feature screens/providers; GPS domain imported a presentation session state | Inverted dependencies, untestable notification delivery and one large cross-layer cycle | Injected notification navigation at app composition, relocated GPS gap model into domain |
| Medium, fixed | Baseline `calendar_screen.dart` ↔ `kinetic_history_range_tabs.dart` and `aetron_ui.dart` ↔ shared buttons/cards/states | Two local presentation import cycles | Extracted `history_range.dart` and `aetron_tokens.dart` |
| Medium | `metrics.json#importCycles` identifies 17 presentation files in one strongly connected component, including `auth_wrapper.dart`, `main_shell.dart` and `record_screen.dart` | Navigation dependencies are hard to isolate in tests; import graph is cyclic | Preserve existing navigation until scoped routing seams can be introduced; medium |
| Medium | `measurement_coverage_contract.dart:1197` `parseMeasurementCoverage`: 726 body lines, estimated 118 decisions | Format contract changes are difficult to review; possible regression risk | Extract cohesive validation stages with golden evidence tests; medium/high |
| Medium, improved | `workout_session_finalizer.dart:44` `finalize`: baseline 587 body lines, 20 parameters, 3 booleans, estimated 107 decisions | Coupled lifecycle and canonical metric construction; substantial regression surface | Extracted optional preprocessing/reconstruction helpers without changing metrics; 539 body lines and estimated 100 decisions remain. Contract input redesign requires a separate, evidence-backed change; medium/high |
| Medium | `record_screen.dart:677` `build`: 620 body lines, estimated 46 decisions | Presentation change and rebuild reasoning become difficult | Extract stable view sections after UI golden/widget coverage; medium |
| Medium | `lib/features/profile/presentation/widgets/edit_display_name_sheet.dart:42-72`, `lib/features/onboarding/presentation/screens/welcome_screen.dart:28` access `Supabase.instance` directly | Auth infrastructure tied to widget tests and lifecycle | Move selected calls into existing auth/profile services as localized follow-up; medium |
| Low/uncertain | `metrics.json#unreachedFromMain` lists scientific research alternatives and workout AI modules | Could mean dormant experimentation or indirect/dynamic entry; no deletion justified | Validate actual callers and alternative entry points before pruning; medium |
| Medium | `ios/RunnerTests/RunnerTests.swift:6-11` currently tests only an example | Simulator test target compiles, but native behavior lacks meaningful assertions | Add platform-native permission/sensor lifecycle tests with device or simulator fixtures; medium |
| Medium | `workout_session_finalizer.dart` has an experimental unsupported-activity fallback that can derive distance from filtered geometry | Future activity extension could unintentionally confer measurement authority on display geometry | Preserve current supported walking/running/cycling policy; require explicit source-arbitration contract before extension; medium |
| Low | Flutter Android build warns that AGP 8.11.1 and Kotlin 2.2.20 support will be dropped in a future Flutter release | Future toolchain upgrades can break Android builds | Upgrade dependencies in a separately validated toolchain change, not as an audit-only refactor |

The navigation cycle has an **explicit narrow exception** in
`tooling/architecture/boundary_exceptions.json`; new nodes and edges in that
cycle are rejected. This exception documents debt, rather than declaring the
dependency graph acyclic. The same checker restricts recognized feature imports
from shared components. File/line references are evidence at the audited snapshot;
line positions can shift after refactors.

## SOLID and quality assessments

| Dimension | Status | Basis |
| --- | --- | --- |
| Clean Code | PARTIAL | Quantified long methods and concentrated branch complexity |
| Single Responsibility | PARTIAL | Finalizer and record UI each manage broad sets of concerns |
| Open/Closed | PARTIAL | Multiple measurement implementations exist; extension seams not behaviorally proven |
| Liskov Substitution | NOT VERIFIED | No full substitutability matrix for repository/sensor implementations |
| Interface Segregation | PARTIAL | Workout repository is broad; consumer-specific contracts not audited exhaustively |
| Dependency Inversion | PARTIAL | Repository interface exists, but presentation reads Supabase concretely in several places |
| Modularity | PARTIAL | Feature boundaries are measurable; cross-feature navigation cycle remains |
| Architectural integrity | PARTIAL | Checker finds zero violations of its existing rules; a documented cycle persists |
| Maintainability | PARTIAL | Large stateful functions and indirect dependencies increase change cost |
| Extensibility | PARTIAL | Distinct science components exist; adding new sources has not been exhaustively tested |
| Testability | PARTIAL | Architecture negative controls pass, but runtime and integration coverage remain to be verified |

These statuses are evidence-scoped and not numerical grades. The source graph
confirms positive DIP improvements, but direct infrastructure access and a
broad finalizer still prevent a blanket Clean Architecture PASS.

## Reproducible before-and-after indicators

The original `f46b4b10` `lib/` tree was extracted into
`build/architecture-audit/baseline-src` using `git archive` and analyzed
with **the same AST inventory and checker implementation** as the refactor,
with identical pinned navigation exceptions. The original tree was not edited.

| Structural measure | Before (`f46b4b10`) | Refactored source | Difference |
| --- | ---: | ---: | ---: |
| All Dart files | 320 | 324 | +4 |
| Handwritten measured files | 303 | 307 | +4 |
| Token-bearing lines | 83,311 | 83,350 | +39 |
| Function bodies | 2,767 | 2,771 | +4 |
| Classes | 634 | 634 | 0 |
| Provider declarations | 58 | 58 | 0 |
| Provider references | 393 | 395 | +2 |
| Internal directive edges | 1,224 | 1,234 | +10 |
| Strongly connected import components | 3 | 1 | -2 |
| Boundary violations under identical rules | 8 | 0 | -8 |
| `WorkoutSessionFinalizer.finalize` body lines | 587 | 539 | -48 |
| Estimated finalizer decision complexity | 107 | 100 | -7 |

The increased file count comes from explicitly named composition/model/token
files, not a wholesale architecture rewrite. Complexity figures are AST-based
decision counts and must not be interpreted as universal quality scores.

## Refactoring and verification log

Refactors reviewed and exercised on the product worktree include: GPS gap
model moved into domain (no domain → presentation import), notification
delivery separated from navigation through the app composition root,
profile/insight datasource dependency injection, history range and shared
UI token extractions, unused Flutter package removals, backend response/hash
deduplication and route-correction stub pruning. A separate review restored
the `workout_id` and `job_id` response fields from the route worker
to preserve its existing HTTP response contract. Optional trajectory
preprocessing and reconstruction were extracted from the finalizer into
small helpers, with the same guards, method selection and failure fallback.
Every claim is limited to verified source paths and tests; none asserts
unmeasured accuracy improvement.

Observed architecture tool result: 324 sources / 307 handwritten measured;
one permitted navigation SCC, zero violations under existing rules; 14/14
architecture negative-control tests pass. `flutter analyze --no-pub` passes.

The initial full Flutter regression with `flutter test --exclude-tags external-data`
reported **1,462 passed, 6 skipped and 1 failed**, exit code 1. The failing case was
`test/workout_list_refresh_ordering_test.dart:133-165`,
`unavailable raw custody preserves history but withholds credit`.
The focused rerun reproduces `Bad state: No element` at line 157 when
`workoutListProvider` remains empty; test logs also show
`MissingPluginException` for `getApplicationDocumentsDirectory`. The
provider's raw-custody fallback in
`lib/features/workout/presentation/providers/workout_providers.dart:175-223`
adds asynchronous stages. A temporary increase in `pumpEventQueue` iterations
removed the symptom, but the test remained timing-dependent. The final harness
uses a `ProviderContainer.listen` observer and awaits the specific expected
workout state; the global flush count is back to its prior value. All **19**
tests in that file passed after the deterministic observer change. No
eligibility or production measurement logic was changed.
After the finalizer extraction, **67 focused scientific/finalization
tests passed**. The complete Flutter regression was then rerun:
**1,463 passed, six skipped, zero failed, exit code 0**.

Backend verification used Deno **2.9.7**, with 233/233 unit and contract
tests passing and all function entry points passing `deno check`.
The isolated Supabase local QA database passed **eight** SQL integration
scripts, all using `BEGIN`/`ROLLBACK`; raw tracking schema contract
passed 10/10 tests under Node 20. The local backend HTTP E2E passed account
isolation, auth recovery callback restrictions, workout creation, GPS retries,
worker signed replay rejection, raw-evidence authority, AI fallback/cache,
and recovery-code replay controls. The tests used disposable local accounts,
not a hosted production database.

Native iOS `xcodebuild test` succeeded after the refactor on an iOS 26.5
simulator for the `RunnerTests` target. The native target contains only
`testExample`, so this verifies build/test integration, **not** actual
device step custody or background survival. `flutter build apk --debug
--no-pub` produced a successful Android debug APK; it is a build check,
not an Android instrumentation run. A Docker image rebuilt from the modified
route-worker Dockerfile successfully. Android/iOS on-device background
reliability, battery behavior and physical measurement accuracy remain
distinct verification gaps.
The previous reported 1,480-pass/two-failure/25-skip baseline is a
historical claim, not the current result.
Do not conceal missing original Isar/backup evidence or convert unavailable data
to passes.

## Decisions and evolution

Retain Riverpod and the established local-first repository model. Preserve
original sensor evidence, canonical distance, eligibility attribution and
display-route independence. Do not use display geometry as measurement truth.
Keep scientific strategies independently testable and document changes to units,
configuration or source provenance. New sensors and experiments should enter
through the existing measurement and source-arbitration seams after behaviorally
equivalent replay checks. The existing navigation cycle is a documented temporary
exception, not an architectural target.

## Test architecture findings

The Flutter unit and widget suite exercises Riverpod owner transitions, local
workout reconciliation, GPS/step distance invariants, route visualization,
recording finalization and eligibility. Scientific finalizer branches have
focused integration tests; the 67 focused tests passed after helper extraction.
Architecture negative controls intentionally inject invalid dependency edges
and cycles and verify that CI rejects them. Database SQL assertions use
transaction rollback against an isolated local QA database. Deno tests verify
policy and calculation behavior without a hosted service.

These test designs are more informative than the raw test count alone.
The remaining six Flutter skips are not silently counted as passes. An
original database/backup-evidence path cannot be fabricated by synthetic
fixtures. Native test quality is weak (placeholder iOS test, no verified
Android instrumentation test) and has been identified separately above.

## Release status

Field RC build 3 remains the installed physical-iPhone reference.
Flutter runtime and backend source at the audited implementation revision
`9799bc11` differ from `f46b4b10`, so a **new signed field build and iPhone
reinstall are required before field acceptance**. The Android debug APK and
the iOS simulator test do not replace physical field verification. No app
was installed on the owner's field iPhone, no production deployment or
`main` merge was performed. Production release hold remains active.
The final audited implementation commit is `9799bc11`; the complete audit
documentation and deterministic test harness are committed in follow-up
reviewable changes.
