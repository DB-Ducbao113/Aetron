import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// The checkpoint and terminal save use the same profile, route, and evidence
/// schema. Differences in finalization time and reconstruction are explicit.
final class RecordSessionFinalizationComposer {
  const RecordSessionFinalizationComposer(this._finalizer);

  final WorkoutSessionFinalizer _finalizer;

  WorkoutSessionFinalization compose({
    required WorkoutSessionState state,
    required String userId,
    required DateTime finishedAt,
    required int caloriesBurned,
    required double weightKg,
    required double? heightCm,
    required String? gender,
    required WeightProvenance weightProvenance,
    required WorkoutTrackingEngine trackingEngine,
    required List<Position> rawGpsPositions,
    required String gpsAlgorithm,
    required bool reconstructTrajectory,
    required MotionCoverageSnapshot? motionCoverage,
    required AdaptiveDistanceLedger? distanceLedger,
    required Map<String, Object?> motionValidation,
    required Map<String, double> motionDistanceSources,
    required String? runningCalibrationReference,
    required bool hasUnallocatableLapJump,
  }) {
    final profile = UserProfile(
      id: 'active-session',
      userId: userId,
      weightKg: weightKg,
      heightCm: (heightCm ?? 170).clamp(50.0, 250.0),
      legacyAge: 0,
      gender: gender ?? 'male',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
    return _finalizer.finalize(
      state: state,
      userId: userId,
      finishedAt: finishedAt,
      caloriesBurned: caloriesBurned,
      fallbackStrideLengthMeters: state.strideLengthMeters,
      trackingEngine: trackingEngine,
      rawGpsPositions: rawGpsPositions,
      filteredRouteSegments: immutableRouteSegments(state),
      gpsAlgorithm: gpsAlgorithm,
      enableTrajectoryReconstruction: reconstructTrajectory,
      userProfile: profile,
      weightProvenance: weightProvenance,
      motionCoverage: motionCoverage,
      distanceLedger: distanceLedger,
      motionValidation: motionValidation,
      motionDistanceSources: Map.unmodifiable(motionDistanceSources),
      runningCalibrationReference: runningCalibrationReference,
      hasUnallocatableLapJump: hasUnallocatableLapJump,
    );
  }

  static List<List<LatLng>> immutableRouteSegments(WorkoutSessionState state) =>
      List<List<LatLng>>.unmodifiable(
        (state.smoothedRouteSegments.isNotEmpty
                ? state.smoothedRouteSegments
                : state.routeSegments)
            .where((segment) => segment.isNotEmpty)
            .map((segment) => List<LatLng>.unmodifiable(segment)),
      );
}
