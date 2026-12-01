import 'dart:convert';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

class WorkoutSessionFinalization {
  final String sessionId;
  final int caloriesBurned;
  final double avgSpeedKmh;
  final WorkoutGpsAnalysis gpsAnalysis;
  final WorkoutSession session;

  const WorkoutSessionFinalization({
    required this.sessionId,
    required this.caloriesBurned,
    required this.avgSpeedKmh,
    required this.gpsAnalysis,
    required this.session,
  });
}

class WorkoutSessionFinalizer {
  const WorkoutSessionFinalizer();

  WorkoutSessionFinalization finalize({
    required WorkoutSessionState state,
    required String userId,
    required DateTime finishedAt,
    required int caloriesBurned,
    required double fallbackStrideLengthMeters,
    required WorkoutTrackingEngine trackingEngine,
    required List<Position> rawGpsPositions,
    required List<List<LatLng>> filteredRouteSegments,
    String gpsAlgorithm = 'ekf_4state',
    UserProfile? userProfile,
    WeightProvenance? weightProvenance,
    MotionCoverageSnapshot? motionCoverage,
    bool hasUnallocatableLapJump = false,
    bool enableTrajectoryPreprocessing = kEnableTrajectoryPreprocessing,
    bool enableTrajectoryReconstruction = kEnableTrajectoryReconstruction,
    ReconstructionMethod? reconstructionMethod,
  }) {
    final gpsAnalysis = trackingEngine.analyzeGpsWorkout(
      GpsWorkoutAnalysisInput(
        rawPositions: rawGpsPositions,
        activityType: state.activityType,
        totalDurationSec: state.durationSeconds,
        fallbackDistanceMeters: state.distanceMeters,
      ),
    );

    final QuantizedCoveragePartition partition;
    if (motionCoverage != null) {
      partition = MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
        elapsedActiveUs: motionCoverage.elapsedActiveUs,
        manualPausedUs: motionCoverage.manualPausedUs,
        movingIntervalsUs: motionCoverage.movingIntervalsUs,
        stationaryIntervalsUs: motionCoverage.stationaryIntervalsUs,
      );
    } else {
      final fallbackElapsedSec = math.max(0, state.durationSeconds);
      final fallbackMovingSec = math.max(
        0,
        math.min(state.movingTimeSeconds, fallbackElapsedSec),
      );
      partition = MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
        elapsedActiveUs: fallbackElapsedSec * Duration.microsecondsPerSecond,
        manualPausedUs: 0,
        movingIntervalsUs: fallbackMovingSec > 0
            ? [
                MicrosecondInterval(
                  startUs: 0,
                  endUs: fallbackMovingSec * Duration.microsecondsPerSecond,
                ),
              ]
            : const [],
      );
    }

    final durationSec = state.durationSeconds;
    final movingTimeSec = math.min(state.movingTimeSeconds, durationSec);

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
        final rawSamples = rawGpsPositions
            .asMap()
            .entries
            .map((entry) {
              final pos = entry.value;
              return TrajectoryRawSample(
                index: entry.key,
                timestamp: pos.timestamp,
                point: LatLng(pos.latitude, pos.longitude),
                altitudeMeters: pos.altitude,
                sensorSpeedMs: pos.speed,
                accuracyMeters: pos.accuracy,
                sensorHeadingDeg: pos.heading,
                deviceSource: 'finalizer_batch',
              );
            })
            .toList(growable: false);
        preprocessorResult = batchPreprocessor.process(rawSamples);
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
              switch (kTrajectoryReconstructionMethod) {
                'monotonePchip' => ReconstructionMethod.monotonePchip,
                'fritschCarlsonS2' => ReconstructionMethod.fritschCarlsonS2,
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

    final legacyDistanceKm = gpsAnalysis.validDistanceKm > 0
        ? gpsAnalysis.validDistanceKm
        : (gpsAnalysis.totalDistanceKm > 0
              ? gpsAnalysis.totalDistanceKm
              : WorkoutMetricsCalculator.distanceMetersToKm(
                  state.distanceMeters,
                ));

    double filteredRouteDistanceM = 0.0;
    for (final segment in filteredRouteSegments) {
      for (var i = 1; i < segment.length; i++) {
        filteredRouteDistanceM += Geolocator.distanceBetween(
          segment[i - 1].latitude,
          segment[i - 1].longitude,
          segment[i].latitude,
          segment[i].longitude,
        );
      }
    }

    final double distanceKm;
    final String distanceSelectionPolicy;
    if (rawGpsPositions.isNotEmpty &&
        const ['walking', 'running', 'cycling'].contains(
          state.activityType.toLowerCase(),
        )) {
      distanceKm = WorkoutMetricsCalculator.distanceMetersToKm(
        state.distanceMeters,
      );
      distanceSelectionPolicy = kRecordedGpsDistancePolicy;
    } else if (state.stepDistanceMeters > 0) {
      // The provider records step-only distance separately and breaks its
      // genuine GNSS route when recovering. Do not re-add the gap or the
      // display-only P03 route, and never discard step-only contributions.
      final gpsMeters =
          enableTrajectoryPreprocessing && filteredRouteDistanceM > 0
          ? filteredRouteDistanceM
          : state.gpsDistanceMeters;
      distanceKm = (gpsMeters + state.stepDistanceMeters) / 1000.0;
      distanceSelectionPolicy = gpsMeters > 0
          ? 'segmented_gps_plus_step_distance'
          : 'live_step_distance_only';
    } else if (state.adaptiveStepCount > 0 && state.trackingMode == 'indoor') {
      // Indoor estimated distance is accumulated from step contributions.
      // Mixed sessions ending outdoors retain the existing GPS validation policy.
      distanceKm = WorkoutMetricsCalculator.distanceMetersToKm(
        state.distanceMeters,
      );
      distanceSelectionPolicy = state.activityType.toLowerCase() == 'running'
          ? 'live_accumulated_adaptive_run_steps'
          : 'live_accumulated_adaptive_walk_steps';
    } else if (enableTrajectoryPreprocessing &&
        state.trackingMode == 'outdoor' &&
        rawGpsPositions.length >= 2) {
      if (filteredRouteDistanceM > 0) {
        distanceKm = filteredRouteDistanceM / 1000.0;
        distanceSelectionPolicy = 'aekf_filtered_then_preprocessed_clean';
      } else if (preprocessorResult != null &&
          preprocessorResult.cleanDistanceMeters > 0) {
        distanceKm = preprocessorResult.cleanDistanceMeters / 1000.0;
        distanceSelectionPolicy = 'preprocessed_clean_then_raw_valid_then_live';
      } else {
        distanceKm = legacyDistanceKm;
        distanceSelectionPolicy = 'raw_valid_then_raw_total_then_live';
      }
    } else {
      distanceKm = legacyDistanceKm;
      distanceSelectionPolicy = 'raw_valid_then_raw_total_then_live';
    }

    final avgSpeedKmh = WorkoutMetricsCalculator.computeAverageSpeedKmh(
      distanceKm: distanceKm,
      durationSec: durationSec,
    );

    // Missing step measurements are not inferred from GPS distance.
    final isCycling = state.activityType.toLowerCase() == 'cycling';
    final finalSteps = isCycling ? 0 : math.max(0, state.stepCount);

    // Build canonical coverage_version: 1 metadata and resolve terminal kcal.
    final movingSupportSources = _resolveMovingSupportSources(
      partition: partition,
      motionCoverage: motionCoverage,
      state: state,
    );
    final stationaryEvidenceBasis = partition.confirmedStationaryMs > 0
        ? StationaryEvidenceBasis.gpsStationarySensorPolicy
        : StationaryEvidenceBasis.none;
    final wallReversal = motionCoverage?.wallClockReversalObserved ?? false;
    final clockBasis = CoverageClockBasis(
      elapsedClock: ElapsedClockBasis.monotonicStopwatch,
      captureClockMapping: wallReversal
          ? CaptureClockMapping.wallReversalObserved
          : (partition.elapsedActiveMs == 0 ||
                    (partition.supportedMovingMs == 0 &&
                        partition.confirmedStationaryMs == 0)
                ? CaptureClockMapping.unavailable
                : CaptureClockMapping.compatibleUtcWall),
      wallClockReversalObserved: wallReversal,
    );
    final distanceTimeAlignment = _resolveDistanceTimeAlignment(
      partition: partition,
      movingSupportSources: movingSupportSources,
      state: state,
      distanceKm: distanceKm,
      wallReversal: wallReversal,
      hasUnsupportedAggregateSteps:
          motionCoverage?.hasUnsupportedAggregateSteps ?? false,
    );

    final (weightKgUsed, resolvedWeightProvenance) = _resolveWeightProvenance(
      userProfile: userProfile,
      weightProvenance: weightProvenance,
    );

    final isCompendiumDistance =
        UserProfile.compendiumDistanceMet(activityType: state.activityType) !=
        null;

    CalorieComputationResult? calorieCalc;
    var resolvedCalories = caloriesBurned;
    if (distanceSelectionPolicy == kRecordedGpsDistancePolicy) {
      if (distanceKm <= 0 ||
          movingTimeSec <= 0 ||
          partition.movingAvailability == MovingAvailability.unavailable) {
        resolvedCalories = 0;
      } else if (userProfile != null) {
        calorieCalc = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
          profile: userProfile,
          activityType: state.activityType,
          distanceMeters: distanceKm * 1000.0,
          durationSec: durationSec,
          movingDurationSec: movingTimeSec,
        );
        resolvedCalories = calorieCalc.kcal;
      } else {
        // Legacy direct-call fallback when no UserProfile snapshot is provided.
        resolvedCalories = state.caloriesBurned;
      }
    } else if (userProfile != null) {
      if (isCompendiumDistance &&
          (distanceKm <= 0 ||
              movingTimeSec <= 0 ||
              partition.movingAvailability == MovingAvailability.unavailable)) {
        resolvedCalories = 0;
      } else {
        calorieCalc = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
          profile: userProfile,
          activityType: state.activityType,
          distanceMeters: distanceKm * 1000.0,
          durationSec: durationSec,
          movingDurationSec: movingTimeSec,
        );
        resolvedCalories = isCompendiumDistance
            ? calorieCalc.kcal
            : math.max(caloriesBurned, calorieCalc.kcal);
      }
    }

    final (
      energyBasis,
      metCodeUsed,
      metValueUsed,
      caloriesAvailability,
    ) = _resolveEnergyProvenance(
      partition: partition,
      isCompendiumDistance: isCompendiumDistance,
      distanceTimeAlignment: distanceTimeAlignment,
      weightKgUsed: weightKgUsed,
      distanceKm: distanceKm,
      calorieCalc: calorieCalc,
    );

    if (isCompendiumDistance &&
        (partition.movingAvailability == MovingAvailability.unavailable ||
            distanceKm <= 0)) {
      resolvedCalories = 0;
    }

    final metricAvailability = _resolveMetricAvailability(
      partition: partition,
      distanceTimeAlignment: distanceTimeAlignment,
      distanceKm: distanceKm,
      isCycling: isCycling,
      finalSteps: finalSteps,
      caloriesAvailability: caloriesAvailability,
    );

    final coverage = MeasurementCoverage(
      coverageVersion: kMeasurementCoverageVersion,
      elapsedActiveMs: partition.elapsedActiveMs,
      manualPausedMs: partition.manualPausedMs,
      supportedMovingMs: partition.supportedMovingMs,
      confirmedStationaryMs: partition.confirmedStationaryMs,
      unknownActiveMs: partition.unknownActiveMs,
      coverageCompleteness: partition.coverageCompleteness,
      movingAvailability: partition.movingAvailability,
      movingSupportSources: movingSupportSources,
      stationaryEvidenceBasis: stationaryEvidenceBasis,
      clockBasis: clockBasis,
      distanceTimeAlignment: distanceTimeAlignment,
      metricAvailability: metricAvailability,
      weightKgUsed: weightKgUsed,
      weightProvenance: resolvedWeightProvenance,
      energyBasis: energyBasis,
      metCodeUsed: metCodeUsed,
      metValueUsed: metValueUsed,
      sourceGeneration: gpsAlgorithm,
    );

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

    // The DB column is `uuid`, so the fallback must also be a valid UUID.
    // (A raw epoch string here would make the Supabase insert fail with
    // "invalid input syntax for type uuid", losing the workout silently.)
    final sessionId = _isUuid(state.sessionId)
        ? state.sessionId!
        : const Uuid().v4();

    final routeMetrics = <String, dynamic>{
      if (state.status == RecordingState.stopping ||
          state.status == RecordingState.finished)
        'scientific_result_version': 1,
      kMeasurementCoverageKey: coverage.toJson(),
      'unallocated_lap_distance_km': unallocatedLapDistanceKm,
      'unallocated_lap_duration_sec': unallocatedLapDurationSec,
      'lap_split_conservation_status': lapConservationStatus,
      'gps_algorithm': gpsAlgorithm,
      'dbscan_enabled': false,
      'filter_branch': 'experiment/ekf4-field-recording',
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
      'gps_live_distance_m': state.gpsDistanceMeters,
      'oxford_detected_step_count': state.researchDetectedSteps,
      if (state.activityType.toLowerCase() == 'walking')
        'forest_oak_detected_step_count': state.forestOakDetectedSteps,
      'xu_detected_step_count': state.xuDetectedSteps,
      if (state.stepDistanceMeters > 0)
        'step_length_fallback':
            'renaudin_cohort_mean_frequency_or_population_step',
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
    final session = WorkoutSession(
      id: sessionId,
      userId: userId,
      activityType: state.activityType,
      startedAt:
          state.startedAt?.toUtc() ??
          finishedAt.toUtc().subtract(Duration(seconds: durationSec)),
      endedAt: finishedAt.toUtc(),
      durationSec: durationSec,
      movingTimeSec: movingTimeSec,
      distanceKm: distanceKm,
      steps: finalSteps,
      avgSpeedKmh: avgSpeedKmh,
      caloriesKcal: resolvedCalories.toDouble(),
      mode: state.trackingMode,
      createdAt: finishedAt.toUtc(),
      lapSplits: state.lapSplits,
      gpsAnalysis: gpsAnalysis,
      filteredRouteJson: _encodeRouteSegments(filteredRouteSegments),
      matchedRouteJson: reconstructionResult != null
          ? _encodeReconstructedSegments(reconstructionResult.points)
          : '[]',
      routeMatchStatus: reconstructionResult != null
          ? (reconstructionResult.method == ReconstructionMethod.linearChord
                ? 'reconstructed_linear'
                : 'reconstructed_pchip')
          : 'pending',
      routeDistanceSource: 'filtered',
      routeMatchMetricsJson: jsonEncode(routeMetrics),
    );

    return WorkoutSessionFinalization(
      sessionId: sessionId,
      caloriesBurned: resolvedCalories,
      avgSpeedKmh: avgSpeedKmh,
      gpsAnalysis: gpsAnalysis,
      session: session,
    );
  }
}

