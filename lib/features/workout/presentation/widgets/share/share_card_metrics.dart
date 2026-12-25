import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart'
    show resolveCaloriesMetric;
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

const String kShareMetricPlaceholder = '—';

final NumberFormat _integerFormatter = NumberFormat('#,###', 'en_US');

enum ShareActivityKind { running, walking, hiking, cycling, other }

ShareActivityKind resolveShareActivityKind(String activityType) =>
    switch (activityType.trim().toLowerCase()) {
      'cycling' || 'cycle' || 'bike' => ShareActivityKind.cycling,
      'walking' || 'walk' => ShareActivityKind.walking,
      'hiking' || 'hike' => ShareActivityKind.hiking,
      'running' || 'run' => ShareActivityKind.running,
      _ => ShareActivityKind.other,
    };

@immutable
class ShareCardMetrics {
  const ShareCardMetrics({
    required this.activityKind,
    required this.activityBadge,
    required this.canShowDistance,
    required this.distanceDisplay,
    required this.durationDisplay,
    required this.primaryMetricLabel,
    required this.primaryMetricValue,
    required this.speedDisplay,
    required this.paceDisplay,
    required this.caloriesDisplay,
    required this.hasCalories,
    this.hasPartialCalories = false,
    this.partialCaloriesSubtitle,
    required this.stepsDisplay,
    required this.hasSteps,
    required this.dateDisplay,
  });

  final ShareActivityKind activityKind;
  final String activityBadge;
  final bool canShowDistance;
  final String distanceDisplay;
  final String durationDisplay;
  final String primaryMetricLabel;
  final String primaryMetricValue;
  final String speedDisplay;
  final String paceDisplay;
  final String caloriesDisplay;
  final bool hasCalories;
  final bool hasPartialCalories;
  final String? partialCaloriesSubtitle;
  final String stepsDisplay;
  final bool hasSteps;
  final String dateDisplay;

  factory ShareCardMetrics.resolve({
    required String activityType,
    required double distanceKm,
    required int durationSeconds,
    required double avgSpeedKmh,
    required int calories,
    required int steps,
    required bool useMetricUnits,
    required AppLanguage currentLang,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
    DateTime? startedAt,
  }) {
    final isVi = currentLang == AppLanguage.vi;
    final trimmedActivity = activityType.trim();
    final kind = resolveShareActivityKind(trimmedActivity);
    final isCycling = kind == ShareActivityKind.cycling;
    final canDisplayDistance = _canShowDistance(
      distanceKm: distanceKm,
      coverage: coverage,
      isCoverageMalformed: isCoverageMalformed,
    );
    final safeDistanceKm = canDisplayDistance
        ? _normalizeZero(distanceKm)
        : 0.0;
    final distanceDisplay = _formatDistanceDisplay(
      canDisplayDistance: canDisplayDistance,
      distanceKm: safeDistanceKm,
      useMetricUnits: useMetricUnits,
    );
    final distanceVisible = distanceDisplay != kShareMetricPlaceholder;
    final hasValidDuration = _isValidSafeInt(durationSeconds);
    final durationDisplay = hasValidDuration
        ? WorkoutFormatters.formatDurationFromSeconds(durationSeconds)
        : kShareMetricPlaceholder;
    final speedKmh = _resolveSpeedKmh(
      canDisplayDistance: distanceVisible,
      hasValidDuration: hasValidDuration,
      distanceKm: safeDistanceKm,
      durationSeconds: durationSeconds,
      avgSpeedKmh: avgSpeedKmh,
      coverage: coverage,
      isCoverageMalformed: isCoverageMalformed,
    );
    final speedDisplay = _formatSpeed(speedKmh, useMetricUnits: useMetricUnits);
    final paceDisplay = _resolvePaceDisplay(
      canDisplayDistance: distanceVisible,
      hasValidDuration: hasValidDuration,
      distanceKm: safeDistanceKm,
      durationSeconds: durationSeconds,
      coverage: coverage,
      isCoverageMalformed: isCoverageMalformed,
      useMetricUnits: useMetricUnits,
    );
    final hasCalories =
        !isCoverageMalformed &&
        _isValidSafeInt(calories) &&
        WorkoutFormatters.isMetricAvailable(
          coverage?.metricAvailability.calories,
        );
    final partialCalories =
        hasCalories &&
        coverage?.metricAvailability.calories ==
            MetricAvailabilityStatus.partialEstimate;
    final calorieValue = partialCalories
        ? (calories == 0 ? '<1' : '~${_integerFormatter.format(calories)}')
        : _integerFormatter.format(calories);
    final caloriesDisplay = hasCalories
        ? '$calorieValue kcal'
        : kShareMetricPlaceholder;
    final supportsSteps =
        kind == ShareActivityKind.running ||
        kind == ShareActivityKind.walking ||
        kind == ShareActivityKind.hiking;
    final hasSteps =
        !isCoverageMalformed && supportsSteps && _isValidSafeInt(steps, min: 1);
    final stepsDisplay = hasSteps
        ? _integerFormatter.format(steps)
        : kShareMetricPlaceholder;
    final localTimestamp = (startedAt ?? DateTime.now()).toLocal();

    return ShareCardMetrics(
      activityKind: kind,
      activityBadge: WorkoutFormatters.formatActivityType(
        trimmedActivity,
        currentLang,
      ).toUpperCase(),
      canShowDistance: distanceVisible,
      distanceDisplay: distanceDisplay,
      durationDisplay: durationDisplay,
      primaryMetricLabel: _primaryLabel(isCycling: isCycling, isVi: isVi),
      primaryMetricValue: isCycling ? speedDisplay : paceDisplay,
      speedDisplay: speedDisplay,
      paceDisplay: paceDisplay,
      caloriesDisplay: caloriesDisplay,
      hasCalories: hasCalories,
      hasPartialCalories: partialCalories,
      partialCaloriesSubtitle: partialCalories
          ? resolveCaloriesMetric(
              caloriesKcal: calories.toDouble(),
              distanceKm: safeDistanceKm,
              coverage: coverage,
              isMalformed: isCoverageMalformed,
              usesRecordedGps: false,
              lang: currentLang,
            ).subtitle
          : null,
      stepsDisplay: stepsDisplay,
      hasSteps: hasSteps,
      dateDisplay: _formatDate(localTimestamp),
    );
  }
}

