import 'dart:math' as math;

import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_narrative.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';

double sanitizeStoryKm(double value) => value.isFinite && value > 0 ? value : 0;

int _safePercent(double numerator, double denominator) {
  if (!numerator.isFinite ||
      !denominator.isFinite ||
      numerator <= 0 ||
      denominator <= 0) {
    return 0;
  }
  final raw = (numerator / denominator) * 100.0;
  return raw.isFinite ? raw.round().clamp(0, 100) : 0;
}

@immutable
class StoryBentoMetrics {
  const StoryBentoMetrics({
    required this.dayNames,
    required this.dayDistancesKm,
    required this.peakValueKm,
    required this.peakDayIndex,
    required this.dailyAverageKm,
    required this.maxBarHeightKm,
    required this.peakSharePercent,
    required this.safeCurrentDistanceKm,
    required this.displayTotalDistance,
    required this.distanceUnit,
    required this.percentChange,
    required this.isNewBenchmark,
    required this.isPositive,
    required this.eyebrow,
    required this.groupingSubLabel,
    required this.headline,
    required this.body,
    required this.totalLabel,
    required this.useMetricUnits,
    required this.isVi,
    required this.period,
  });

  final List<String> dayNames;
  final List<double> dayDistancesKm;
  final double peakValueKm;
  final int peakDayIndex;
  final double dailyAverageKm;
  final double maxBarHeightKm;
  final int peakSharePercent;
  final double safeCurrentDistanceKm;
  final double displayTotalDistance;
  final String distanceUnit;
  final double? percentChange;
  final bool isNewBenchmark;
  final bool isPositive;
  final String eyebrow;
  final String? groupingSubLabel;
  final String headline;
  final String body;
  final String totalLabel;
  final bool useMetricUnits;
  final bool isVi;
  final TimePeriod period;

  double toDisplayDistance(double km) {
    final safeKm = sanitizeStoryKm(km);
    final converted = useMetricUnits
        ? safeKm
        : WorkoutFormatters.kmToMi(safeKm);
    return converted.isFinite ? converted : 0.0;
  }

