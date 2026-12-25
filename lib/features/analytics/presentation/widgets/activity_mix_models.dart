import 'dart:ui';

import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/foundation.dart';

enum ActivityMixPattern { solid, dots, diagonalStripes }

@immutable
class ActivityMixSegment {
  const ActivityMixSegment({
    required this.key,
    required this.label,
    required this.distanceKm,
    required this.displayDistance,
    required this.unit,
    required this.sessions,
    required this.displayPercent,
    required this.fillColor,
    required this.textColor,
    required this.patternInkColor,
    required this.pattern,
    required this.icon,
  });

  final String key;
  final String label;
  final double distanceKm;
  final double displayDistance;
  final String unit;
  final int sessions;
  final int displayPercent;
  final Color fillColor;
  final Color textColor;
  final Color patternInkColor;
  final ActivityMixPattern pattern;
  final BladeIconName icon;

  String formattedDistance() {
    if (!displayDistance.isFinite || displayDistance < 0) {
      return '—';
    }
    return '${displayDistance.toStringAsFixed(1)} $unit';
  }

  String formattedSessions(bool isVi) {
    if (isVi) {
      return '$sessions buổi';
    }
    return sessions == 1 ? '1 session' : '$sessions sessions';
  }
}

double _maxPositiveValue(List<double> values) {
  var maxVal = 0.0;
  for (final value in values) {
    if (value.isFinite && value > maxVal) {
      maxVal = value;
    }
  }
  return maxVal;
}

List<int> allocateHamiltonPercentages(List<double> values) {
  final maxValue = _maxPositiveValue(values);
  if (maxValue <= 0) {
    return List<int>.filled(values.length, 0);
  }
  final scaled = <double>[
    for (final value in values)
      value.isFinite && value > 0 ? value / maxValue : 0.0,
  ];
  final scaledTotal = scaled.fold<double>(0.0, (sum, value) => sum + value);
  if (!scaledTotal.isFinite || scaledTotal <= 0) {
    return List<int>.filled(values.length, 0);
  }
  final shares = <int>[];
  final remainders = <(int, double)>[];
  var assigned = 0;
  for (var i = 0; i < scaled.length; i++) {
    final normalized = scaled[i];
    if (normalized <= 0) {
      shares.add(0);
      continue;
    }
    final exact = (normalized / scaledTotal) * 100.0;
    final base = exact < 1.0 ? 1 : exact.floor();
    shares.add(base);
    assigned += base;
    remainders.add((i, exact - base));
  }
  _rebalanceShares(shares, remainders, 100 - assigned);
  return shares;
}

void _rebalanceShares(
  List<int> shares,
  List<(int, double)> remainders,
  int delta,
) {
  if (delta > 0) {
    if (remainders.isEmpty) {
      return;
    }
    remainders.sort((a, b) {
      final byRem = b.$2.compareTo(a.$2);
      return byRem != 0 ? byRem : a.$1.compareTo(b.$1);
    });
    for (var i = 0; i < delta; i++) {
      shares[remainders[i % remainders.length].$1]++;
    }
    return;
  }
  _trimExcessShares(shares, -delta);
}

void _trimExcessShares(List<int> shares, int excess) {
  var remaining = excess;
  while (remaining > 0) {
    var largestIndex = 0;
    for (var i = 1; i < shares.length; i++) {
      if (shares[i] > shares[largestIndex]) {
        largestIndex = i;
      }
    }
    if (shares[largestIndex] <= 1) {
      break;
    }
    shares[largestIndex]--;
    remaining--;
  }
}

(double, double, double, int, int, int) _tallyDisciplines(
  List<WorkoutSession> workouts,
  Map<String, CachedWorkoutCoverage>? coverageById,
) {
  var runningKm = 0.0;
  var cyclingKm = 0.0;
  var walkingKm = 0.0;
  var runningSessions = 0;
  var cyclingSessions = 0;
  var walkingSessions = 0;

  for (final workout in WorkoutEligibility.creditedForMetrics(workouts, [
    FitnessCreditMetric.distance,
    FitnessCreditMetric.workout,
  ])) {
    final km = displayableDistanceKm(workout, coverageById) ?? 0.0;
    switch (workout.activityType.toLowerCase()) {
      case 'cycling':
        cyclingKm += km;
        cyclingSessions++;
      case 'walking':
        walkingKm += km;
        walkingSessions++;
      default:
        runningKm += km;
        runningSessions++;
    }
  }
  return (
    runningKm,
    cyclingKm,
    walkingKm,
    runningSessions,
    cyclingSessions,
    walkingSessions,
  );
}

List<ActivityMixSegment> buildActivityMixSegments({
  required List<WorkoutSession> workouts,
  required bool useMetricUnits,
  required bool isVi,
  required KineticColors colors,
  Map<String, CachedWorkoutCoverage>? coverageById,
}) {
  final (runKm, cycleKm, walkKm, runCount, cycleCount, walkCount) =
      _tallyDisciplines(workouts, coverageById);
  final percents = allocateHamiltonPercentages([runKm, cycleKm, walkKm]);
  final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
  double toDisplay(double km) =>
      useMetricUnits ? km : WorkoutFormatters.kmToMi(km);
  final dotInk = colors.isDark
      ? const Color(0xFFEEF2FF)
      : const Color(0xFFE0E7FF);
  const stripeInk = Color(0xFF451A03);

  return [
    ActivityMixSegment(
      key: 'running',
      label: isVi ? 'Chạy bộ' : 'Running',
      distanceKm: runKm,
      displayDistance: toDisplay(runKm),
      unit: unit,
      sessions: runCount,
      displayPercent: percents[0],
      fillColor: colors.mixRun,
      textColor: colors.mixRun,
      patternInkColor: colors.mixRun,
      pattern: ActivityMixPattern.solid,
      icon: BladeIconName.run,
    ),
    ActivityMixSegment(
      key: 'cycling',
      label: isVi ? 'Đạp xe' : 'Cycling',
      distanceKm: cycleKm,
      displayDistance: toDisplay(cycleKm),
      unit: unit,
      sessions: cycleCount,
      displayPercent: percents[1],
      fillColor: colors.mixCycle,
      textColor: colors.mixCycleText,
      patternInkColor: dotInk,
      pattern: ActivityMixPattern.dots,
      icon: BladeIconName.bike,
    ),
    ActivityMixSegment(
      key: 'walking',
      label: isVi ? 'Đi bộ' : 'Walking',
      distanceKm: walkKm,
      displayDistance: toDisplay(walkKm),
      unit: unit,
      sessions: walkCount,
      displayPercent: percents[2],
      fillColor: colors.mixWalk,
      textColor: colors.mixWalkText,
      patternInkColor: stripeInk,
      pattern: ActivityMixPattern.diagonalStripes,
      icon: BladeIconName.walk,
    ),
  ];
}
