import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:intl/intl.dart';

const String kWorkoutMissingMetric = '—';

String normalizeWorkoutMissingMetric(String raw) {
  if (raw == '--' || raw.contains('NaN') || raw.contains('Infinity')) {
    return kWorkoutMissingMetric;
  }
  return raw;
}

String formatSafeSplitPace(double paceMinPerKm, {required bool useMetric}) {
  if (!paceMinPerKm.isFinite || paceMinPerKm <= 0) {
    return kWorkoutMissingMetric;
  }
  final factor = useMetric ? 60.0 : 60.0 * WorkoutFormatters.kKmPerMile;
  final totalSeconds = paceMinPerKm * factor;
  if (!totalSeconds.isFinite || totalSeconds > kMeasurementMaxSafeInteger) {
    return kWorkoutMissingMetric;
  }
  return normalizeWorkoutMissingMetric(
    WorkoutFormatters.formatSplitPace(paceMinPerKm, useMetric: useMetric),
  );
}

final NumberFormat _stepIntegerFormat = NumberFormat('#,###', 'en_US');

String formatWorkoutStepCount(int steps) =>
    _stepIntegerFormat.format(steps < 0 ? 0 : steps);

String _formatProjectedSeconds(int projectedSec, double exactSec) =>
    projectedSec > 0
    ? WorkoutFormatters.formatDurationFromSeconds(projectedSec)
    : '${exactSec.toStringAsFixed(1)}s';

typedef MovingMetricResult = ({
  String formatted,
  bool hasValue,
  double? supportedSec,
  bool showElapsed,
});

typedef CaloriesMetricResult = ({
  bool available,
  String value,
  String subtitle,
});

typedef StepsMetricResult = ({
  String value,
  String? unit,
  int? cadenceSpm,
  String cadenceSubtitle,
});

MovingMetricResult _resolveCoverageMoving(
  int durationSec,
  MeasurementCoverage coverage,
  MovingMetricResult missing,
) {
  if (coverage.movingAvailability == MovingAvailability.confirmedZero) {
    return (
      formatted: '0:00',
      hasValue: true,
      supportedSec: null,
      showElapsed: durationSec > 0,
    );
  }
  final supported =
      coverage.movingAvailability == MovingAvailability.complete ||
      coverage.movingAvailability == MovingAvailability.partial;
  final exact = coverage.supportedMovingExactSec;
  if (!supported || coverage.supportedMovingMs <= 0 || !exact.isFinite) {
    return missing;
  }
  final floored = coverage
      .toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)
      .supportedMovingSec;
  return (
    formatted: _formatProjectedSeconds(floored, exact),
    hasValue: true,
    supportedSec: exact,
    showElapsed: durationSec > floored,
  );
}

MovingMetricResult resolveMovingMetric({
  required int durationSec,
  required int movingSec,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
}) {
  final missing = (
    formatted: kWorkoutMissingMetric,
    hasValue: false,
    supportedSec: null,
    showElapsed: durationSec > 0,
  );
  if (isMalformed) {
    return missing;
  }
  if (coverage != null) {
    return _resolveCoverageMoving(durationSec, coverage, missing);
  }
  if (movingSec > 0) {
    return (
      formatted: WorkoutFormatters.formatDurationFromSeconds(movingSec),
      hasValue: true,
      supportedSec: movingSec.toDouble(),
      showElapsed: durationSec > movingSec,
    );
  }
  return missing;
}

String resolveStationaryMetric({
  required MeasurementCoverage? coverage,
  required bool isMalformed,
}) {
  if (isMalformed || coverage == null || coverage.confirmedStationaryMs < 0) {
    return kWorkoutMissingMetric;
  }
  final exact = coverage.confirmedStationaryExactSec;
  if (coverage.confirmedStationaryMs > 0 && exact.isFinite) {
    final floored = coverage
        .toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)
        .confirmedStationarySec;
    return _formatProjectedSeconds(floored, exact);
  }
  if (coverage.unknownActiveMs == 0 && coverage.elapsedActiveMs > 0) {
    return '0s';
  }
  return kWorkoutMissingMetric;
}

String resolveMovingPaceMetric({
  required double? distanceKm,
  required bool hasDistance,
  required double? supportedMovingSec,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required bool useMetric,
}) {
  if (isMalformed || coverage == null || !hasDistance || distanceKm == null) {
    return kWorkoutMissingMetric;
  }
  final status = coverage.metricAvailability.movingPace;
  final okStatus =
      status == MetricAvailabilityStatus.available ||
      status == MetricAvailabilityStatus.partialEstimate;
  final alignment = coverage.distanceTimeAlignment;
  final okAlignment =
      alignment != DistanceTimeAlignment.unalignedPartialOrAggregate &&
      alignment != DistanceTimeAlignment.notApplicable;
  final okSeconds =
      supportedMovingSec != null &&
      supportedMovingSec.isFinite &&
      supportedMovingSec > 0 &&
      coverage.supportedMovingMs > 0;
  if (!okStatus || !okAlignment || !okSeconds || distanceKm <= 0) {
    return kWorkoutMissingMetric;
  }
  final paceMinPerKm = (coverage.supportedMovingMs / 60000.0) / distanceKm;
  return formatSafeSplitPace(paceMinPerKm, useMetric: useMetric);
}

