part of 'record_providers.dart';

extension _RecordMetrics on WorkoutSessionNotifier {
  ({int value, bool available}) _computeCalories({
    double? distanceMeters,
    int? durationSec,
  }) {
    final profile = UserProfile(
      id: 'active-session',
      userId: _ref.read(currentUserIdProvider) ?? 'active-session',
      weightKg: _weightKg,
      heightCm: (_heightCm ?? 170).clamp(50.0, 250.0),
      legacyAge: 0,
      gender: _gender ?? 'male',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
    final activeDistanceMeters =
        distanceMeters ?? _processingState.distanceMeters;
    final coverage = _motionAccounting.buildSnapshot(
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
    );
    final partition = coverage.partition();
    final ownedMovingMs =
        coverage.matchesGpsDistanceKm(activeDistanceMeters / 1000.0) &&
            partition.conflictingOverlapUs == 0 &&
            partition.supportedMovingMs > 0
        ? partition.supportedMovingMs
        : null;
    final calculated = WorkoutMetricsCalculator.computeCaloriesKcal(
      profile: profile,
      activityType: _processingState.activityType,
      distanceMeters: activeDistanceMeters,
      durationSec: durationSec ?? _processingState.durationSeconds,
      movingDurationSec: _processingState.movingTimeSeconds,
      elapsedActiveMs: partition.elapsedActiveMs,
      supportedMovingMs: ownedMovingMs,
    );
    final available =
        UserProfile.compendiumDistanceMet(
              activityType: _processingState.activityType,
            ) ==
            null ||
        ownedMovingMs != null ||
        (activeDistanceMeters == 0 &&
            partition.movingAvailability == MovingAvailability.confirmedZero);
    return (
      value: _requiresGpsTracking(_processingState.activityType)
          ? calculated
          : math.max(_processingState.caloriesBurned, calculated),
      available: available,
    );
  }
}
