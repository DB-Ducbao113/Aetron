import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/widgets.dart';

@immutable
class ActivityVisualSpec {
  const ActivityVisualSpec({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.surfaceTint,
    required this.isCycling,
    required this.supportsSteps,
  });

  final BladeIconName icon;
  final String label;
  final Color accentColor;
  final Color surfaceTint;
  final bool isCycling;
  final bool supportsSteps;

  static const Color _lightRunningAccent = Color(0xFF0B57D0);
  static const Color _lightWalkingAccent = Color(0xFF166534);
  static const Color _lightCyclingAccent = Color(0xFF92400E);

  static bool isCyclingType(String activityType) {
    final normalized = activityType.trim().toLowerCase();
    return normalized == 'cycling' ||
        normalized == 'cycle' ||
        normalized == 'bike';
  }

  static bool supportsStepsType(String activityType) {
    final normalized = activityType.trim().toLowerCase();
    return normalized == 'running' ||
        normalized == 'run' ||
        normalized == 'walking' ||
        normalized == 'walk' ||
        normalized == 'hiking' ||
        normalized == 'hike';
  }

  static ActivityVisualSpec resolve(
    String activityType, {
    required KineticColors colors,
    required AppLanguage lang,
    bool highContrast = false,
  }) {
    final trimmed = activityType.trim();
    final normalized = trimmed.toLowerCase();
    final isStrong = colors.highContrast || highContrast;
    final palette = isStrong && !colors.highContrast
        ? (colors.isDark
              ? KineticColors.darkHighContrast
              : KineticColors.lightHighContrast)
        : colors;
    final icon = _resolveIcon(normalized);
    final accent = _resolveAccent(normalized, palette, isStrong);
    final fallbackLabel = lang == AppLanguage.vi ? 'Buổi tập' : 'Workout';
    final label = trimmed.isEmpty
        ? fallbackLabel
        : WorkoutFormatters.formatActivityType(trimmed, lang);
    final tintAlpha = isStrong
        ? (colors.isDark ? 0.28 : 0.18)
        : (colors.isDark ? 0.18 : 0.11);

    return ActivityVisualSpec(
      icon: icon,
      label: label,
      accentColor: accent,
      surfaceTint: accent.withValues(alpha: tintAlpha),
      isCycling: isCyclingType(normalized),
      supportsSteps: supportsStepsType(normalized),
    );
  }

  static BladeIconName _resolveIcon(String normalized) => switch (normalized) {
    'running' || 'run' => BladeIconName.run,
    'walking' || 'walk' => BladeIconName.walk,
    'cycling' || 'cycle' || 'bike' => BladeIconName.bike,
    'hiking' || 'hike' => BladeIconName.hike,
    _ => BladeIconName.bolt,
  };

  static Color _resolveAccent(
    String normalized,
    KineticColors colors,
    bool highContrast,
  ) {
    final useTokenColor = colors.isDark || highContrast;
    return switch (normalized) {
      'running' ||
      'run' => useTokenColor ? colors.primary : _lightRunningAccent,
      'walking' ||
      'walk' ||
      'hiking' ||
      'hike' => useTokenColor ? colors.successText : _lightWalkingAccent,
      'cycling' ||
      'cycle' ||
      'bike' => useTokenColor ? colors.tertiaryText : _lightCyclingAccent,
      _ => useTokenColor ? colors.primary : _lightRunningAccent,
    };
  }
}

String? formatTrackingModeBadge(String trackingMode, AppLanguage lang) {
  final isVi = lang == AppLanguage.vi;
  return switch (trackingMode.trim().toLowerCase()) {
    'outdoor' => isVi ? 'Ngoài trời' : 'Outdoor',
    'indoor' => isVi ? 'Trong nhà' : 'Indoor',
    'auto' => isVi ? 'Tự động' : 'Auto',
    _ => null,
  };
}

String missingMetricSemanticsLabel(AppLanguage lang) =>
    lang == AppLanguage.vi ? 'chưa có dữ liệu' : 'unavailable';
