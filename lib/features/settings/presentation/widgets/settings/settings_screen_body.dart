import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_top_bar.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_account_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_data_legal_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permissions_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_preferences_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_profile_hero_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_split_layout.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_version_footer.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Scaffold, ThemeMode;
import 'package:flutter/widgets.dart';

class SettingsScreenBody extends StatelessWidget {
  const SettingsScreenBody({
    super.key,
    required this.lang,
    required this.themeMode,
    required this.displayName,
    required this.email,
    required this.hasAuthenticatedUser,
    required this.useMetricUnits,
    required this.permissions,
    required this.appVersion,
    required this.cacheSizeLabel,
    required this.isClearingCache,
    required this.isPermissionBusy,
    required this.isAccountBusy,
    required this.scrolled,
    required this.primaryController,
    required this.secondaryController,
    required this.onRefresh,
    required this.onEditName,
    required this.onLanguageTap,
    required this.onUnitsTap,
    required this.onThemeTap,
    required this.onRemindersTap,
    required this.onNotificationPermissionTap,
    required this.onCameraPermissionTap,
    required this.onPhotosPermissionTap,
    required this.onLocationPermissionTap,
    required this.onClearCacheTap,
    required this.onPrivacyTap,
    required this.onTermsTap,
    required this.onSecurityTap,
    required this.onSignOutTap,
    required this.onDeleteAccountTap,
  });

  final AppLanguage lang;
  final ThemeMode themeMode;
  final String displayName;
  final String? email;
  final bool hasAuthenticatedUser;
  final bool useMetricUnits;
  final SettingsPermissionSnapshot permissions;
  final String? appVersion;
  final String? cacheSizeLabel;
  final bool isClearingCache;
  final bool isPermissionBusy;
  final bool isAccountBusy;
  final bool scrolled;
  final ScrollController primaryController;
  final ScrollController secondaryController;
  final Future<void> Function() onRefresh;
  final VoidCallback onEditName;
  final VoidCallback onLanguageTap;
  final VoidCallback onUnitsTap;
  final VoidCallback onThemeTap;
  final VoidCallback onRemindersTap;
  final VoidCallback onNotificationPermissionTap;
  final VoidCallback onCameraPermissionTap;
  final VoidCallback onPhotosPermissionTap;
  final VoidCallback onLocationPermissionTap;
  final VoidCallback onClearCacheTap;
  final VoidCallback onPrivacyTap;
  final VoidCallback onTermsTap;
  final VoidCallback onSecurityTap;
  final VoidCallback onSignOutTap;
  final VoidCallback onDeleteAccountTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = lang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerInset = estimateSettingsHeaderInset(context);
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom + 24.0;
    final refreshLabel = isVi ? 'Đang làm mới cài đặt' : 'Refreshing settings';

    const gap = SizedBox(height: KineticTokens.spaceLG);
    final profileCard = SettingsProfileHeroCard(
      displayName: displayName,
      email: email,
      hasAuthenticatedUser: hasAuthenticatedUser,
      nameLabel: AppTranslations.get('display_name', lang),
      editLabel: isVi ? 'Đổi tên' : 'Edit',
      onTap: onEditName,
    );
    final preferencesSection = SettingsPreferencesSection(
      currentLang: lang,
      useMetricUnits: useMetricUnits,
      themeMode: themeMode,
      isNotificationActive: permissions.isNotificationActive,
      isNotificationGranted: permissions.isNotificationGranted,
      loadingPermissions: permissions.loading,
      onLanguageTap: onLanguageTap,
      onUnitsTap: onUnitsTap,
      onThemeTap: onThemeTap,
      onRemindersTap: onRemindersTap,
    );
    final permissionsSection = SettingsPermissionsSection(
      currentLang: lang,
      snapshot: permissions,
      busy: isPermissionBusy,
      onNotificationTap: onNotificationPermissionTap,
      onCameraTap: onCameraPermissionTap,
      onPhotosTap: onPhotosPermissionTap,
      onLocationTap: onLocationPermissionTap,
    );
    final dataSection = SettingsDataSection(
      currentLang: lang,
      isClearingCache: isClearingCache,
      cacheSizeLabel: cacheSizeLabel,
      onClearCacheTap: onClearCacheTap,
    );
    final legalSection = SettingsLegalSection(
      currentLang: lang,
      onPrivacyTap: onPrivacyTap,
      onTermsTap: onTermsTap,
    );
    final accountSection = SettingsAccountSection(
      currentLang: lang,
      busy: isAccountBusy,
      onSecurityTap: onSecurityTap,
      onSignOutTap: onSignOutTap,
      onDeleteAccountTap: onDeleteAccountTap,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        showBottomScrim: false,
        child: Stack(
          children: [
            KineticPullToRefresh(
              edgeOffset: headerInset,
              semanticsLabel: refreshLabel,
              onRefresh: onRefresh,
              refreshingOverlayBuilder: (_) =>
                  KineticSkeleton.settings(isVi: isVi),
              child: SettingsSplitLayout(
                horizontalPadding: hPad,
                topPadding: headerInset + 8.0,
                bottomPadding: bottomPad,
                primaryController: primaryController,
                secondaryController: secondaryController,
                compactChildren: [
                  profileCard,
                  gap,
                  preferencesSection,
                  gap,
                  permissionsSection,
                  gap,
                  dataSection,
                  gap,
                  legalSection,
                  gap,
                  accountSection,
                ],
                primaryChildren: [
                  profileCard,
                  gap,
                  preferencesSection,
                  gap,
                  legalSection,
                ],
                secondaryChildren: [
                  permissionsSection,
                  gap,
                  dataSection,
                  gap,
                  accountSection,
                ],
                footer: SettingsVersionFooter(
                  currentLang: lang,
                  appVersion: appVersion,
                ),
              ),
            ),
            Positioned(
              top: 0.0,
              left: 0.0,
              right: 0.0,
              child: KineticSettingsTopBar(
                currentLang: lang,
                scrolled: scrolled,
                showVersionPill: false,
                padding: EdgeInsets.fromLTRB(hPad, 8.0, hPad, 8.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
