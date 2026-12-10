import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart'
    hide PasswordSecurityMeter;
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_security_meter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart' show AutofillHints, TextInputAction;
import 'package:flutter/widgets.dart';

class ForceUpgradeFormCard extends StatelessWidget {
  const ForceUpgradeFormCard({
    super.key,
    required this.formKey,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.passwordFocus,
    required this.confirmFocus,
    required this.lang,
    required this.username,
    required this.isLoading,
    required this.isBusy,
    required this.didComplete,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.errorMessage,
    required this.onTogglePassword,
    required this.onToggleConfirmPassword,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final FocusNode passwordFocus;
  final FocusNode confirmFocus;
  final AppLanguage lang;
  final String? username;
  final bool isLoading;
  final bool isBusy;
  final bool didComplete;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final String? errorMessage;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirmPassword;
  final VoidCallback onSubmit;

  String? _validateConfirm(String? value, bool isVi) {
    if (value == null || value.trim().isEmpty) {
      return isVi
          ? 'Vui lòng xác nhận mật khẩu mới'
          : 'Please confirm your new password';
    }
    if (value != passwordController.text) {
      return AppTranslations.get('password_mismatch', lang);
    }
    return null;
  }

  Widget _buildShieldMedallion(KineticColors colors, bool highContrast) {
    final bgAlpha = colors.isDark ? 0.18 : 0.12;
    final side = highContrast
        ? BorderSide(color: colors.borderControl, width: 1.5)
        : BorderSide.none;
    return Center(
      child: SizedBox.square(
        dimension: 68.0,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: CircleBorder(side: side),
            color: colors.tertiary.withValues(alpha: bgAlpha),
          ),
          child: Center(
            child: BladeIcon(
              BladeIconName.shield,
              color: colors.tertiaryText,
              size: 28.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoticeBox(KineticColors colors, bool highContrast, bool isVi) {
    final innerRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusAuthFormCard,
      KineticTokens.spaceMD,
    );
    final noticeText = isVi
        ? 'Mật khẩu hiện tại chưa đạt chuẩn bảo mật mới. Hãy tạo mật khẩu mới để tiếp tục.'
        : 'Your current password does not meet our new security standards. Create a new password to continue.';
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.surface2,
          shape: KineticTokens.squircleBorder(
            innerRadius,
            side: BorderSide(
              color: highContrast ? colors.borderControl : colors.borderSubtle,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
          child: Text(
            noticeText,
            textAlign: TextAlign.center,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textPrimary,
              fontSize: 13.0,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = lang == AppLanguage.vi;
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final enabled = !isBusy && !didComplete;
    final showLabel = isVi ? 'Hiện mật khẩu' : 'Show password';
    final hideLabel = isVi ? 'Ẩn mật khẩu' : 'Hide password';
    final error = errorMessage;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusAuthFormCard,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6.0),
              _buildShieldMedallion(colors, highContrast),
              const SizedBox(height: 14.0),
              _buildNoticeBox(colors, highContrast, isVi),
              const SizedBox(height: 18.0),
              AuthTextField(
                controller: passwordController,
                focusNode: passwordFocus,
                label: isVi ? 'Mật khẩu mới' : 'New password',
                hintText: isVi ? 'Tối thiểu 8 ký tự' : 'At least 8 characters',
                prefixIcon: BladeIconName.lock,
                obscureText: obscurePassword,
                toggleShowLabel: showLabel,
                toggleHideLabel: hideLabel,
                onToggleObscure: onTogglePassword,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                enabled: enabled,
                onSubmitted: (_) => confirmFocus.requestFocus(),
                validator: (value) =>
                    validatePasswordStrict(value, lang, username: username),
              ),
              ListenableBuilder(
                listenable: passwordController,
                builder: (_, _) => PasswordSecurityMeter(
                  password: passwordController.text,
                  lang: lang,
                  username: username,
                ),
              ),
              const SizedBox(height: 14.0),
              AuthTextField(
                controller: confirmPasswordController,
                focusNode: confirmFocus,
                label: isVi ? 'Xác nhận mật khẩu mới' : 'Confirm new password',
                hintText: isVi
                    ? 'Nhập lại mật khẩu mới'
                    : 'Repeat new password',
                prefixIcon: BladeIconName.lock,
                obscureText: obscureConfirmPassword,
                toggleShowLabel: showLabel,
                toggleHideLabel: hideLabel,
                onToggleObscure: onToggleConfirmPassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                enabled: enabled,
                onSubmitted: (_) => onSubmit(),
                validator: (value) => _validateConfirm(value, isVi),
              ),
              if (error != null) ...[
                const SizedBox(height: 12.0),
                AuthErrorBanner(error),
              ],
              const SizedBox(height: 20.0),
              KineticButton(
                label: isVi
                    ? 'Cập nhật và đăng nhập lại'
                    : 'Update and sign in again',
                icon: BladeIcon.iconDataFor(BladeIconName.shield),
                isLoading: isLoading,
                height: KineticTokens.buttonHeightHero,
                onPressed: enabled ? onSubmit : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ForceUpgradeLogoutAction extends StatelessWidget {
  const ForceUpgradeLogoutAction({
    super.key,
    required this.isVi,
    required this.enabled,
    required this.onLogout,
  });

  final bool isVi;
  final bool enabled;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final metrics = KineticAdaptiveLayout.of(context);
    final size = MediaQuery.sizeOf(context);
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(12.0) / 12.0;
    final safeScale = scale.isFinite ? scale : 1.0;
    final extraScale = (safeScale - 1.0).clamp(0.0, 1.5);
    final safeHorizontal = MediaQuery.viewPaddingOf(context).horizontal;
    final toggleWidth = (98.0 + extraScale * 36.0).clamp(98.0, 156.0);
    final rawAvailable =
        size.width - safeHorizontal - hPad * 2 - toggleWidth - 8.0;
    final available = rawAvailable.isFinite
        ? rawAvailable
        : KineticTokens.minTouchTarget;
    final maxWidth = metrics.isSplitHorizontal
        ? double.infinity
        : math.max(KineticTokens.minTouchTarget, available);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: KineticTextAction(
        label: isVi ? 'Đăng xuất' : 'Log out',
        leadingIcon: BladeIconName.logout,
        color: colors.dangerText,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        semanticsLabel: isVi
            ? 'Đăng xuất khỏi tài khoản hiện tại'
            : 'Log out of current account',
        onPressed: enabled ? onLogout : null,
      ),
    );
  }
}
