import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_runtime.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a new recording discards prior terminal and checkpoint state', () {
    final runtime = RecordSessionRuntime();
    final oldQueue = runtime.persistence;
    runtime.persistence.seal();
    runtime.recordingOwnerId = 'previous-user';
    runtime.stopRequestedAt = DateTime.utc(2026, 12, 11);
    runtime.frozenStopState = WorkoutSessionState(
      status: RecordingState.stopping,
      activityType: 'Walking',
      trackingMode: 'outdoor',
    );
    runtime.pauseCheckpointSaved = true;
    runtime.allowOfflineReconstruction = false;
    runtime.isStopping = true;

    runtime.resetForStart();

    expect(runtime.persistence, isNot(same(oldQueue)));
    expect(runtime.persistence.isSealed, false);
    expect(runtime.recordingOwnerId, isNull);
    expect(runtime.stopRequestedAt, isNull);
    expect(runtime.frozenStopState, isNull);
    expect(runtime.pauseCheckpointSaved, false);
    expect(runtime.allowOfflineReconstruction, true);
    expect(runtime.isStopping, false);
  });
}
