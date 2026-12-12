import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

@immutable
class AchievementMetalPalette {
  const AchievementMetalPalette({
    required this.primary,
    required this.secondary,
    required this.glow,
  });

  final Color primary;
  final Color secondary;
  final Color glow;
}

AchievementMetalPalette tierMetalPaletteFor(BadgeTier tier) => switch (tier) {
  BadgeTier.bronze => const AchievementMetalPalette(
    primary: Color(0xFFFF9F43),
    secondary: Color(0xFFD35400),
    glow: Color(0x59FF9F43),
  ),
  BadgeTier.silver => const AchievementMetalPalette(
    primary: Color(0xFFE0E6ED),
    secondary: Color(0xFF94A3B8),
    glow: Color(0x4DE0E6ED),
  ),
  BadgeTier.gold => const AchievementMetalPalette(
    primary: Color(0xFFFFBA20),
    secondary: Color(0xFFE67E22),
    glow: Color(0x66FFBA20),
  ),
  BadgeTier.quantum => const AchievementMetalPalette(
    primary: Color(0xFFA8DCE7),
    secondary: Color(0xFFA55EEA),
    glow: Color(0x73A8DCE7),
  ),
};

BladeIconName tierIconFor(BadgeTier tier) => switch (tier) {
  BadgeTier.bronze => BladeIconName.medal,
  BadgeTier.silver => BladeIconName.shield,
  BadgeTier.gold => BladeIconName.trophy,
  BadgeTier.quantum => BladeIconName.star,
};

BladeIconName categoryIconFor(BadgeCategory category) => switch (category) {
  BadgeCategory.all => BladeIconName.trophy,
  BadgeCategory.milestone => BladeIconName.flag,
  BadgeCategory.streak => BladeIconName.flame,
  BadgeCategory.distance => BladeIconName.route,
  BadgeCategory.speed => BladeIconName.bolt,
  BadgeCategory.special => BladeIconName.star,
};

BladeIconName badgeIconFor(String badgeId, BadgeCategory fallbackCategory) =>
    switch (badgeId) {
      'first_signal' => BladeIconName.bolt,
      'gps_locked' => BladeIconName.locate,
      'pioneer_5k' => BladeIconName.run,
      '3day_spark' => BladeIconName.flame,
      'weekly_ignite' => BladeIconName.medal,
      '14day_orbit' => BladeIconName.shield,
      'unstoppable_month' => BladeIconName.flame,
      'distance_25k' => BladeIconName.route,
      '10k_breakthrough' => BladeIconName.bolt,
      'century_100k' => BladeIconName.map,
      'half_marathon_21k' => BladeIconName.trophy,
      'quantum_500k' => BladeIconName.globe,
      'pace_breaker' => BladeIconName.pulse,
      'calorie_reactor' => BladeIconName.flame,
      'iron_endurance' => BladeIconName.clock,
      'dawn_runner' => BladeIconName.sunrise,
      'night_strider' => BladeIconName.moon,
      'program_master' => BladeIconName.target,
      _ => categoryIconFor(fallbackCategory),
    };

bool isAchievementHighContrast(BuildContext context, KineticColors colors) {
  return colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
}

String badgeHeroTag(String source, String badgeId) {
  return 'achievement-$source-medal-$badgeId';
}

double safeBadgeProgress(AchievementBadge badge) {
  final raw = badge.progress;
  if (!raw.isFinite) {
    return 0.0;
  }
  return raw.clamp(0.0, 1.0).toDouble();
}

int safeBadgeProgressPercent(AchievementBadge badge) {
  return (safeBadgeProgress(badge) * 100.0).round();
}

String _formatScalar(double value) {
  if (!value.isFinite || value <= 0) {
    return '0';
  }
  if (value >= 1e21) {
    return value.toStringAsExponential(1);
  }
  if (value % 1 == 0) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

bool _isDistanceKmBadge(AchievementBadge badge) {
  return badge.unitEn.toLowerCase() == 'km';
}

double _displayBadgeValue(double raw, bool convertToMiles) {
  if (!raw.isFinite || raw <= 0) {
    return 0.0;
  }
  final converted = convertToMiles ? WorkoutFormatters.kmToMi(raw) : raw;
  return converted.isFinite ? converted : 0.0;
}

String _displayBadgeUnit(
  AchievementBadge badge,
  AppLanguage lang,
  bool convertToMiles,
) {
  if (convertToMiles) {
    return WorkoutFormatters.distanceUnitLabel(useMetric: false);
  }
  return badge.unit(lang);
}

String formatBadgeProgress(
  AchievementBadge badge,
  AppLanguage lang, {
  required bool useMetricUnits,
}) {
  final convert = !useMetricUnits && _isDistanceKmBadge(badge);
  final current = _formatScalar(
    _displayBadgeValue(badge.currentValue, convert),
  );
  final target = _formatScalar(_displayBadgeValue(badge.targetValue, convert));
  final unit = _displayBadgeUnit(badge, lang, convert);
  return '$current / $target $unit';
}

String formatBadgeRemaining(
  AchievementBadge badge,
  AppLanguage lang, {
  required bool useMetricUnits,
}) {
  if (badge.isUnlocked) {
    return lang == AppLanguage.vi ? 'Đã đạt được' : 'Unlocked';
  }
  final convert = !useMetricUnits && _isDistanceKmBadge(badge);
  final target = badge.targetValue.isFinite && badge.targetValue > 0
      ? badge.targetValue
      : 0.0;
  final current = badge.currentValue.isFinite ? badge.currentValue : 0.0;
  final remainingRaw = (target - current).clamp(0.0, target).toDouble();
  final remaining = _formatScalar(_displayBadgeValue(remainingRaw, convert));
  final unit = _displayBadgeUnit(badge, lang, convert);
  return lang == AppLanguage.vi
      ? 'Còn $remaining $unit'
      : '$remaining $unit left';
}

String formatBadgeSheetSemantics(
  AchievementBadge badge,
  AppLanguage lang, {
  required bool useMetricUnits,
}) {
  final progress = formatBadgeProgress(
    badge,
    lang,
    useMetricUnits: useMetricUnits,
  );
  final status = formatBadgeRemaining(
    badge,
    lang,
    useMetricUnits: useMetricUnits,
  );
  return '${badge.title(lang)}, ${badge.tier.label(lang)}, $progress, $status';
}
