import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart'
    hide PasswordSecurityMeter;
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_security_meter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class ResetPasswordFormCard extends StatelessWidget {
  const ResetPasswordFormCard({
    super.key,
    required this.formKey,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.passwordFocus,
    required this.confirmFocus,
    required this.lang,
    required this.username,
    required this.isLoading,
    required this.didComplete,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.errorMessage,
    required this.successMessage,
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
  final bool didComplete;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final String? errorMessage;
  final String? successMessage;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirmPassword;
  final VoidCallback onSubmit;

  String? _validateConfirm(String? value, bool isVi) {
    if (value == null || value.trim().isEmpty) {
      return isVi
          ? 'Vui lòng xác nhận mật khẩu'
          : 'Please confirm your password';
    }
    if (value != passwordController.text) {
      return isVi ? 'Mật khẩu xác nhận không khớp' : 'Passwords do not match';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isVi = lang == AppLanguage.vi;
    final colors = context.kinetic;
    final enabled = !isLoading && !didComplete;
    final showLabel = isVi ? 'Hiện mật khẩu' : 'Show password';
    final hideLabel = isVi ? 'Ẩn mật khẩu' : 'Hide password';
    final error = errorMessage;
    final success = successMessage;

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
              Center(
                child: SizedBox.square(
                  dimension: 68.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primaryTint,
                    ),
                    child: Center(
                      child: BladeIcon(
                        BladeIconName.shield,
                        color: colors.primary,
                        size: 28.0,
                      ),
                    ),
                  ),
                ),
              ),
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
                label: isVi ? 'Xác nhận mật khẩu' : 'Confirm password',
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
              if (success != null) ...[
                const SizedBox(height: 12.0),
                AuthErrorBanner(success, tone: AuthBannerTone.success),
              ],
              const SizedBox(height: 20.0),
              KineticButton(
                label: isVi ? 'Cập nhật mật khẩu' : 'Update password',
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
