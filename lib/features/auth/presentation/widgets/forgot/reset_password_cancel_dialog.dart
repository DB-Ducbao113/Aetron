import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors, Theme;
import 'package:flutter/widgets.dart';

const double _compactDialogWidth = 340.0;

void _safePopDialog(BuildContext dialogContext, bool result) {
  final navigator = Navigator.of(dialogContext);
  final route = ModalRoute.of(dialogContext);
  final isCurrent = route?.isCurrent ?? false;
  if (navigator.mounted && isCurrent && navigator.canPop()) {
    navigator.pop(result);
  }
}

Widget _buildNeutralAction({
  required BuildContext dialogContext,
  required KineticColors colors,
  required bool highContrast,
  required String label,
}) {
  final radius = BorderRadius.circular(KineticTokens.radiusPill);
  return Builder(
    builder: (innerContext) {
      final fill = highContrast
          ? colors.surface1
          : colors.glassInnerSurface(innerContext);
      final borderColor = highContrast
          ? colors.borderControl
          : colors.glassInnerBorder(innerContext, strong: true);
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: () => _safePopDialog(dialogContext, false),
        child: KineticPressable(
          onTap: () => _safePopDialog(dialogContext, false),
          haptic: true,
          pressedOpacity: 0.72,
          pressedScale: 0.97,
          minWidth: KineticTokens.minTouchTarget,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: radius,
              border: Border.all(
                color: borderColor,
                width: highContrast ? 1.5 : 0.75,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14.0,
                vertical: 10.0,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 15.0,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget _buildDestructiveAction({
  required BuildContext dialogContext,
  required KineticColors colors,
  required bool isIOS,
  required bool reduceTransparency,
  required bool highContrast,
  required String label,
}) {
  final radius = BorderRadius.circular(KineticTokens.radiusPill);
  final allowTranslucent = !reduceTransparency && !highContrast;
  final style = KineticButtonStyleSpec.resolve(
    variant: KineticButtonVariant.danger,
    colors: colors,
    isDisabled: false,
    isIOS: isIOS,
    canBlur: allowTranslucent,
    insideGlass: allowTranslucent,
    highContrast: highContrast,
  );
  return Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: () => _safePopDialog(dialogContext, true),
    child: KineticPressable(
      onTap: () => _safePopDialog(dialogContext, true),
      haptic: true,
      pressedOpacity: 0.78,
      pressedScale: 0.97,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: style.bgColor,
          borderRadius: radius,
          border: style.border != null
              ? Border.fromBorderSide(style.border!)
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
          child: Center(
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                fontSize: 15.0,
                fontWeight: FontWeight.w600,
                color: style.fgColor,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildCancelDialogBody(BuildContext dialogContext, bool isVi) {
  final dialogColors = dialogContext.kinetic;
  final isIOS = Theme.of(dialogContext).platform == TargetPlatform.iOS;
  final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(
    dialogContext,
  );
  final highContrast =
      dialogColors.highContrast ||
      NativeLiquidGlass.increaseContrastOf(dialogContext);
  final textScale = MediaQuery.textScalerOf(dialogContext).scale(14.0) / 14.0;
  final viewportWidth = MediaQuery.sizeOf(dialogContext).width;
  final stackVertically =
      textScale >= 1.35 || viewportWidth < _compactDialogWidth;
  final titleText = isVi ? 'Hủy đặt lại mật khẩu?' : 'Cancel password reset?';
  final bodyText = isVi
      ? 'Mật khẩu mới chưa được lưu. Bạn có chắc muốn rời khỏi màn hình này?'
      : 'Your new password has not been saved yet. Leave this screen?';
  final stayButton = _buildNeutralAction(
    dialogContext: dialogContext,
    colors: dialogColors,
    highContrast: highContrast,
    label: isVi ? 'Ở lại' : 'Stay',
  );
  final leaveButton = _buildDestructiveAction(
    dialogContext: dialogContext,
    colors: dialogColors,
    isIOS: isIOS,
    reduceTransparency: reduceTransparency,
    highContrast: highContrast,
    label: isVi ? 'Rời đi' : 'Leave',
  );
  final actions = stackVertically
      ? <Widget>[
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [leaveButton, const SizedBox(height: 8.0), stayButton],
          ),
        ]
      : <Widget>[stayButton, leaveButton];

  return Focus(
    autofocus: true,
    skipTraversal: true,
    child: KineticGlassDialog(
      borderColor: resolveDestructiveDialogBorderColor(
        dialogColors,
        highContrast: highContrast,
      ),
      title: Text(
        titleText,
        style: KineticTypography.headlineMedium.copyWith(
          color: dialogColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        bodyText,
        style: KineticTypography.bodyMedium.copyWith(
          color: dialogColors.textMutedOnGlass,
        ),
      ),
      actions: actions,
    ),
  );
}

Widget _buildDialogTransition(
  BuildContext context,
  Animation<double> animation,
  Widget child,
) {
  if (NativeLiquidGlass.reduceMotionOf(context)) {
    return child;
  }
  final curved = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  return FadeTransition(
    opacity: curved,
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
      child: child,
    ),
  );
}

Future<bool?> showResetPasswordCancelDialog(
  BuildContext context, {
  required bool isVi,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isVi ? 'Đóng' : 'Close',
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    transitionBuilder: (dialogContext, animation, _, child) =>
        _buildDialogTransition(dialogContext, animation, child),
    pageBuilder: (dialogContext, _, _) =>
        _buildCancelDialogBody(dialogContext, isVi),
  );
}
