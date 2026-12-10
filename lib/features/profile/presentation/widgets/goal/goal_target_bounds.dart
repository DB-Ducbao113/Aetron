import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

const double kGoalMilesPerKm = 0.621371;

final RegExp _kThousandsPattern = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

double sanitizeGoalValue(double value, {required double fallback}) {
  if (!value.isFinite) {
    return fallback;
  }
  return value;
}

double clampGoalValue(double value, double minValue, double maxValue) {
  final safeMin = sanitizeGoalValue(minValue, fallback: 0.0);
  final safeMax = sanitizeGoalValue(maxValue, fallback: safeMin);
  final upper = safeMax < safeMin ? safeMin : safeMax;
  if (value == double.infinity) {
    return upper;
  }
  final safeValue = sanitizeGoalValue(value, fallback: safeMin);
  return safeValue.clamp(safeMin, upper).toDouble();
}

double convertGoalDistanceUnits(double value, {required bool toMetric}) {
  if (!value.isFinite || value <= 0.0) {
    return 0.0;
  }
  if (toMetric) {
    return sanitizeGoalValue(value / kGoalMilesPerKm, fallback: 0.0);
  }
  return sanitizeGoalValue(WorkoutFormatters.kmToMi(value), fallback: 0.0);
}

double normalizeGoalTargetForSave({
  required double displayValue,
  required GoalType type,
  required bool useMetricUnits,
}) {
  if (!displayValue.isFinite || displayValue <= 0.0) {
    return 0.0;
  }
  if (type == GoalType.distance && !useMetricUnits) {
    return sanitizeGoalValue(displayValue / kGoalMilesPerKm, fallback: 0.0);
  }
  return displayValue;
}

double existingGoalDisplayTarget(UserGoal goal, {required bool useMetric}) {
  final fallback = defaultGoalTargetFor(
    goal.goalType,
    goal.period,
    useMetric: useMetric,
  );
  final raw = goal.targetValue;
  if (!raw.isFinite || raw <= 0.0) {
    return fallback;
  }
  if (goal.goalType == GoalType.distance && !useMetric) {
    return sanitizeGoalValue(WorkoutFormatters.kmToMi(raw), fallback: fallback);
  }
  return raw;
}

double defaultGoalTargetFor(
  GoalType type,
  GoalPeriod period, {
  required bool useMetric,
}) {
  final isWeekly = period == GoalPeriod.weekly;
  switch (type) {
    case GoalType.distance:
      final km = isWeekly ? 35.0 : 150.0;
      return useMetric ? km : WorkoutFormatters.kmToMi(km).roundToDouble();
    case GoalType.workouts:
      return isWeekly ? 4.0 : 16.0;
    case GoalType.calories:
      return isWeekly ? 3500.0 : 15000.0;
  }
}

double minGoalTargetFor(
  GoalType type,
  GoalPeriod period, {
  required bool useMetric,
}) {
  final isWeekly = period == GoalPeriod.weekly;
  switch (type) {
    case GoalType.distance:
      final km = isWeekly ? 5.0 : 20.0;
      return useMetric ? km : WorkoutFormatters.kmToMi(km).roundToDouble();
    case GoalType.workouts:
      return isWeekly ? 1.0 : 4.0;
    case GoalType.calories:
      return isWeekly ? 500.0 : 2000.0;
  }
}

double maxGoalTargetFor(
  GoalType type,
  GoalPeriod period, {
  required bool useMetric,
}) {
  final isWeekly = period == GoalPeriod.weekly;
  switch (type) {
    case GoalType.distance:
      final km = isWeekly ? 150.0 : 600.0;
      return useMetric ? km : WorkoutFormatters.kmToMi(km).roundToDouble();
    case GoalType.workouts:
      return isWeekly ? 14.0 : 45.0;
    case GoalType.calories:
      return isWeekly ? 15000.0 : 60000.0;
  }
}

double stepSizeForGoal(GoalType type) {
  switch (type) {
    case GoalType.distance:
      return 2.5;
    case GoalType.workouts:
      return 1.0;
    case GoalType.calories:
      return 250.0;
  }
}

String formatGoalTargetValue(double value, GoalType type) {
  final safe = sanitizeGoalValue(value, fallback: 0.0);
  if (type == GoalType.calories) {
    return safe.round().toString().replaceAllMapped(
      _kThousandsPattern,
      (match) => '${match[1]},',
    );
  }
  return safe % 1 == 0 ? safe.round().toString() : safe.toStringAsFixed(1);
}

String formatGoalEditableValue(double value) {
  final safe = sanitizeGoalValue(value, fallback: 0.0);
  return safe % 1 == 0 ? safe.round().toString() : safe.toStringAsFixed(1);
}

String goalUnitLabel(
  GoalType type, {
  required bool useMetricUnits,
  required bool isVi,
}) {
  return switch (type) {
    GoalType.distance => WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    ),
    GoalType.workouts => isVi ? 'buổi' : 'sessions',
    GoalType.calories => 'kcal',
  };
}

String goalTypeLabel(GoalType type, {required bool isVi}) {
  return switch (type) {
    GoalType.distance => isVi ? 'Cự ly' : 'Distance',
    GoalType.workouts => isVi ? 'Buổi tập' : 'Sessions',
    GoalType.calories => isVi ? 'Calo' : 'Calories',
  };
}

String goalPeriodShortLabel(GoalPeriod period, {required bool isVi}) {
  if (period == GoalPeriod.weekly) {
    return isVi ? 'tuần' : 'wk';
  }
  return isVi ? 'tháng' : 'mo';
}
