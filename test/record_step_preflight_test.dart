import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_preflight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const preflight = DefaultRecordStepPreflight();
  const policy = DefaultRecordStepObservationPolicy();
  final now = DateTime.utc(2026, 12, 11, 8);
  var clockReads = 0;
  DateTime clock() {
    clockReads++;
    return now;
  }

  WorkoutStepUpdate update({
    StepSensorSource source = StepSensorSource.iosCoreMotion,
    int activeSteps = 8,
    int xuSteps = 0,
    DateTime? capturedAt,
    bool isPaused = false,
    OakActivityEpoch? oak,
  }) => WorkoutStepUpdate(
    totalSessionSteps: activeSteps,
    activeSessionSteps: activeSteps,
    deltaSteps: 1,
    currentCadenceSpm: 60,
    avgCadenceSpm: 55,
    timestamp: now,
    capturedAt: capturedAt ?? now,
    isPaused: isPaused,
    source: source,
    observedXuSteps: xuSteps,
    oakActivity: oak,
  );

  RecordStepPreflightDecision classify(
    WorkoutStepUpdate event, {
    String activityType = 'Walking',
    bool active = true,
    bool paused = false,
    int baseline = 0,
    DateTime? resumedAt,
  }) => preflight.classify(
    update: event,
    activityType: activityType,
    isActive: active,
    isPaused: paused,
    resumedAt: resumedAt,
    lastObservedActiveSteps: baseline,
    now: clock,
    policy: policy,
  );

  test('cycling exclusion and Oak activity win over cumulative totals', () {
    clockReads = 0;
    expect(
      classify(update(activeSteps: 8), activityType: 'Cycling').kind,
      RecordStepAdmissionKind.excludedActivity,
    );
    expect(
      classify(
        update(oak: (end: now, isQuiet: true), activeSteps: 1),
        baseline: 10,
      ).kind,
      RecordStepAdmissionKind.oakWindow,
    );
    expect(clockReads, 0);
  });

  test(
    'Xu observations stay observational; future/pre-resume captures drop',
    () {
      clockReads = 0;
      expect(
        classify(update(xuSteps: 2)).kind,
        RecordStepAdmissionKind.xuEvidence,
      );
      expect(clockReads, 1);
      expect(
        classify(
          update(xuSteps: 2, capturedAt: now.add(const Duration(seconds: 1))),
        ).kind,
        RecordStepAdmissionKind.ignore,
      );
      expect(
        classify(
          update(
            xuSteps: 2,
            capturedAt: now.subtract(const Duration(seconds: 2)),
          ),
          resumedAt: now.subtract(const Duration(seconds: 1)),
        ).kind,
        RecordStepAdmissionKind.ignore,
      );
      expect(
        classify(update(xuSteps: 2, isPaused: true)).kind,
        RecordStepAdmissionKind.ignore,
      );
    },
  );

  test('stale, pause, inactive and pre-resume admit no active interval', () {
    clockReads = 0;
    expect(
      classify(update(activeSteps: 2), baseline: 3).kind,
      RecordStepAdmissionKind.staleTotal,
    );
    expect(
      classify(update(), active: false, paused: true).kind,
      RecordStepAdmissionKind.paused,
    );
    expect(
      classify(update(), active: false).kind,
      RecordStepAdmissionKind.inactive,
    );
    expect(
      classify(
        update(capturedAt: now.subtract(const Duration(seconds: 2))),
        resumedAt: now.subtract(const Duration(seconds: 1)),
      ).kind,
      RecordStepAdmissionKind.preResume,
    );
    expect(clockReads, 0);
  });

  test('active admission reports one receipt after source/pause gating', () {
    clockReads = 0;
    final decision = classify(update());
    expect(decision.kind, RecordStepAdmissionKind.active);
    expect(decision.receivedAt, now);
    expect(clockReads, 1);
  });
}
