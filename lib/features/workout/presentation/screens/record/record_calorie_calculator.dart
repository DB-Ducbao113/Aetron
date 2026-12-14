import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

/// Pure calorie calculation boundary; knows nothing about Riverpod, timers,
/// record lifecycle, or GPS and step source selection.
abstract interface class RecordCalorieCalculator {
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
  });
}

/// Optional evidence inputs keep replacement calculators source compatible.
abstract interface class RecordCalorieEvidenceCalculator
    implements RecordCalorieCalculator {
  @override
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  });
}

final class StandardRecordCalorieCalculator
    implements RecordCalorieEvidenceCalculator {
  const StandardRecordCalorieCalculator();

  @override
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  }) {
    final result = calculateDisclosure(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      previousCalories: previousCalories,
      coverage: coverage,
      requiresGpsTracking: requiresGpsTracking,
      hasDistanceLedger: hasDistanceLedger,
      weightProvenance: weightProvenance,
      stepDistanceMeters: stepDistanceMeters,
      gpsDistanceMeters: gpsDistanceMeters,
    );
    return (value: result.value, available: result.available);
  }

  ({int value, bool available, bool partial, bool lessThanOne})
  calculateDisclosure({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  }) {
    final partition = coverage.partition();
    final ownedMovingMs =
        coverage.matchesGpsDistanceKm(distanceMeters / 1000.0) &&
            partition.conflictingOverlapUs == 0 &&
            partition.supportedMovingMs > 0
        ? partition.supportedMovingMs
        : null;
    final capture =
        !hasDistanceLedger || weightProvenance != WeightProvenance.userProfile
        ? null
        : coverage.captureGpsEnergySupport;
    final partialSupport =
        coverage.partialGpsEnergySupport ??
        (capture == null
            ? null
            : (
                distanceMeters: capture.distanceMeters,
                movingMs: capture.movingMs,
              ));
    final partialGpsCalories =
        ownedMovingMs == null &&
        partialSupport != null &&
        stepDistanceMeters == 0 &&
        gpsDistanceMeters > 0 &&
        partition.conflictingOverlapUs == 0 &&
        coverage.movingIntervalsBySource.length == 1 &&
        coverage.movingIntervalsBySource.containsKey(
          MovingSupportSource.gpsAcceptedEdgeTicks,
        ) &&
        partialSupport.movingMs <= partition.supportedMovingMs;
    final calculation = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
      profile: profile,
      activityType: activityType,
      distanceMeters: partialGpsCalories
          ? partialSupport.distanceMeters
          : distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      elapsedActiveMs: partition.elapsedActiveMs,
      supportedMovingMs: partialGpsCalories
          ? partialSupport.movingMs
          : ownedMovingMs,
    );
    final available =
        UserProfile.compendiumDistanceMet(activityType: activityType) == null ||
        ownedMovingMs != null ||
        (partialGpsCalories &&
            calculation.metCode != null &&
            calculation.metValue != null) ||
        (distanceMeters == 0 &&
            partition.movingAvailability == MovingAvailability.confirmedZero);
    return (
      value: requiresGpsTracking
          ? calculation.kcal
          : math.max(previousCalories, calculation.kcal),
      available: available,
      partial:
          available &&
          (partialGpsCalories ||
              partition.movingAvailability == MovingAvailability.partial),
      lessThanOne:
          available &&
          calculation.kcal == 0 &&
          calculation.unroundedKcal > 0 &&
          calculation.unroundedKcal < 1,
    );
  }
}
