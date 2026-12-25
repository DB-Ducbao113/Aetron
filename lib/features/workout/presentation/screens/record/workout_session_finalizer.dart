import 'dart:convert';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/capture_calorie_evidence.dart';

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
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

class WorkoutSessionFinalization {
  final String sessionId;
  final int caloriesBurned;
  final bool? caloriesAvailable;
  final double avgSpeedKmh;
  final WorkoutGpsAnalysis gpsAnalysis;
  final WorkoutSession session;

  const WorkoutSessionFinalization({
    required this.sessionId,
    required this.caloriesBurned,
    this.caloriesAvailable,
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
    AdaptiveDistanceLedger? distanceLedger,
    Map<String, Object?>? motionValidation,
    Map<String, double>? motionDistanceSources,
    String? runningCalibrationReference,
    bool hasUnallocatableLapJump = false,
    bool enableTrajectoryPreprocessing = kEnableTrajectoryPreprocessing,
    bool enableTrajectoryReconstruction = kEnableTrajectoryReconstruction,
    ReconstructionMethod? reconstructionMethod,
  }) {
    var gpsAnalysis = trackingEngine.analyzeGpsWorkout(
      GpsWorkoutAnalysisInput(
        rawPositions: rawGpsPositions,
        activityType: state.activityType,
        totalDurationSec: state.durationSeconds,
        fallbackDistanceMeters: state.distanceMeters,
      ),
    );

    final partition = motionCoverage?.partition();
    final durationSec = partition == null
        ? state.durationSeconds
        : partition.elapsedActiveMs ~/ Duration.millisecondsPerSecond;
    final movingTimeSec = partition == null
        ? math.min(state.movingTimeSeconds, durationSec)
        : partition.supportedMovingMs ~/ Duration.millisecondsPerSecond;

    final canReconstruct =
        enableTrajectoryReconstruction &&
        rawGpsPositions.length >= 2 &&
        state.trackingMode == 'outdoor' &&
        state.adaptiveStepCount == 0 &&
        state.stepDistanceMeters == 0 &&
        !state.isIndoorSyntheticRoute &&
        filteredRouteSegments.length <= 1;
    final preprocessorResult = _preprocessRoute(
      rawGpsPositions: rawGpsPositions,
      activityType: state.activityType,
      enabled: enableTrajectoryPreprocessing || canReconstruct,
    );
    final reconstructionResult =
        canReconstruct &&
            preprocessorResult != null &&
            preprocessorResult.processedPoints.isNotEmpty
        ? _reconstructRoute(
            preprocessorResult: preprocessorResult,
            activityType: state.activityType,
            requestedMethod: reconstructionMethod,
          )
        : null;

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
    if (distanceLedger != null) {
      if ((distanceLedger.distanceMeters - state.distanceMeters).abs() > 1e-7) {
        throw StateError('Canonical distance differs from Record');
      }
      distanceKm = distanceLedger.distanceMeters / 1000;
      distanceSelectionPolicy = 'adaptive_exclusive_intervals_v1';
    } else if (state.stepDistanceMeters > 0) {
      // Record has already assigned every accepted GPS/native interval to
      // exactly one owner. Route display geometry must not replace either
      // component at save time or create an independent distance authority.
      final gpsMeters = state.gpsDistanceMeters;
      distanceKm = WorkoutMetricsCalculator.distanceMetersToKm(
        state.distanceMeters,
      );
      distanceSelectionPolicy = gpsMeters > 0
          ? 'segmented_gps_plus_step_distance'
          : 'live_step_distance_only';
    } else if (rawGpsPositions.isNotEmpty &&
        const [
          'walking',
          'running',
          'cycling',
        ].contains(state.activityType.toLowerCase())) {
      distanceKm = WorkoutMetricsCalculator.distanceMetersToKm(
        state.distanceMeters,
      );
      distanceSelectionPolicy = kRecordedGpsDistancePolicy;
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

    final avgSpeedKmh = partition == null
        ? WorkoutMetricsCalculator.computeAverageSpeedKmh(
            distanceKm: distanceKm,
            durationSec: durationSec,
          )
        : WorkoutMetricsCalculator.computeAverageSpeedKmhFromMilliseconds(
            distanceKm: distanceKm,
            durationMs: partition.elapsedActiveMs,
          );
    final isCycling = state.activityType.toLowerCase() == 'cycling';
    // Unsupported native counts remain in the raw archive and motion audit.
    // Only corroborated steps are presented as completed workout steps.
    final finalSteps = isCycling
        ? 0
        : motionValidation == null
        ? math.max(0, state.stepCount)
        : (motionValidation['accepted_steps'] as int? ?? 0);
    final uncertainSteps = motionValidation?['uncertain_steps'] as int? ?? 0;
    final rejectedSteps = motionValidation?['rejected_steps'] as int? ?? 0;
    final measurementStatus = distanceLedger?.verificationFor(
      partition?.elapsedActiveMs ?? state.elapsedActiveMs ?? durationSec * 1000,
    );
    final verification =
        measurementStatus == 'validated' &&
            (uncertainSteps > 0 || rejectedSteps > 0)
        ? 'partial'
        : measurementStatus;
    if (verification != null) {
      gpsAnalysis = WorkoutGpsAnalysis(
        totalDistanceKm: gpsAnalysis.totalDistanceKm,
        validDistanceKm: gpsAnalysis.validDistanceKm,
        suspiciousDistanceKm: gpsAnalysis.suspiciousDistanceKm,
        invalidDistanceKm: gpsAnalysis.invalidDistanceKm,
        restDurationSec: gpsAnalysis.restDurationSec,
        gpsGapCount: gpsAnalysis.gpsGapCount,
        gpsGapDurationSec: gpsAnalysis.gpsGapDurationSec,
        effectivePaceSecPerKm: gpsAnalysis.effectivePaceSecPerKm,
        suspiciousRatio: gpsAnalysis.suspiciousRatio,
        flaggedSegments: gpsAnalysis.flaggedSegments,
        validityFlag: switch (verification) {
          'validated' => WorkoutValidityFlag.verified,
          'partial' => WorkoutValidityFlag.partial,
          _ => WorkoutValidityFlag.unverified,
        },
      );
    }
    final isCompendiumDistance =
        UserProfile.compendiumDistanceMet(activityType: state.activityType) !=
        null;

    MeasurementCoverage? coverage;
    ({double distanceMeters, int movingMs})? selectedPartial;
    ({
      double distanceMeters,
      int movingMs,
      int captureDurationUs,
      int selectedEdgeCount,
    })?
    selectedCaptureEvidence;
    var resolvedCalories = caloriesBurned;
    if (motionCoverage != null && partition != null) {
      final movingSupportSources = partition.supportedMovingMs == 0
          ? const [MovingSupportSource.none]
          : [
              for (final entry
                  in motionCoverage.movingIntervalsBySource.entries)
                if (entry.value.isNotEmpty) entry.key,
            ];
      final alignment =
          partition.elapsedActiveMs == 0 ||
              (distanceKm <= 0 && partition.supportedMovingMs == 0)
          ? DistanceTimeAlignment.notApplicable
          : partition.supportedMovingMs > 0 &&
                partition.conflictingOverlapUs == 0 &&
                !motionCoverage.wallClockReversalObserved &&
                state.stepDistanceMeters == 0 &&
                movingSupportSources.length == 1 &&
                movingSupportSources.first ==
                    MovingSupportSource.gpsAcceptedEdgeTicks &&
                (distanceSelectionPolicy == kRecordedGpsDistancePolicy ||
                    distanceSelectionPolicy ==
                        'adaptive_exclusive_intervals_v1') &&
                motionCoverage.matchesGpsDistanceKm(distanceKm)
          ? DistanceTimeAlignment.alignedGpsEdges
          : DistanceTimeAlignment.unalignedPartialOrAggregate;

      final (weightKgUsed, resolvedWeightProvenance) = _resolveWeightProvenance(
        userProfile: userProfile,
        weightProvenance: weightProvenance,
      );
      CalorieComputationResult? calorieCalc;
      var partialGpsCalories = false;
      if (isCompendiumDistance) {
        resolvedCalories = 0;
        if (userProfile != null &&
            weightKgUsed != null &&
            alignment == DistanceTimeAlignment.alignedGpsEdges) {
          calorieCalc = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
            profile: userProfile,
            activityType: state.activityType,
            distanceMeters: distanceKm * 1000,
            durationSec: durationSec,
            elapsedActiveMs: partition.elapsedActiveMs,
            supportedMovingMs: partition.supportedMovingMs,
          );
          resolvedCalories = calorieCalc.kcal;
        } else {
          final capture =
              distanceLedger == null ||
                  resolvedWeightProvenance != WeightProvenance.userProfile
              ? null
              : motionCoverage.captureGpsEnergySupport;
          final supported =
              motionCoverage.partialGpsEnergySupport ??
              (capture == null
                  ? null
                  : (
                      distanceMeters: capture.distanceMeters,
                      movingMs: capture.movingMs,
                    ));
          // A partially supported workout may report only its independently
          // covered GPS edges. Never pair the whole route with partial time.
          if (userProfile != null &&
              weightKgUsed != null &&
              supported != null &&
              state.stepDistanceMeters == 0 &&
              movingSupportSources.length == 1 &&
              movingSupportSources.single ==
                  MovingSupportSource.gpsAcceptedEdgeTicks &&
              partition.conflictingOverlapUs == 0 &&
              (distanceSelectionPolicy == kRecordedGpsDistancePolicy ||
                  distanceSelectionPolicy ==
                      'adaptive_exclusive_intervals_v1') &&
              supported.movingMs <= partition.supportedMovingMs &&
              (motionCoverage.partialGpsEnergySupport != null ||
                  (capture != null &&
                      !motionCoverage.wallClockReversalObserved &&
                      capture.captureDurationUs >= 1000 &&
                      capture.captureDurationUs <= kMeasurementMaxSafeInteger &&
                      capture.selectedEdgeCount > 0 &&
                      capture.selectedEdgeCount <= kMeasurementMaxSafeInteger &&
                      capture.movingMs > 0 &&
                      capture.captureDurationUs ~/ 1000 == capture.movingMs &&
                      capture.captureDurationUs <=
                          partition.supportedMovingMs * 1000 &&
                      capture.distanceMeters.isFinite &&
                      capture.distanceMeters > 0 &&
                      distanceKm.isFinite &&
                      distanceKm > 0 &&
                      capture.distanceMeters <=
                          distanceKm * 1000 +
                              5e-14 *
                                  math.max(
                                    capture.distanceMeters,
                                    distanceKm * 1000,
                                  )))) {
            final estimate =
                WorkoutMetricsCalculator.computeCaloriesWithProvenance(
                  profile: userProfile,
                  activityType: state.activityType,
                  distanceMeters: supported.distanceMeters,
                  durationSec: durationSec,
                  elapsedActiveMs: partition.elapsedActiveMs,
                  supportedMovingMs: supported.movingMs,
                );
            if (estimate.metCode != null && estimate.metValue != null) {
              calorieCalc = estimate;
              resolvedCalories = estimate.kcal;
              partialGpsCalories = true;
              selectedPartial = supported;
              if (motionCoverage.partialGpsEnergySupport == null) {
                selectedCaptureEvidence = capture;
              }
            }
          }
        }
      } else if (userProfile != null) {
        resolvedCalories = math.max(
          caloriesBurned,
          WorkoutMetricsCalculator.computeCaloriesKcal(
            profile: userProfile,
            activityType: state.activityType,
            distanceMeters: distanceKm * 1000,
            durationSec: durationSec,
            movingDurationSec: movingTimeSec,
          ),
        );
      }

      final (
        energyBasis,
        metCodeUsed,
        metValueUsed,
        caloriesAvailability,
      ) = _resolveEnergyProvenance(
        partition: partition,
        isCompendiumDistance: isCompendiumDistance,
        distanceTimeAlignment: alignment,
        weightKgUsed: weightKgUsed,
        distanceKm: distanceKm,
        calorieCalc: calorieCalc,
        partialGpsCalories: partialGpsCalories,
      );
      final wallReversal = motionCoverage.wallClockReversalObserved;
      coverage = MeasurementCoverage(
        coverageVersion: kMeasurementCoverageVersion,
        elapsedActiveMs: partition.elapsedActiveMs,
        manualPausedMs: partition.manualPausedMs,
        supportedMovingMs: partition.supportedMovingMs,
        confirmedStationaryMs: partition.confirmedStationaryMs,
        unknownActiveMs: partition.unknownActiveMs,
        coverageCompleteness: partition.coverageCompleteness,
        movingAvailability: partition.movingAvailability,
        movingSupportSources: movingSupportSources,
        stationaryEvidenceBasis: partition.confirmedStationaryMs > 0
            ? StationaryEvidenceBasis.gpsStationarySensorPolicy
            : StationaryEvidenceBasis.none,
        clockBasis: CoverageClockBasis(
          elapsedClock: ElapsedClockBasis.monotonicStopwatch,
          captureClockMapping: wallReversal
              ? CaptureClockMapping.wallReversalObserved
              : partition.supportedMovingMs == 0 &&
                    partition.confirmedStationaryMs == 0
              ? CaptureClockMapping.unavailable
              : CaptureClockMapping.compatibleUtcWall,
          wallClockReversalObserved: wallReversal,
        ),
        distanceTimeAlignment: alignment,
        metricAvailability: _resolveMetricAvailability(
          partition: partition,
          distanceTimeAlignment: alignment,
          distanceKm: distanceKm,
          hasAcceptedGpsDistance:
              distanceSelectionPolicy == kRecordedGpsDistancePolicy &&
              state.stepDistanceMeters == 0 &&
              state.gpsDistanceMeters > 0,
          isCycling: isCycling,
          caloriesAvailability: caloriesAvailability,
          hasValidatedMaxSpeed: distanceLedger?.maxValidatedSpeedMs != null,
          hasSupportedCadence:
              (motionValidation?['supported_cadence_spm'] as num? ?? 0) > 0,
          measuredDistanceAvailability: distanceLedger?.availabilityFor(
            partition.elapsedActiveMs,
          ),
        ),
        weightKgUsed: weightKgUsed,
        weightProvenance: resolvedWeightProvenance,
        energyBasis: energyBasis,
        metCodeUsed: metCodeUsed,
        metValueUsed: metValueUsed,
      );
    } else {
      // Historical callers supplied only compatibility scalars. Preserve their
      // calculation and omit the versioned claim rather than invent support.
      if (isCompendiumDistance && (distanceKm <= 0 || movingTimeSec <= 0)) {
        resolvedCalories = 0;
      } else if (userProfile != null) {
        final estimate = WorkoutMetricsCalculator.computeCaloriesKcal(
          profile: userProfile,
          activityType: state.activityType,
          distanceMeters: distanceKm * 1000,
          durationSec: durationSec,
          movingDurationSec: movingTimeSec,
        );
        resolvedCalories = isCompendiumDistance
            ? estimate
            : math.max(caloriesBurned, estimate);
      } else if (distanceSelectionPolicy == kRecordedGpsDistancePolicy) {
        resolvedCalories = state.caloriesBurned;
      }
    }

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
    final adaptiveSnapshot = distanceLedger?.snapshot(
      sessionId: sessionId,
      endUs: finishedAt.difference(state.startedAt!).inMicroseconds,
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
      // Client recordings start pending; GPS quality is a separate concern.
      'achievement_eligibility': {
        'version': 1,
        'status': 'pending',
        'authority': 'client',
      },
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
      if (coverage?.metricAvailability.calories ==
              MetricAvailabilityStatus.partialEstimate &&
          selectedPartial != null) ...{
        'calorie_supported_gps_distance_m': selectedPartial.distanceMeters,
        'calorie_supported_gps_moving_ms': selectedPartial.movingMs,
        'calorie_scope': selectedCaptureEvidence == null
            ? 'supported_gps_edges_only'
            : captureCalorieScope,
        if (selectedCaptureEvidence != null)
          'calorie_evidence': {
            'version': 1,
            'basis':
                'accepted_capture_edges_corroborated_by_positive_timer_events',
            'selection':
                'chronological_whole_edge_under_supported_moving_budget',
            'capture_duration_us': selectedCaptureEvidence.captureDurationUs,
            'selected_edge_count': selectedCaptureEvidence.selectedEdgeCount,
          },
      },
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
      caloriesAvailable: switch (coverage?.metricAvailability.calories) {
        MetricAvailabilityStatus.available ||
        MetricAvailabilityStatus.partialEstimate => true,
        MetricAvailabilityStatus.unavailable ||
        MetricAvailabilityStatus.notApplicable => false,
        _ => null,
      },
      avgSpeedKmh: avgSpeedKmh,
      gpsAnalysis: gpsAnalysis,
      session: session,
    );
  }
}

