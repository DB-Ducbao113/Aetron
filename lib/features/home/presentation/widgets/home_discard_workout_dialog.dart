import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

final Animatable<double> _kDiscardDialogScaleTween = Tween<double>(
  begin: 0.90,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

Widget _buildDialogCapsuleButton({
  required String label,
  required Color backgroundColor,
  required Color foregroundColor,
  required Color borderColor,
  required double borderWidth,
  required VoidCallback onTap,
}) {
  return Semantics(
    container: true,
    button: true,
    label: label,
    child: KineticPressable(
      onTap: onTap,
      haptic: true,
      pressedOpacity: 0.82,
      pressedScale: 1.03,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Center(
            child: ExcludeSemantics(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.label.copyWith(
                  color: foregroundColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildDialogActions({
  required bool stacked,
  required Widget cancelButton,
  required Widget discardButton,
}) {
  if (stacked) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [discardButton, const SizedBox(height: 10), cancelButton],
    );
  }
  return Row(
    children: [
      Expanded(child: cancelButton),
      const SizedBox(width: 10),
      Expanded(child: discardButton),
    ],
  );
}

Future<bool?> showHomeDiscardWorkoutDialog(
  BuildContext context, {
  required bool isVi,
}) {
  final colors = context.kinetic;
  final isDark = colors.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final strongSurface = highContrast || reduceTransparency;
  final palette = highContrast && !colors.highContrast
      ? (isDark
            ? KineticColors.darkHighContrast
            : KineticColors.lightHighContrast)
      : colors;
  final title = isVi ? 'Bỏ buổi tập?' : 'Discard workout?';
  final message = isVi
      ? 'Dữ liệu của buổi tập này sẽ bị xóa hoàn toàn.'
      : 'This unsaved session will be permanently deleted.';
  final cancelLabel = isVi ? 'Hủy' : 'Cancel';
  final discardLabel = isVi ? 'Xóa bỏ' : 'Discard';
  final cancelBg = strongSurface
      ? palette.surface2
      : (isDark ? const Color(0x47787880) : const Color(0x1F787880));
  final subtleCancelBorder = isDark
      ? Colors.white.withValues(alpha: 0.14)
      : Colors.white.withValues(alpha: 0.50);
  final cancelBorder = strongSurface
      ? palette.borderControl
      : subtleCancelBorder;
  final cancelBorderWidth = strongSurface ? 1.5 : 0.75;
  final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
  final allowTranslucent = !reduceTransparency && !highContrast;
  final dangerSpec = KineticButtonStyleSpec.resolve(
    variant: KineticButtonVariant.danger,
    colors: palette,
    isDisabled: false,
    isIOS: isIOS,
    canBlur: allowTranslucent,
    insideGlass: allowTranslucent,
    highContrast: highContrast,
  );
  final barrierAlpha = reduceTransparency
      ? (isDark ? 0.68 : 0.45)
      : (isDark ? 0.42 : 0.20);

  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: Colors.black.withValues(alpha: barrierAlpha),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240),
    pageBuilder: (ctx, _, _) {
      final stacked = MediaQuery.textScalerOf(ctx).scale(1.0) >= 1.5;
      final cancelButton = _buildDialogCapsuleButton(
        label: cancelLabel,
        backgroundColor: cancelBg,
        foregroundColor: palette.textPrimary,
        borderColor: cancelBorder,
        borderWidth: cancelBorderWidth,
        onTap: () => Navigator.of(ctx).pop(false),
      );
      final discardButton = _buildDialogCapsuleButton(
        label: discardLabel,
        backgroundColor: dangerSpec.bgColor,
        foregroundColor: dangerSpec.fgColor,
        borderColor: dangerSpec.border?.color ?? palette.dangerText,
        borderWidth: dangerSpec.border?.width ?? (highContrast ? 1.5 : 1.0),
        onTap: () => Navigator.of(ctx).pop(true),
      );
      return KineticGlassDialog(
        borderColor: resolveDestructiveDialogBorderColor(
          palette,
          highContrast: highContrast,
        ),
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.start,
              style: KineticTypography.headlineSmall.copyWith(
                color: palette.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.start,
              style: KineticTypography.bodyMedium.copyWith(
                color: palette.textSecondary,
                fontSize: 14.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            _buildDialogActions(
              stacked: stacked,
              cancelButton: cancelButton,
              discardButton: discardButton,
            ),
          ],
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
          scale: animation.drive(_kDiscardDialogScaleTween),
          child: child,
        ),
      );
    },
  );
}
