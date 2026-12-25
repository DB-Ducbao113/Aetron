import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors, showGeneralDialog;
import 'package:flutter/widgets.dart';

final Animatable<double> _kGoalDialogScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

void _popDialogIfCurrent(BuildContext ctx, bool result) {
  final navigator = Navigator.of(ctx);
  final isCurrent = ModalRoute.of(ctx)?.isCurrent ?? false;
  if (navigator.mounted && isCurrent) {
    navigator.pop(result);
  }
}

Widget _buildDialogActions({
  required bool stacked,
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
    variant: KineticButtonVariant.danger,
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

Widget _buildDialogSurface({
  required BuildContext dialogContext,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
}) {
  final colors = dialogContext.kinetic;
  final highContrast =
      colors.highContrast ||
      NativeLiquidGlass.increaseContrastOf(dialogContext);
  final accent = KineticButtonStyleSpec.destructiveInk(colors);
  final badgeFill = KineticButtonStyleSpec.destructiveTintFill(colors);
  final textScale = MediaQuery.textScalerOf(dialogContext).scale(1.0);
  final stacked =
      textScale >= 1.35 || MediaQuery.sizeOf(dialogContext).width < 340;

  return KineticGlassDialog(
    borderColor: resolveDestructiveDialogBorderColor(
      colors,
      highContrast: highContrast,
    ),
    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: ShapeDecoration(
                  color: badgeFill,
                  shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
                ),
                child: Center(
                  child: BladeIcon(
                    BladeIconName.trash,
                    color: accent,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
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
          _buildDialogActions(
            stacked: stacked,
            cancelLabel: cancelLabel,
            confirmLabel: confirmLabel,
            onCancel: () => _popDialogIfCurrent(dialogContext, false),
            onConfirm: () => _popDialogIfCurrent(dialogContext, true),
          ),
        ],
      ),
    ),
  );
}

Future<bool?> showGoalDeleteConfirmDialog(
  BuildContext context, {
  required bool isVi,
}) {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final cancelLabel = isVi ? 'Hủy' : 'Cancel';
  final confirmLabel = isVi ? 'Xóa mục tiêu' : 'Delete Goal';
  final title = isVi ? 'Hủy bỏ mục tiêu này?' : 'Remove This Goal?';
  final message = isVi
      ? 'Bạn có chắc chắn muốn xóa mục tiêu hiện tại? Dữ liệu tiến độ mục tiêu sẽ được đặt lại.'
      : 'Are you sure you want to delete your active goal? All progress tracking will be reset.';

  return showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => _buildDialogSurface(
      dialogContext: dialogContext,
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
    ),
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(_kGoalDialogScaleTween),
          child: child,
        ),
      );
    },
  );
}