List<MovingSupportSource> _resolveMovingSupportSources({
  required QuantizedCoveragePartition partition,
  required MotionCoverageSnapshot? motionCoverage,
  required WorkoutSessionState state,
}) {
  if (partition.supportedMovingMs == 0) {
    return const [MovingSupportSource.none];
  }
  if (motionCoverage != null) {
    final sources = <MovingSupportSource>[];
    for (final candidate in const [
      MovingSupportSource.oakEstimatedPositiveIntervals,
      MovingSupportSource.gpsAcceptedEdgeTicks,
      MovingSupportSource.legacyStepTickerHeuristic,
    ]) {
      final list = motionCoverage.movingIntervalsBySource[candidate];
      if (list != null && list.isNotEmpty) {
        sources.add(candidate);
      }
    }
    if (sources.isNotEmpty) return sources;
  }
  if (state.recordingSource == 'gps') {
    return const [MovingSupportSource.gpsAcceptedEdgeTicks];
  }
  if (state.forestOakDetectedSteps > 0) {
    return const [MovingSupportSource.oakEstimatedPositiveIntervals];
  }
  return const [MovingSupportSource.legacyStepTickerHeuristic];
}

DistanceTimeAlignment _resolveDistanceTimeAlignment({
  required QuantizedCoveragePartition partition,
  required List<MovingSupportSource> movingSupportSources,
  required WorkoutSessionState state,
  required double distanceKm,
  required bool wallReversal,
  required bool hasUnsupportedAggregateSteps,
}) {
  if (partition.elapsedActiveMs == 0 ||
      (distanceKm <= 0 && partition.supportedMovingMs == 0)) {
    return DistanceTimeAlignment.notApplicable;
  }
  if (partition.supportedMovingMs == 0) {
    return DistanceTimeAlignment.unalignedPartialOrAggregate;
  }
  final hasGpsTicks = movingSupportSources.contains(
    MovingSupportSource.gpsAcceptedEdgeTicks,
  );
  final hasStepSupport =
      movingSupportSources.contains(
        MovingSupportSource.oakEstimatedPositiveIntervals,
      ) ||
      movingSupportSources.contains(
        MovingSupportSource.legacyStepTickerHeuristic,
      );
  if (hasGpsTicks && state.stepDistanceMeters == 0 && !wallReversal) {
    return DistanceTimeAlignment.alignedGpsEdges;
  }
  if (hasStepSupport &&
      state.gpsDistanceMeters == 0 &&
      partition.unknownActiveMs == 0 &&
      !wallReversal &&
      !hasUnsupportedAggregateSteps) {
    return DistanceTimeAlignment.alignedSupportedStepIntervals;
  }
  return DistanceTimeAlignment.unalignedPartialOrAggregate;
}

