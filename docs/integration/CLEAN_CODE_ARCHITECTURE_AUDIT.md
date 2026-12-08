# Aetron — Clean Code, SOLID and architecture audit

Audit date: 2026-12-08. Canonical product branch: `integration/final-system-rc`.
Audited baseline: `f46b4b108f959c2d564caa05ee1b261fa0780a61`.
The working tree contains additional uncommitted changes; any results below describe
the observed working tree, **not** a release or a committed revision. No production
deployment or Field RC replacement is authorized by this audit.

## Scope and evidence

The source-inventory tool (`tooling/architecture/run_checks.py`) parsed 324 Dart
source files, excluding 13 generated files and four model weight tables from its
handwritten-file measure (307 measured files, 83,330 token-bearing lines).
It discovered 1,234 internal directive edges, 58 provider declarations, 395
provider references, 634 classes and 2,769 functions. These are automated
structural measurements, not proof of manual review of every file.
The scan covers `lib/`; it does not cover every native, SQL, TypeScript, Flutter
test or generated file. Dart AST decision-complexity is a structural approximation,
not a formally calibrated cognitive-complexity metric.

Source-derived outputs:
`build/architecture-audit/{metrics.json,dependency_graph.json,provider_graph.json,module_dependencies.mmd,provider_dependencies.mmd,source_inventory.json}`.
Recreate them with `python3 tooling/architecture/run_checks.py`.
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
Independent numeric invariance and production field behavior are not established
by an architecture scan; preserved test coverage must be run to establish them.

## Confirmed findings and prioritized remediation

| Severity | Evidence | Impact / risk | Remediation and effort |
| --- | --- | --- | --- |
| High | `.github/workflows/ci.yml` invokes `tooling/architecture/run_checks.py`, while the prior `.gitignore:105` ignored `/tooling/*`; none of these scripts was tracked | Clean CI checkouts lack the invoked command, blocking verification | Explicitly allow and commit the five architecture tool files; low |
| Medium | `metrics.json#importCycles` identifies 17 presentation files in one strongly connected component, including `auth_wrapper.dart`, `main_shell.dart` and `record_screen.dart` | Navigation dependencies are hard to isolate in tests; import graph is cyclic | Preserve existing navigation until scoped routing seams can be introduced; medium |
| Medium | `measurement_coverage_contract.dart:1197` `parseMeasurementCoverage`: 726 body lines, estimated 118 decisions | Format contract changes are difficult to review; possible regression risk | Extract cohesive validation stages with golden evidence tests; medium/high |
| Medium | `workout_session_finalizer.dart:44` `finalize`: 587 body lines, 20 parameters, 3 booleans, estimated 107 decisions | Coupled lifecycle and canonical metric construction; substantial regression surface | Introduce narrowly scoped input value object and staged helpers only with original outputs fixed by tests; medium/high |
| Medium | `record_screen.dart:677` `build`: 620 body lines, estimated 46 decisions | Presentation change and rebuild reasoning become difficult | Extract stable view sections after UI golden/widget coverage; medium |
| Medium | `lib/features/profile/presentation/widgets/edit_display_name_sheet.dart:42-72`, `lib/features/onboarding/presentation/screens/welcome_screen.dart:28` access `Supabase.instance` directly | Auth infrastructure tied to widget tests and lifecycle | Move selected calls into existing auth/profile services as localized follow-up; medium |
| Low/uncertain | `metrics.json#unreachedFromMain` lists scientific research alternatives and workout AI modules | Could mean dormant experimentation or indirect/dynamic entry; no deletion justified | Validate actual callers and alternative entry points before pruning; medium |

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

These statuses are evidence-scoped and not numerical grades.

## Refactoring and verification log

Observed uncommitted refactors at review time: moving GPS gap model into domain,
notification navigation extraction, provider composition cleanup, shared UI token
extraction, backend deduplication and dependency removals. These pre-existing
changes remain uncommitted and are **not claimed as completed or validated**.
The architecture tool ignore-rule correction was performed during this audit.

Observed architecture tool result: 324 sources / 307 handwritten measured;
one permitted navigation SCC, zero violations under existing rules; 14/14
architecture negative-control tests pass. `flutter analyze --no-pub` passes.
Before-refactor measurements at baseline commit have **not** been independently
regenerated, so no invented numerical before/after improvement is asserted.

The initial full Flutter regression with `flutter test --exclude-tags external-data`
reported **1,462 passed, 6 skipped and 1 failed**, exit code 1. The failing case was
`test/workout_list_refresh_ordering_test.dart:133-165`,
`unavailable raw custody preserves history but withholds credit`.
The focused rerun reproduces `Bad state: No element` at line 157 when
`workoutListProvider` remains empty; test logs also show
`MissingPluginException` for `getApplicationDocumentsDirectory`. The
provider's raw-custody fallback in
`lib/features/workout/presentation/providers/workout_providers.dart:175-223`
adds asynchronous stages. Increasing the test-only `_drain` event queue
flush in `test/workout_list_refresh_ordering_test.dart:126` from 10 to 30
eliminated the premature assertion: the isolated test and all 19 tests in that
file passed. The **full regression rerun then passed, 1,463 passed and
6 skipped (exit code 0)**. No eligibility or production measurement logic
was changed to address this asynchronous fixture timing.
Backend tests, native tests and independent scientific invariant checks were
not exhaustively completed in this audit. The previous reported
1,480-pass/two-failure/25-skip baseline is a historical claim, not the current result.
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

## Release status

Field RC build 3 remains the installed reference. The local tree contains changes
to Flutter runtime and backend code relative to `f46b4b10`, so those changes
would require a new app build and reinstall **if selected for field acceptance**.
No replacement build has been validated here. Production release hold remains active.
Final clean product commit: **not established** while pre-existing uncommitted
changes and incomplete regression validation remain.
