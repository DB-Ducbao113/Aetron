import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class SettingsDataSection extends StatelessWidget {
  const SettingsDataSection({
    super.key,
    required this.currentLang,
    required this.isClearingCache,
    required this.cacheSizeLabel,
    required this.onClearCacheTap,
  });

  final AppLanguage currentLang;
  final bool isClearingCache;
  final String? cacheSizeLabel;
  final VoidCallback onClearCacheTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = currentLang == AppLanguage.vi;
    final idleSubtitle = isVi
        ? 'Xóa tệp tạm và bộ nhớ đệm hình ảnh'
        : 'Clear temporary files and cached images';
    final subtitle = isClearingCache
        ? AppTranslations.get('clearing_cache', currentLang)
        : idleSubtitle;
    final actionText =
        cacheSizeLabel ?? AppTranslations.get('clear', currentLang);
    final trailingColor = cacheSizeLabel != null
        ? colors.textSecondary
        : colors.primary;

    final baseActionStyle = KineticTypography.label.copyWith(
      fontSize: 13.0,
      fontWeight: FontWeight.w600,
      color: trailingColor,
    );
    final actionStyle = cacheSizeLabel != null
        ? KineticTypography.tabular(baseActionStyle, platform: platform)
        : baseActionStyle;

    return KineticSettingsSectionGroup(
      title: AppTranslations.get('data', currentLang),
      children: [
        KineticSettingsTile(
          bladeIcon: BladeIconName.trash,
          title: AppTranslations.get('clear_cache', currentLang),
          subtitle: subtitle,
          accentColor: colors.tertiary,
          enabled: !isClearingCache,
          onTap: isClearingCache ? null : onClearCacheTap,
          semanticLabel:
              '${AppTranslations.get('clear_cache', currentLang)}, $actionText',
          trailing: isClearingCache
              ? KineticLoadingIndicator(
                  color: colors.primary,
                  width: 36.0,
                  height: 6.0,
                )
              : ExcludeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96.0),
                    child: Text(
                      actionText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: actionStyle,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class SettingsLegalSection extends StatelessWidget {
  const SettingsLegalSection({
    super.key,
    required this.currentLang,
    required this.onPrivacyTap,
    required this.onTermsTap,
  });

  final AppLanguage currentLang;
  final VoidCallback onPrivacyTap;
  final VoidCallback onTermsTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return KineticSettingsSectionGroup(
      title: AppTranslations.get('legal_and_support', currentLang),
      children: [
        KineticSettingsTile(
          bladeIcon: BladeIconName.shield,
          title: AppTranslations.get('privacy_policy', currentLang),
          subtitle: AppTranslations.get('privacy_sub', currentLang),
          accentColor: colors.primary,
          showChevron: true,
          onTap: onPrivacyTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.doc,
          title: AppTranslations.get('terms_of_service', currentLang),
          subtitle: AppTranslations.get('terms_sub', currentLang),
          accentColor: colors.secondary,
          showChevron: true,
          onTap: onTermsTap,
        ),
      ],
    );
  }
}
