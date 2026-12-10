import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_detail_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_medallion.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticNextMilestoneSpotlight extends StatelessWidget {
  const KineticNextMilestoneSpotlight({
    super.key,
    required this.badge,
    required this.currentLang,
    this.useMetricUnits = true,
  });

  final AchievementBadge badge;
  final AppLanguage currentLang;
  final bool useMetricUnits;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = currentLang == AppLanguage.vi;
    final progressText = formatBadgeProgress(
      badge,
      currentLang,
      useMetricUnits: useMetricUnits,
    );
    final remainingText = formatBadgeRemaining(
      badge,
      currentLang,
      useMetricUnits: useMetricUnits,
    );
    final percentText = '${safeBadgeProgressPercent(badge)}%';
    final heroTag = badgeHeroTag('spotlight', badge.id);
    final radius = BorderRadius.circular(KineticTokens.radiusHero);

    void openDetail() {
      AchievementDetailSheet.show(
        context,
        badge: badge,
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        heroTag: heroTag,
      );
    }

    return Semantics(
      button: true,
      label: '${badge.title(currentLang)} - $progressText, $percentText',
      excludeSemantics: true,
      onTap: openDetail,
      child: KineticPressable(
        onTap: openDetail,
        haptic: true,
        pressedOpacity: 0.90,
        pressedScale: 0.985,
        borderRadius: radius,
        child: KineticCard(
          useLiquidGlass: false,
          borderRadius: KineticTokens.radiusHero,
          padding: EdgeInsets.zero,
          child: ClipRSuperellipse(
            borderRadius: radius,
            child: Stack(
              children: [
                Positioned.fill(child: SceneBackdrop(tint: colors.primary)),
                Padding(
                  padding: const EdgeInsets.all(KineticTokens.spaceMD),
                  child: Row(
                    children: [
                      AchievementMedallion(
                        badge: badge,
                        size: 58,
                        heroTag: heroTag,
                      ),
                      const SizedBox(width: KineticTokens.spaceSM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isVi ? 'Cột mốc tiếp theo' : 'Next milestone',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KineticTypography.pageEyebrow.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              badge.title(currentLang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KineticTypography.headlineSmall.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            buildTabularMixedText(
                              '$progressText · $remainingText',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              baseStyle: KineticTypography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                              platform: platform,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: KineticTokens.spaceXS),
                      buildTabularMixedText(
                        percentText,
                        baseStyle: KineticTypography.headlineSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                        ),
                        platform: platform,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
