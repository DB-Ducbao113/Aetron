import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

String formatProfileGoalBadge({
  required UserGoal? activeGoal,
  required bool useMetricUnits,
  required AppLanguage currentLang,
}) {
  final isVi = currentLang == AppLanguage.vi;
  if (activeGoal == null) {
    return isVi ? 'Thiết lập' : 'Set goal';
  }
  final target = activeGoal.targetValue;
  if (!target.isFinite || target <= 0) {
    return '--';
  }
  switch (activeGoal.goalType) {
    case GoalType.distance:
      final displayDistance = useMetricUnits
          ? target
          : WorkoutFormatters.kmToMi(target);
      if (!displayDistance.isFinite) {
        return '--';
      }
      final unit = WorkoutFormatters.distanceUnitLabel(
        useMetric: useMetricUnits,
      );
      final isWhole = displayDistance == displayDistance.roundToDouble();
      final formatted = isWhole
          ? displayDistance.toStringAsFixed(0)
          : displayDistance.toStringAsFixed(1);
      return '$formatted $unit';
    case GoalType.workouts:
      final unit = isVi ? 'buổi' : 'runs';
      return '${target.round()} $unit';
    case GoalType.calories:
      return '${target.round()} kcal';
  }
}
