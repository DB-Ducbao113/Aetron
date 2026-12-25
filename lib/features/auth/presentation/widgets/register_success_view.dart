import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class RegisterSuccessView extends StatelessWidget {
  const RegisterSuccessView({
    super.key,
    required this.username,
    required this.isVi,
    required this.onContinueToLogin,
  });

  final String username;
  final bool isVi;
  final VoidCallback onContinueToLogin;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final pillBorderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final pillBorderWidth = highContrast ? 1.5 : 0.5;
    final title = isVi ? 'Đăng ký thành công' : 'Registration successful';
    final subtitle = isVi
        ? 'Tài khoản của bạn đã được tạo với tên đăng nhập:'
        : 'Your account was created with username:';
    final detail = isVi
        ? 'Bạn có thể đăng nhập bằng tên đăng nhập và mật khẩu vừa tạo.'
        : 'You can sign in with the username and password you just created.';
    final buttonLabel = isVi ? 'Đăng nhập ngay' : 'Sign in now';

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusAuthFormCard,
      padding: const EdgeInsets.fromLTRB(20.0, 28.0, 20.0, 24.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox.square(
              dimension: 72.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.successTint,
                ),
                child: Center(
                  child: BladeIcon(
                    BladeIconName.check,
                    color: colors.successText,
                    size: 30.0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20.0),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KineticTypography.cardTitle.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10.0),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 10.0),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface2,
                borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
                border: Border.all(
                  color: pillBorderColor,
                  width: pillBorderWidth,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14.0,
                  vertical: 8.0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      BladeIconName.user,
                      size: 14.0,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6.0),
                    Flexible(
                      child: Text(
                        username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.label.copyWith(
                          color: colors.primary,
                          fontSize: 14.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16.0),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: KineticTypography.bodySmall.copyWith(
              fontSize: 13.0,
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24.0),
          KineticButton(
            label: buttonLabel,
            height: KineticTokens.buttonHeightHero,
            onPressed: onContinueToLogin,
          ),
        ],
      ),
    );
  }
}
