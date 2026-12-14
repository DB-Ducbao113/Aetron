import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticAchievementsTopBar extends StatelessWidget {
  const KineticAchievementsTopBar({
    super.key,
    required this.currentLang,
    required this.unlockedCount,
    required this.totalCount,
    this.scrolled = false,
    this.horizontalPadding = 0,
  });

  final AppLanguage currentLang;
  final int unlockedCount;
  final int totalCount;
  final bool scrolled;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isAchievementHighContrast(context, colors);
    final isVi = currentLang == AppLanguage.vi;
    final countLabel = '$unlockedCount / $totalCount';

    final pillFill = highContrast
        ? colors.surface2
        : (colors.isDark ? const Color(0x24787880) : const Color(0x14787880));

    return KineticScrollEdgeHeader(
      title: isVi ? 'Kho Huy Hiệu' : 'Badge Vault',
      scrolled: scrolled,
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 8),
      leading: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        blurBackdrop: !scrolled,
        label: isVi ? 'Quay lại' : 'Back',
        onPressed: () => trySafeMaybePop(context),
        icon: BladeIcon(
          BladeIconName.chevL,
          size: 18,
          color: colors.textPrimary,
          strokeWidth: 1.8,
        ),
      ),
      trailing: Semantics(
        label: isVi
            ? 'Đã mở khóa $unlockedCount trên $totalCount huy hiệu'
            : '$unlockedCount of $totalCount badges unlocked',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: KineticTokens.spaceSM,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: pillFill,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            border: Border.all(
              color: highContrast ? colors.borderControl : colors.borderSubtle,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(BladeIconName.trophy, size: 14, color: colors.primary),
              const SizedBox(width: 5),
              Text(
                countLabel,
                style: KineticTypography.tabular(
                  KineticTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                  platform: platform,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
