import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

/// Assembles coverage and calorie claims from confirmed measurement evidence.
class WorkoutCoverageAssembler {
  const WorkoutCoverageAssembler();

  ({
    MeasurementCoverage? coverage,
    int calories,
    ({double distanceMeters, int movingMs})? selectedPartial,
    ({
      double distanceMeters,
      int movingMs,
      int captureDurationUs,
      int selectedEdgeCount,
    })?
    selectedCaptureEvidence,
  })
  assemble({
    required WorkoutSessionState state,
    required MotionCoverageSnapshot? motionCoverage,
    required QuantizedCoveragePartition? partition,
    required UserProfile? userProfile,
    required WeightProvenance? weightProvenance,
    required AdaptiveDistanceLedger? distanceLedger,
    required Map<String, Object?>? motionValidation,
    required String distanceSelectionPolicy,
    required double distanceKm,
    required int durationSec,
    required int movingTimeSec,
    required int caloriesBurned,
    required bool isCycling,
  }) {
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
              (distanceSelectionPolicy == kRecordedGpsDistancePolicy ||
                  distanceSelectionPolicy ==
                      'adaptive_exclusive_intervals_v1') &&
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

    return (
      coverage: coverage,
      calories: resolvedCalories,
      selectedPartial: selectedPartial,
      selectedCaptureEvidence: selectedCaptureEvidence,
    );
  }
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
