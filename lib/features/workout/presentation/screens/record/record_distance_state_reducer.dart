import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:latlong2/latlong.dart';

/// Immutable projection of accepted, ledger-owned metres into display state.
/// This is not a new source of distance or an independent route integrator.
abstract interface class RecordDistanceStateReducer {
  WorkoutSessionState acceptGps({
    required WorkoutSessionState current,
    required double canonicalDistanceMeters,
    required double creditedGpsMeters,
    required LatLng livePoint,
    required LatLng displayedPoint,
    required LatLng routeCandidate,
    required bool breakDisplayRoute,
    required GpsConfidence gpsConfidence,
    required bool stationary,
    required double speedKmh,
    required List<WorkoutLapSplit> lapSplits,
    required int caloriesKcal,
    required bool caloriesAvailable,
    required double gpsGapDurationSec,
  });

  WorkoutSessionState acceptMotion({
    required WorkoutSessionState current,
    required double canonicalDistanceMeters,
    required double creditedMotionMeters,
    required bool isAutoPaused,
    required List<WorkoutLapSplit> lapSplits,
    required int caloriesKcal,
    required bool caloriesAvailable,
  });
}

final class StandardRecordDistanceStateReducer
    implements RecordDistanceStateReducer {
  const StandardRecordDistanceStateReducer();

  @override
  WorkoutSessionState acceptGps({
    required WorkoutSessionState current,
    required double canonicalDistanceMeters,
    required double creditedGpsMeters,
    required LatLng livePoint,
    required LatLng displayedPoint,
    required LatLng routeCandidate,
    required bool breakDisplayRoute,
    required GpsConfidence gpsConfidence,
    required bool stationary,
    required double speedKmh,
    required List<WorkoutLapSplit> lapSplits,
    required int caloriesKcal,
    required bool caloriesAvailable,
    required double gpsGapDurationSec,
  }) {
    return current.copyWith(
      trackingMode: 'outdoor',
      recordingSource: 'gps',
      gpsFallbackActive: false,
      currentLatLng: livePoint,
      smoothedCurrentLatLng: displayedPoint,
      gpsGapMarker: breakDisplayRoute ? routeCandidate : current.gpsGapMarker,
      isIndoorSyntheticRoute: false,
      gpsConfidence: gpsConfidence,
      isStationaryByGps: stationary,
      distanceMeters: canonicalDistanceMeters,
      gpsDistanceMeters: current.gpsDistanceMeters + creditedGpsMeters,
      speedKmh: speedKmh,
      lapSplits: lapSplits,
      caloriesBurned: caloriesKcal,
      liveCaloriesAvailable: caloriesAvailable,
      isAutoPaused: false,
      isGpsSignalWeak: false,
      lastGpsGapDurationSec: gpsGapDurationSec,
    );
  }

  @override
  WorkoutSessionState acceptMotion({
    required WorkoutSessionState current,
    required double canonicalDistanceMeters,
    required double creditedMotionMeters,
    required bool isAutoPaused,
    required List<WorkoutLapSplit> lapSplits,
    required int caloriesKcal,
    required bool caloriesAvailable,
  }) {
    return current.copyWith(
      distanceMeters: canonicalDistanceMeters,
      stepDistanceMeters: current.stepDistanceMeters + creditedMotionMeters,
      speedKmh: 0,
      lapSplits: lapSplits,
      caloriesBurned: caloriesKcal,
      liveCaloriesAvailable: caloriesAvailable,
      isAutoPaused: isAutoPaused,
    );
  }
}
