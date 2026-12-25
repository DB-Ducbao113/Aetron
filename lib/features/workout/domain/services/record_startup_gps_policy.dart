import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:geolocator/geolocator.dart';

/// Applies the same freshness and seed-route admission as streamed GPS fixes.
/// No raw observation or distance is credited by this policy.
final class RecordStartupGpsPolicy {
  const RecordStartupGpsPolicy();

  Position? admit({
    required Position? candidate,
    required DateTime startedAt,
    required String activityType,
    required bool usesSpeedDistance,
    required WorkoutTrackingEngine trackingEngine,
  }) {
    if (candidate == null) return null;
    if (candidate.timestamp.isAfter(
          startedAt.add(const Duration(seconds: 1)),
        ) ||
        startedAt.difference(candidate.timestamp) >
            const Duration(seconds: 10)) {
      return null;
    }
    final result = trackingEngine.evaluateGpsUpdate(
      position: candidate,
      activityType: activityType,
      routePoints: const [],
      currentLatLng: null,
      distanceAnchorPoint: null,
      lastAcceptedPositionTime: null,
      shouldResetAnchorOnResume: false,
      usesSpeedDistance: usesSpeedDistance,
    );
    return result.type == TrackingGpsDecisionType.seedRoute ? candidate : null;
  }
}
