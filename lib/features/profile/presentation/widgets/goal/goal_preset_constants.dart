import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/material.dart' show Color;

@immutable
class GoalPresetOption {
  const GoalPresetOption({
    required this.title,
    required this.tag,
    required this.targetValue,
    required this.icon,
    required this.color,
  });

  final String title;
  final String tag;
  final double targetValue;
  final BladeIconName icon;
  final Color color;
}

@immutable
class _GoalPresetMeta {
  const _GoalPresetMeta({
    required this.titleVi,
    required this.titleEn,
    required this.tagVi,
    required this.tagEn,
  });

  final String titleVi;
  final String titleEn;
  final String tagVi;
  final String tagEn;
}

const List<_GoalPresetMeta> _kPresetMetadata = [
  _GoalPresetMeta(
    titleVi: 'Khởi Đầu',
    titleEn: 'Starter',
    tagVi: 'Làm quen',
    tagEn: 'Base',
  ),
  _GoalPresetMeta(
    titleVi: 'Tiến Bộ',
    titleEn: 'Pro',
    tagVi: 'Đều đặn',
    tagEn: 'Steady',
  ),
  _GoalPresetMeta(
    titleVi: 'Bứt Phá',
    titleEn: 'Elite',
    tagVi: 'Nâng cao',
    tagEn: 'Challenge',
  ),
  _GoalPresetMeta(
    titleVi: 'Vô Cực',
    titleEn: 'Beast',
    tagVi: 'Đỉnh cao',
    tagEn: 'Ultra',
  ),
];

const List<double> _kWeeklyDistanceKm = [20.0, 45.0, 80.0, 120.0];
const List<double> _kMonthlyDistanceKm = [80.0, 180.0, 320.0, 480.0];
const List<double> _kWeeklyWorkouts = [3.0, 5.0, 7.0, 10.0];
const List<double> _kMonthlyWorkouts = [12.0, 20.0, 28.0, 38.0];
const List<double> _kWeeklyCalories = [2000.0, 4500.0, 8000.0, 12000.0];
const List<double> _kMonthlyCalories = [8000.0, 18000.0, 32000.0, 48000.0];

List<double> _resolvePresetValues({
  required GoalType type,
  required GoalPeriod period,
  required bool useMetricUnits,
}) {
  final isWeekly = period == GoalPeriod.weekly;
  switch (type) {
    case GoalType.distance:
      final base = isWeekly ? _kWeeklyDistanceKm : _kMonthlyDistanceKm;
      if (useMetricUnits) {
        return base;
      }
      return base
          .map((km) => WorkoutFormatters.kmToMi(km).roundToDouble())
          .toList(growable: false);
    case GoalType.workouts:
      return isWeekly ? _kWeeklyWorkouts : _kMonthlyWorkouts;
    case GoalType.calories:
      return isWeekly ? _kWeeklyCalories : _kMonthlyCalories;
  }
}

List<GoalPresetOption> buildGoalPresetsFor({
  required GoalType type,
  required GoalPeriod period,
  required bool useMetricUnits,
  required bool isVi,
  required KineticColors colors,
  bool highContrast = false,
}) {
  final values = _resolvePresetValues(
    type: type,
    period: period,
    useMetricUnits: useMetricUnits,
  );
  return List<GoalPresetOption>.generate(_kPresetMetadata.length, (index) {
    final meta = _kPresetMetadata[index];
    return GoalPresetOption(
      title: isVi ? meta.titleVi : meta.titleEn,
      tag: isVi ? meta.tagVi : meta.tagEn,
      targetValue: values[index],
      icon: kGoalTierIcons[index],
      color: kGoalTierPalettes[index].resolve(
        colors,
        highContrast: highContrast,
      ),
    );
  }, growable: false);
}
