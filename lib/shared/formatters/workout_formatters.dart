import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';

// Shared workout formatters.

class WorkoutFormatters {
  /// Exact international mile in kilometers (1 mi = 1,609.344 m).
  static const double kKmPerMile = 1.609344;

  static double kmToMi(double km) => km / kKmPerMile;

  static double miToKm(double mi) => mi * kKmPerMile;

  static double kmhToMph(double kmh) => kmh / kKmPerMile;

  static double mphToKmh(double mph) => mph * kKmPerMile;

  static String distanceUnitLabel({bool useMetric = true}) =>
      useMetric ? 'km' : 'mi';

  static String speedUnitLabel({bool useMetric = true}) =>
      useMetric ? 'km/h' : 'mph';

  static String formatSplitCount(int count, AppLanguage language) {
    final label = language == AppLanguage.vi
        ? 'chặng'
        : (count == 1 ? 'split' : 'splits');
    return '$count $label';
  }

  /// Format calories.
  static String formatCalories(int calories) {
    return '$calories kcal';
  }

  /// Format duration from minutes.
  static String formatDuration(int durationMinutes) {
    if (durationMinutes < 60) {
      return '$durationMinutes min';
    }

    final hours = durationMinutes ~/ 60;
    final minutes = durationMinutes % 60;

    if (minutes == 0) {
      return '${hours}h';
    }

    return '${hours}h ${minutes}min';
  }

  /// Format duration from seconds.
  static String formatDurationFromSeconds(int durationSeconds) {
    if (durationSeconds <= 0) return '0s';

    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;
    final seconds = durationSeconds % 60;

    if (hours > 0) {
      if (seconds == 0) {
        return '${hours}h ${minutes}m';
      }
      return '${hours}h ${minutes}m ${seconds}s';
    }

    if (minutes > 0) {
      if (seconds == 0) {
        return '${minutes}m';
      }
      return '${minutes}m ${seconds}s';
    }

    return '${seconds}s';
  }

