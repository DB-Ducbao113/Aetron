import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum KineticToastVariant { info, success, warning, error }

class KineticToastPill extends StatelessWidget {
  const KineticToastPill({
    super.key,
    required this.message,
    this.variant = KineticToastVariant.info,
    this.onDismiss,
  });

  final String message;
  final KineticToastVariant variant;
  final VoidCallback? onDismiss;

  (Color, BladeIconName) _resolveVisual(
    KineticColors colors,
  ) => switch (variant) {
    KineticToastVariant.success => (colors.successText, BladeIconName.check),
    KineticToastVariant.warning => (colors.tertiaryText, BladeIconName.info),
    KineticToastVariant.error => (colors.dangerText, BladeIconName.info),
    KineticToastVariant.info => (colors.primary, BladeIconName.info),
  };

  bool _isVietnamese(BuildContext context) {
    final scope = context
        .findAncestorWidgetOfExactType<UncontrolledProviderScope>();
    if (scope != null) {
      return scope.container.read(appLanguageProvider) == AppLanguage.vi;
    }
    return Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
  }

  Widget _buildCloseButton(KineticColors colors, String label) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onDismiss,
    child: SizedBox(
      width: KineticTokens.minTouchTarget,
      height: KineticTokens.minTouchTarget,
      child: KineticPressable(
        onTap: onDismiss,
        pressedOpacity: 0.58,
        pressedScale: 1.06,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          child: BladeIcon(
            BladeIconName.x,
            size: 16,
            color: colors.textSecondary,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final (accent, iconName) = _resolveVisual(colors);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final dismissLabel = _isVietnamese(context)
        ? 'Đóng thông báo'
        : 'Dismiss notice';
    final borderColor = highContrast
        ? accent
        : accent.withValues(alpha: colors.isDark ? 0.55 : 0.40);
    final shadows = colors.isDark
        ? KineticTokens.shadowCardDark()
        : KineticTokens.shadowCardLight();
    final rightPad = onDismiss == null ? 14.0 : 4.0;

    return Semantics(
      liveRegion: true,
      container: true,
      label: message,
      child: KineticGlassSurface(
        borderRadius: KineticTokens.radiusXL,
        sigma: KineticTokens.blurPill,
        borderColor: borderColor,
        shadows: shadows,
        padding: EdgeInsets.fromLTRB(14, 6, rightPad, 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: KineticTokens.minTouchTarget,
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.14),
                ),
                child: Center(
                  child: BladeIcon(iconName, color: accent, size: 16),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    message,
                    style: KineticTypography.label.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              if (onDismiss != null) _buildCloseButton(colors, dismissLabel),
            ],
          ),
        ),
      ),
    );
  }
}
