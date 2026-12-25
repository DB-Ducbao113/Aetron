import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticCategoryFilterTabs extends StatelessWidget {
  const KineticCategoryFilterTabs({
    super.key,
    required this.selectedCategory,
    required this.currentLang,
    required this.onSelectCategory,
  });

  final BadgeCategory selectedCategory;
  final AppLanguage currentLang;
  final ValueChanged<BadgeCategory> onSelectCategory;

  Color _resolveBackgroundColor(
    KineticColors colors,
    bool isSelected,
    bool highContrast,
  ) {
    if (isSelected) {
      return highContrast
          ? colors.primaryTint
          : colors.primary.withValues(alpha: colors.isDark ? 0.22 : 0.13);
    }
    if (highContrast) {
      return colors.surface1;
    }
    return colors.isDark ? const Color(0x24787880) : const Color(0x12787880);
  }

  Color _resolveBorderColor(
    KineticColors colors,
    bool isSelected,
    bool highContrast,
  ) {
    if (highContrast) {
      return isSelected ? colors.primary : colors.borderControl;
    }
    if (isSelected) {
      return colors.primary.withValues(alpha: colors.isDark ? 0.42 : 0.28);
    }
    return colors.borderSubtle;
  }

  Widget _buildTab(
    BuildContext context,
    KineticColors colors,
    BadgeCategory category, {
    required bool highContrast,
    required bool reduceMotion,
  }) {
    final isSelected = category == selectedCategory;
    final showIcon = category != BadgeCategory.all;
    final label = category.label(currentLang);
    final foreground = isSelected ? colors.primary : colors.textSecondary;
    final background = _resolveBackgroundColor(
      colors,
      isSelected,
      highContrast,
    );
    final radius = BorderRadius.circular(KineticTokens.radiusPill);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: () => onSelectCategory(category),
      child: KineticPressable(
        onTap: () => onSelectCategory(category),
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(2.5),
        pressedOpacity: 0.78,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : KineticTokens.motionTab,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 38),
          padding: EdgeInsets.symmetric(
            horizontal: showIcon ? KineticTokens.spaceSM : 14,
            vertical: KineticTokens.spaceXS,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: radius,
            border: Border.all(
              color: _resolveBorderColor(colors, isSelected, highContrast),
              width: highContrast ? 1.5 : (isSelected ? 0.75 : 0.5),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showIcon) ...[
                BladeIcon(
                  categoryIconFor(category),
                  size: 14,
                  color: foreground,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.bodySmall.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isAchievementHighContrast(context, colors);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    const categories = BadgeCategory.values;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        primary: false,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (var i = 0; i < categories.length; i++) ...[
              if (i > 0) const SizedBox(width: KineticTokens.spaceXS),
              _buildTab(
                context,
                colors,
                categories[i],
                highContrast: highContrast,
                reduceMotion: reduceMotion,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
