# Record Engine — boundaries and verification

This guide describes the recording pipeline after the runtime-ownership
refactor. It is not a claim of physical GPS accuracy.

## Ownership

The sole StateNotifier publisher is WorkoutSessionNotifier in
lib/features/workout/presentation/screens/record/record_providers.dart.
Record feature implementations are independently compiled Dart libraries,
not part extensions. Registration and replaceable interfaces are separated
into record_dependency_providers.dart.

| Concern | Component | Invariant |
| --- | --- | --- |
| GPS capture acceptance | RecordGpsFeature and RecordGpsEvaluationPort | Filtering cannot award metres |
| GPS credit | RecordGpsCreditPort and AdaptiveDistanceLedger | Ledger alone decides credited distance |
| Raw tracking | RecordGpsEvidence and WorkoutRecordingCoordinator | Preserve timestamps, local row IDs and rejected evidence |
| Step preflight | RecordStepPreflightPort | Reject stale, paused and pre-resume events |
| Motion accounting | RecordMotionFeature and RecordMotionEvidencePort | No synthetic GNSS route; uncertain evidence remains deferred |
| Environment arbitration | RecordEnvironmentFeature | Switching sources resets GPS anchors, never awards metres |
| GPS failure recovery | RecordGpsRecoveryController | Restart does not confirm recovery until fresh evidence |
| Sensor subscription lifetime | RecordSensorSubscriptions | Generations suppress callbacks after stop/disposal |
| Session state transitions | RecordSessionLifecycleFeature and RecordSessionRuntime | Persist locally before navigating to finished |
| Timer and auto-pause | RecordTimingFeature and RecordTimerRegistry | Cancel all active recording timers on shutdown |
| Checkpoint queue | RecordCheckpointFeature and RecordSessionFinalizationComposer | Checkpoint and finish share immutable finalization schema |
| Athlete inputs | RecordAthleteProfile | Separate measured personal inputs from fallback assumptions |

The original live GPS, running, walking, and cycling scientific coefficients,
including EKF/P02 research comparators, are not changed by the structural
refactor. Raw and reconstructed trajectories remain independently auditable.

## Architecture controls

The architecture checker rejects:

- Any revived Record part files/directives in the recording notifier.
- A second StateNotifier.state publication owner.
- GPS modules writing step-owned credited distance.
- Motion modules writing GPS-owned credited distance.
- Disallowed import direction and import cycles.

Check the actual code and validate with the command-line gates:

    flutter analyze --no-pub
    python3 scripts/architecture/run_checks.py
    flutter test --no-pub --exclude-tags external-data --concurrency=3 test
    flutter build ios --simulator --debug --no-codesign --no-pub
    flutter build apk --debug --no-pub

Tests and simulator builds validate software contracts; they do not replace
physical-device field measurement, GPS reference equipment or offline
evaluation. No claim of scientific equivalence is made without those results.

Source privacy: a public remote is incompatible with the research-private
source protection gate. Do not bypass the gate to push these commits.
