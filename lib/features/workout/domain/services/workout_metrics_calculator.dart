import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';

class CalorieComputationResult {
  const CalorieComputationResult({
    required this.kcal,
    required this.unroundedKcal,
    required this.metCode,
    required this.metValue,
    required this.speedKmh,
  });

  final int kcal;
  final double unroundedKcal;
  final String? metCode;
  final double? metValue;
  final double speedKmh;
}

class WorkoutMetricsCalculator {
  const WorkoutMetricsCalculator._();

  static double distanceMetersToKm(double distanceMeters) {
    if (distanceMeters <= 0) return 0.0;
    return distanceMeters / 1000.0;
  }

  static double computeAverageSpeedKmh({
    required double distanceKm,
    required int durationSec,
  }) {
    if (distanceKm <= 0 || durationSec <= 0) return 0.0;
    return distanceKm / (durationSec / 3600.0);
  }

  static double computePaceMinPerKm({
    required double distanceKm,
    required int durationSec,
  }) {
    if (distanceKm <= 0 || durationSec <= 0) return 0.0;
    return durationSec / 60.0 / distanceKm;
  }

  static CalorieComputationResult computeCaloriesWithProvenance({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    int? movingDurationSec,
  }) {
    final distanceKm = distanceMetersToKm(distanceMeters);
    final effectiveMovingSec = movingDurationSec ?? durationSec;
    final avgMovingSpeedKmh = computeAverageSpeedKmh(
      distanceKm: distanceKm,
      durationSec: effectiveMovingSec,
    );

    final unrounded = profile.calculateCalories(
      activityType: activityType,
      distanceKm: distanceKm,
      speedKmh: avgMovingSpeedKmh,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
    );
    final isCompendiumDistance =
        UserProfile.compendiumDistanceMet(activityType: activityType) != null;
    final hasPositiveCompendiumEnergy =
        isCompendiumDistance &&
        distanceKm > 0 &&
        effectiveMovingSec > 0 &&
        profile.weightKg.isFinite &&
        profile.weightKg > 0;
    final entry = hasPositiveCompendiumEnergy
        ? UserProfile.compendiumDistanceMet(
            activityType: activityType,
            speedKmh: avgMovingSpeedKmh,
          )
        : null;

    return CalorieComputationResult(
      kcal: unrounded.round(),
      unroundedKcal: unrounded,
      metCode: entry?.code,
      metValue: entry?.met,
      speedKmh: avgMovingSpeedKmh,
    );
  }

  static int computeCaloriesKcal({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    int? movingDurationSec,
  }) {
    return computeCaloriesWithProvenance(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
    ).kcal;
  }
}
