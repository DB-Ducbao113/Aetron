import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

enum AuthBannerTone { error, success, info }

class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner(
    this.message, {
    super.key,
    this.tone = AuthBannerTone.error,
    this.liveRegion = true,
  });

  final String message;
  final AuthBannerTone tone;
  final bool liveRegion;

  (Color accent, Color background, BladeIconName icon) _resolvePalette(
    KineticColors colors,
  ) {
    final bgAlpha = colors.isDark ? 0.16 : 0.10;
    return switch (tone) {
      AuthBannerTone.error => (
        colors.dangerText,
        colors.error.withValues(alpha: bgAlpha),
        BladeIconName.info,
      ),
      AuthBannerTone.success => (
        colors.successText,
        colors.success.withValues(alpha: bgAlpha),
        BladeIconName.check,
      ),
      AuthBannerTone.info => (
        colors.primary,
        colors.primaryTint,
        BladeIconName.info,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final (accent, background, icon) = _resolvePalette(colors);
    final borderAlpha = colors.isDark ? 0.42 : 0.28;
    final borderColor = highContrast
        ? colors.borderControl
        : accent.withValues(alpha: borderAlpha);

    return Semantics(
      container: true,
      liveRegion: liveRegion,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(
              color: borderColor,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.0),
                child: BladeIcon(icon, color: accent, size: 16.0),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Text(
                  message,
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
