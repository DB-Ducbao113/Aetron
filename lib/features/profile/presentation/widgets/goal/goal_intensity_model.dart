import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

bool isGoalHighContrast(BuildContext context, KineticColors colors) =>
    colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);

@immutable
class GoalTierPalette {
  const GoalTierPalette({
    required this.light,
    required this.dark,
    required this.lightHighContrast,
    required this.darkHighContrast,
  });

  final Color light;
  final Color dark;
  final Color lightHighContrast;
  final Color darkHighContrast;

  Color resolve(KineticColors colors, {bool highContrast = false}) {
    if (colors.highContrast || highContrast) {
      return colors.isDark ? darkHighContrast : lightHighContrast;
    }
    return colors.isDark ? dark : light;
  }
}

@immutable
class GoalIntensityInfo {
  const GoalIntensityInfo({
    required this.titleVi,
    required this.titleEn,
    required this.color,
    required this.icon,
  });

  final String titleVi;
  final String titleEn;
  final Color color;
  final BladeIconName icon;

  String labelFor({required bool isVi}) => isVi ? titleVi : titleEn;
}

const List<GoalTierPalette> kGoalTierPalettes = [
  GoalTierPalette(
    light: Color(0xFF0D6A63),
    dark: Color(0xFF4EBE9E),
    lightHighContrast: Color(0xFF0F524C),
    darkHighContrast: Color(0xFF5EEAD4),
  ),
  GoalTierPalette(
    light: Color(0xFF0369A1),
    dark: Color(0xFF5AC8FA),
    lightHighContrast: Color(0xFF074B73),
    darkHighContrast: Color(0xFF93C5FD),
  ),
  GoalTierPalette(
    light: Color(0xFF6D28D9),
    dark: Color(0xFFC084FC),
    lightHighContrast: Color(0xFF5B21B6),
    darkHighContrast: Color(0xFFD8B4FE),
  ),
  GoalTierPalette(
    light: Color(0xFFB91C1C),
    dark: Color(0xFFFF6961),
    lightHighContrast: Color(0xFF991B1B),
    darkHighContrast: Color(0xFFFECACA),
  ),
];

const List<BladeIconName> kGoalTierIcons = [
  BladeIconName.sun,
  BladeIconName.chart,
  BladeIconName.bolt,
  BladeIconName.flame,
];

Color resolveGoalAccent(GoalType type, KineticColors colors) {
  return switch (type) {
    GoalType.distance => colors.primary,
    GoalType.workouts => colors.secondary,
    GoalType.calories => colors.tertiary,
  };
}

Color _resolveLightTertiaryInk(
  KineticColors colors, {
  required bool effectiveHc,
}) {
  if (!effectiveHc) {
    return const Color(0xFFB45309);
  }
  return colors.highContrast ? colors.tertiaryText : const Color(0xFF78350F);
}

Color readableGoalAccent(
  Color accent,
  KineticColors colors, {
  bool highContrast = false,
}) {
  if (colors.isDark) {
    return accent;
  }
  final effectiveHc = colors.highContrast || highContrast;
  if (accent == colors.tertiary) {
    return _resolveLightTertiaryInk(colors, effectiveHc: effectiveHc);
  }
  if (accent == colors.secondary) {
    return effectiveHc ? const Color(0xFF1E3A8A) : const Color(0xFF0369A1);
  }
  if (effectiveHc) {
    return const Color(0xFF093E8A);
  }
  return accent;
}

Color resolveGlassSheetAccentInk(
  GoalType type,
  KineticColors colors, {
  required bool highContrast,
}) {
  if (colors.isDark) {
    return readableGoalAccent(
      resolveGoalAccent(type, colors),
      colors,
      highContrast: highContrast,
    );
  }
  return switch (type) {
    GoalType.distance => const Color(0xFF093E8A),
    GoalType.workouts => const Color(0xFF1E3A8A),
    GoalType.calories => const Color(0xFF78350F),
  };
}

double computeGoalProgressRatio({
  required double value,
  required double minValue,
  required double maxValue,
}) {
  final safeMin = sanitizeGoalValue(minValue, fallback: 0.0);
  final safeMax = sanitizeGoalValue(maxValue, fallback: safeMin + 1.0);
  final span = safeMax - safeMin;
  if (!span.isFinite || span <= 0.0) {
    return 0.0;
  }
  final safeValue = sanitizeGoalValue(value, fallback: safeMin);
  final ratio = (safeValue - safeMin) / span;
  if (!ratio.isFinite) {
    return 0.0;
  }
  return ratio.clamp(0.0, 1.0).toDouble();
}

GoalIntensityInfo resolveGoalIntensity({
  required double ratio,
  required KineticColors colors,
  bool highContrast = false,
}) {
  final safeRatio = sanitizeGoalValue(ratio, fallback: 0.0);
  final tierIndex = _tierIndexForRatio(safeRatio);
  final color = kGoalTierPalettes[tierIndex].resolve(
    colors,
    highContrast: highContrast,
  );
  final icon = kGoalTierIcons[tierIndex];
  return switch (tierIndex) {
    0 => GoalIntensityInfo(
      titleVi: 'Khởi động nhẹ nhàng',
      titleEn: 'Base & Recovery',
      color: color,
      icon: icon,
    ),
    1 => GoalIntensityInfo(
      titleVi: 'Vừa sức & Đều đặn',
      titleEn: 'Steady Progression',
      color: color,
      icon: icon,
    ),
    2 => GoalIntensityInfo(
      titleVi: 'Thử thách bứt phá',
      titleEn: 'Challenger Tier',
      color: color,
      icon: icon,
    ),
    _ => GoalIntensityInfo(
      titleVi: 'Chiến binh vô cực',
      titleEn: 'Elite Beast Mode',
      color: color,
      icon: icon,
    ),
  };
}

int _tierIndexForRatio(double ratio) {
  if (ratio < 0.28) {
    return 0;
  }
  if (ratio < 0.60) {
    return 1;
  }
  if (ratio < 0.85) {
    return 2;
  }
  return 3;
}
