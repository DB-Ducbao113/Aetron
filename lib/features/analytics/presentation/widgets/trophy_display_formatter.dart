import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';

const List<String> trophySportFilterKeys = [
  'all',
  'running',
  'cycling',
  'walking',
];

String? resolveEffectiveRecordSport({
  required SingleRecordItem record,
  required String? activityType,
  required Map<String, String>? workoutSportById,
}) {
  if (activityType != null && activityType != 'all') {
    return activityType.toLowerCase();
  }
  final workoutId = record.workoutId;
  if (workoutId == null || workoutSportById == null) {
    return null;
  }
  return workoutSportById[workoutId];
}

String formatTrophySportLabel(String sport, bool isVi) =>
    switch (sport.toLowerCase()) {
      'running' => isVi ? 'Chạy bộ' : 'Running',
      'cycling' => isVi ? 'Đạp xe' : 'Cycling',
      'walking' => isVi ? 'Đi bộ' : 'Walking',
      _ => isVi ? 'Tất cả' : 'All',
    };

String formatTrophyTitle({
  required SingleRecordItem record,
  required AppLanguage lang,
  required String? effectiveSport,
}) {
  if (record.id == 'pr_fastest_pace' && effectiveSport == 'cycling') {
    return lang == AppLanguage.vi ? 'Tốc độ TB cao nhất' : 'Top Average Speed';
  }
  return lang == AppLanguage.vi ? record.titleVi : record.titleEn;
}

String _formatSpeedOrPace(
  double value, {
  required bool useMetricUnits,
  required String? effectiveSport,
}) {
  if (value <= 0 || !value.isFinite) {
    return '—';
  }
  if (effectiveSport == 'cycling') {
    final speed = useMetricUnits ? value : WorkoutFormatters.kmToMi(value);
    if (!speed.isFinite || speed <= 0) {
      return '—';
    }
    final unit = useMetricUnits ? 'km/h' : 'mph';
    return '${speed.toStringAsFixed(1)} $unit';
  }
  return WorkoutFormatters.formatPaceFromSpeedKmh(
    value,
    useMetric: useMetricUnits,
  );
}

String formatTrophyValue({
  required SingleRecordItem record,
  required bool useMetricUnits,
  required String? effectiveSport,
}) {
  final durationSec = record.durationSec;
  if (durationSec != null) {
    final duration = WorkoutFormatters.formatDurationFromSeconds(durationSec);
    return record.isEstimated ? '≈ $duration' : duration;
  }
  final value = record.numericValue;
  if (value == null || !value.isFinite) {
    return '—';
  }
  return switch (record.id) {
    'pr_longest_dist' => WorkoutFormatters.formatDistance(
      value,
      useMetric: useMetricUnits,
      decimals: 1,
    ),
    'pr_fastest_pace' => _formatSpeedOrPace(
      value,
      useMetricUnits: useMetricUnits,
      effectiveSport: effectiveSport,
    ),
    'pr_max_cal' => '${formatWholeNumberWithCommas(value)} kcal',
    _ => '—',
  };
}

String formatTrophyStatusLabel(bool isUnlocked, bool isVi) {
  if (isUnlocked) {
    return isVi ? 'Kỷ lục cá nhân đã xác lập' : 'Personal best established';
  }
  return isVi ? 'Chưa mở khóa' : 'Not yet unlocked';
}

Color resolveTrophyAccent(KineticColors colors, String category) =>
    switch (category) {
      'speed' => colors.primary,
      'distance' => colors.mixWalkText,
      'energy' => colors.isDark ? colors.secondary : colors.goalSkyText,
      _ => colors.textSecondary,
    };

BladeIconName resolveTrophyIcon(String id) => switch (id) {
  'pr_1k' => BladeIconName.bolt,
  'pr_5k' => BladeIconName.run,
  'pr_10k' => BladeIconName.medal,
  'pr_21k' => BladeIconName.trophy,
  'pr_longest_dist' => BladeIconName.route,
  'pr_fastest_pace' => BladeIconName.pulse,
  'pr_max_cal' => BladeIconName.flame,
  _ => BladeIconName.clock,
};