TrajectoryPreprocessingResult? _preprocessRoute({
  required List<Position> rawGpsPositions,
  required String activityType,
  required bool enabled,
}) {
  if (!enabled || rawGpsPositions.isEmpty) return null;
  try {
    final limits = KinematicLimits.forActivity(activityType);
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
    return batchPreprocessor.process(rawSamples);
  } catch (_) {
    // A malformed raw trajectory cannot prevent saving the live workout.
    return null;
  }
}

TrajectoryReconstructionResult? _reconstructRoute({
  required TrajectoryPreprocessingResult preprocessorResult,
  required String activityType,
  required ReconstructionMethod? requestedMethod,
}) {
  try {
    const reconstructionEngine = KinematicTrajectoryReconstructionEngine();
    final candidate = reconstructionEngine.reconstructTrajectory(
      points: preprocessorResult.processedPoints,
      activityType: activityType,
      method:
          requestedMethod ??
          switch ((
            activityType.toLowerCase(),
            const bool.hasEnvironment(
              'FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD',
            ),
            kTrajectoryReconstructionMethod,
          )) {
            ('cycling', false, _) => ReconstructionMethod.monotonePchip,
            (_, _, 'monotonePchip') => ReconstructionMethod.monotonePchip,
            (_, _, 'fritschCarlsonS2') => ReconstructionMethod.fritschCarlsonS2,
            _ => ReconstructionMethod.linearChord,
          },
    );
    // Keep the previously validated geometry on dense routes.
    if (candidate.interpolatedPointCount > 0 ||
        candidate.indeterminateGapCount > 0) {
      return candidate;
    }
  } catch (_) {
    // Reconstruction is optional and cannot prevent session persistence.
  }
  return null;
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
  bool partialGpsCalories = false,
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
  if (partition.movingAvailability == MovingAvailability.confirmedZero &&
      distanceKm == 0) {
    return (
      EnergyBasis.grossCompendium2024_1kcalPerKgH,
      null,
      null,
      MetricAvailabilityStatus.available,
    );
  }
  if (partialGpsCalories && calorieCalc != null) {
    return (
      EnergyBasis.grossCompendium2024_1kcalPerKgH,
      calorieCalc.metCode,
      calorieCalc.metValue,
      MetricAvailabilityStatus.partialEstimate,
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
  required bool hasAcceptedGpsDistance,
  required bool isCycling,
  required MetricAvailabilityStatus caloriesAvailability,
  String? measuredDistanceAvailability,
  bool hasValidatedMaxSpeed = false,
  bool hasSupportedCadence = false,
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
  if (measuredDistanceAvailability != null) {
    distanceAvail = switch (measuredDistanceAvailability) {
      'available' => MetricAvailabilityStatus.available,
      'partial_estimate' => MetricAvailabilityStatus.partialEstimate,
      _ => MetricAvailabilityStatus.unavailable,
    };
  } else if (distanceTimeAlignment ==
          DistanceTimeAlignment.unalignedPartialOrAggregate &&
      distanceKm > 0 &&
      !hasAcceptedGpsDistance) {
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

  // Cadence uses accepted native capture intervals in motion_validation.
  // A cumulative count divided by unrelated GPS moving time is unsupported.
  final cadenceAvail = isCycling
      ? MetricAvailabilityStatus.notApplicable
      : hasSupportedCadence
      ? MetricAvailabilityStatus.partialEstimate
      : MetricAvailabilityStatus.unavailable;

  return CoverageMetricAvailability(
    distance: distanceAvail,
    avgSpeed: distanceAvail,
    avgPace: avgPaceAvail,
    movingSpeed: movingRateAvail,
    movingPace: movingRateAvail,
    cadence: cadenceAvail,
    calories: caloriesAvailability,
    maxSpeed: hasValidatedMaxSpeed
        ? MetricAvailabilityStatus.available
        : MetricAvailabilityStatus.unavailable,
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
