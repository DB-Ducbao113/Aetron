import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_day_capsule.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class DetailedStreakDayCapsule extends StatelessWidget {
  final String label;
  final String fullName;
  final DateTime date;
  final DateTime today;
  final bool isActive;
  final StreakTierSpec tier;
  final bool isVi;

  const DetailedStreakDayCapsule({
    super.key,
    required this.label,
    required this.fullName,
    required this.date,
    required this.today,
    required this.isActive,
    required this.tier,
    required this.isVi,
  });

  Widget _buildIndicator(KineticColors colors, bool isToday, bool isFuture) {
    if (isActive) {
      return BladeIcon(BladeIconName.flame, color: tier.onFillColor, size: 11);
    }
    if (isToday) {
      return streakTodayDot(colors);
    }
    return streakEmptyDayGlyph(colors, isFuture: isFuture);
  }

  BorderSide _resolveSide(
    BuildContext context,
    KineticColors colors, {
    required bool isToday,
    required bool highContrast,
  }) {
    if (isToday) {
      return BorderSide(color: colors.accentFill, width: 1.5);
    }
    if (highContrast) {
      return BorderSide(color: colors.borderControl, width: 1.0);
    }
    if (isActive) {
      return BorderSide(
        color: tier.textColor.withValues(alpha: 0.32),
        width: 0.75,
      );
    }
    return BorderSide(color: colors.glassInnerBorder(context), width: 0.5);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final platform = Theme.of(context).platform;
    final isToday = date == today;
    final isFuture = date.isAfter(today);
    final status = streakDayStatusSemantic(
      isVi: isVi,
      isActive: isActive,
      isToday: isToday,
      isFuture: isFuture,
    );
    final dayTitle = isVi
        ? '$fullName ngày ${date.day}'
        : '$fullName ${date.day}';
    final activeBg = colors.glassInnerTint(
      context,
      tier.textColor,
      opaqueFallback: tier.textColor.withValues(
        alpha: colors.isDark ? 0.16 : 0.10,
      ),
    );
    final idleBg = isToday
        ? colors.glassInnerTint(
            context,
            colors.accentFill,
            opaqueFallback: colors.accentFill.withValues(
              alpha: colors.isDark ? 0.22 : 0.12,
            ),
          )
        : colors.glassInnerSurface(context, subtle: true);
    final idleBadge = isToday
        ? colors.accentFill.withValues(alpha: 0.16)
        : Colors.transparent;
    final todayInk = colors.isDark ? colors.primary : colors.splitFastest;

    return Semantics(
      label: '$dayTitle, $status',
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: KineticTokens.spaceXS,
          horizontal: 2,
        ),
        decoration: ShapeDecoration(
          color: isActive ? activeBg : idleBg,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: _resolveSide(
              context,
              colors,
              isToday: isToday,
              highContrast: highContrast,
            ),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Text(
                  label,
                  style: KineticTypography.unitLabel.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: isToday ? todayInk : colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceXXS),
              ExcludeSemantics(
                child: Text(
                  '${date.day}',
                  style: KineticTypography.tabular(
                    KineticTypography.bodySmall.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isToday ? todayInk : colors.textPrimary,
                    ),
                    platform: platform,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceXXS),
              Container(
                width: 19,
                height: 19,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isActive ? tier.fillColor : idleBadge,
                ),
                child: _buildIndicator(colors, isToday, isFuture),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
