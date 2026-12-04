import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';

class CalorieComputationResult {
  const CalorieComputationResult({
    required this.kcal,
    required this.unroundedKcal,
    required this.metCode,
    required this.metValue,
    required this.speedKmh,
    this.usesPublishedRunningSpeedRange = false,
  });

  final int kcal;
  final double unroundedKcal;
  final String? metCode;
  final double? metValue;
  final double speedKmh;
  final bool usesPublishedRunningSpeedRange;
}

class WorkoutMetricsCalculator {
  const WorkoutMetricsCalculator._();

  static const publishedRunningSpeedRangeGeneration =
      'compendium_2024_running_speed_range';

  static double distanceMetersToKm(double distanceMeters) {
    if (!distanceMeters.isFinite || distanceMeters <= 0) return 0.0;
    return distanceMeters / 1000.0;
  }

  static double computeAverageSpeedKmh({
    required double distanceKm,
    required int durationSec,
  }) {
    if (!distanceKm.isFinite || distanceKm <= 0 || durationSec <= 0) return 0.0;
    return distanceKm / (durationSec / 3600.0);
  }

  static double computePaceMinPerKm({
    required double distanceKm,
    required int durationSec,
  }) {
    if (!distanceKm.isFinite || distanceKm <= 0 || durationSec <= 0) return 0.0;
    return durationSec / 60.0 / distanceKm;
  }

  static double computeAverageSpeedKmhFromMilliseconds({
    required double distanceKm,
    required int durationMs,
  }) {
    if (!distanceKm.isFinite || distanceKm <= 0 || durationMs <= 0) return 0.0;
    final speed = distanceKm * Duration.millisecondsPerHour / durationMs;
    return speed.isFinite ? speed : 0.0;
  }

  static double computePaceMinPerKmFromMilliseconds({
    required double distanceKm,
    required int durationMs,
  }) {
    if (!distanceKm.isFinite || distanceKm <= 0 || durationMs <= 0) return 0.0;
    final pace = durationMs / Duration.millisecondsPerMinute / distanceKm;
    return pace.isFinite ? pace : 0.0;
  }

  static CalorieComputationResult computeCaloriesWithProvenance({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    int? movingDurationSec,
    int? elapsedActiveMs,
    int? supportedMovingMs,
  }) {
    final distanceKm = distanceMetersToKm(distanceMeters);
    final isCompendiumDistance =
        UserProfile.compendiumDistanceMet(activityType: activityType) != null;
    if (isCompendiumDistance &&
        (elapsedActiveMs != null || supportedMovingMs != null)) {
      // In versioned measurements the caller must own the numerator and its
      // matching supported interval. Missing support has no numeric estimate.
      final activeMs =
          elapsedActiveMs ?? durationSec * Duration.millisecondsPerSecond;
      final movingMs = supportedMovingMs ?? 0;
      final speed = computeAverageSpeedKmhFromMilliseconds(
        distanceKm: distanceKm,
        durationMs: movingMs,
      );
      final eligible = speed > 0 &&
          movingMs <= activeMs &&
          profile.weightKg.isFinite &&
          profile.weightKg > 0;
      final published = eligible && activityType.toLowerCase() == 'running'
          ? UserProfile.publishedRunningMetForSpeed(speed)
          : null;
      final entry = eligible
          ? published ?? UserProfile.compendiumDistanceMet(
              activityType: activityType,
              speedKmh: speed,
            )
          : null;
      final unrounded = entry == null
          ? 0.0
          : entry.met *
                profile.weightKg *
                movingMs /
                Duration.millisecondsPerHour;
      return CalorieComputationResult(
        kcal: unrounded.isFinite ? unrounded.round() : 0,
        unroundedKcal: unrounded.isFinite ? unrounded : 0.0,
        metCode: unrounded.isFinite ? entry?.code : null,
        metValue: unrounded.isFinite ? entry?.met : null,
        speedKmh: speed,
        usesPublishedRunningSpeedRange: unrounded.isFinite && published != null,
      );
    }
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
    int? elapsedActiveMs,
    int? supportedMovingMs,
  }) {
    return computeCaloriesWithProvenance(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      elapsedActiveMs: elapsedActiveMs,
      supportedMovingMs: supportedMovingMs,
    ).kcal;
  }
}
