import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:flutter/foundation.dart' show immutable;

const int _kWeeklyDays = 7;
const int _kMonthlyDays = 30;
const double _kKcalPerKm = 68.0;
const double _kKcalPerKgFat = 7700.0;
const double _kKcalPerMeal = 500.0;
const int _kKcalPerWorkout = 360;

@immutable
class GoalBenchmarkSummary {
  const GoalBenchmarkSummary({
    required this.landmark,
    required this.calorieImpact,
    required this.schedule,
  });

  final String landmark;
  final String calorieImpact;
  final String schedule;
}

String _formatMultiple(double ratio) {
  final safe = sanitizeGoalValue(ratio, fallback: 0.0);
  if (safe <= 0.0) {
    return '0';
  }
  final scaled = sanitizeGoalValue(safe * 10.0, fallback: 0.0);
  final rounded = scaled.round() / 10.0;
  return rounded % 1 == 0
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1);
}

String _resolveDistanceLandmark(double kmEquiv, {required bool isVi}) {
  if (kmEquiv <= 15.0) {
    final count = _formatMultiple(kmEquiv / 5.0);
    return isVi ? '~$count lần cự ly 5K' : '~$count× 5K runs';
  }
  if (kmEquiv <= 35.0) {
    final count = _formatMultiple(kmEquiv / 21.1);
    return isVi
        ? '~$count lần Half Marathon (21.1 km)'
        : '~$count× Half Marathon (21.1 km)';
  }
  if (kmEquiv <= 60.0) {
    final count = _formatMultiple(kmEquiv / 42.2);
    return isVi
        ? '~$count lần Full Marathon (42.2 km)'
        : '~$count× Full Marathon (42.2 km)';
  }
  if (kmEquiv <= 150.0) {
    return isVi
        ? 'Cự ly đường dài trên 60 km'
        : 'Long-distance endurance (> 60 km)';
  }
  return isVi
      ? 'Cự ly Ultra Marathon bền bỉ'
      : 'Ultra Marathon endurance volume';
}

GoalBenchmarkSummary _computeDistanceBenchmark({
  required double targetValue,
  required bool isWeekly,
  required bool useMetricUnits,
  required bool isVi,
}) {
  final safeTarget = math.max(0.0, sanitizeGoalValue(targetValue, fallback: 0));
  final kmEquiv = useMetricUnits ? safeTarget : safeTarget / kGoalMilesPerKm;
  final safeKm = sanitizeGoalValue(kmEquiv, fallback: 0.0);
  final unitLabel = useMetricUnits ? 'km' : 'mi';
  final kcal = sanitizeGoalValue(safeKm * _kKcalPerKm, fallback: 0.0).round();
  final fatKg = sanitizeGoalValue(
    kcal / _kKcalPerKgFat,
    fallback: 0.0,
  ).toStringAsFixed(2);
  final sessions = isWeekly ? 4 : 16;
  final perSession = sanitizeGoalValue(
    safeTarget / sessions,
    fallback: 0.0,
  ).toStringAsFixed(1);
  return GoalBenchmarkSummary(
    landmark: _resolveDistanceLandmark(safeKm, isVi: isVi),
    calorieImpact: isVi
        ? '~$kcal kcal · ~$fatKg kg mỡ'
        : '~$kcal kcal · ~$fatKg kg fat',
    schedule: isVi
        ? '~$sessions buổi · $perSession $unitLabel/buổi'
        : '~$sessions sessions · $perSession $unitLabel each',
  );
}

String _resolveWorkoutCadenceLabel(double perWeek, {required bool isVi}) {
  if (perWeek <= 3.0) {
    return isVi
        ? 'Nhịp độ nhẹ nhàng để duy trì thói quen'
        : 'Light cadence to build a steady habit';
  }
  if (perWeek <= 5.0) {
    return isVi
        ? 'Đạt tần suất khuyến nghị của WHO'
        : 'Meets WHO recommended frequency';
  }
  if (perWeek <= 7.0) {
    return isVi ? 'Vận động đều đặn mỗi ngày' : 'Daily active discipline';
  }
  return isVi
      ? 'Cường độ kép cho vận động viên'
      : 'Double-session athlete cadence';
}

GoalBenchmarkSummary _computeWorkoutBenchmark({
  required double targetValue,
  required bool isWeekly,
  required bool isVi,
}) {
  final sessions = math.max(
    1,
    sanitizeGoalValue(targetValue, fallback: 1.0).round(),
  );
  final periodDays = isWeekly ? _kWeeklyDays : _kMonthlyDays;
  final daysBetween = sanitizeGoalValue(
    periodDays / sessions,
    fallback: periodDays.toDouble(),
  ).toStringAsFixed(1);
  final sessionsPerWeek = isWeekly
      ? sessions.toDouble()
      : sanitizeGoalValue((sessions * 7.0) / _kMonthlyDays, fallback: 0.0);
  final estKcal = sanitizeGoalValue(
    sessions.toDouble() * _kKcalPerWorkout,
    fallback: 0.0,
  ).round();
  return GoalBenchmarkSummary(
    landmark: _resolveWorkoutCadenceLabel(sessionsPerWeek, isVi: isVi),
    calorieImpact: isVi
        ? '~$estKcal kcal tiêu hao ước tính'
        : '~$estKcal estimated kcal burned',
    schedule: isVi
        ? '1 buổi mỗi $daysBetween ngày'
        : '1 workout every $daysBetween days',
  );
}

GoalBenchmarkSummary _computeCalorieBenchmark({
  required double targetValue,
  required bool isWeekly,
  required bool isVi,
}) {
  final kcal = math.max(
    0,
    sanitizeGoalValue(targetValue, fallback: 0.0).round(),
  );
  final fatKg = sanitizeGoalValue(
    kcal / _kKcalPerKgFat,
    fallback: 0.0,
  ).toStringAsFixed(2);
  final meals = sanitizeGoalValue(
    kcal / _kKcalPerMeal,
    fallback: 0.0,
  ).toStringAsFixed(1);
  final days = isWeekly ? _kWeeklyDays : _kMonthlyDays;
  final perDay = sanitizeGoalValue(kcal / days, fallback: 0.0).round();
  return GoalBenchmarkSummary(
    landmark: isVi
        ? 'Tương đương ~$meals bữa ăn tiêu chuẩn'
        : 'Equivalent to ~$meals standard meals',
    calorieImpact: isVi
        ? '~$fatKg kg mỡ tiêu hao ước tính'
        : '~$fatKg kg stored fat burned',
    schedule: isVi
        ? 'Trung bình ~$perDay kcal/ngày'
        : 'Average ~$perDay kcal/day',
  );
}

GoalBenchmarkSummary computeGoalBenchmark({
  required GoalType type,
  required GoalPeriod period,
  required double targetValue,
  required bool useMetricUnits,
  required bool isVi,
}) {
  final isWeekly = period == GoalPeriod.weekly;
  return switch (type) {
    GoalType.distance => _computeDistanceBenchmark(
      targetValue: targetValue,
      isWeekly: isWeekly,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    ),
    GoalType.workouts => _computeWorkoutBenchmark(
      targetValue: targetValue,
      isWeekly: isWeekly,
      isVi: isVi,
    ),
    GoalType.calories => _computeCalorieBenchmark(
      targetValue: targetValue,
      isWeekly: isWeekly,
      isVi: isVi,
    ),
  };
}
