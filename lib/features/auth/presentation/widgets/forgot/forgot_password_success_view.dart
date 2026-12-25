import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_banner.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class ForgotPasswordSuccessView extends StatelessWidget {
  const ForgotPasswordSuccessView({
    super.key,
    required this.sentEmail,
    required this.resendCountdown,
    required this.isVi,
    required this.isLoading,
    required this.errorMessage,
    required this.onOpenEmailApp,
    required this.onResend,
    required this.onEditEmail,
  });

  final String sentEmail;
  final int resendCountdown;
  final bool isVi;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onOpenEmailApp;
  final VoidCallback onResend;
  final VoidCallback onEditEmail;

  String _resendSemanticLabel() {
    if (resendCountdown > 0) {
      return isVi
          ? 'Gửi lại sau (${resendCountdown}s)'
          : 'Resend in (${resendCountdown}s)';
    }
    return isVi ? 'Gửi lại email' : 'Resend email';
  }

  Widget _buildResendLabel(BuildContext context, TextStyle baseStyle) {
    if (resendCountdown <= 0) {
      return Text(
        isVi ? 'Gửi lại email' : 'Resend email',
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }
    final prefix = isVi ? 'Gửi lại sau (' : 'Resend in (';
    final numericStyle = KineticTypography.tabular(
      baseStyle,
      platform: Theme.of(context).platform,
    );
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: prefix),
          TextSpan(text: '${resendCountdown}s', style: numericStyle),
          const TextSpan(text: ')'),
        ],
      ),
      maxLines: 2,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildResendButton(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) {
    final enabled = resendCountdown == 0 && !isLoading;
    final label = _resendSemanticLabel();
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final fillColor = enabled ? colors.surface2 : colors.surface1;
    final restBorder = enabled ? colors.borderStrong : colors.borderSubtle;
    final borderColor = highContrast ? colors.borderControl : restBorder;
    final textColor = enabled ? colors.textPrimary : colors.textSecondary;
    final baseStyle = KineticTypography.label.copyWith(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      color: textColor,
    );
    final child = isLoading
        ? Center(
            child: KineticLoadingIndicator(
              color: colors.primary,
              width: 38.0,
              height: 6.0,
            ),
          )
        : Center(child: _buildResendLabel(context, baseStyle));

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onResend : null,
      child: KineticPressable(
        onTap: enabled ? onResend : null,
        haptic: true,
        pressedOpacity: 0.76,
        pressedScale: 0.98,
        minHeight: KineticTokens.buttonHeightHero,
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: radius,
            border: Border.all(
              color: borderColor,
              width: highContrast ? 1.5 : 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final pillBorderColor = highContrast
        ? colors.borderControl
        : colors.primary.withValues(alpha: 0.35);
    final title = isVi ? 'Đã gửi liên kết đặt lại' : 'Check your inbox';
    final instruction = isVi
        ? 'Chúng tôi đã gửi email chứa đường dẫn khôi phục mật khẩu. Hãy mở hộp thư và nhấn vào liên kết để tạo mật khẩu mới (kiểm tra cả mục Thư rác/Spam).'
        : 'We sent a secure password reset link to your email. Open the message and follow the link to set a new password (please also check your Spam folder).';
    final error = errorMessage;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusAuthFormCard,
      padding: const EdgeInsets.fromLTRB(20.0, 26.0, 20.0, 20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox.square(
              dimension: 68.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.successTint,
                ),
                child: Center(
                  child: BladeIcon(
                    BladeIconName.mail,
                    color: colors.successText,
                    size: 28.0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18.0),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KineticTypography.cardTitle.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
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
                  width: highContrast ? 1.5 : 0.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14.0,
                  vertical: 7.0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      BladeIconName.mail,
                      color: colors.primary,
                      size: 14.0,
                    ),
                    const SizedBox(width: 8.0),
                    Flexible(
                      child: Text(
                        sentEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.label.copyWith(
                          color: colors.primary,
                          fontSize: 13.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14.0),
          Text(
            instruction,
            textAlign: TextAlign.center,
            style: KineticTypography.bodySmall.copyWith(
              fontSize: 13.5,
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22.0),
          KineticButton(
            label: isVi ? 'Mở ứng dụng email' : 'Open email app',
            height: KineticTokens.buttonHeightHero,
            onPressed: onOpenEmailApp,
          ),
          const SizedBox(height: 12.0),
          _buildResendButton(context, colors, highContrast),
          if (error != null) ...[
            const SizedBox(height: 12.0),
            AuthErrorBanner(error),
          ],
          const SizedBox(height: 10.0),
          Center(
            child: KineticTextAction(
              label: isVi ? 'Đổi email' : 'Edit email',
              leadingIcon: BladeIconName.edit,
              fontSize: 14.0,
              onPressed: isLoading ? null : onEditEmail,
            ),
          ),
        ],
      ),
    );
  }
}
