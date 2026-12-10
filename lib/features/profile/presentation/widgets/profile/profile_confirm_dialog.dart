import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

final Animatable<double> _kConfirmDialogScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

Widget _buildConfirmButtons({
  required bool stacked,
  required bool isDestructive,
  required String cancelLabel,
  required String confirmLabel,
  required VoidCallback onCancel,
  required VoidCallback onConfirm,
}) {
  final cancelButton = KineticButton(
    label: cancelLabel,
    variant: KineticButtonVariant.secondary,
    height: KineticTokens.buttonHeight,
    onPressed: onCancel,
  );
  final confirmButton = KineticButton(
    label: confirmLabel,
    variant: isDestructive
        ? KineticButtonVariant.danger
        : KineticButtonVariant.primary,
    height: KineticTokens.buttonHeight,
    onPressed: onConfirm,
  );
  if (stacked) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [confirmButton, const SizedBox(height: 10), cancelButton],
    );
  }
  return Row(
    children: [
      Expanded(child: cancelButton),
      const SizedBox(width: 10),
      Expanded(child: confirmButton),
    ],
  );
}

Future<bool?> showProfileConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  BladeIconName? icon,
  bool isDestructive = true,
}) {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  return showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) {
      final colors = ctx.kinetic;
      final highContrast =
          colors.highContrast || NativeLiquidGlass.increaseContrastOf(ctx);
      final accent = isDestructive
          ? KineticButtonStyleSpec.destructiveInk(colors)
          : colors.primary;
      final primaryFill = colors.primary.withValues(
        alpha: colors.isDark ? 0.18 : 0.12,
      );
      final badgeFill = isDestructive
          ? KineticButtonStyleSpec.destructiveTintFill(colors)
          : primaryFill;
      final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
      final stacked = textScale >= 1.35 || MediaQuery.sizeOf(ctx).width < 340;
      return KineticGlassDialog(
        borderColor: isDestructive
            ? resolveDestructiveDialogBorderColor(
                colors,
                highContrast: highContrast,
              )
            : null,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: ShapeDecoration(
                        color: badgeFill,
                        shape: KineticTokens.squircleBorder(
                          KineticTokens.radiusMD,
                        ),
                      ),
                      child: Center(
                        child: BladeIcon(icon, color: accent, size: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.start,
                      style: KineticTypography.headlineSmall.copyWith(
                        color: colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.start,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              _buildConfirmButtons(
                stacked: stacked,
                isDestructive: isDestructive,
                cancelLabel: cancelLabel,
                confirmLabel: confirmLabel,
                onCancel: () => Navigator.of(ctx).pop(false),
                onConfirm: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      );
    },
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(_kConfirmDialogScaleTween),
          child: child,
        ),
      );
    },
  );
}
