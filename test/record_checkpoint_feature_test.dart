import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorkoutSessionState session({
    RecordingState status = RecordingState.active,
    int seconds = 1,
    double distance = 0,
    int steps = 0,
  }) => WorkoutSessionState(
    status: status,
    activityType: 'Walking',
    trackingMode: 'outdoor',
    durationSeconds: seconds,
    distanceMeters: distance,
    stepCount: steps,
  );

  bool admitted(
    WorkoutSessionState state, {
    bool force = false,
    bool mounted = true,
    bool sealed = false,
    bool pending = false,
    bool pauseSaved = false,
  }) => RecordCheckpointFeature.shouldPersist(
    state: state,
    mounted: mounted,
    queueSealed: sealed,
    pending: pending,
    pauseSaved: pauseSaved,
    force: force,
  );

  test('no empty, non-active, sealed or unmounted checkpoint writes', () {
    expect(admitted(session(seconds: 0)), false);
    expect(admitted(session(status: RecordingState.idle)), false);
    expect(admitted(session(status: RecordingState.stopping)), false);
    expect(admitted(session(), sealed: true), false);
    expect(admitted(session(), mounted: false), false);
    expect(admitted(session(seconds: 0, distance: 3)), true);
    expect(admitted(session(seconds: 0, steps: 4)), true);
  });

  test('forced pause checkpoint bypasses only the pending/pause guards', () {
    final paused = session(status: RecordingState.paused);
    expect(admitted(paused, pauseSaved: true), false);
    expect(admitted(paused, pending: true), false);
    expect(admitted(paused, force: true, pauseSaved: true, pending: true), true);
    expect(admitted(paused, force: true, sealed: true), false);
    expect(admitted(session(status: RecordingState.finished), force: true), false);
    expect(admitted(session(seconds: 0), force: true), false);
  });
}
