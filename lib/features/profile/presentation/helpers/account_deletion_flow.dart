import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

/// Runs permanent account deletion behind a root-mounted progress dialog and
/// guarantees the dialog is removed even when auth sign-out unmounts the
/// initiating screen before [onDelete] returns.
Future<void> executeAccountDeletionWithDialog({
  required BuildContext context,
  required AppLanguage lang,
  required Future<void> Function() onDelete,
}) async {
  final isVi = lang == AppLanguage.vi;
  final colors = context.kinetic;
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  final messenger =
      ScaffoldMessenger.maybeOf(rootNavigator.context) ??
      ScaffoldMessenger.maybeOf(context);

  final progressRoute = DialogRoute<void>(
    context: rootNavigator.context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: KineticCard(
            useLiquidGlass: true,
            borderRadius: 21,
            borderColor: colors.error.withValues(alpha: 0.4),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KineticLoadingIndicator(
                  color: colors.error,
                  width: 44,
                  height: 6,
                ),
                const SizedBox(height: KineticTokens.spaceLG),
                Text(
                  isVi ? 'Đang xóa tài khoản...' : 'Deleting account...',
                  style: KineticTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  unawaited(rootNavigator.push<void>(progressRoute));

  try {
    await onDelete();
    if (rootNavigator.mounted) {
      if (progressRoute.isActive) {
        rootNavigator.removeRoute(progressRoute);
      }
      rootNavigator.popUntil((route) => route.isFirst);
    }
    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: colors.surface1,
          content: Text(
            isVi
                ? 'Tài khoản và toàn bộ dữ liệu đã được xóa thành công.'
                : 'Account and all data deleted successfully.',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
      );
    }
  } catch (e) {
    if (rootNavigator.mounted && progressRoute.isActive) {
      rootNavigator.removeRoute(progressRoute);
    }
    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: colors.error,
          content: Text(
            isVi ? 'Lỗi khi xóa tài khoản: $e' : 'Error deleting account: $e',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.onPrimary,
            ),
          ),
        ),
      );
    }
  }
}
