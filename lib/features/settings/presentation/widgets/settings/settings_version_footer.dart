import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class SettingsVersionFooter extends StatelessWidget {
  const SettingsVersionFooter({
    super.key,
    required this.currentLang,
    required this.appVersion,
  });

  final AppLanguage currentLang;
  final String? appVersion;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final hasVersion = appVersion != null && appVersion!.isNotEmpty;
    final versionText = hasVersion ? 'v$appVersion' : '—';
    final versionPrefix = AppTranslations.get('version', currentLang);
    final semanticLabel = hasVersion
        ? 'Aetron, $versionPrefix $appVersion'
        : 'Aetron';

    final baseVersionStyle = KineticTypography.bodySmall.copyWith(
      color: colors.textMuted,
      fontWeight: FontWeight.w500,
    );
    final versionStyle = hasVersion
        ? KineticTypography.tabular(baseVersionStyle, platform: platform)
        : baseVersionStyle;

    return Semantics(
      container: true,
      button: false,
      label: semanticLabel,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: KineticTokens.spaceSM),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const ExcludeSemantics(
              child: AetronBrandLockup(
                key: ValueKey('settings-version-brand-lockup'),
                markSize: 16.0,
                wordmarkHeight: 11.0,
                spacing: 5.0,
              ),
            ),
            const SizedBox(height: 6.0),
            ExcludeSemantics(
              child: Text(
                versionText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: versionStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