(double?, WeightProvenance) _resolveWeightProvenance({
  required UserProfile? userProfile,
  required WeightProvenance? weightProvenance,
}) {
  if (userProfile == null ||
      !userProfile.weightKg.isFinite ||
      userProfile.weightKg <= 0 ||
      userProfile.weightKg > kMeasurementMaxWeightKg) {
    return (null, WeightProvenance.unavailable);
  }
  if (weightProvenance == WeightProvenance.defaultFallback60kg &&
      userProfile.weightKg == kMeasurementDefaultFallbackWeightKg) {
    return (
      kMeasurementDefaultFallbackWeightKg,
      WeightProvenance.defaultFallback60kg,
    );
  }
  return (userProfile.weightKg, WeightProvenance.userProfile);
}

(EnergyBasis, String?, double?, MetricAvailabilityStatus)
_resolveEnergyProvenance({
  required QuantizedCoveragePartition partition,
  required bool isCompendiumDistance,
  required DistanceTimeAlignment distanceTimeAlignment,
  required double? weightKgUsed,
  required double distanceKm,
  required CalorieComputationResult? calorieCalc,
}) {
  if (partition.elapsedActiveMs == 0) {
    return (
      EnergyBasis.unavailable,
      null,
      null,
      MetricAvailabilityStatus.notApplicable,
    );
  }
  if (!isCompendiumDistance) {
    return (
      EnergyBasis.legacyUnspecified,
      null,
      null,
      MetricAvailabilityStatus.legacyUnspecified,
    );
  }
  if (partition.movingAvailability == MovingAvailability.unavailable ||
      weightKgUsed == null) {
    return (
      EnergyBasis.unavailable,
      null,
      null,
      MetricAvailabilityStatus.unavailable,
    );
  }
  if (partition.movingAvailability == MovingAvailability.confirmedZero) {
    return (
      EnergyBasis.grossCompendium2024_1kcalPerKgH,
      null,
      null,
      MetricAvailabilityStatus.available,
    );
  }
  if (distanceTimeAlignment ==
      DistanceTimeAlignment.unalignedPartialOrAggregate) {
    // Do not compute/claim total kcal from unaligned numerator and denominator.
    return (
      EnergyBasis.unavailable,
      null,
      null,
      MetricAvailabilityStatus.unavailable,
    );
  }
  final availability =
      partition.movingAvailability == MovingAvailability.complete
      ? MetricAvailabilityStatus.available
      : MetricAvailabilityStatus.partialEstimate;
  if (distanceKm <= 0) {
    return (
      EnergyBasis.grossCompendium2024_1kcalPerKgH,
      null,
      null,
      availability,
    );
  }
  return (
    EnergyBasis.grossCompendium2024_1kcalPerKgH,
    calorieCalc?.metCode,
    calorieCalc?.metValue,
    availability,
  );
}

