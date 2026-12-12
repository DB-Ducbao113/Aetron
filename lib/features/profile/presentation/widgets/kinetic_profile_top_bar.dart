import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/widgets.dart';

class KineticProfileTopBar extends StatelessWidget {
  const KineticProfileTopBar({
    super.key,
    required this.currentLang,
    this.onSettingsTap,
  });

  final AppLanguage currentLang;
  final VoidCallback? onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final settingsLabel = AppTranslations.get('settings', currentLang);
    final handleSettings =
        onSettingsTap ??
        () => Navigator.of(context).push(
          buildProfilePageRoute<void>(context, (_) => const SettingsScreen()),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentLang == AppLanguage.vi ? 'Tài khoản' : 'Account',
                  style: KineticTypography.tabEyebrowOf(colors),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppTranslations.get('profile', currentLang),
                    style: KineticTypography.tabTitleOf(colors),
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceXS),
        KineticGlassIconButton(
          size: KineticTokens.minTouchTarget,
          visualSize: KineticTokens.iconControlVisualSize,
          label: settingsLabel,
          onPressed: handleSettings,
          icon: BladeIcon(
            BladeIconName.gear,
            color: colors.textSecondary,
            size: 18,
            strokeWidth: 1.7,
          ),
        ),
      ],
    );
  }
}
