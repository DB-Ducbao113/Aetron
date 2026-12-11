import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_finished_state_projector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 11);
  WorkoutSessionFinalization finish(double kilometres) {
    final session = WorkoutSession(
      id: 'same-session',
      userId: 'user-a',
      activityType: 'Running',
      startedAt: now,
      endedAt: now.add(const Duration(seconds: 128)),
      durationSec: 128,
      movingTimeSec: 105,
      distanceKm: kilometres,
      steps: 245,
      avgSpeedKmh: 6,
      caloriesKcal: 47,
      mode: 'outdoor',
      createdAt: now,
      routeMatchMetricsJson: '{"checkpoint":false}',
    );
    return WorkoutSessionFinalization(
      sessionId: session.id,
      caloriesBurned: 47,
      caloriesAvailable: true,
      avgSpeedKmh: 6,
      gpsAnalysis: const WorkoutGpsAnalysis(),
      session: session,
    );
  }

  WorkoutSessionState frozen() => WorkoutSessionState(
    status: RecordingState.stopping,
    activityType: 'Running',
    trackingMode: 'outdoor',
    distanceMeters: 1200,
    elapsedActiveMs: 128000,
    durationSeconds: 128,
    stepCount: 200,
  );

  test(
    'summary projection retains byte-equivalent metres from frozen state',
    () {
      final summary = const RecordFinishedStateProjector().project(
        frozen: frozen(),
        finalization: finish(1.2),
        lifecycle: const WorkoutSessionLifecycle(),
      );
      expect(summary.status, RecordingState.finished);
      expect(summary.distanceMeters, 1200);
      expect(summary.stepCount, 245);
      expect(summary.durationSeconds, 128);
      expect(summary.elapsedActiveMs, 128000);
      expect(summary.movingTimeSeconds, 105);
      expect(summary.liveCaloriesAvailable, true);
      expect(summary.finalRouteMatchMetricsJson, '{"checkpoint":false}');
    },
  );

  test(
    'corrected finalized distance is preferred when physically different',
    () {
      final summary = const RecordFinishedStateProjector().project(
        frozen: frozen(),
        finalization: finish(1.25),
        lifecycle: const WorkoutSessionLifecycle(),
      );
      expect(summary.distanceMeters, 1250);
    },
  );
}