String _partialCalorieSubtitle(MeasurementCoverage coverage, AppLanguage lang) {
  final sources = coverage.movingSupportSources;
  final hasGps = sources.contains(MovingSupportSource.gpsAcceptedEdgeTicks);
  final hasSteps = sources.any(
    (source) =>
        source != MovingSupportSource.gpsAcceptedEdgeTicks &&
        source != MovingSupportSource.none,
  );
  final key = hasGps && !hasSteps
      ? 'calories_supported_gps'
      : hasSteps && !hasGps
      ? 'calories_supported_steps'
      : 'calories_supported_active';
  return AppTranslations.get(key, lang);
}

CaloriesMetricResult resolveCaloriesMetric({
  required double caloriesKcal,
  bool? measuredLessThanOne,
  bool isProofOverride = false,
  required double? distanceKm,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required bool usesRecordedGps,
  bool allowLegacyZeroCalories = false,
  required AppLanguage lang,
}) {
  final missingSub = lang == AppLanguage.vi
      ? 'Chưa đủ dữ liệu cân nặng/vận động'
      : 'Missing weight or motion data';
  final missing = (
    available: false,
    value: kWorkoutMissingMetric,
    subtitle: missingSub,
  );
  final inRange =
      caloriesKcal.isFinite &&
      caloriesKcal >= 0 &&
      caloriesKcal <= kMeasurementMaxSafeInteger;
  if (isMalformed || !inRange) {
    return missing;
  }
  final zeroConfirmed =
      usesRecordedGps ||
      (distanceKm != null && distanceKm.isFinite && distanceKm == 0);
  final allowed = isProofOverride
      ? true
      : coverage != null
      ? WorkoutFormatters.isMetricAvailable(
          coverage.metricAvailability.calories,
        )
      : (caloriesKcal > 0 || zeroConfirmed || allowLegacyZeroCalories);
  if (!allowed) {
    return missing;
  }
  final coverageIsPartial =
      coverage?.metricAvailability.calories ==
      MetricAvailabilityStatus.partialEstimate;
  final partial = isProofOverride || coverageIsPartial;
  final rounded = caloriesKcal.round();
  final subOne = measuredLessThanOne == true || (partial && rounded == 0);
  return (
    available: true,
    value: subOne
        ? '<1'
        : partial
        ? '~$rounded'
        : '$rounded',
    subtitle: partial
        ? (coverageIsPartial
              ? _partialCalorieSubtitle(coverage!, lang)
              : AppTranslations.get(
                  subOne
                      ? 'calories_partial_sub_one'
                      : 'calories_partial_estimate',
                  lang,
                ))
        : AppTranslations.get('est_calories_gross', lang),
  );
}

StepsMetricResult resolveStepsMetric({
  required String activityType,
  required bool supportsSteps,
  required int steps,
  required double? supportedMovingSec,
  double? supportedCadenceSpm,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required AppLanguage lang,
}) {
  final isVi = lang == AppLanguage.vi;
  final unit = isVi ? 'bước' : 'steps';
  final cadenceLabel = isVi ? 'Guồng chân' : 'Cadence';
  final confirmedZero =
      coverage?.movingAvailability == MovingAvailability.confirmedZero &&
      steps == 0;
  final show = supportsSteps && !isMalformed && (steps > 0 || confirmedZero);
  final cadence = show
      ? (supportedCadenceSpm?.round() ??
            WorkoutFormatters.computeAverageCadenceSpm(
              activityType: activityType,
              steps: steps,
              supportedMovingSec: supportedMovingSec,
              cadenceAvailability: coverage?.metricAvailability.cadence,
              isCoverageMalformed: isMalformed,
            ))
      : null;
  var subtitle = AppTranslations.get('metric_unavailable', lang);
  if (cadence != null) {
    subtitle = '$cadence spm · $cadenceLabel';
  } else if (show && steps > 0) {
    subtitle = '$cadenceLabel: $kWorkoutMissingMetric';
  }
  return (
    value: show ? formatWorkoutStepCount(steps) : kWorkoutMissingMetric,
    unit: show ? unit : null,
    cadenceSpm: cadence,
    cadenceSubtitle: subtitle,
  );
}

(String, String?) resolveMaxSpeedMetric({
  required double? maxSpeedKmh,
  required MeasurementCoverage? coverage,
  required bool isMalformed,
  required bool useMetric,
}) {
  final valid =
      !isMalformed &&
      WorkoutFormatters.isMetricAvailable(
        coverage?.metricAvailability.maxSpeed,
      ) &&
      maxSpeedKmh != null &&
      maxSpeedKmh.isFinite &&
      maxSpeedKmh > 0;
  if (!valid) {
    return (kWorkoutMissingMetric, null);
  }
  final display = useMetric
      ? maxSpeedKmh
      : WorkoutFormatters.kmhToMph(maxSpeedKmh);
  if (!display.isFinite) {
    return (kWorkoutMissingMetric, null);
  }
  return (
    normalizeWorkoutMissingMetric(display.toStringAsFixed(1)),
    WorkoutFormatters.speedUnitLabel(useMetric: useMetric),
  );
}
