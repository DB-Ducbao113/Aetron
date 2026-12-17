import 'dart:convert';
import 'dart:math' as math;
import 'package:fitness_exercise_application/core/constants/debug_config.dart';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_trajectory_preparation.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_coverage_assembler.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_route_audit_builder.dart';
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

    final preparedRoute = const WorkoutTrajectoryPreparation().prepare(
      state: state,
      rawGpsPositions: rawGpsPositions,
      filteredRouteSegments: filteredRouteSegments,
      enableTrajectoryPreprocessing: enableTrajectoryPreprocessing,
      enableTrajectoryReconstruction: enableTrajectoryReconstruction,
      reconstructionMethod: reconstructionMethod,
    );
    final preprocessorResult = preparedRoute.preprocessing;
    final reconstructionResult = preparedRoute.reconstruction;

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
    final coverageResult = const WorkoutCoverageAssembler().assemble(
      state: state,
      motionCoverage: motionCoverage,
      partition: partition,
      userProfile: userProfile,
      weightProvenance: weightProvenance,
      distanceLedger: distanceLedger,
      motionValidation: motionValidation,
      distanceSelectionPolicy: distanceSelectionPolicy,
      distanceKm: distanceKm,
      durationSec: durationSec,
      movingTimeSec: movingTimeSec,
      caloriesBurned: caloriesBurned,
      isCycling: isCycling,
    );
    final coverage = coverageResult.coverage;
    final resolvedCalories = coverageResult.calories;

    // The DB column is `uuid`, so the fallback must also be a valid UUID.
    // (A raw epoch string here would make the Supabase insert fail with
    // "invalid input syntax for type uuid", losing the workout silently.)
    final sessionId = _isUuid(state.sessionId)
        ? state.sessionId!
        : const Uuid().v4();
    final routeMetrics = const WorkoutRouteAuditBuilder().build(
      state: state,
      sessionId: sessionId,
      finishedAt: finishedAt,
      distanceKm: distanceKm,
      durationSec: durationSec,
      movingTimeSec: movingTimeSec,
      finalSteps: finalSteps,
      resolvedCalories: resolvedCalories,
      hasUnallocatableLapJump: hasUnallocatableLapJump,
      isCycling: isCycling,
      gpsAlgorithm: gpsAlgorithm,
      distanceSelectionPolicy: distanceSelectionPolicy,
      verification: verification,
      gpsAnalysis: gpsAnalysis,
      coverage: coverage,
      selectedPartial: coverageResult.selectedPartial,
      selectedNative: coverageResult.selectedNative,
      selectedCaptureEvidence: coverageResult.selectedCaptureEvidence,
      distanceLedger: distanceLedger,
      partition: partition,
      rawGpsPositions: rawGpsPositions,
      motionValidation: motionValidation,
      motionDistanceSources: motionDistanceSources,
      runningCalibrationReference: runningCalibrationReference,
      filteredRouteDistanceM: filteredRouteDistanceM,
      legacyDistanceKm: legacyDistanceKm,
      preprocessorResult: preprocessorResult,
      reconstructionResult: reconstructionResult,
      enableTrajectoryPreprocessing: enableTrajectoryPreprocessing,
    );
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
