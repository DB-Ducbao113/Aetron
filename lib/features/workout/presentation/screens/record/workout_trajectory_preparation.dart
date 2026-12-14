import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Optional route enrichment. Never changes Record's distance authority.
class WorkoutTrajectoryPreparation {
  const WorkoutTrajectoryPreparation();

  ({
    TrajectoryPreprocessingResult? preprocessing,
    TrajectoryReconstructionResult? reconstruction,
  })
  prepare({
    required WorkoutSessionState state,
    required List<Position> rawGpsPositions,
    required List<List<LatLng>> filteredRouteSegments,
    required bool enableTrajectoryPreprocessing,
    required bool enableTrajectoryReconstruction,
    ReconstructionMethod? reconstructionMethod,
  }) {
    final canReconstruct =
        enableTrajectoryReconstruction &&
        rawGpsPositions.length >= 2 &&
        state.trackingMode == 'outdoor' &&
        state.adaptiveStepCount == 0 &&
        state.stepDistanceMeters == 0 &&
        !state.isIndoorSyntheticRoute &&
        filteredRouteSegments.length <= 1;
    TrajectoryPreprocessingResult? preprocessorResult;
    if ((enableTrajectoryPreprocessing || canReconstruct) &&
        rawGpsPositions.isNotEmpty) {
      try {
        final limits = KinematicLimits.forActivity(state.activityType);
        final batchPreprocessor = BatchTrajectoryPreprocessor(limits: limits);
        final sanitizedSortedPositions =
            rawGpsPositions
                .where(
                  (pos) =>
                      pos.latitude.isFinite &&
                      pos.longitude.isFinite &&
                      pos.latitude.abs() <= 90.0 &&
                      pos.longitude.abs() <= 180.0 &&
                      pos.accuracy.isFinite &&
                      pos.accuracy > 0.0,
                )
                .toList()
              ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        final rawSamples = sanitizedSortedPositions
            .asMap()
            .entries
            .map((entry) {
              final pos = entry.value;
              return TrajectoryRawSample(
                index: entry.key,
                timestamp: pos.timestamp,
                point: LatLng(pos.latitude, pos.longitude),
                altitudeMeters: pos.altitude.isFinite ? pos.altitude : null,
                sensorSpeedMs: (pos.speed.isFinite && pos.speed >= 0)
                    ? pos.speed
                    : 0.0,
                accuracyMeters: pos.accuracy,
                sensorHeadingDeg: (pos.heading.isFinite && pos.heading >= 0)
                    ? pos.heading % 360.0
                    : null,
                deviceSource: 'finalizer_batch',
              );
            })
            .toList(growable: false);
        if (rawSamples.isNotEmpty) {
          preprocessorResult = batchPreprocessor.process(rawSamples);
        }
      } catch (e) {
        // Fallback safely if batch preprocessing fails on unusual inputs
      }
    }

    TrajectoryReconstructionResult? reconstructionResult;
    if (canReconstruct &&
        preprocessorResult != null &&
        preprocessorResult.processedPoints.isNotEmpty) {
      try {
        const reconstructionEngine = KinematicTrajectoryReconstructionEngine();
        final candidate = reconstructionEngine.reconstructTrajectory(
          points: preprocessorResult.processedPoints,
          activityType: state.activityType,
          method:
              reconstructionMethod ??
              switch ((
                state.activityType.toLowerCase(),
                const bool.hasEnvironment(
                  'FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD',
                ),
                kTrajectoryReconstructionMethod,
              )) {
                ('cycling', false, _) => ReconstructionMethod.monotonePchip,
                (_, _, 'monotonePchip') => ReconstructionMethod.monotonePchip,
                (_, _, 'fritschCarlsonS2') =>
                  ReconstructionMethod.fritschCarlsonS2,
                _ => ReconstructionMethod.linearChord,
              },
        );
        // On dense routes prefer the existing validated display geometry.
        if (candidate.interpolatedPointCount > 0 ||
            candidate.indeterminateGapCount > 0) {
          reconstructionResult = candidate;
        }
      } catch (e) {
        // Fallback safely if reconstruction fails
      }
    }

    return (
      preprocessing: preprocessorResult,
      reconstruction: reconstructionResult,
    );
  }
}
