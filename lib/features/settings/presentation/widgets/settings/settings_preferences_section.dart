import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';

String _unitDisplayLabel(bool useMetricUnits, bool isVi) {
  if (useMetricUnits) {
    return isVi ? 'Hệ mét' : 'Metric';
  }
  return isVi ? 'Hệ Anh' : 'Imperial';
}

String _themeDisplayLabel(ThemeMode mode, bool isVi) => switch (mode) {
  ThemeMode.dark => isVi ? 'Tối' : 'Dark',
  ThemeMode.light => isVi ? 'Sáng' : 'Light',
  ThemeMode.system => isVi ? 'Theo hệ thống' : 'System',
};

String _reminderDisplayValue({
  required bool isActive,
  required bool isGranted,
  required bool loading,
  required bool isVi,
}) {
  if (loading) {
    return '—';
  }
  if (isActive) {
    return isVi ? 'Bật' : 'On';
  }
  if (!isGranted) {
    return isVi ? 'Chưa cấp' : 'Off';
  }
  return isVi ? 'Tắt' : 'Off';
}

class SettingsPreferencesSection extends StatelessWidget {
  const SettingsPreferencesSection({
    super.key,
    required this.currentLang,
    required this.useMetricUnits,
    required this.themeMode,
    required this.isNotificationActive,
    required this.isNotificationGranted,
    required this.loadingPermissions,
    required this.onLanguageTap,
    required this.onUnitsTap,
    required this.onThemeTap,
    required this.onRemindersTap,
  });

  final AppLanguage currentLang;
  final bool useMetricUnits;
  final ThemeMode themeMode;
  final bool isNotificationActive;
  final bool isNotificationGranted;
  final bool loadingPermissions;
  final VoidCallback onLanguageTap;
  final VoidCallback onUnitsTap;
  final VoidCallback onThemeTap;
  final VoidCallback onRemindersTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final languageLabel = isVi ? 'Tiếng Việt' : 'English';
    final unitLabel = _unitDisplayLabel(useMetricUnits, isVi);
    final themeLabel = _themeDisplayLabel(themeMode, isVi);
    final reminderValue = _reminderDisplayValue(
      isActive: isNotificationActive,
      isGranted: isNotificationGranted,
      loading: loadingPermissions,
      isVi: isVi,
    );

    return KineticSettingsSectionGroup(
      title: AppTranslations.get('app_preferences', currentLang),
      children: [
        KineticSettingsTile(
          bladeIcon: BladeIconName.globe,
          title: AppTranslations.get('app_language', currentLang),
          trailingValue: languageLabel,
          showChevron: false,
          accentColor: colors.primary,
          onTap: onLanguageTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.units,
          title: AppTranslations.get('units', currentLang),
          trailingValue: unitLabel,
          showChevron: false,
          accentColor: colors.secondary,
          onTap: onUnitsTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.moon,
          title: isVi ? 'Giao diện' : 'Appearance',
          trailingValue: themeLabel,
          showChevron: false,
          accentColor: colors.primary,
          onTap: onThemeTap,
        ),
        KineticSettingsTile(
          bladeIcon: BladeIconName.bell,
          title: isVi ? 'Lịch nhắc tập luyện' : 'Workout Reminders',
          subtitle: isVi
              ? 'Giờ nhắc · khung giờ yên tĩnh'
              : 'Daily schedule · quiet hours',
          trailingValue: reminderValue,
          showChevron: true,
          accentColor: colors.secondary,
          onTap: onRemindersTap,
        ),
      ],
    );
  }
}
