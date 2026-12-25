import 'package:fitness_exercise_application/features/auth/presentation/helpers/username_auth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_form_copy.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_google_button.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class LoginFormCard extends StatelessWidget {
  const LoginFormCard({
    super.key,
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.usernameFocus,
    required this.passwordFocus,
    required this.isVi,
    required this.isLoading,
    required this.isGoogleLoading,
    required this.obscurePassword,
    required this.errorMessage,
    required this.onTogglePassword,
    required this.onSubmit,
    required this.onGoogleSignIn,
    required this.onForgotPassword,
    required this.onCreateAccount,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final FocusNode usernameFocus;
  final FocusNode passwordFocus;
  final bool isVi;
  final bool isLoading;
  final bool isGoogleLoading;
  final bool obscurePassword;
  final String? errorMessage;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onForgotPassword;
  final VoidCallback onCreateAccount;

  String? _validatePassword(String? value, LoginFormCopy copy) {
    if (value == null || value.trim().isEmpty) {
      return copy.emptyPassword;
    }
    if (value.length < 6) {
      return copy.shortPassword;
    }
    return null;
  }

  Widget _buildErrorSlot() {
    final error = errorMessage;
    if (error == null) {
      return const SizedBox(height: 8.0);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4.0, bottom: 12.0),
      child: AuthErrorBanner(error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final copy = LoginFormCopy.resolve(isVi);
    final isBusy = isLoading || isGoogleLoading;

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
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                enabled: !isBusy,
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
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                enabled: !isBusy,
                onSubmitted: (_) => onSubmit(),
                validator: (value) => _validatePassword(value, copy),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: KineticTextAction(
                  label: copy.forgotPassword,
                  fontSize: 13.0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.0,
                    vertical: 10.0,
                  ),
                  onPressed: isBusy ? null : onForgotPassword,
                ),
              ),
              _buildErrorSlot(),
              KineticButton(
                label: copy.signIn,
                isLoading: isLoading,
                height: KineticTokens.buttonHeightHero,
                onPressed: isBusy ? null : onSubmit,
              ),
              const SizedBox(height: 16.0),
              KineticLabeledHairline(
                label: copy.orContinueWith,
                textStyle: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16.0),
              AuthGoogleButton(
                label: copy.continueWithGoogle,
                isLoading: isGoogleLoading,
                disabled: isLoading,
                onPressed: onGoogleSignIn,
              ),
              const SizedBox(height: 14.0),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    copy.noAccountPrompt,
                    style: KineticTypography.bodySmall.copyWith(
                      fontSize: 13.0,
                      color: colors.textSecondary,
                    ),
                  ),
                  KineticTextAction(
                    label: copy.createAccount,
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6.0,
                      vertical: 10.0,
                    ),
                    onPressed: isBusy ? null : onCreateAccount,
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