CoverageMetricAvailability _resolveMetricAvailability({
  required QuantizedCoveragePartition partition,
  required DistanceTimeAlignment distanceTimeAlignment,
  required double distanceKm,
  required bool isCycling,
  required int finalSteps,
  required MetricAvailabilityStatus caloriesAvailability,
}) {
  if (partition.elapsedActiveMs == 0) {
    return const CoverageMetricAvailability(
      distance: MetricAvailabilityStatus.notApplicable,
      avgSpeed: MetricAvailabilityStatus.notApplicable,
      avgPace: MetricAvailabilityStatus.notApplicable,
      movingSpeed: MetricAvailabilityStatus.notApplicable,
      movingPace: MetricAvailabilityStatus.notApplicable,
      cadence: MetricAvailabilityStatus.notApplicable,
      calories: MetricAvailabilityStatus.notApplicable,
      maxSpeed: MetricAvailabilityStatus.notApplicable,
    );
  }

  final MetricAvailabilityStatus distanceAvail;
  if (distanceTimeAlignment ==
          DistanceTimeAlignment.unalignedPartialOrAggregate &&
      distanceKm > 0) {
    distanceAvail = MetricAvailabilityStatus.partialEstimate;
  } else if (partition.coverageCompleteness ==
          CoverageCompleteness.unavailable &&
      distanceKm <= 0) {
    distanceAvail = MetricAvailabilityStatus.unavailable;
  } else {
    distanceAvail = MetricAvailabilityStatus.available;
  }

  final avgPaceAvail = distanceKm > 0
      ? distanceAvail
      : MetricAvailabilityStatus.unavailable;

  final hasAlignedPositiveMoving =
      (distanceTimeAlignment == DistanceTimeAlignment.alignedGpsEdges ||
          distanceTimeAlignment ==
              DistanceTimeAlignment.alignedSupportedStepIntervals) &&
      (partition.movingAvailability == MovingAvailability.complete ||
          partition.movingAvailability == MovingAvailability.partial) &&
      distanceKm > 0;

  final movingRateAvail = hasAlignedPositiveMoving
      ? (partition.movingAvailability == MovingAvailability.complete
            ? MetricAvailabilityStatus.available
            : MetricAvailabilityStatus.partialEstimate)
      : MetricAvailabilityStatus.unavailable;

  final MetricAvailabilityStatus cadenceAvail;
  if (isCycling) {
    cadenceAvail = MetricAvailabilityStatus.notApplicable;
  } else if (finalSteps > 0 && partition.supportedMovingMs > 0) {
    cadenceAvail = partition.movingAvailability == MovingAvailability.complete
        ? MetricAvailabilityStatus.available
        : MetricAvailabilityStatus.partialEstimate;
  } else {
    cadenceAvail = MetricAvailabilityStatus.unavailable;
  }

  return CoverageMetricAvailability(
    distance: distanceAvail,
    avgSpeed: distanceAvail,
    avgPace: avgPaceAvail,
    movingSpeed: movingRateAvail,
    movingPace: movingRateAvail,
    cadence: cadenceAvail,
    calories: caloriesAvailability,
    maxSpeed: MetricAvailabilityStatus.unavailable,
  );
}

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool _isUuid(String? value) => value != null && _uuidPattern.hasMatch(value);

String _encodeRouteSegments(List<List<LatLng>> segments) {
  final jsonSegments = segments
      .where((segment) => segment.isNotEmpty)
      .map(
        (segment) => segment
            .map((point) => {'lat': point.latitude, 'lng': point.longitude})
            .toList(growable: false),
      )
      .toList(growable: false);
  return jsonEncode(jsonSegments);
}

String _encodeReconstructedSegments(List<ReconstructedPoint> points) {
  if (points.isEmpty) return '[]';
  final segments = <List<Map<String, dynamic>>>[];
  var currentSegment = <Map<String, dynamic>>[];

  for (final p in points) {
    if (p.gapType == ReconstructionGapType.indeterminateOutage &&
        currentSegment.isNotEmpty) {
      segments.add(currentSegment);
      currentSegment = <Map<String, dynamic>>[];
    }
    currentSegment.add({
      'lat': p.point.latitude,
      'lng': p.point.longitude,
      'interpolated': p.isInterpolated,
      'gap_type': p.gapType.name,
    });
  }
  if (currentSegment.isNotEmpty) {
    segments.add(currentSegment);
  }
  return jsonEncode(segments);
}
