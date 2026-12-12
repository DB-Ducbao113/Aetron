import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/edit_display_name_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_permission_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_preference_store.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_top_bar.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_skeleton.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

User? _getSafeUser() {
  try {
    return Supabase.instance.client.auth.currentUser;
  } catch (_) {
    return null;
  }
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  final SettingsPreferences _preferences = SharedSettingsPreferences();
  late final SettingsPermissionController _permissions = SettingsPermissionController(
    platform: const NativeSettingsPermissionPlatform(),
    isMounted: () => mounted,
    publish: setState,
    readNotifications: _preferences.readNotifications,
    writeNotifications: _persistNotificationsEnabled,
    writeMetricUnits: _persistMetricUnits,
  );
  PermissionStatus get _notificationStatus => _permissions.notification;
  PermissionStatus get _cameraStatus => _permissions.camera;
  PermissionStatus get _locationStatus => _permissions.location;
  PermissionState get _photosStatus => _permissions.photos;
  bool get _loadingPermissions => _permissions.loading;
  bool get _notificationsEnabled => _permissions.notificationsEnabled;
  set _notificationsEnabled(bool value) => _permissions.notificationsEnabled = value;
  bool get _useMetricUnits => _permissions.useMetricUnits;
  set _useMetricUnits(bool value) => _permissions.useMetricUnits = value;
  String? _appVersion;
  bool _isClearingCache = false;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
    _loadPreferences();
    _loadVersion();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _loadPreferences() async {
    await _preferences.load();
    if (!mounted) return;
    setState(() {
      final prefs = _preferences.readBoth();
      _notificationsEnabled = prefs.notifications ?? _notificationsEnabled;
      _useMetricUnits = prefs.metric ?? _useMetricUnits;
    });
  }

  Future<void> _showLanguageSelector(AppLanguage currentLang) async {
    final colors = context.kinetic;
    final selected = await showModalBottomSheet<AppLanguage>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => KineticGlassBottomSheet(
        floating: true,
        borderRadius: 26,
        padding: const EdgeInsets.all(KineticTokens.spaceLG),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTranslations.get('select_language', currentLang),
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _LanguageOptionTile(
                flag: '🇻🇳',
                name: 'Tiếng Việt',
                isSelected: currentLang == AppLanguage.vi,
                onTap: () => Navigator.of(context).pop(AppLanguage.vi),
              ),
              const SizedBox(height: 10),
              _LanguageOptionTile(
                flag: '🇬🇧',
                name: 'English',
                isSelected: currentLang == AppLanguage.en,
                onTap: () => Navigator.of(context).pop(AppLanguage.en),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != currentLang) {
      await ref.read(appLanguageProvider.notifier).setLanguage(selected);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selected == AppLanguage.vi
                  ? 'Đã đổi ngôn ngữ sang Tiếng Việt'
                  : 'App language set to English',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showUnitSelector(AppLanguage currentLang) async {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final selected = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => KineticGlassBottomSheet(
        floating: true,
        borderRadius: 26,
        padding: const EdgeInsets.all(KineticTokens.spaceLG),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isVi
                    ? 'Chọn hệ đơn vị đo lường'
                    : 'Select Measurement Unit',
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _UnitOptionTile(
                icon: Icons.straighten_rounded,
                title: isVi ? 'Hệ mét (Metric)' : 'Metric System',
                subtitle: isVi
                    ? 'Kilômét (km), Mét (m), Vận tốc (km/h), Nhịp độ (phút/km)'
                    : 'Kilometers (km), Meters (m), Speed (km/h), Pace (min/km)',
                isSelected: _useMetricUnits,
                onTap: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 10),
              _UnitOptionTile(
                icon: Icons.speed_rounded,
                title: isVi ? 'Hệ Anh (Imperial)' : 'Imperial System',
                subtitle: isVi
                    ? 'Dặm (mi), Feet (ft), Vận tốc (mph), Nhịp độ (phút/mi)'
                    : 'Miles (mi), Feet (ft), Speed (mph), Pace (min/mi)',
                isSelected: !_useMetricUnits,
                onTap: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null && selected != _useMetricUnits) {
      await _setUseMetricUnits(selected);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selected
                  ? (isVi
                        ? 'Đã chuyển sang Hệ mét (km, km/h)'
                        : 'Switched to Metric units (km, km/h)')
                  : (isVi
                        ? 'Đã chuyển sang Hệ dặm (mi, mph)'
                        : 'Switched to Imperial units (mi, mph)'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _showThemeSelector(AppLanguage currentLang) async {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final currentMode = ref.read(themeModeProvider);

    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => KineticGlassBottomSheet(
        floating: true,
        borderRadius: 26,
        padding: const EdgeInsets.all(KineticTokens.spaceLG),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isVi
                    ? 'Chọn giao diện hiển thị'
                    : 'Select Appearance Theme',
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _UnitOptionTile(
                icon: Icons.dark_mode_rounded,
                title: isVi ? 'Tối (Nền tối)' : 'Dark Mode',
                subtitle: isVi
                    ? 'Nền tối sẫm, độ tương phản cao, dịu mắt ban đêm'
                    : 'Deep obsidian canvas with azure accents',
                isSelected: currentMode == ThemeMode.dark,
                onTap: () => Navigator.of(context).pop(ThemeMode.dark),
              ),
              const SizedBox(height: 10),
              _UnitOptionTile(
                icon: Icons.light_mode_rounded,
                title: isVi ? 'Sáng (Trắng xanh)' : 'Light Mode',
                subtitle: isVi
                    ? 'Nền sáng trắng xanh rõ nét ngoài trời'
                    : 'Crisp white & athletic blue daylight interface',
                isSelected: currentMode == ThemeMode.light,
                onTap: () => Navigator.of(context).pop(ThemeMode.light),
              ),
              const SizedBox(height: 10),
              _UnitOptionTile(
                icon: Icons.brightness_auto_rounded,
                title: isVi ? 'Tự động theo hệ thống' : 'System Default',
                subtitle: isVi
                    ? 'Tự động đổi theo chế độ sáng/tối của thiết bị'
                    : 'Follow device OS light/dark schedule',
                isSelected: currentMode == ThemeMode.system,
                onTap: () => Navigator.of(context).pop(ThemeMode.system),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null && selected != currentMode) {
      await ref.read(themeModeProvider.notifier).setThemeMode(selected);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Đã cập nhật giao diện ứng dụng'
                  : 'Appearance theme updated',
            ),
          ),
        );
      }
    }
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _appVersion = '${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // The installed version may be unavailable on some hosts.
    }
  }

  Future<void> _persistNotificationsEnabled(bool value) async {
    await _preferences.writeNotifications(value);
    if (!mounted) return;
    ref.invalidate(notificationsPreferenceProvider);
    ref.invalidate(notificationSettingsProvider);

    final lang = ref.read(appLanguageProvider);
    final workouts = ref.read(workoutListProvider).valueOrNull ?? [];
    final activeGoal = ref.read(userGoalProvider).valueOrNull;
    final streak = ref.read(streakProvider).currentStreak;
    final useMetric = _useMetricUnits;

    final settings = _preferences.notificationSettings(value);

    NotificationScheduler.refreshSchedules(
      notificationsEnabled: value,
      workoutRemindersEnabled: settings.workoutRemindersEnabled,
      morningReminderTime: settings.morningTime,
      goalProgressEnabled: settings.goalProgressEnabled,
      eveningCheckInEnabled: settings.eveningCheckInEnabled,
      eveningCheckInTime: settings.eveningTime,
      achievementEnabled: settings.achievementEnabled,
      streakRemindersEnabled: settings.streakRemindersEnabled,
      inactivityRemindersEnabled: settings.inactivityRemindersEnabled,
      quietHoursEnabled: settings.quietHoursEnabled,
      quietHoursStart: settings.quietHoursStart,
      quietHoursEnd: settings.quietHoursEnd,
      lang: lang,
      workouts: workouts,
      activeGoal: activeGoal,
      currentStreak: streak,
      useMetricUnits: useMetric,
    );
  }

  Future<void> _setUseMetricUnits(bool value) => _permissions.setMetricUnits(value);

  Future<void> _persistMetricUnits(bool value) async {
    await _preferences.writeMetricUnits(value);
    if (!mounted) return;
    ref.invalidate(metricUnitsPreferenceProvider);
  }

  Future<void> _refreshPermissions() => _permissions.refresh();

  bool get _isNotificationGranted =>
      _notificationStatus.isGranted || _notificationStatus.isLimited;

  bool get _isNotificationActive =>
      _notificationsEnabled && _isNotificationGranted;

  bool get _isCameraGranted =>
      _cameraStatus.isGranted || _cameraStatus.isLimited;

  bool get _isPhotosGranted =>
      _photosStatus.isAuth ||
      _photosStatus == PermissionState.authorized ||
      _photosStatus == PermissionState.limited;

  bool get _isLocationGranted =>
      _locationStatus.isGranted || _locationStatus.isLimited;

  Future<void> _toggleNotificationPermission(bool value, AppLanguage lang) => _permissions.toggleNotification(value);
  Future<void> _toggleCameraPermission(bool value, AppLanguage lang) => _permissions.toggleCamera(value);
  Future<void> _togglePhotoPermission(bool value, AppLanguage lang) => _permissions.togglePhotos(value);
  Future<void> _toggleLocationPermission(bool value, AppLanguage lang) => _permissions.toggleLocation(value);

  Future<void> _clearCache() async {
    if (_isClearingCache) return;
    setState(() => _isClearingCache = true);
    final lang = ref.read(appLanguageProvider);
    final isVi = lang == AppLanguage.vi;
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      if (!kIsWeb) {
        try {
          final tempDir = await getTemporaryDirectory();
          if (tempDir.existsSync()) {
            final entities = tempDir.listSync(followLinks: false);
            for (final entity in entities) {
              try {
                if (entity is File) {
                  await entity.delete();
                } else if (entity is Directory) {
                  await entity.delete(recursive: true);
                }
              } catch (_) {}
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã xóa bộ nhớ đệm thành công'
                : 'Cache cleared successfully',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Không thể xóa bộ nhớ đệm' : 'Could not clear cache',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isClearingCache = false);
      }
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AppLanguage lang,
  ) async {
    final colors = context.kinetic;
    final isVi = lang == AppLanguage.vi;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => KineticGlassDialog(
        borderColor: colors.error.withValues(alpha: 0.45),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.error.withValues(alpha: 0.15),
              ),
              child: Icon(
                Icons.warning_amber_rounded,
                color: colors.error,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isVi ? 'Xóa tài khoản vĩnh viễn' : 'Delete Account',
                style: KineticTypography.headlineSmall.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isVi
              ? 'Hành động này sẽ xóa vĩnh viễn toàn bộ lịch sử tập luyện, huy hiệu, mục tiêu và dữ liệu cá nhân của bạn. Dữ liệu không thể phục hồi sau khi xóa.'
              : 'This action will permanently delete all your workout history, badges, goals, and personal data. This cannot be undone.',
          style: KineticTypography.bodyMedium.copyWith(
            fontSize: 13,
            color: colors.textSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              isVi ? 'Hủy bỏ' : 'Cancel',
              style: KineticTypography.label.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              isVi ? 'Xác nhận xóa' : 'Confirm Delete',
              style: KineticTypography.label.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.error,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final user = _getSafeUser();
      if (user != null) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => PopScope(
            canPop: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: KineticCard(
                  useLiquidGlass: true,
                  borderRadius: 21,
                  borderColor: colors.error.withValues(alpha: 0.4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: colors.error),
                      const SizedBox(height: KineticTokens.spaceLG),
                      Text(
                        isVi ? 'Đang xóa tài khoản...' : 'Deleting account...',
                        style: KineticTypography.bodyLarge.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        try {
          ref.invalidate(workoutListProvider);
          ref.invalidate(userProfileProvider(user.id));
          ref.invalidate(currentAvatarDisplayProvider);
          ref.invalidate(userGoalProvider);

          await ref.read(userProfileRepositoryProvider).deleteAccount(user.id);

          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
            Navigator.of(context).pushNamedAndRemoveUntil<void>(AppRouteNames.auth, (_) => false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  isVi
                      ? 'Tài khoản và toàn bộ dữ liệu đã được xóa thành công.'
                      : 'Account and all data deleted successfully.',
                ),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: colors.error,
                content: Text(
                  isVi
                      ? 'Lỗi khi xóa tài khoản: $e'
                      : 'Error deleting account: $e',
                ),
              ),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final user = _getSafeUser();

    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 8),
              child: KineticSettingsTopBar(
                currentLang: currentLang,
                appVersion: _appVersion,
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                color: colors.primary,
                backgroundColor: colors.surface1,
                onRefresh: () async {
                  setState(() => _isRefreshing = true);
                  try {
                    await _refreshPermissions();
                  } finally {
                    if (mounted) setState(() => _isRefreshing = false);
                  }
                },
                child: _isRefreshing
                    ? const SettingsSkeletonView()
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          8,
                          hPad,
                          MediaQuery.viewPaddingOf(context).bottom + 24,
                        ),
                        children: [
                          // SECTION 0: PROFILE HERO CARD
                          _ProfileHeroCard(
                            displayName: _settingsDisplayName(user),
                            email: user?.email,
                            nameLabel: AppTranslations.get(
                              'display_name',
                              currentLang,
                            ),
                            editLabel: currentLang == AppLanguage.vi
                                ? 'Đổi tên'
                                : 'Edit',
                            onTap: () async {
                              final updated = await showEditDisplayNameSheet(
                                context,
                                currentName: _settingsDisplayName(user),
                              );
                              if (updated == true && mounted) {
                                setState(() {});
                              }
                            },
                          ),
                          const SizedBox(height: KineticTokens.spaceLG),

                          // SECTION 1: APP PREFERENCES
                          KineticSettingsSectionGroup(
                            title: AppTranslations.get(
                              'app_preferences',
                              currentLang,
                            ),
                            children: [
                              KineticSettingsTile(
                                icon: Icons.language_rounded,
                                bladeIcon: BladeIconName.globe,
                                title: AppTranslations.get(
                                  'app_language',
                                  currentLang,
                                ),
                                subtitle: currentLang == AppLanguage.vi
                                    ? '🇻🇳 Tiếng Việt'
                                    : '🇬🇧 English',
                                accentColor: colors.primary,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textSecondary,
                                ),
                                onTap: () => _showLanguageSelector(currentLang),
                              ),
                              KineticSettingsTile(
                                icon: Icons.straighten_rounded,
                                bladeIcon: BladeIconName.units,
                                title: AppTranslations.get(
                                  'units',
                                  currentLang,
                                ),
                                subtitle: _useMetricUnits
                                    ? (currentLang == AppLanguage.vi
                                          ? 'Hệ mét (km, m, km/h)'
                                          : 'Metric (km, m, km/h)')
                                    : (currentLang == AppLanguage.vi
                                          ? 'Hệ Anh (mi, ft, mph)'
                                          : 'Imperial (mi, ft, mph)'),
                                accentColor: colors.secondary,
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surface2,
                                    borderRadius: BorderRadius.circular(
                                      KineticTokens.radiusSM,
                                    ),
                                    border: Border.all(
                                      color: colors.borderSubtle,
                                    ),
                                  ),
                                  child: Text(
                                    _useMetricUnits ? 'KM / H' : 'MI / H',
                                    style: KineticTypography.unitLabel.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: colors.secondary,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                onTap: () => _showUnitSelector(currentLang),
                              ),
                              KineticSettingsTile(
                                icon: Icons.palette_outlined,
                                bladeIcon: BladeIconName.moon,
                                title: currentLang == AppLanguage.vi
                                    ? 'Giao diện'
                                    : 'Appearance',
                                subtitle: switch (ref.watch(
                                  themeModeProvider,
                                )) {
                                  ThemeMode.dark =>
                                    currentLang == AppLanguage.vi
                                        ? 'Tối (Nền tối)'
                                        : 'Dark',
                                  ThemeMode.light =>
                                    currentLang == AppLanguage.vi
                                        ? 'Sáng (Trắng xanh)'
                                        : 'Light',
                                  ThemeMode.system =>
                                    currentLang == AppLanguage.vi
                                        ? 'Theo hệ thống'
                                        : 'System default',
                                },
                                accentColor: colors.primary,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textSecondary,
                                ),
                                onTap: () => _showThemeSelector(currentLang),
                              ),
                              KineticSettingsTile(
                                icon: Icons.notifications_outlined,
                                bladeIcon: BladeIconName.bell,
                                title: currentLang == AppLanguage.vi
                                    ? 'Lịch nhắc tập luyện'
                                    : 'Workout Reminders',
                                subtitle: _isNotificationActive
                                    ? (currentLang == AppLanguage.vi
                                          ? 'Đang bật • Giờ nhắc & khung giờ yên tĩnh'
                                          : 'On • Daily schedule & quiet hours')
                                    : (currentLang == AppLanguage.vi
                                          ? 'Tùy chỉnh giờ nhắc & khung giờ yên tĩnh'
                                          : 'Configure schedule & quiet hours'),
                                accentColor: colors.secondary,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textSecondary,
                                ),
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const NotificationSettingsScreen(),
                                    ),
                                  );
                                  if (!mounted) return;
                                  await _loadPreferences();
                                  await _refreshPermissions();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: KineticTokens.spaceLG),

                          // SECTION 2: PRIVACY & PERMISSIONS ACCESS
                          KineticSettingsSectionGroup(
                            title: AppTranslations.get(
                              'privacy_access',
                              currentLang,
                            ),
                            children: [
                              KineticSettingsTile(
                                icon: Icons.notifications_active_rounded,
                                bladeIcon: BladeIconName.bell,
                                title: currentLang == AppLanguage.vi
                                    ? 'Thông báo'
                                    : 'Notifications',
                                subtitle: _loadingPermissions
                                    ? AppTranslations.get(
                                        'checking_access',
                                        currentLang,
                                      )
                                    : _isNotificationGranted
                                    ? (currentLang == AppLanguage.vi
                                          ? 'Đã cho phép • Chạm để mở cài đặt hệ thống'
                                          : 'Allowed • Tap to open system settings')
                                    : (currentLang == AppLanguage.vi
                                          ? 'Chưa cho phép • Bật trong cài đặt hệ thống'
                                          : 'Denied • Tap to allow in system settings'),
                                accentColor: colors.secondary,
                                trailing: CupertinoSwitch(
                                  value: _isNotificationGranted,
                                  onChanged: (val) =>
                                      _toggleNotificationPermission(
                                        val,
                                        currentLang,
                                      ),
                                  activeTrackColor: const Color(0xFF34C759),
                                  inactiveTrackColor: colors.surface3,
                                  thumbColor: Colors.white,
                                ),
                                onTap: () => _toggleNotificationPermission(
                                  !_isNotificationGranted,
                                  currentLang,
                                ),
                              ),
                              KineticSettingsTile(
                                icon: Icons.camera_alt_rounded,
                                bladeIcon: BladeIconName.cam,
                                title: AppTranslations.get(
                                  'camera_access',
                                  currentLang,
                                ),
                                subtitle: _loadingPermissions
                                    ? AppTranslations.get(
                                        'checking_access',
                                        currentLang,
                                      )
                                    : _permissionDescription(
                                        _cameraStatus,
                                        allowed: AppTranslations.get(
                                          'camera_ready',
                                          currentLang,
                                        ),
                                        denied: AppTranslations.get(
                                          'camera_denied',
                                          currentLang,
                                        ),
                                        lang: currentLang,
                                      ),
                                accentColor: colors.primary,
                                trailing: CupertinoSwitch(
                                  value: _isCameraGranted,
                                  onChanged: (val) =>
                                      _toggleCameraPermission(val, currentLang),
                                  activeTrackColor: const Color(0xFF34C759),
                                  inactiveTrackColor: colors.surface3,
                                  thumbColor: Colors.white,
                                ),
                                onTap: () => _toggleCameraPermission(
                                  !_isCameraGranted,
                                  currentLang,
                                ),
                              ),
                              KineticSettingsTile(
                                icon: Icons.photo_library_rounded,
                                title: AppTranslations.get(
                                  'photo_access',
                                  currentLang,
                                ),
                                subtitle: _loadingPermissions
                                    ? AppTranslations.get(
                                        'checking_access',
                                        currentLang,
                                      )
                                    : _photoPermissionDescription(
                                        _photosStatus,
                                        full: AppTranslations.get(
                                          'photos_ready',
                                          currentLang,
                                        ),
                                        denied: AppTranslations.get(
                                          'photos_denied',
                                          currentLang,
                                        ),
                                        limited: AppTranslations.get(
                                          'photos_limited',
                                          currentLang,
                                        ),
                                        lang: currentLang,
                                      ),
                                accentColor: colors.secondary,
                                trailing: CupertinoSwitch(
                                  value: _isPhotosGranted,
                                  onChanged: (val) =>
                                      _togglePhotoPermission(val, currentLang),
                                  activeTrackColor: const Color(0xFF34C759),
                                  inactiveTrackColor: colors.surface3,
                                  thumbColor: Colors.white,
                                ),
                                onTap: () => _togglePhotoPermission(
                                  !_isPhotosGranted,
                                  currentLang,
                                ),
                              ),
                              KineticSettingsTile(
                                icon: Icons.location_on_rounded,
                                bladeIcon: BladeIconName.gps,
                                title: AppTranslations.get(
                                  'location_access',
                                  currentLang,
                                ),
                                subtitle: _loadingPermissions
                                    ? AppTranslations.get(
                                        'checking_access',
                                        currentLang,
                                      )
                                    : _permissionDescription(
                                        _locationStatus,
                                        allowed: AppTranslations.get(
                                          'location_ready',
                                          currentLang,
                                        ),
                                        denied: AppTranslations.get(
                                          'location_denied',
                                          currentLang,
                                        ),
                                        lang: currentLang,
                                      ),
                                accentColor: colors.tertiary,
                                trailing: CupertinoSwitch(
                                  value: _isLocationGranted,
                                  onChanged: (val) => _toggleLocationPermission(
                                    val,
                                    currentLang,
                                  ),
                                  activeTrackColor: const Color(0xFF34C759),
                                  inactiveTrackColor: colors.surface3,
                                  thumbColor: Colors.white,
                                ),
                                onTap: () => _toggleLocationPermission(
                                  !_isLocationGranted,
                                  currentLang,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: KineticTokens.spaceLG),

                          // SECTION 3: DATA & STORAGE
                          KineticSettingsSectionGroup(
                            title: AppTranslations.get('data', currentLang),
                            children: [
                              KineticSettingsTile(
                                icon: Icons.delete_sweep_rounded,
                                bladeIcon: BladeIconName.trash,
                                title: AppTranslations.get(
                                  'clear_cache',
                                  currentLang,
                                ),
                                subtitle: _isClearingCache
                                    ? AppTranslations.get(
                                        'clearing_cache',
                                        currentLang,
                                      )
                                    : (currentLang == AppLanguage.vi
                                          ? 'Xóa tệp tạm và bộ nhớ đệm hình ảnh'
                                          : 'Clear temporary files and cached images'),
                                accentColor: colors.tertiary,
                                trailing: _isClearingCache
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.primary,
                                        ),
                                      )
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        color: colors.textSecondary,
                                      ),
                                onTap: _clearCache,
                              ),
                            ],
                          ),
                          const SizedBox(height: KineticTokens.spaceLG),

                          // SECTION 4: LEGAL & SUPPORT
                          KineticSettingsSectionGroup(
                            title: AppTranslations.get(
                              'legal_and_support',
                              currentLang,
                            ),
                            children: [
                              KineticSettingsTile(
                                icon: Icons.privacy_tip_outlined,
                                bladeIcon: BladeIconName.shield,
                                title: AppTranslations.get(
                                  'privacy_policy',
                                  currentLang,
                                ),
                                subtitle: AppTranslations.get(
                                  'privacy_sub',
                                  currentLang,
                                ),
                                accentColor: colors.primary,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textSecondary,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PrivacyPolicyScreen(),
                                    ),
                                  );
                                },
                              ),
                              KineticSettingsTile(
                                icon: Icons.description_outlined,
                                bladeIcon: BladeIconName.doc,
                                title: AppTranslations.get(
                                  'terms_of_service',
                                  currentLang,
                                ),
                                subtitle: AppTranslations.get(
                                  'terms_sub',
                                  currentLang,
                                ),
                                accentColor: colors.secondary,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textSecondary,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const TermsOfServiceScreen(),
                                    ),
                                  );
                                },
                              ),
                              KineticSettingsTile(
                                icon: Icons.info_outline_rounded,
                                bladeIcon: BladeIconName.info,
                                title: currentLang == AppLanguage.vi
                                    ? 'Phiên bản ứng dụng'
                                    : 'App Version',
                                subtitle: _appVersion ?? '—',
                                accentColor: colors.secondary,
                                onTap: () {},
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surface2,
                                    borderRadius: BorderRadius.circular(
                                      KineticTokens.radiusSM,
                                    ),
                                    border: Border.all(
                                      color: colors.borderSubtle,
                                    ),
                                  ),
                                  child: const AetronBrandLockup(
                                    key: ValueKey(
                                      'settings-version-brand-lockup',
                                    ),
                                    markSize: 16,
                                    wordmarkHeight: 11,
                                    spacing: 5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: KineticTokens.spaceLG),

                          // SECTION 5: ACCOUNT DELETION
                          KineticSettingsSectionGroup(
                            title: currentLang == AppLanguage.vi
                                ? 'Quản lý tài khoản'
                                : 'Account management',
                            children: [
                              KineticSettingsTile(
                                icon: Icons.person_remove_rounded,
                                bladeIcon: BladeIconName.trash,
                                title: currentLang == AppLanguage.vi
                                    ? 'Xóa tài khoản'
                                    : 'Delete Account',
                                subtitle: currentLang == AppLanguage.vi
                                    ? 'Xóa vĩnh viễn tài khoản và toàn bộ dữ liệu'
                                    : 'Permanently remove your account and all data',
                                accentColor: colors.error,
                                danger: true,
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.error,
                                ),
                                onTap: () =>
                                    _confirmDeleteAccount(context, currentLang),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _permissionDescription(
    PermissionStatus status, {
    required String allowed,
    required String denied,
    required AppLanguage lang,
  }) {
    if (status.isGranted) return allowed;
    if (status.isLimited) return AppTranslations.get('photos_limited', lang);
    if (status.isRestricted) {
      return AppTranslations.get('location_blocked', lang);
    }
    return denied;
  }

  String _photoPermissionDescription(
    PermissionState status, {
    required String full,
    required String denied,
    required String limited,
    required AppLanguage lang,
  }) {
    if (status == PermissionState.authorized) return full;
    if (status == PermissionState.limited) return limited;
    return denied;
  }
}

class _LanguageOptionTile extends StatelessWidget {
  final String flag;
  final String name;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageOptionTile({
    required this.flag,
    required this.name,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: name,
      child: KineticGlassOptionTile(
        leading: Text(flag, style: const TextStyle(fontSize: 22)),
        title: name,
        isSelected: isSelected,
        showChevron: false,
        onTap: onTap,
      ),
    );
  }
}

class _UnitOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _UnitOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title, $subtitle',
      child: KineticGlassOptionTile(
        icon: icon,
        title: title,
        subtitle: subtitle,
        isSelected: isSelected,
        showChevron: false,
        onTap: onTap,
      ),
    );
  }
}

/// Profile hero card (board v2/v3 composition): the identity block at the
/// top of Settings, rendered as a scene card — topographic backdrop,
/// strong 1.5px edge, initials avatar, name + email, and the same Edit
/// affordance the old identity tile carried.
class _ProfileHeroCard extends StatelessWidget {
  final String displayName;
  final String? email;
  final String nameLabel;
  final String editLabel;
  final VoidCallback onTap;

  const _ProfileHeroCard({
    required this.displayName,
    required this.email,
    required this.nameLabel,
    required this.editLabel,
    required this.onTap,
  });

  String get _initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hasEmail = email != null && email!.isNotEmpty;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final isDark = colors.isDark;

    return Semantics(
      button: true,
      label: hasEmail
          ? '$nameLabel, $displayName, $email'
          : '$nameLabel, $displayName',
      child: KineticCard(
        useLiquidGlass: true,
        borderRadius: 21,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(21),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(KineticTokens.spaceMD),
              child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.primary.withValues(alpha: isIOS ? 0.18 : 0.16),
                          border: Border.all(
                            color: colors.primary.withValues(alpha: isIOS ? 0.35 : 0.25),
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _initials,
                          style: KineticTypography.headlineMedium.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: KineticTokens.spaceSM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nameLabel,
                              style: KineticTypography.sectionEyebrow.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              displayName,
                              style: KineticTypography.headlineSmall.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (hasEmail) ...[
                              const SizedBox(height: 2),
                              Text(
                                email!,
                                style: KineticTypography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: KineticTokens.spaceSM),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: isDark
                              ? const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0x2ECAE9FF),
                                    Color(0x21314B6B),
                                  ],
                                )
                              : const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xCCFFFFFF),
                                    Color(0x404EABE7),
                                  ],
                                ),
                          borderRadius: BorderRadius.circular(
                            KineticTokens.radiusPill,
                          ),
                          border: Border.all(
                            color: isDark
                                ? const Color(0x4DB6DCFF)
                                : Colors.white.withValues(alpha: .90),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isDark
                                  ? Colors.black.withValues(alpha: 0.20)
                                  : const Color(0xFF1F406E).withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              editLabel,
                              style: KineticTypography.label.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            BladeIcon(
                              BladeIconName.edit,
                              size: 13,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
  }
}

String _settingsDisplayName(User? user) {
  final meta = user?.userMetadata;
  final displayName =
      (meta?['display_name'] ?? meta?['full_name'] ?? meta?['name']) as String?;
  if (displayName != null && displayName.trim().isNotEmpty) {
    return displayName.trim();
  }
  final email = user?.email;
  if (email != null && email.contains('@')) {
    return email.split('@').first;
  }
  return 'Athlete';
}
