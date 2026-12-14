import 'dart:async' show unawaited;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticSettingsTopBar extends StatelessWidget {
  const KineticSettingsTopBar({
    super.key,
    required this.currentLang,
    this.title,
    this.subtitle,
    this.showVersionPill = true,
    this.appVersion,
    this.scrolled = false,
    this.showBackButton = true,
    this.onBack,
    this.padding,
  });

  final AppLanguage currentLang;
  final String? title;
  final String? subtitle;
  final bool showVersionPill;
  final String? appVersion;
  final bool scrolled;
  final bool showBackButton;
  final VoidCallback? onBack;
  final EdgeInsetsGeometry? padding;

  Widget? _buildVersionBadge(BuildContext context, KineticColors colors) {
    if (!showVersionPill || appVersion == null || appVersion!.isEmpty) {
      return null;
    }
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final platform = Theme.of(context).platform;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: Border.all(
          color: highContrast ? colors.borderControl : colors.borderSubtle,
          width: highContrast ? 1.5 : 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 6.0,
              height: 6.0,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              'v$appVersion',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.tabular(
                KineticTypography.unitLabel.copyWith(
                  color: colors.textPrimary,
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                ),
                platform: platform,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDefaultBack(BuildContext context) {
    final navigator = Navigator.maybeOf(context);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (navigator != null &&
        navigator.mounted &&
        navigator.canPop() &&
        isCurrent) {
      unawaited(navigator.maybePop());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final effectiveTitle =
        title ?? AppTranslations.get('settings', currentLang);
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;
    final backLabel = currentLang == AppLanguage.vi ? 'Quay lại' : 'Back';

    return KineticScrollEdgeHeader(
      title: effectiveTitle,
      eyebrow: hasSubtitle ? subtitle : null,
      scrolled: scrolled,
      padding: padding,
      leading: showBackButton
          ? KineticGlassIconButton(
              size: KineticTokens.minTouchTarget,
              visualSize: KineticTokens.iconControlVisualSize,
              blurBackdrop: !scrolled,
              label: backLabel,
              onPressed: onBack ?? () => _handleDefaultBack(context),
              icon: BladeIcon(
                BladeIconName.chevL,
                size: 18.0,
                color: colors.textSecondary,
                strokeWidth: 1.7,
              ),
            )
          : null,
      trailing: _buildVersionBadge(context, colors),
    );
  }
}
