import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_google_button.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

final RegExp _recoveryEmailPattern = RegExp(
  r'^[^@\s]+@[^@.\s]+(?:\.[^@.\s]+)+$',
);
final RegExp _trailingDotsPattern = RegExp(r'\.+$');

String? validateRecoveryEmail(String? value, {required bool isVi}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) {
    return isVi ? 'Vui lòng nhập email của bạn' : 'Please enter your email';
  }
  final lower = text.toLowerCase();
  final strippedHost = lower.replaceFirst(_trailingDotsPattern, '');
  if (lower.endsWith('@aetron.local') ||
      lower.endsWith('@aetron.local.') ||
      strippedHost.endsWith('@aetron.local')) {
    return isVi
        ? 'Tài khoản tên đăng nhập nội bộ không thể nhận email khôi phục. Vui lòng nhập email thật đã liên kết.'
        : 'Internal username accounts cannot receive reset emails. Enter a linked email address.';
  }
  if (!_recoveryEmailPattern.hasMatch(text)) {
    return isVi
        ? 'Định dạng email không hợp lệ'
        : 'Invalid email address format';
  }
  return null;
}

class ForgotPasswordInputView extends StatelessWidget {
  const ForgotPasswordInputView({
    super.key,
    required this.formKey,
    required this.emailController,
    required this.emailFocusNode,
    required this.isVi,
    required this.isLoading,
    required this.errorMessage,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final FocusNode emailFocusNode;
  final bool isVi;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onSubmit;

  static const Color _badgeSurface = Color(0xFFFFFFFF);

  Widget _buildGoogleNotice(KineticColors colors, bool highContrast) {
    final copy = isVi
        ? 'Đăng nhập bằng Google? Bạn không cần mật khẩu Aetron. Hãy chọn "Tiếp tục với Google" ở màn hình đăng nhập.'
        : 'Using Google Sign-In? You do not need an Aetron password. Choose "Continue with Google" on the sign-in screen.';
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final borderWidth = highContrast ? 1.5 : 0.5;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surface2,
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: 28.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _badgeSurface,
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: borderWidth),
                ),
                child: const Center(child: AuthGoogleMark(size: 16.0)),
              ),
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: Text(
                copy,
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final infoCopy = isVi
        ? 'Khôi phục qua email chỉ áp dụng cho tài khoản đã liên kết email thật. Nếu bạn chỉ đăng ký bằng tên đăng nhập và chưa liên kết email, hãy liên hệ hỗ trợ hoặc dùng Google nếu đã liên kết.'
        : 'Email reset works only for accounts with a linked email address. If you signed up with a username only and have not linked an email, contact support or continue with Google.';
    final ctaLabel = isVi ? 'Gửi liên kết đặt lại' : 'Send reset link';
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
                        BladeIconName.mail,
                        color: colors.primary,
                        size: 28.0,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              AuthErrorBanner(
                infoCopy,
                tone: AuthBannerTone.info,
                liveRegion: false,
              ),
              const SizedBox(height: 16.0),
              AuthTextField(
                controller: emailController,
                focusNode: emailFocusNode,
                label: isVi ? 'Địa chỉ email' : 'Email address',
                hintText: 'name@example.com',
                prefixIcon: BladeIconName.mail,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                enabled: !isLoading,
                onSubmitted: (_) => onSubmit(),
                validator: (value) => validateRecoveryEmail(value, isVi: isVi),
              ),
              if (error != null) ...[
                const SizedBox(height: 12.0),
                AuthErrorBanner(error),
              ],
              const SizedBox(height: 20.0),
              KineticButton(
                label: ctaLabel,
                isLoading: isLoading,
                height: KineticTokens.buttonHeightHero,
                onPressed: isLoading ? null : onSubmit,
              ),
              const SizedBox(height: 16.0),
              _buildGoogleNotice(colors, highContrast),
            ],
          ),
        ),
      ),
    );
  }
}
