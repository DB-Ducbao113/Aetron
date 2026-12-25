import 'dart:async';
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

final Animatable<double> _kDeleteDialogScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

class AccountDeleteDialog extends StatelessWidget {
  const AccountDeleteDialog({
    super.key,
    required this.language,
    this.onCancel,
    this.onConfirm,
  });

  final AppLanguage language;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;

  Widget _buildActions({
    required bool stacked,
    required String cancelLabel,
    required String confirmLabel,
    required VoidCallback handleCancel,
    required VoidCallback handleConfirm,
  }) {
    final cancelButton = KineticButton(
      label: cancelLabel,
      variant: KineticButtonVariant.secondary,
      height: KineticTokens.buttonHeight,
      onPressed: handleCancel,
    );
    final confirmButton = KineticButton(
      label: confirmLabel,
      variant: KineticButtonVariant.danger,
      height: KineticTokens.buttonHeight,
      onPressed: handleConfirm,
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

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = language == AppLanguage.vi;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final stacked = textScale >= 1.35 || narrow;
    final title = isVi ? 'Xóa tài khoản vĩnh viễn' : 'Delete Account';
    final message = isVi
        ? 'Hành động này sẽ xóa vĩnh viễn toàn bộ lịch sử tập luyện, huy hiệu, mục tiêu và dữ liệu cá nhân của bạn. Dữ liệu không thể phục hồi sau khi xóa.'
        : 'This action will permanently delete all your workout history, badges, goals, and personal data. This cannot be undone.';
    final cancelLabel = isVi ? 'Hủy bỏ' : 'Cancel';
    final confirmLabel = isVi ? 'Xác nhận xóa' : 'Confirm Delete';
    final handleCancel = onCancel ?? () => Navigator.of(context).pop(false);
    final handleConfirm = onConfirm ?? () => Navigator.of(context).pop(true);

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
                    color: KineticButtonStyleSpec.destructiveTintFill(colors),
                    shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
                  ),
                  child: Center(
                    child: BladeIcon(
                      BladeIconName.trash,
                      color: KineticButtonStyleSpec.destructiveInk(colors),
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
            _buildActions(
              stacked: stacked,
              cancelLabel: cancelLabel,
              confirmLabel: confirmLabel,
              handleCancel: handleCancel,
              handleConfirm: handleConfirm,
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool?> showAccountDeleteDialog(
  BuildContext context, {
  required AppLanguage language,
  bool useRootNavigator = true,
}) {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final barrierLabel = language == AppLanguage.vi ? 'Hủy bỏ' : 'Cancel';
  return showGeneralDialog<bool>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: true,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => AccountDeleteDialog(language: language),
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(_kDeleteDialogScaleTween),
          child: child,
        ),
      );
    },
  );
}

void _showRootToast(
  NavigatorState rootNavigator,
  String message,
  KineticToastVariant variant,
) {
  final toastContext =
      rootNavigator.overlay?.context ??
      (rootNavigator.mounted ? rootNavigator.context : null);
  if (toastContext == null || !toastContext.mounted) {
    return;
  }
  KineticToast.show(toastContext, message, variant: variant);
}

RawDialogRoute<void> _buildDeletingOverlayRoute(
  bool isDark,
  AppLanguage language,
) {
  final isVi = language == AppLanguage.vi;
  final statusText = isVi ? 'Đang xóa tài khoản...' : 'Deleting account...';
  return RawDialogRoute<void>(
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.50 : 0.28),
    transitionDuration: Duration.zero,
    pageBuilder: (ctx, _, _) {
      final colors = ctx.kinetic;
      final highContrast =
          colors.highContrast || NativeLiquidGlass.increaseContrastOf(ctx);
      return PopScope(
        canPop: false,
        child: KineticGlassDialog(
          borderColor: resolveDestructiveDialogBorderColor(
            colors,
            highContrast: highContrast,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
          child: Semantics(
            liveRegion: true,
            label: statusText,
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KineticLoadingIndicator(
                  color: KineticButtonStyleSpec.destructiveInk(colors),
                  width: 28,
                  height: 6,
                ),
                const SizedBox(width: 14),
                Flexible(
                  child: Text(
                    statusText,
                    textAlign: TextAlign.start,
                    style: KineticTypography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<bool> runAccountDeleteFlow({
  required BuildContext context,
  required AppLanguage language,
  required Future<void> Function() onDelete,
  VoidCallback? onDeleted,
  String? successMessage,
  String? errorMessage,
  Duration deleteTimeout = const Duration(seconds: 30),
}) async {
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  final confirmed = await showAccountDeleteDialog(context, language: language);
  if (confirmed != true || !rootNavigator.mounted) {
    return false;
  }
  final isVi = language == AppLanguage.vi;
  final resolvedSuccess =
      successMessage ??
      (isVi
          ? 'Tài khoản và toàn bộ dữ liệu đã được xóa thành công.'
          : 'Account and all data deleted successfully.');
  final resolvedError =
      errorMessage ??
      (isVi
          ? 'Chưa thể xóa tài khoản. Vui lòng thử lại.'
          : 'Could not delete account. Please try again.');
  final isDark = rootNavigator.context.kinetic.isDark;
  final overlayRoute = _buildDeletingOverlayRoute(isDark, language);
  unawaited(rootNavigator.push(overlayRoute));
  var deleted = false;
  var timedOut = false;
  var partialCleanup = false;
  try {
    await onDelete().timeout(deleteTimeout);
    deleted = true;
  } catch (error) {
    timedOut = error is TimeoutException;
    partialCleanup = error is AccountCleanupException;
    if (kDebugMode) {
      debugPrint('deleteAccount failed: ${error.runtimeType}');
    }
  } finally {
    if (overlayRoute.isActive && rootNavigator.mounted) {
      rootNavigator.removeRoute(overlayRoute);
    }
  }
  if (timedOut) {
    _showRootToast(
      rootNavigator,
      isVi
          ? 'Yêu cầu đã hết thời gian chờ. Tài khoản có thể đã được xử lý; hãy kiểm tra bằng cách đăng nhập hoặc thử lại.'
          : 'The request timed out. Your account may already have been processed; please verify by signing in or retrying.',
      KineticToastVariant.error,
    );
    return false;
  }
  if (partialCleanup) {
    onDeleted?.call();
    _showRootToast(
      rootNavigator,
      isVi
          ? 'Tài khoản đã xóa, nhưng chưa thể dọn hết dữ liệu trên thiết bị. Vui lòng thử dọn lại.'
          : 'Account deleted, but some device data could not be cleared. Please retry cleanup.',
      KineticToastVariant.error,
    );
    return false;
  }
  if (deleted) {
    onDeleted?.call();
    _showRootToast(rootNavigator, resolvedSuccess, KineticToastVariant.success);
    return true;
  }
  _showRootToast(rootNavigator, resolvedError, KineticToastVariant.error);
  return false;
}
