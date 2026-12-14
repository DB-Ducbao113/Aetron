import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';

enum RecordStepAdmissionKind {
  excludedActivity,
  oakWindow,
  xuEvidence,
  ignore,
  staleTotal,
  paused,
  inactive,
  preResume,
  active,
}

final class RecordStepPreflightDecision {
  const RecordStepPreflightDecision(this.kind, {this.receivedAt});
  final RecordStepAdmissionKind kind;
  final DateTime? receivedAt;
}

/// Preflight does not count steps, update motion state, or claim distance.
/// Ordering of evidence classes is part of the native sensor contract.
abstract interface class RecordStepPreflightPort {
  RecordStepPreflightDecision classify({
    required WorkoutStepUpdate update,
    required String activityType,
    required bool isActive,
    required bool isPaused,
    required DateTime? resumedAt,
    required int lastObservedActiveSteps,
    required DateTime Function() now,
    required RecordStepObservationPolicy policy,
  });
}

final class DefaultRecordStepPreflight implements RecordStepPreflightPort {
  const DefaultRecordStepPreflight();

  @override
  RecordStepPreflightDecision classify({
    required WorkoutStepUpdate update,
    required String activityType,
    required bool isActive,
    required bool isPaused,
    required DateTime? resumedAt,
    required int lastObservedActiveSteps,
    required DateTime Function() now,
    required RecordStepObservationPolicy policy,
  }) {
    if (activityType.toLowerCase() == 'cycling') {
      return const RecordStepPreflightDecision(
        RecordStepAdmissionKind.excludedActivity,
      );
    }
    if (update.oakActivity != null) {
      return const RecordStepPreflightDecision(
        RecordStepAdmissionKind.oakWindow,
      );
    }
    if (update.observedXuSteps > 0) {
      final plausible =
          isActive &&
          !update.isPaused &&
          policy.hasPlausibleCapture(
            capture: update.capturedAt ?? update.timestamp,
            receipt: now(),
            resumedAt: resumedAt,
          );
      return RecordStepPreflightDecision(
        plausible
            ? RecordStepAdmissionKind.xuEvidence
            : RecordStepAdmissionKind.ignore,
      );
    }
    if (policy.isOutdatedTotal(
      observed: update.activeSessionSteps,
      lastObserved: lastObservedActiveSteps,
    )) {
      return const RecordStepPreflightDecision(
        RecordStepAdmissionKind.staleTotal,
      );
    }
    if (isPaused) {
      return const RecordStepPreflightDecision(RecordStepAdmissionKind.paused);
    }
    if (!isActive) {
      return const RecordStepPreflightDecision(
        RecordStepAdmissionKind.inactive,
      );
    }
    if (policy.capturedBeforeResume(
      resumedAt: resumedAt,
      capturedAt: update.capturedAt,
    )) {
      return const RecordStepPreflightDecision(
        RecordStepAdmissionKind.preResume,
      );
    }
    return RecordStepPreflightDecision(
      RecordStepAdmissionKind.active,
      receivedAt: now(),
    );
  }
}