  /// Format elapsed duration in clock style for workout screens.
  static String formatElapsedClock(int totalSeconds) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }

    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Format distance.
  static String formatDistance(
    double distanceKm, {
    bool useMetric = true,
    int decimals = 1,
  }) {
    if (!distanceKm.isFinite) return '--';
    final distance = useMetric ? distanceKm : kmToMi(distanceKm);
    return '${distance.toStringAsFixed(decimals)} ${distanceUnitLabel(useMetric: useMetric)}';
  }

  /// Compute average speed from persisted distance and duration.
  static double computeAverageSpeedKmh({
    required double distanceKm,
    required int durationSec,
  }) {
    return WorkoutMetricsCalculator.computeAverageSpeedKmh(
      distanceKm: distanceKm,
      durationSec: durationSec,
    );
  }

  /// Canonical primary average speed (km/h): `distanceKm / (elapsedActiveSec / 3600)`.
  ///
  /// Returns `null` when either input is non-positive or non-finite.
  static double? computePrimaryAvgSpeedKmh({
    required double distanceKm,
    required int elapsedActiveSec,
    int? elapsedActiveMs,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
  }) {
    if (isCoverageMalformed ||
        !isMetricAvailable(coverage?.metricAvailability.avgSpeed)) {
      return null;
    }
    final exactMs = coverage?.elapsedActiveMs ?? elapsedActiveMs;
    if (distanceKm == 0 &&
        (exactMs ?? 0) > 0 &&
        coverage?.movingAvailability == MovingAvailability.confirmedZero) {
      return 0;
    }
    final value = exactMs == null
        ? WorkoutMetricsCalculator.computeAverageSpeedKmh(
            distanceKm: distanceKm,
            durationSec: elapsedActiveSec,
          )
        : WorkoutMetricsCalculator.computeAverageSpeedKmhFromMilliseconds(
            distanceKm: distanceKm,
            durationMs: exactMs,
          );
    return value.isFinite && value > 0 ? value : null;
  }

  /// Canonical primary average pace (min/km): `(elapsedActiveSec / 60) / distanceKm`.
  ///
  /// Exact reciprocal of [computePrimaryAvgSpeedKmh] (`speedKmh * paceMinPerKm == 60`).
  /// Returns `null` when either input is non-positive or non-finite.
  static double? computePrimaryPaceMinPerKm({
    required double distanceKm,
    required int elapsedActiveSec,
    int? elapsedActiveMs,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
  }) {
    if (isCoverageMalformed ||
        !isMetricAvailable(coverage?.metricAvailability.avgPace)) {
      return null;
    }
    final exactMs = coverage?.elapsedActiveMs ?? elapsedActiveMs;
    final value = exactMs == null
        ? WorkoutMetricsCalculator.computePaceMinPerKm(
            distanceKm: distanceKm,
            durationSec: elapsedActiveSec,
          )
        : WorkoutMetricsCalculator.computePaceMinPerKmFromMilliseconds(
            distanceKm: distanceKm,
            durationMs: exactMs,
          );
    return value.isFinite && value > 0 ? value : null;
  }

  static bool isMetricAvailable(MetricAvailabilityStatus? availability) =>
      availability != MetricAvailabilityStatus.unavailable &&
      availability != MetricAvailabilityStatus.notApplicable;

  /// The stored scalar remains a compatibility field even when a versioned
  /// measurement claim explicitly marks distance as unavailable. Absence of
  /// coverage on legacy rows is not proof either way; display the stored
  /// scalar without manufacturing a new verified claim.
  static bool canDisplayDistance({
    required double distanceKm,
    MetricAvailabilityStatus? distanceAvailability,
    bool isCoverageMalformed = false,
  }) =>
      !isCoverageMalformed &&
      distanceKm.isFinite &&
      distanceKm >= 0 &&
      isMetricAvailable(distanceAvailability);

  /// Standardized cadence (steps per minute) across Summary and Details.
  ///
  /// Returns `null` (unavailable) for Cycling (`not_applicable`), malformed
  /// coverage, explicit `unavailable`/`not_applicable` cadence availability, or
  /// non-positive steps/supported moving duration. Never falls back to elapsed
  /// duration when moving support is absent. Clamped to `[0, 270]` spm.
  static int? computeAverageCadenceSpm({
    required String activityType,
    required int steps,
    required double? supportedMovingSec,
    MetricAvailabilityStatus? cadenceAvailability,
    bool isCoverageMalformed = false,
  }) {
    if (activityType.toLowerCase() == 'cycling') return null;
    if (isCoverageMalformed) return null;
    if (cadenceAvailability == MetricAvailabilityStatus.unavailable ||
        cadenceAvailability == MetricAvailabilityStatus.notApplicable) {
      return null;
    }
    if (steps <= 0 ||
        supportedMovingSec == null ||
        !supportedMovingSec.isFinite ||
        supportedMovingSec <= 0) {
      return null;
    }
    final spm = (steps * 60.0 / supportedMovingSec).round();
    return spm.clamp(0, 270);
  }

  /// Format pace from speed in km/h.
  static String formatPaceFromSpeedKmh(
    double speedKmh, {
    bool useMetric = true,
  }) {
    if (!speedKmh.isFinite || speedKmh < 0.1) return '--';
    final effectiveSpeed = useMetric ? speedKmh : kmhToMph(speedKmh);
    if (!effectiveSpeed.isFinite || effectiveSpeed <= 0) return '--';
    final totalSeconds = (3600 / effectiveSpeed).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}/${distanceUnitLabel(useMetric: useMetric)}';
  }

  /// Format pace directly from persisted distance and elapsed active duration.
  static String formatPaceFromDistanceAndDuration({
    required double distanceKm,
    required int durationSec,
    int? elapsedActiveMs,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
    bool useMetric = true,
  }) {
    final paceMinPerKm = computePrimaryPaceMinPerKm(
      distanceKm: distanceKm,
      elapsedActiveSec: durationSec,
      elapsedActiveMs: elapsedActiveMs,
      coverage: coverage,
      isCoverageMalformed: isCoverageMalformed,
    );
    if (paceMinPerKm == null) return '--';
    return formatSplitPace(paceMinPerKm, useMetric: useMetric);
  }

  /// Format pace directly from elapsed seconds per kilometer.
  static String formatPaceFromSecondsPerKm(
    double paceSecPerKm, {
    bool useMetric = true,
  }) {
    if (!paceSecPerKm.isFinite || paceSecPerKm <= 0) return '--';
    return formatSplitPace(paceSecPerKm / 60.0, useMetric: useMetric);
  }

  /// Format moving pace by excluding detected rest time from the duration.
  static String formatMovingPaceFromDistanceAndDuration({
    required double distanceKm,
    required int durationSec,
    required int restDurationSec,
    bool useMetric = true,
  }) {
    final movingDurationSec = durationSec - restDurationSec;
    if (movingDurationSec <= 0) return '--';
    return formatPaceFromDistanceAndDuration(
      distanceKm: distanceKm,
      durationSec: movingDurationSec,
      useMetric: useMetric,
    );
  }

  static String formatSplitPace(double paceMinPerKm, {bool useMetric = true}) {
    if (!paceMinPerKm.isFinite || paceMinPerKm <= 0) return '--';
    final effectivePace = useMetric ? paceMinPerKm : paceMinPerKm * kKmPerMile;
    if (!effectivePace.isFinite || effectivePace <= 0) return '--';
    final totalSeconds = (effectivePace * 60.0).round();
    final safeMinutes = totalSeconds ~/ 60;
    final paceSeconds = totalSeconds % 60;
    return '$safeMinutes:${paceSeconds.toString().padLeft(2, '0')}/${distanceUnitLabel(useMetric: useMetric)}';
  }

  /// Format speed directly from persisted distance and duration.
  static String formatSpeedFromDistanceAndDuration({
    required double distanceKm,
    required int durationSec,
    bool useMetric = true,
  }) {
    final speedKmh = computePrimaryAvgSpeedKmh(
      distanceKm: distanceKm,
      elapsedActiveSec: durationSec,
    );
    if (speedKmh == null) return '--';
    final speed = useMetric ? speedKmh : kmhToMph(speedKmh);
    return speed.toStringAsFixed(speed >= 10 ? 0 : 1);
  }

  static double splitOrderingPace(
    WorkoutLapSplit split, {
    required bool showSpeed,
  }) {
    if (!showSpeed) return split.paceMinPerKm;
    return computePrimaryPaceMinPerKm(
          distanceKm: split.distanceKm,
          elapsedActiveSec: split.durationSeconds,
        ) ??
        0;
  }

  static String formatSplitSpeed(
    WorkoutLapSplit split, {
    required bool useMetric,
  }) {
    final speed = formatSpeedFromDistanceAndDuration(
      distanceKm: split.distanceKm,
      durationSec: split.durationSeconds,
      useMetric: useMetric,
    );
    return speed == '--'
        ? speed
        : '$speed ${speedUnitLabel(useMetric: useMetric)}';
  }

  /// Format activity label with translation support.
  static String formatActivityType(String activityType, [AppLanguage? lang]) {
    if (activityType.isEmpty) return activityType;
    final lower = activityType.toLowerCase();
    if (lang == AppLanguage.vi) {
      switch (lower) {
        case 'running':
        case 'run':
          return 'Chạy bộ';
        case 'walking':
        case 'walk':
          return 'Đi bộ';
        case 'cycling':
        case 'cycle':
        case 'bike':
          return 'Đạp xe';
        default:
          return activityType[0].toUpperCase() + activityType.substring(1);
      }
    }
    return activityType[0].toUpperCase() + activityType.substring(1);
  }
}
