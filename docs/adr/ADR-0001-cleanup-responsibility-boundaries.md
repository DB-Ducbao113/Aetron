# ADR-0001: Bound cleanup to cohesive I/O responsibilities

Status: Accepted by prime Orchestrator · 2026-12-11

## Context

In baseline `cf1d73179dfa9df2054e4762beb297c45809e009`, `RecordSessionLifecycleFeature` receives 61 constructor parameters and directly reads Riverpod providers and LocalDB (`lib/features/workout/presentation/screens/record/record_session_lifecycle_feature.dart`); `AuthWrapper` and Settings screens directly invoke preference and permission APIs. This hinders isolated testing of the approved behavioral invariants in `00-spec-and-routing.md` REQ-03–05. The existing Unified Workout Engine and serialized contracts are authoritative and unchanged.

## Decision

Extract focused lifecycle acquisition and owner/local persistence operations, retaining `WorkoutSessionLifecyclePort`, `WorkoutSensorPort`, `RecordSensorSubscriptions`, `RecordingPersistence<T>` and the current ledger as their actual owners. Keep AuthWrapper as the Welcome route owner and move preference I/O behind a narrow adapter; isolate Settings preference and permission I/O from widget rendering. Lifecycle remains responsible for transition guards and ordering: initialize state and clocks before unawaited acquisition; take pause checkpoint before sensor shutdown; freeze finalization once, verify owner and drain writes, then save locally before publishing finished. Composition remains with the existing caller. Preserve the source contracts at `lib/features/workout/presentation/screens/record/workout_session_lifecycle.dart`, `workout_sensor_controller.dart`, `record_sensor_subscriptions.dart`, `record_session_lifecycle_feature.dart`, `lib/features/auth/presentation/screens/auth_wrapper.dart` and `lib/features/settings/presentation/screens/settings_screen.dart`; `docs/architecture/record_engine.md` records the durable engine boundaries. The task's `02-architecture.md` provides the proposed signatures and error detail. This is an authorized reversible responsibility extraction, not a new architecture or scientific method.

## Alternatives considered

- Leave direct framework and I/O calls in the lifecycle and widgets: smallest immediate diff but retains the verified cross-responsibility coupling and makes isolated error-path tests harder.
- Wrap the existing 61 parameters in one generic parameter/dependency bag: shorter constructor only; it hides coupling and does not create independently testable behavioral ownership.
- Replace the workout engine or introduce a new storage/service architecture: disproportionate to the observed problem and outside approved scope.

## Compatibility, consequences and reversal

No change to state ordering, distance attribution, data schema, API/native events, permission semantics or Welcome controls is authorized. The focused seams require composition and regression tests, but make individual I/O failures testable. If a seam cannot preserve existing ordering or requires a changed external contract, stop that affected edit and return to the prime with evidence; the extraction can be reversed locally by restoring the former calls and retaining the same stored data, with focused tests rerun. Independent maker/checker review and final QA remain required.