double _normalizeZero(double value) => value == 0.0 ? 0.0 : value;

bool _isValidSafeInt(int value, {int min = 0}) =>
    value.isFinite && value >= min && value <= kMeasurementMaxSafeInteger;

bool _canShowDistance({
  required double distanceKm,
  required MeasurementCoverage? coverage,
  required bool isCoverageMalformed,
}) =>
    distanceKm.isFinite &&
    WorkoutFormatters.canDisplayDistance(
      distanceKm: distanceKm,
      distanceAvailability: coverage?.metricAvailability.distance,
      isCoverageMalformed: isCoverageMalformed,
    );

String _formatDistanceDisplay({
  required bool canDisplayDistance,
  required double distanceKm,
  required bool useMetricUnits,
}) {
  if (!canDisplayDistance) {
    return kShareMetricPlaceholder;
  }
  final converted = useMetricUnits
      ? distanceKm
      : WorkoutFormatters.kmToMi(distanceKm);
  if (!converted.isFinite) {
    return kShareMetricPlaceholder;
  }
  final raw = WorkoutFormatters.formatDistance(
    _normalizeZero(distanceKm),
    useMetric: useMetricUnits,
    decimals: 2,
  );
  return _normalizePlaceholder(raw);
}

double? _resolveSpeedKmh({
  required bool canDisplayDistance,
  required bool hasValidDuration,
  required double distanceKm,
  required int durationSeconds,
  required double avgSpeedKmh,
  required MeasurementCoverage? coverage,
  required bool isCoverageMalformed,
}) {
  if (!canDisplayDistance || !hasValidDuration) {
    return null;
  }
  final computed = WorkoutFormatters.computePrimaryAvgSpeedKmh(
    distanceKm: distanceKm,
    elapsedActiveSec: durationSeconds,
    coverage: coverage,
    isCoverageMalformed: isCoverageMalformed,
  );
  if (computed != null && computed.isFinite && computed >= 0) {
    return _normalizeZero(computed);
  }
  final allowLegacy =
      coverage == null &&
      !isCoverageMalformed &&
      avgSpeedKmh.isFinite &&
      avgSpeedKmh > 0 &&
      durationSeconds > 0;
  return allowLegacy ? _normalizeZero(avgSpeedKmh) : null;
}

String _resolvePaceDisplay({
  required bool canDisplayDistance,
  required bool hasValidDuration,
  required double distanceKm,
  required int durationSeconds,
  required MeasurementCoverage? coverage,
  required bool isCoverageMalformed,
  required bool useMetricUnits,
}) {
  if (!canDisplayDistance || !hasValidDuration || durationSeconds <= 0) {
    return kShareMetricPlaceholder;
  }
  final pace = WorkoutFormatters.computePrimaryPaceMinPerKm(
    distanceKm: distanceKm,
    elapsedActiveSec: durationSeconds,
    coverage: coverage,
    isCoverageMalformed: isCoverageMalformed,
  );
  if (pace == null || !pace.isFinite || pace <= 0) {
    return kShareMetricPlaceholder;
  }
  final effectivePace = useMetricUnits
      ? pace
      : pace * WorkoutFormatters.kKmPerMile;
  final totalSec = effectivePace * 60.0;
  final isRepresentable =
      effectivePace.isFinite &&
      effectivePace > 0 &&
      totalSec.isFinite &&
      totalSec > 0 &&
      totalSec <= kMeasurementMaxSafeInteger;
  if (!isRepresentable) {
    return kShareMetricPlaceholder;
  }
  return _normalizePlaceholder(
    WorkoutFormatters.formatSplitPace(pace, useMetric: useMetricUnits),
  );
}

String _formatSpeed(double? speedKmh, {required bool useMetricUnits}) {
  if (speedKmh == null || !speedKmh.isFinite || speedKmh < 0) {
    return kShareMetricPlaceholder;
  }
  final converted = useMetricUnits
      ? speedKmh
      : WorkoutFormatters.kmhToMph(speedKmh);
  if (!converted.isFinite) {
    return kShareMetricPlaceholder;
  }
  final safeSpeed = _normalizeZero(converted);
  final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
  return '${safeSpeed.toStringAsFixed(1)} $unit';
}

String _primaryLabel({required bool isCycling, required bool isVi}) {
  if (isCycling) {
    return isVi ? 'Tốc độ TB' : 'Avg speed';
  }
  return isVi ? 'Nhịp độ TB' : 'Avg pace';
}

String _normalizePlaceholder(String raw) {
  if (raw == '--' || raw.contains('NaN') || raw.contains('Infinity')) {
    return kShareMetricPlaceholder;
  }
  return raw;
}

String _formatDate(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day.$month.${value.year}';
}
