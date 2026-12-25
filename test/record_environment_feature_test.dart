import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_environment_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FilterResetSpy implements RecordGpsFilterPort {
  int resets = 0;
  @override
  void reset() => resets++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const policy = RecordEnvironmentPolicy();

  WorkoutSessionState active() => WorkoutSessionState(
    status: RecordingState.active,
    activityType: 'Running',
    trackingMode: 'outdoor',
    environmentHint: 'detecting',
    recordingSource: 'gps',
  );

  test('source transition is state-only and preserves canonical metres', () {
    final state = active().copyWith(
      distanceMeters: 25.0,
      gpsDistanceMeters: 20.0,
      stepDistanceMeters: 5.0,
    );
    final motion = policy.transition(
      session: state,
      source: DistanceSource.motion,
    );
    expect(motion.recordingSource, 'step_fallback');
    expect(motion.gpsFallbackActive, true);
    expect(motion.trackingMode, 'indoor');
    expect(motion.speedKmh, 0);
    expect(motion.distanceMeters, 25.0);
    expect(motion.gpsDistanceMeters, 20.0);
    expect(motion.stepDistanceMeters, 5.0);
    expect(
      identical(
        motion,
        policy.transition(session: motion, source: DistanceSource.motion),
      ),
      true,
    );
    expect(
      policy
          .transition(session: motion, source: DistanceSource.gps)
          .recordingSource,
      'gps',
    );
    expect(
      policy
          .transition(session: state, source: DistanceSource.unavailable)
          .recordingSource,
      'unavailable',
    );
  });

  test('record environment owns side effects only when lane changes', () {
    var current = active();
    final filter = _FilterResetSpy();
    final speed = RecordSpeedWindow();
    speed.add(12);
    var publishes = 0;
    var anchorResets = 0;
    var watchdogRefreshes = 0;
    final now = DateTime.utc(2026, 12, 11);
    final handler = RecordEnvironmentFeature(
      readState: () => current,
      publish: (next) {
        current = next;
        publishes++;
      },
      now: () => now,
      isMounted: () => true,
      motionAvailable: () => false,
      arbiter: () => AdaptiveSourceArbiter(activityType: 'running'),
      gpsFilter: () => filter,
      controller: WorkoutEnvironmentController(),
      requestGpsAnchorReset: () => anchorResets++,
      speedWindow: speed,
      refreshIndoorWatchdog: () => watchdogRefreshes++,
    );
    handler.reconcile();
    expect(current.recordingSource, 'unavailable');
    expect(filter.resets, 1);
    expect(anchorResets, 1);
    expect(speed.speedKmh, 0);
    expect(watchdogRefreshes, 1);
    handler.reconcile();
    expect(publishes, 1);
    expect(filter.resets, 1);
    handler.onClassifierEvent(
      const ClassifierEvent(TrackingEnvironment.indoor, 'test_hint'),
    );
    expect(current.environmentHint, 'indoor');
    expect(publishes, 2);
    expect(filter.resets, 1);
  });

  test('cycling classifier is an advisory-only lane', () {
    var current = active().copyWith(activityType: 'Cycling');
    final handler = RecordEnvironmentFeature(
      readState: () => current,
      publish: (next) => current = next,
      now: DateTime.now,
      isMounted: () => true,
      motionAvailable: () => false,
      arbiter: () => AdaptiveSourceArbiter(activityType: 'cycling'),
      gpsFilter: () => throw StateError('should not change filter'),
      controller: WorkoutEnvironmentController(),
      requestGpsAnchorReset: () {},
      speedWindow: RecordSpeedWindow(),
      refreshIndoorWatchdog: () {},
    );
    handler.onClassifierEvent(
      const ClassifierEvent(TrackingEnvironment.indoor, 'test_hint'),
    );
    expect(current.environmentHint, 'detecting');
  });
}
