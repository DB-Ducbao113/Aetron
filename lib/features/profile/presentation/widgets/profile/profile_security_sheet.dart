import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_google_recovery_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_security_banners.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_update_password_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

Future<void> _openPasswordFlow(
  BuildContext hostContext, {
  required AppLanguage currentLang,
  required bool isSecurityUpgrade,
}) async {
  final updated = await showProfileUpdatePasswordSheet(
    hostContext,
    currentLang: currentLang,
    isSecurityUpgrade: isSecurityUpgrade,
  );
  if (updated == true && hostContext.mounted) {
    KineticToast.show(
      hostContext,
      AppTranslations.get('password_updated_success', currentLang),
      variant: KineticToastVariant.success,
    );
  }
}

Widget _buildHeader(
  KineticColors colors,
  AppLanguage currentLang,
  String accountUsername,
) {
  return Row(
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: ShapeDecoration(
          color: colors.secondary.withValues(
            alpha: colors.isDark ? 0.20 : 0.12,
          ),
          shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
        ),
        child: Center(
          child: BladeIcon(
            BladeIconName.shield,
            color: colors.secondary,
            size: 20,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppTranslations.get('security', currentLang),
              style: KineticTypography.headlineMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '@$accountUsername',
              style: KineticTypography.bodySmall.copyWith(
                color: colors.textMuted,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ],
  );
}

Future<void> showProfileSecuritySheet(
  BuildContext hostContext, {
  required String accountUsername,
  required AppLanguage currentLang,
  required Future<void> Function() onDeleteAccount,
}) {
  final user = getSafeProfileUser();
  final metadata = user?.userMetadata ?? const <String, dynamic>{};
  final isGoogleUser = user?.appMetadata['provider'] == 'google';
  final isPasswordUpgraded =
      isGoogleUser || metadata['password_upgraded_v1'] == true;
  final isVi = currentLang == AppLanguage.vi;

  return showKineticGlassSheet<void>(
    context: hostContext,
    isScrollControlled: true,
    builder: (ctx) {
      final colors = ctx.kinetic;
      final groupRadius = KineticTokens.concentricRadius(
        KineticTokens.radiusPartialSheet,
        KineticTokens.spaceSM,
      );
      return KineticGlassBottomSheet(
        floating: true,
        showCloseButton: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(colors, currentLang, accountUsername),
              const SizedBox(height: 16),
              if (!isPasswordUpgraded)
                ProfileSecurityUpgradeBanner(
                  currentLang: currentLang,
                  onUpgradeTap: () {
                    Navigator.of(ctx).pop();
                    if (!hostContext.mounted) {
                      return;
                    }
                    unawaited(
                      _openPasswordFlow(
                        hostContext,
                        currentLang: currentLang,
                        isSecurityUpgrade: true,
                      ),
                    );
                  },
                )
              else
                ProfileSecurityHealthyBanner(
                  isVi: isVi,
                  isGoogleUser: isGoogleUser,
                ),
              const SizedBox(height: 16),
              KineticCard(
                useLiquidGlass: false,
                borderRadius: groupRadius,
                padding: EdgeInsets.zero,
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(groupRadius),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isGoogleUser) ...[
                        KineticInsetRow(
                          leadingIcon: BladeIconName.lock,
                          iconColor: colors.primary,
                          title: isVi ? 'Đổi mật khẩu mới' : 'Change password',
                          subtitle: isVi
                              ? 'Cập nhật lại mật khẩu đăng nhập tài khoản.'
                              : 'Update your account login password.',
                          onTap: () {
                            Navigator.of(ctx).pop();
                            if (!hostContext.mounted) {
                              return;
                            }
                            unawaited(
                              _openPasswordFlow(
                                hostContext,
                                currentLang: currentLang,
                                isSecurityUpgrade: false,
                              ),
                            );
                          },
                        ),
                        const KineticHairline(indent: 58, thickness: 0.5),
                      ],
                      KineticInsetRow(
                        leadingIcon: BladeIconName.mail,
                        iconColor: colors.secondary,
                        title: isVi
                            ? 'Khôi phục qua Google'
                            : 'Google recovery',
                        subtitle: isVi
                            ? 'Liên kết tài khoản Google để khôi phục khi quên mật khẩu.'
                            : 'Link a Google account to sign back in if you lose access.',
                        onTap: () {
                          Navigator.of(ctx).pop();
                          if (!hostContext.mounted) {
                            return;
                          }
                          unawaited(
                            showProfileGoogleRecoverySheet(
                              hostContext,
                              currentLang: currentLang,
                            ),
                          );
                        },
                      ),
                      const KineticHairline(indent: 58, thickness: 0.5),
                      KineticInsetRow(
                        leadingIcon: BladeIconName.trash,
                        isDestructive: true,
                        title: isVi
                            ? 'Xóa tài khoản vĩnh viễn'
                            : 'Delete account permanently',
                        subtitle: isVi
                            ? 'Xóa vĩnh viễn dữ liệu tài khoản và toàn bộ lịch sử tập luyện.'
                            : 'Permanently remove your account and all workout records.',
                        onTap: () {
                          Navigator.of(ctx).pop();
                          if (!hostContext.mounted) {
                            return;
                          }
                          unawaited(onDeleteAccount());
                        },
                      ),
                    ],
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
