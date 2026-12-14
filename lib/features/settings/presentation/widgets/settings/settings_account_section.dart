import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class SettingsAccountSection extends StatelessWidget {
  const SettingsAccountSection({
    super.key,
    required this.currentLang,
    required this.busy,
    required this.onSecurityTap,
    required this.onSignOutTap,
    required this.onDeleteAccountTap,
  });

  final AppLanguage currentLang;
  final bool busy;
  final VoidCallback onSecurityTap;
  final VoidCallback onSignOutTap;
  final VoidCallback onDeleteAccountTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final signOutSubtitle = isVi
        ? 'Đăng xuất khỏi thiết bị hiện tại'
        : 'Sign out from this device';
    final deleteSubtitle = isVi
        ? 'Xóa vĩnh viễn tài khoản và toàn bộ dữ liệu'
        : 'Permanently remove your account and all data';

    return KineticSettingsSectionGroup(
      title: isVi ? 'Quản lý tài khoản' : 'Account management',
      children: [
        KineticSettingsTile(
          bladeIcon: BladeIconName.shield,
          title: AppTranslations.get('security', currentLang),
          subtitle: isVi
              ? 'Mật khẩu và khôi phục tài khoản'
              : 'Password and account recovery',
          accentColor: colors.primary,
          showChevron: false,
          enabled: !busy,
          onTap: busy ? null : onSecurityTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.logout,
          title: AppTranslations.get('logout', currentLang),
          subtitle: signOutSubtitle,
          accentColor: colors.secondary,
          showChevron: false,
          enabled: !busy,
          onTap: busy ? null : onSignOutTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.trash,
          title: isVi ? 'Xóa tài khoản' : 'Delete Account',
          subtitle: deleteSubtitle,
          accentColor: colors.dangerText,
          danger: true,
          showChevron: false,
          enabled: !busy,
          onTap: busy ? null : onDeleteAccountTap,
        ),
      ],
    );
  }
}
