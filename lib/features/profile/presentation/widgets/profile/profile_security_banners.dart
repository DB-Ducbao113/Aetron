import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

BorderSide _resolveBannerBorder(BuildContext context, KineticColors colors) {
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  return BorderSide(
    color: highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context),
    width: highContrast ? 1.2 : 0.5,
  );
}

class ProfileSecurityUpgradeBanner extends StatelessWidget {
  const ProfileSecurityUpgradeBanner({
    super.key,
    required this.currentLang,
    required this.onUpgradeTap,
  });

  final AppLanguage currentLang;
  final VoidCallback onUpgradeTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final accent = colors.tertiaryText;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusLG,
          side: _resolveBannerBorder(context, colors),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              BladeIcon(BladeIconName.info, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppTranslations.get('security_upgrade_title', currentLang),
                  style: KineticTypography.label.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppTranslations.get('security_upgrade_desc', currentLang),
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          KineticButton(
            label: AppTranslations.get('update_password_action', currentLang),
            icon: BladeIcon.iconDataFor(BladeIconName.lock),
            variant: KineticButtonVariant.primary,
            onPressed: onUpgradeTap,
          ),
        ],
      ),
    );
  }
}

class ProfileSecurityHealthyBanner extends StatelessWidget {
  const ProfileSecurityHealthyBanner({
    super.key,
    required this.isVi,
    required this.isGoogleUser,
  });

  final bool isVi;
  final bool isGoogleUser;

  String _resolveBody() {
    if (isGoogleUser) {
      return isVi
          ? 'Tài khoản Google được quản lý bảo mật qua Google.'
          : 'Google sign-in security is managed by Google.';
    }
    return isVi
        ? 'Mật khẩu đáp ứng đầy đủ tiêu chuẩn bảo mật.'
        : 'Your password meets all security requirements.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final accent = colors.successText;
    final title = isVi
        ? 'Bảo mật đã đạt chuẩn tối ưu'
        : 'Strong security active';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusLG,
          side: _resolveBannerBorder(context, colors),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: ShapeDecoration(
              color: accent.withValues(alpha: colors.isDark ? 0.22 : 0.14),
              shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
            ),
            child: Center(
              child: BladeIcon(BladeIconName.shield, color: accent, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: KineticTypography.label.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _resolveBody(),
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
