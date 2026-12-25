import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_medallion.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class AchievementBadgeItem extends StatefulWidget {
  const AchievementBadgeItem({
    super.key,
    required this.badge,
    required this.currentLang,
    required this.onTap,
    this.useMetricUnits = true,
    this.heroTag,
  });

  final AchievementBadge badge;
  final AppLanguage currentLang;
  final VoidCallback onTap;
  final bool useMetricUnits;
  final String? heroTag;

  @override
  State<AchievementBadgeItem> createState() => _AchievementBadgeItemState();
}

class _AchievementBadgeItemState extends State<AchievementBadgeItem> {
  bool _pressed = false;

  Color? _resolveCardBorder(
    KineticColors colors,
    bool highContrast,
    bool isUnlocked,
    BadgeTier tier,
  ) {
    if (highContrast) {
      return isUnlocked ? colors.primary : colors.borderControl;
    }
    if (isUnlocked && colors.isDark) {
      return tierMetalPaletteFor(tier).primary.withValues(alpha: 0.36);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final badge = widget.badge;
    final currentLang = widget.currentLang;
    final colors = context.kinetic;
    final highContrast = isAchievementHighContrast(context, colors);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final isUnlocked = badge.isUnlocked;
    final remaining = formatBadgeRemaining(
      badge,
      currentLang,
      useMetricUnits: widget.useMetricUnits,
    );
    final radius = BorderRadius.circular(KineticTokens.radiusCard);
    final cardBorder = _resolveCardBorder(
      colors,
      highContrast,
      isUnlocked,
      badge.tier,
    );

    return Semantics(
      button: true,
      label: '${badge.title(currentLang)} - $remaining',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: KineticPressable(
        onTap: widget.onTap,
        haptic: true,
        onHighlightChanged: (pressed) {
          if (mounted && _pressed != pressed) {
            setState(() => _pressed = pressed);
          }
        },
        pressedOpacity: 0.96,
        borderRadius: radius,
        child: AnimatedScale(
          scale: _pressed && !reduceMotion ? 0.95 : 1.0,
          duration: reduceMotion ? Duration.zero : KineticTokens.motionPress,
          curve: KineticTokens.motionPressCurve,
          child: KineticCard(
            useLiquidGlass: false,
            borderRadius: KineticTokens.radiusCard,
            borderColor: cardBorder,
            padding: const EdgeInsets.symmetric(
              horizontal: KineticTokens.spaceSM,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AchievementMedallion(
                      badge: badge,
                      size: 54,
                      heroTag: widget.heroTag,
                    ),
                    const SizedBox(width: KineticTokens.spaceXXS),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: KineticTokens.spaceXS,
                          vertical: 3,
                        ),
                        decoration: ShapeDecoration(
                          color: colors.surface2,
                          shape: KineticTokens.squircleBorder(
                            KineticTokens.radiusSM,
                            side: BorderSide(
                              color: highContrast
                                  ? colors.borderControl
                                  : colors.borderSubtle,
                              width: highContrast ? 1.5 : 0.5,
                            ),
                          ),
                        ),
                        child: Text(
                          badge.tier.label(currentLang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KineticTypography.unitLabel.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isUnlocked
                                ? colors.textPrimary
                                : colors.textSecondary,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  badge.title(currentLang),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 12.5,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w700,
                    color: isUnlocked ? colors.textPrimary : colors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  remaining,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.unitLabel.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isUnlocked ? colors.primary : colors.textMuted,
                    letterSpacing: isUnlocked ? 0.4 : 0.0,
                  ),
                ),
                if (!isUnlocked) ...[
                  const Spacer(),
                  const SizedBox(height: 4),
                  KineticProgressTrack(
                    progress: safeBadgeProgress(badge),
                    height: 5.0,
                    fillColor: colors.textMuted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
