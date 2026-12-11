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

final class StandardRecordCalorieCalculator implements RecordCalorieCalculator {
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
  }) {
    final partition = coverage.partition();
    final ownedMovingMs =
        coverage.matchesGpsDistanceKm(distanceMeters / 1000.0) &&
            partition.conflictingOverlapUs == 0 &&
            partition.supportedMovingMs > 0
        ? partition.supportedMovingMs
        : null;
    final calculated = WorkoutMetricsCalculator.computeCaloriesKcal(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      elapsedActiveMs: partition.elapsedActiveMs,
      supportedMovingMs: ownedMovingMs,
    );
    final available =
        UserProfile.compendiumDistanceMet(activityType: activityType) == null ||
        ownedMovingMs != null ||
        (distanceMeters == 0 &&
            partition.movingAvailability == MovingAvailability.confirmedZero);
    return (
      value: requiresGpsTracking
          ? calculated
          : math.max(previousCalories, calculated),
      available: available,
    );
  }
}