  String exactDayDistance(double km) {
    if (!km.isFinite || km <= 0) {
      return '0';
    }
    final normalizedKm = double.parse(km.toStringAsPrecision(15));
    final display = useMetricUnits
        ? normalizedKm
        : WorkoutFormatters.kmToMi(normalizedKm);
    if (!display.isFinite || display <= 0) {
      return '0';
    }
    final fixed = display < 0.005
        ? display.toStringAsFixed(3)
        : display.toStringAsFixed(2);
    if (fixed.contains('e') || !fixed.contains('.')) {
      return fixed;
    }
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  int sharePercentFor(double km) {
    final total = dayDistancesKm.fold<double>(
      0.0,
      (sum, value) => sum + sanitizeStoryKm(value),
    );
    return _safePercent(km, total);
  }

  String _averageKindLabel() {
    if (period == TimePeriod.week) {
      return isVi ? 'Trung bình ngày' : 'Daily average';
    }
    return isVi ? 'Trung bình theo thứ' : 'Weekday average';
  }

  String chartSummaryLabel() {
    final title = isVi
        ? 'Biểu đồ quãng đường theo thứ'
        : 'Weekday distance chart';
    if (peakDayIndex < 0 || peakValueKm <= 0.05) {
      return isVi ? '$title, chưa có quãng đường' : '$title, no distance yet';
    }
    final peakText =
        '${dayNames[peakDayIndex]} ${toDisplayDistance(peakValueKm).toStringAsFixed(1)} $distanceUnit';
    final avgText =
        '${toDisplayDistance(dailyAverageKm).toStringAsFixed(1)} $distanceUnit';
    final peakLabel = isVi ? 'Cao nhất' : 'Peak';
    final avgLabel = _averageKindLabel();
    return '$title. $peakLabel: $peakText. $avgLabel: $avgText.';
  }
}

(double?, bool) _computeDelta(double currentKm, double previousKm) {
  if (currentKm == 0) {
    return (null, false);
  }
  if (previousKm > 0.05) {
    final delta = ((currentKm - previousKm) / previousKm) * 100.0;
    return (delta.isFinite ? delta : null, false);
  }
  if (currentKm > 0.05) {
    return (null, true);
  }
  return (null, false);
}

(List<double>, double, int, double) _bucketWeekdays(
  List<WorkoutSession> workouts,
  Map<String, CachedWorkoutCoverage>? coverageById,
) {
  final dayDistances = List<double>.filled(7, 0.0);
  for (final workout in workouts) {
    final distKm = displayableDistanceKm(workout, coverageById);
    if (distKm != null && distKm > 0) {
      final weekday = workout.startedAt.toLocal().weekday;
      dayDistances[weekday - 1] += distKm;
    }
  }
  var peakVal = 0.0;
  var peakIdx = -1;
  var bucketSum = 0.0;
  for (var i = 0; i < 7; i++) {
    final value = sanitizeStoryKm(dayDistances[i]);
    dayDistances[i] = value;
    bucketSum += value;
    if (value > peakVal) {
      peakVal = value;
      peakIdx = i;
    }
  }
  final average = bucketSum.isFinite ? bucketSum / 7.0 : 0.0;
  return (dayDistances, peakVal, peakIdx, average);
}

StoryBentoMetrics computeStoryBentoMetrics({
  required List<WorkoutSession> workouts,
  required TimePeriod period,
  required double currentDistanceKm,
  required double previousDistanceKm,
  required bool useMetricUnits,
  required bool isVi,
  Map<String, CachedWorkoutCoverage>? coverageById,
  DateTime? now,
}) {
  final credited = WorkoutEligibility.creditedForMetrics(workouts, [
    FitnessCreditMetric.distance,
    FitnessCreditMetric.workout,
  ]);
  final safeCurrent = sanitizeStoryKm(
    credited.fold<double>(
      0,
      (sum, workout) =>
          sum + (displayableDistanceKm(workout, coverageById) ?? 0),
    ),
  );
  final safePrevious = sanitizeStoryKm(previousDistanceKm);
  final dayNames = isVi
      ? const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']
      : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final (dayDistances, peakVal, peakIdx, averageKm) = _bucketWeekdays(
    credited,
    coverageById,
  );
  final (percentChange, isNewBenchmark) = _computeDelta(
    safeCurrent,
    safePrevious,
  );
  final rawDisplay = useMetricUnits
      ? safeCurrent
      : WorkoutFormatters.kmToMi(safeCurrent);
  final displayTotal = rawDisplay.isFinite ? rawDisplay : 0.0;
  final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
  final year = (now ?? DateTime.now()).year;
  final groupingSubLabel = period == TimePeriod.week
      ? null
      : (isVi ? 'Tổng hợp theo thứ trong tuần' : 'Grouped by weekday');
  final (headline, body) = buildStoryBentoNarrative(
    sessionCount: credited.length,
    currentDistanceKm: safeCurrent,
    displayDistance: displayTotal,
    distanceUnit: unit,
    percentChange: percentChange,
    isVi: isVi,
  );
  final rawMaxBar = peakVal * 1.25;
  final maxBarKm = rawMaxBar.isFinite ? math.max(rawMaxBar, 5.0) : 5.0;

  return StoryBentoMetrics(
    dayNames: dayNames,
    dayDistancesKm: dayDistances,
    peakValueKm: peakVal,
    peakDayIndex: peakIdx,
    dailyAverageKm: averageKm,
    maxBarHeightKm: maxBarKm,
    peakSharePercent: _safePercent(peakVal, safeCurrent),
    safeCurrentDistanceKm: safeCurrent,
    displayTotalDistance: displayTotal,
    distanceUnit: unit,
    percentChange: percentChange,
    isNewBenchmark: isNewBenchmark,
    isPositive: percentChange != null && percentChange >= 0,
    eyebrow: resolveStoryEyebrow(period, isVi, year),
    groupingSubLabel: groupingSubLabel,
    headline: headline,
    body: body,
    totalLabel: period.totalLabelFor(isVi),
    useMetricUnits: useMetricUnits,
    isVi: isVi,
    period: period,
  );
}
