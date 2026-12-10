import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum KineticStateTone { empty, info, warning, offline, error }

class KineticStatePanel extends StatelessWidget {
  const KineticStatePanel({
    super.key,
    required this.title,
    required this.message,
    this.tone = KineticStateTone.error,
    this.icon,
    this.retryLabel,
    this.onRetry,
    this.language,
    this.padding = const EdgeInsets.all(KineticTokens.spaceLG),
    this.borderRadius = KineticTokens.radiusCard,
  });

  final String title;
  final String message;
  final KineticStateTone tone;
  final BladeIconName? icon;
  final String? retryLabel;
  final VoidCallback? onRetry;
  final AppLanguage? language;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  (Color, BladeIconName) _resolveTone(KineticColors colors) => switch (tone) {
    KineticStateTone.error => (colors.dangerText, BladeIconName.info),
    KineticStateTone.offline => (colors.tertiaryText, BladeIconName.globe),
    KineticStateTone.warning => (colors.tertiaryText, BladeIconName.info),
    KineticStateTone.info => (colors.primary, BladeIconName.info),
    KineticStateTone.empty => (colors.textSecondary, BladeIconName.search),
  };

  Widget _buildPanel(BuildContext context, bool isVi) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final (accent, defaultIcon) = _resolveTone(colors);
    final borderColor = highContrast
        ? accent
        : accent.withValues(alpha: colors.isDark ? 0.42 : 0.30);
    final shadows = colors.isDark
        ? KineticTokens.shadowCardDark()
        : KineticTokens.shadowCardLight();
    final buttonText = retryLabel ?? (isVi ? 'Thử lại' : 'Retry');

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: ShapeDecoration(
        color: colors.surface1,
        shape: KineticTokens.squircleBorder(
          borderRadius,
          side: BorderSide(color: borderColor, width: highContrast ? 1.5 : 1.0),
        ),
        shadows: shadows,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: ShapeDecoration(
              color: accent.withValues(alpha: colors.isDark ? 0.16 : 0.10),
              shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
            ),
            child: Center(
              child: BladeIcon(icon ?? defaultIcon, color: accent, size: 22),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: KineticTokens.spaceMD),
            KineticButton(
              label: buttonText,
              icon: BladeIcon.iconDataFor(BladeIconName.refresh),
              variant: KineticButtonVariant.secondary,
              isFullWidth: false,
              height: KineticTokens.buttonHeight,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final explicit = language;
    if (explicit != null) {
      return _buildPanel(context, explicit == AppLanguage.vi);
    }
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    if (hasScope) {
      return Consumer(
        builder: (context, ref, _) => _buildPanel(
          context,
          ref.watch(appLanguageProvider) == AppLanguage.vi,
        ),
      );
    }
    final localeVi = Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
    return _buildPanel(context, localeVi);
  }
}
