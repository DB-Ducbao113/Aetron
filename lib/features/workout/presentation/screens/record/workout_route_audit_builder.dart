import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:geolocator/geolocator.dart';

/// Archive metadata only. The canonical ledger determines saved distance.
class WorkoutRouteAuditBuilder {
  const WorkoutRouteAuditBuilder();

  Map<String, dynamic> build({
    required WorkoutSessionState state,
    required String sessionId,
    required DateTime finishedAt,
    required double distanceKm,
    required int durationSec,
    required int movingTimeSec,
    required int finalSteps,
    required int resolvedCalories,
    required bool hasUnallocatableLapJump,
    required bool isCycling,
    required String gpsAlgorithm,
    required String distanceSelectionPolicy,
    required String? verification,
    required WorkoutGpsAnalysis gpsAnalysis,
    required MeasurementCoverage? coverage,
    required AdaptiveDistanceLedger? distanceLedger,
    required QuantizedCoveragePartition? partition,
    required List<Position> rawGpsPositions,
    required Map<String, Object?>? motionValidation,
    required Map<String, double>? motionDistanceSources,
    required String? runningCalibrationReference,
    required double filteredRouteDistanceM,
    required double legacyDistanceKm,
    required TrajectoryPreprocessingResult? preprocessorResult,
    required TrajectoryReconstructionResult? reconstructionResult,
    required bool enableTrajectoryPreprocessing,
  }) {
    // P6-M4 lap conservation accounting on the exact official distance and
    // elapsed active axis.
    final totalLapDistanceKm = state.lapSplits.fold<double>(
      0.0,
      (sum, lap) => sum + lap.distanceKm,
    );
    final totalLapDurationSec = state.lapSplits.fold<int>(
      0,
      (sum, lap) => sum + lap.durationSeconds,
    );
    final rawUnallocatedDistKm = distanceKm - totalLapDistanceKm;
    final unallocatedLapDistanceKm = rawUnallocatedDistKm <= 1e-12
        ? 0.0
        : rawUnallocatedDistKm;
    final unallocatedLapDurationSec = math.max(
      0,
      durationSec - totalLapDurationSec,
    );
    final lapConservationStatus = hasUnallocatableLapJump
        ? 'unallocated_multi_km_jump'
        : (unallocatedLapDistanceKm <= 1e-9 && unallocatedLapDurationSec == 0
              ? 'exact_complete'
              : 'exact_with_unallocated_remainder');

    final adaptiveEndUs = state.startedAt != null
        ? math.max(0, finishedAt.difference(state.startedAt!).inMicroseconds)
        : (partition?.elapsedActiveMs ??
                  state.elapsedActiveMs ??
                  durationSec * 1000) *
              1000;
    final adaptiveSnapshot = distanceLedger?.snapshot(
      sessionId: sessionId,
      endUs: adaptiveEndUs,
      elapsedActiveMs:
          partition?.elapsedActiveMs ??
          state.elapsedActiveMs ??
          durationSec * 1000,
      movingTimeSec: movingTimeSec,
      manualPausedMs: partition?.manualPausedMs ?? 0,
      steps: finalSteps,
      caloriesKcal: resolvedCalories,
      caloriesAvailable: coverage == null
          ? state.liveCaloriesAvailable == true
          : coverage.metricAvailability.calories ==
                    MetricAvailabilityStatus.available ||
                coverage.metricAvailability.calories ==
                    MetricAvailabilityStatus.partialEstimate,
    );

    final routeMetrics = <String, dynamic>{
      if (state.status == RecordingState.stopping ||
          state.status == RecordingState.finished)
        'scientific_result_version': 1,
      if (coverage != null) kMeasurementCoverageKey: coverage.toJson(),
      'unallocated_lap_distance_km': unallocatedLapDistanceKm,
      'unallocated_lap_duration_sec': unallocatedLapDurationSec,
      'lap_split_conservation_status': lapConservationStatus,
      'gps_algorithm': gpsAlgorithm,
      if (verification != null) ...{
        'measurement_verification': verification,
        'workout_validity_status': gpsAnalysis.validityFlag.name,
        'physical_activity_verified': false,
        'max_validated_speed_kmh': distanceLedger?.maxValidatedSpeedMs == null
            ? null
            : distanceLedger!.maxValidatedSpeedMs! * 3.6,
      },
      'motion_validation': ?motionValidation,
      'dbscan_enabled': false,
      'filter_branch': kGitBranch,
      'source_revision': kGitRevision,
      'source_fingerprint': kSourceFingerprint,
      'distance_selection_policy': distanceSelectionPolicy,
      if (state.adaptiveStepCount > 0) ...{
        'step_length_model': state.activityType.toLowerCase() == 'running'
            ? 'renaudin2012_rbds_fit'
            : 'renaudin2012_sledataset2_fit',
        'adaptive_step_count': state.adaptiveStepCount,
      },
      'step_distance_m': state.stepDistanceMeters,
      'adaptive_tracking': ?adaptiveSnapshot,
      'gps_live_distance_m': state.gpsDistanceMeters,
      if (state.stepDistanceMeters > 0) ...{
        // Legacy callers only supplied native iOS distance. Selected Record
        // supplies explicit source totals so Android estimates are never
        // presented as a CMPedometer measurement.
        'step_distance_source': motionDistanceSources == null
            ? 'ios_core_motion_device_estimate'
            : motionDistanceSources.length == 1
            ? motionDistanceSources.keys.single
            : 'mixed_motion_estimates',
        'distance_authority_version':
            motionDistanceSources == null ||
                motionDistanceSources.keys.every(
                  (s) => s == 'ios_core_motion_device_estimate',
                )
            ? 1
            : 2,
        'step_distance_sources_m': ?motionDistanceSources,
        if (motionDistanceSources?.containsKey(
              'android_personally_calibrated_running_estimate',
            ) ==
            true)
          'running_calibration_reference': runningCalibrationReference,
        'distance_owner_total_m': state.distanceMeters,
      },
      'oxford_detected_step_count': state.researchDetectedSteps,
      if (state.activityType.toLowerCase() == 'walking')
        'forest_oak_detected_step_count': state.forestOakDetectedSteps,
      'xu_detected_step_count': state.xuDetectedSteps,
      'step_count_policy': isCycling ? 'not_applicable' : 'sensor_count_only',
      // Match the remote upsert conflict key, so duplicate observations
      // cannot leave deterministic finalization waiting for nonexistent rows.
      'raw_gps_observation_count': rawGpsPositions.length,
      'raw_gps_fix_count': rawGpsPositions
          .map(
            (position) => (
              position.timestamp.microsecondsSinceEpoch,
              position.latitude,
              position.longitude,
            ),
          )
          .toSet()
          .length,
      'live_distance_km': state.distanceMeters / 1000.0,
      'saved_distance_km': distanceKm,
      'saved_minus_live_distance_km':
          distanceKm - state.distanceMeters / 1000.0,
      'filtered_route_distance_km': filteredRouteDistanceM / 1000.0,
      'filtered_minus_saved_distance_km':
          filteredRouteDistanceM / 1000.0 - distanceKm,
      'raw_valid_distance_km': gpsAnalysis.validDistanceKm,
      'preprocessing_enabled': preprocessorResult != null,
      'preprocessing_distance_policy_enabled':
          enableTrajectoryPreprocessing &&
          distanceSelectionPolicy != kRecordedGpsDistancePolicy,
      if (preprocessorResult != null) ...{
        'preprocessing_clean_distance_km':
            preprocessorResult.cleanDistanceMeters / 1000.0,
        'preprocessing_raw_total_distance_km':
            preprocessorResult.rawTotalDistanceMeters / 1000.0,
        'preprocessing_drift_eliminated_m':
            preprocessorResult.stationaryDriftEliminatedMeters,
        'preprocessing_stay_points_count': preprocessorResult.stayPointsCount,
        'preprocessing_stay_duration_sec':
            preprocessorResult.totalStayDurationSeconds,
        'preprocessing_accepted_count': preprocessorResult.acceptedCleanCount,
        'preprocessing_rejected_count':
            preprocessorResult.totalRawCount -
            preprocessorResult.acceptedCleanCount,
        'preprocessing_speed_spikes': preprocessorResult.speedSpikeCount,
        'preprocessing_accel_spikes': preprocessorResult.accelerationSpikeCount,
        'preprocessing_heading_spikes': preprocessorResult.headingSpikeCount,
        'preprocessing_signal_gaps': preprocessorResult.signalGapCount,
        'preprocessing_latency_us_per_sample':
            preprocessorResult.latencyPerSampleUs,
        'legacy_vs_clean_delta_km':
            legacyDistanceKm -
            (preprocessorResult.cleanDistanceMeters / 1000.0),
        'aekf_vs_clean_delta_km':
            (filteredRouteDistanceM - preprocessorResult.cleanDistanceMeters) /
            1000.0,
      },
      'reconstruction_enabled': reconstructionResult != null,
      if (reconstructionResult != null) ...{
        'reconstruction_method': reconstructionResult.method.name,
        'reconstruction_interpolated_points':
            reconstructionResult.interpolatedPointCount,
        'reconstruction_indeterminate_outages':
            reconstructionResult.indeterminateGapCount,
        'reconstruction_distance_km':
            reconstructionResult.totalReconstructedDistanceMeters / 1000.0,
        'reconstruction_interpolation_ratio':
            reconstructionResult.interpolationRatio,
      },
    };
    return routeMetrics;
  }
}
