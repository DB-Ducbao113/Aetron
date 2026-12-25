import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';

/// Projects a durable final session into the existing summary state.
/// It does not save or start remote synchronization.
final class RecordFinishedStateProjector {
  const RecordFinishedStateProjector();

  WorkoutSessionState project({
    required WorkoutSessionState frozen,
    required WorkoutSessionFinalization finalization,
    required WorkoutSessionLifecyclePort lifecycle,
  }) {
    final finished = lifecycle.finish(
      current: frozen,
      caloriesBurned: finalization.caloriesBurned,
      avgSpeedKmh: finalization.avgSpeedKmh,
      sessionId: finalization.sessionId,
      gpsAnalysis: finalization.gpsAnalysis,
    );
    return finished.copyWith(
      distanceMeters:
          finalization.session.distanceKm == frozen.distanceMeters / 1000
          ? frozen.distanceMeters
          : finalization.session.distanceKm * 1000,
      elapsedActiveMs: frozen.elapsedActiveMs,
      durationSeconds: finalization.session.durationSec,
      movingTimeSeconds: finalization.session.movingTimeSec,
      liveCaloriesAvailable: finalization.caloriesAvailable,
      stepCount: finalization.session.steps,
      lapSplits: finalization.session.lapSplits,
      finalRouteMatchMetricsJson: finalization.session.routeMatchMetricsJson,
    );
  }
}
