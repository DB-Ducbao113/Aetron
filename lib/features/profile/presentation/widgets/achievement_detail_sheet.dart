import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievement_medallion.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_detail_progress_box.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class AchievementDetailSheet extends StatelessWidget {
  const AchievementDetailSheet({
    super.key,
    required this.badge,
    required this.currentLang,
    this.useMetricUnits = true,
    this.heroTag,
  });

  final AchievementBadge badge;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final String? heroTag;

  static Future<void> show(
    BuildContext context, {
    required AchievementBadge badge,
    required AppLanguage currentLang,
    bool useMetricUnits = true,
    String? heroTag,
  }) {
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) {
      return Future<void>.value();
    }
    HapticFeedback.lightImpact();
    return showKineticGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AchievementDetailSheet(
        badge: badge,
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        heroTag: heroTag,
      ),
    );
  }

  BorderSide _innerBorderSide(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) => BorderSide(
    color: highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context),
    width: highContrast ? 1.2 : 0.5,
  );

  Widget _buildMetaPill({
    required BuildContext context,
    required KineticColors colors,
    required bool highContrast,
    required BladeIconName icon,
    required Color iconColor,
    required String label,
  }) {
    final border = _innerBorderSide(context, colors, highContrast);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceSM,
        vertical: 5,
      ),
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: StadiumBorder(side: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(icon, size: 13, color: iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.unitLabel.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuoteBox(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) {
    final isUnlocked = badge.isUnlocked;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceMD,
        vertical: KineticTokens.spaceSM,
      ),
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: _innerBorderSide(context, colors, highContrast),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: BladeIcon(
              BladeIconName.doc,
              size: 16,
              color: isUnlocked ? colors.primary : colors.textSecondary,
            ),
          ),
          const SizedBox(width: KineticTokens.spaceXS),
          Expanded(
            child: Text(
              badge.quote(currentLang),
              style: KineticTypography.bodySmall.copyWith(
                fontStyle: FontStyle.italic,
                color: isUnlocked ? colors.textPrimary : colors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isAchievementHighContrast(context, colors);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final isUnlocked = badge.isUnlocked;
    final palette = tierMetalPaletteFor(badge.tier);
    final sheetSummary = formatBadgeSheetSemantics(
      badge,
      currentLang,
      useMetricUnits: useMetricUnits,
    );

    return Semantics(
      container: true,
      label: sheetSummary,
      child: KineticGlassBottomSheet(
        floating: true,
        showCloseButton: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        onClose: () => trySafeMaybePop(context),
        padding: const EdgeInsets.fromLTRB(
          KineticTokens.spaceXL,
          10,
          KineticTokens.spaceXL,
          KineticTokens.spaceXL,
        ),
        child: Builder(
          builder: (sheetContext) => SingleChildScrollView(
            primary: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isUnlocked)
                      SizedBox.square(
                        dimension: 186,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [palette.glow, Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                    AchievementMedallion(
                      badge: badge,
                      size: 156,
                      animateEntrance: true,
                      heroTag: heroTag,
                    ),
                  ],
                ),
                if (isUnlocked && !reduceMotion) ...[
                  const SizedBox(height: 4),
                  Text(
                    isVi
                        ? 'Kéo để nghiêng huy chương'
                        : 'Drag to tilt the medal',
                    textAlign: TextAlign.center,
                    style: KineticTypography.caption.copyWith(
                      color: colors.textMutedOnGlass,
                    ),
                  ),
                ],
                const SizedBox(height: KineticTokens.spaceMD),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: KineticTokens.spaceXS,
                  runSpacing: 6,
                  children: [
                    _buildMetaPill(
                      context: sheetContext,
                      colors: colors,
                      highContrast: highContrast,
                      icon: tierIconFor(badge.tier),
                      iconColor: isUnlocked
                          ? colors.primary
                          : colors.textSecondary,
                      label: badge.tier.label(currentLang),
                    ),
                    _buildMetaPill(
                      context: sheetContext,
                      colors: colors,
                      highContrast: highContrast,
                      icon: categoryIconFor(badge.category),
                      iconColor: colors.goalTealText,
                      label: badge.category.label(currentLang),
                    ),
                  ],
                ),
                const SizedBox(height: KineticTokens.spaceSM),
                Semantics(
                  header: true,
                  child: Text(
                    badge.title(currentLang),
                    textAlign: TextAlign.center,
                    style: KineticTypography.cardTitle.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: KineticTokens.spaceXS),
                Text(
                  badge.description(currentLang),
                  textAlign: TextAlign.center,
                  style: KineticTypography.bodyMedium.copyWith(
                    color: colors.textMutedOnGlass,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: KineticTokens.spaceMD),
                _buildQuoteBox(sheetContext, colors, highContrast),
                const SizedBox(height: KineticTokens.spaceMD),
                AchievementDetailProgressBox(
                  badge: badge,
                  currentLang: currentLang,
                  useMetricUnits: useMetricUnits,
                ),
                const SizedBox(height: KineticTokens.spaceLG),
                KineticButton(
                  label: isVi ? 'Đóng' : 'Close',
                  variant: KineticButtonVariant.secondary,
                  onPressed: () => trySafeMaybePop(sheetContext),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
