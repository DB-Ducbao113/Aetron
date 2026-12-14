import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart'
    hide PasswordSecurityMeter;
import 'package:fitness_exercise_application/features/auth/presentation/helpers/username_auth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_form_copy.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_security_meter.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/register_terms_box.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class RegisterFormCard extends StatelessWidget {
  const RegisterFormCard({
    super.key,
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.usernameFocus,
    required this.passwordFocus,
    required this.confirmFocus,
    required this.meterListenable,
    required this.lang,
    required this.isLoading,
    required this.acceptedTerms,
    required this.termsError,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.errorMessage,
    required this.onTogglePassword,
    required this.onToggleConfirmPassword,
    required this.onTermsChanged,
    required this.onOpenTerms,
    required this.onOpenPrivacy,
    required this.onSubmit,
    required this.onSignIn,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final FocusNode usernameFocus;
  final FocusNode passwordFocus;
  final FocusNode confirmFocus;
  final Listenable meterListenable;
  final AppLanguage lang;
  final bool isLoading;
  final bool acceptedTerms;
  final bool termsError;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final String? errorMessage;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirmPassword;
  final ValueChanged<bool> onTermsChanged;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;
  final VoidCallback onSubmit;
  final VoidCallback onSignIn;

  String? _validateConfirmPassword(String? value, RegisterFormCopy copy) {
    if (value == null || value.trim().isEmpty) {
      return copy.emptyConfirm;
    }
    if (value != passwordController.text) {
      return copy.mismatchConfirm;
    }
    return null;
  }

  Widget _buildPasswordFeedback(RegisterFormCopy copy, KineticColors colors) {
    return ListenableBuilder(
      listenable: meterListenable,
      builder: (_, _) {
        final password = passwordController.text;
        if (password.isNotEmpty) {
          return PasswordSecurityMeter(
            password: password,
            lang: lang,
            username: usernameController.text,
            compact: true,
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 6.0, left: 2.0),
          child: Text(
            copy.passwordRulesHint,
            style: KineticTypography.caption.copyWith(
              fontSize: 11.5,
              color: colors.textSecondary,
              height: 1.35,
            ),
          ),
        );
      },
    );
  }

  Widget _buildConfirmationFeedback(
    RegisterFormCopy copy,
    KineticColors colors,
  ) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        meterListenable,
        confirmPasswordController,
      ]),
      builder: (context, _) {
        final value = confirmPasswordController.text;
        if (value.trim().isEmpty) return const SizedBox.shrink();
        final matches = value == passwordController.text;
        final valid = evaluatePasswordSecurity(
          passwordController.text,
          username: usernameController.text,
        ).isValid;
        final success = matches && valid;
        final label = !matches
            ? copy.confirmMismatch
            : valid
            ? copy.confirmMatch
            : copy.confirmInvalid;
        final color = success ? colors.successText : colors.dangerText;
        return Padding(
          padding: const EdgeInsets.only(top: 8.0, left: 2.0),
          child: Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BladeIcon(
                  success ? BladeIconName.check : BladeIconName.x,
                  size: 16,
                  color: color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: KineticTypography.caption.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildErrorSlot() {
    final error = errorMessage;
    if (error == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12.0),
      child: AuthErrorBanner(error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = lang == AppLanguage.vi;
    final colors = context.kinetic;
    final copy = RegisterFormCopy.resolve(isVi);

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusAuthFormCard,
      padding: const EdgeInsets.fromLTRB(16.0, 20.0, 16.0, 16.0),
      child: AutofillGroup(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                controller: usernameController,
                focusNode: usernameFocus,
                label: copy.usernameLabel,
                hintText: copy.usernameHint,
                prefixIcon: BladeIconName.user,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newUsername],
                enabled: !isLoading,
                onSubmitted: (_) => passwordFocus.requestFocus(),
                validator: (value) => validateUsername(value, isVi: isVi),
              ),
              const SizedBox(height: 14.0),
              AuthTextField(
                controller: passwordController,
                focusNode: passwordFocus,
                label: copy.passwordLabel,
                hintText: copy.passwordHint,
                prefixIcon: BladeIconName.lock,
                obscureText: obscurePassword,
                toggleShowLabel: copy.showPassword,
                toggleHideLabel: copy.hidePassword,
                onToggleObscure: onTogglePassword,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !isLoading,
                onSubmitted: (_) => confirmFocus.requestFocus(),
                validator: (value) => validatePasswordStrict(
                  value,
                  lang,
                  username: usernameController.text,
                ),
              ),
              _buildPasswordFeedback(copy, colors),
              const SizedBox(height: 14.0),
              AuthTextField(
                controller: confirmPasswordController,
                focusNode: confirmFocus,
                label: copy.confirmLabel,
                hintText: copy.confirmHint,
                prefixIcon: BladeIconName.lock,
                obscureText: obscureConfirmPassword,
                toggleShowLabel: copy.showPassword,
                toggleHideLabel: copy.hidePassword,
                onToggleObscure: onToggleConfirmPassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !isLoading,
                onSubmitted: (_) => onSubmit(),
                validator: (value) => _validateConfirmPassword(value, copy),
              ),
              _buildConfirmationFeedback(copy, colors),
              const SizedBox(height: 18.0),
              const KineticHairline(),
              const SizedBox(height: 16.0),
              RegisterTermsBox(
                accepted: acceptedTerms,
                hasError: termsError,
                isVi: isVi,
                enabled: !isLoading,
                onChanged: onTermsChanged,
                onOpenTerms: onOpenTerms,
                onOpenPrivacy: onOpenPrivacy,
              ),
              const SizedBox(height: 10.0),
              Text(
                copy.recoveryNote,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11.5,
                  color: colors.textSecondary,
                  height: 1.35,
                ),
              ),
              _buildErrorSlot(),
              const SizedBox(height: 18.0),
              KineticButton(
                label: copy.createAccount,
                isLoading: isLoading,
                height: KineticTokens.buttonHeightHero,
                onPressed: isLoading ? null : onSubmit,
              ),
              const SizedBox(height: 14.0),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    copy.hasAccountPrompt,
                    style: KineticTypography.bodySmall.copyWith(
                      fontSize: 13.0,
                      color: colors.textSecondary,
                    ),
                  ),
                  KineticTextAction(
                    label: copy.signIn,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6.0,
                      vertical: 10.0,
                    ),
                    onPressed: isLoading ? null : onSignIn,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
