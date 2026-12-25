import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/helpers/account_deletion_flow.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/edit_display_name_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_top_bar.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_skeleton.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  PermissionStatus _notificationStatus = PermissionStatus.denied;
  PermissionStatus _cameraStatus = PermissionStatus.denied;
  PermissionStatus _locationStatus = PermissionStatus.denied;
  PermissionState _photosStatus = PermissionState.notDetermined;
  bool _loadingPermissions = true;
  bool _notificationsEnabled = true;
  bool _useMetricUnits = true;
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
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled =
          prefs.getBool(kNotificationsPrefKey) ?? _notificationsEnabled;
      _useMetricUnits = prefs.getBool(kMetricUnitsPrefKey) ?? _useMetricUnits;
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
              _SettingsSelection<AppLanguage>(
                current: currentLang,
                choices: [
                  (
                    id: AppLanguage.vi,
                    label: 'Tiếng Việt',
                    builder: (selected) => _LanguageOptionTile(
                      flag: '🇻🇳',
                      name: 'Tiếng Việt',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                  (
                    id: AppLanguage.en,
                    label: 'English',
                    builder: (selected) => _LanguageOptionTile(
                      flag: '🇬🇧',
                      name: 'English',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                ],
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
                isVi ? 'Chọn hệ đơn vị đo lường' : 'Select Measurement Unit',
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _SettingsSelection<bool>(
                current: _useMetricUnits,
                choices: [
                  (
                    id: true,
                    label: isVi ? 'Hệ mét (Metric), Kilômét (km), Mét (m), Vận tốc (km/h), Nhịp độ (phút/km)' : 'Metric System, Kilometers (km), Meters (m), Speed (km/h), Pace (min/km)',
                    builder: (selected) => _UnitOptionTile(
                      icon: Icons.straighten_rounded,
                      title: isVi ? 'Hệ mét (Metric)' : 'Metric System',
                      subtitle: isVi
                          ? 'Kilômét (km), Mét (m), Vận tốc (km/h), Nhịp độ (phút/km)'
                          : 'Kilometers (km), Meters (m), Speed (km/h), Pace (min/km)',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                  (
                    id: false,
                    label: isVi ? 'Hệ Anh (Imperial), Dặm (mi), Feet (ft), Vận tốc (mph), Nhịp độ (phút/mi)' : 'Imperial System, Miles (mi), Feet (ft), Speed (mph), Pace (min/mi)',
                    builder: (selected) => _UnitOptionTile(
                      icon: Icons.speed_rounded,
                      title: isVi ? 'Hệ Anh (Imperial)' : 'Imperial System',
                      subtitle: isVi
                          ? 'Dặm (mi), Feet (ft), Vận tốc (mph), Nhịp độ (phút/mi)'
                          : 'Miles (mi), Feet (ft), Speed (mph), Pace (min/mi)',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                ],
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
                isVi ? 'Chọn giao diện hiển thị' : 'Select Appearance Theme',
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _SettingsSelection<ThemeMode>(
                current: currentMode,
                choices: [
                  (
                    id: ThemeMode.dark,
                    label: isVi ? 'Tối (Nền tối), Nền tối sẫm, độ tương phản cao, dịu mắt ban đêm' : 'Dark Mode, Deep obsidian canvas with azure accents',
                    builder: (selected) => _UnitOptionTile(
                      icon: Icons.dark_mode_rounded,
                      title: isVi ? 'Tối (Nền tối)' : 'Dark Mode',
                      subtitle: isVi
                          ? 'Nền tối sẫm, độ tương phản cao, dịu mắt ban đêm'
                          : 'Deep obsidian canvas with azure accents',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                  (
                    id: ThemeMode.light,
                    label: isVi ? 'Sáng (Trắng xanh), Nền sáng trắng xanh rõ nét ngoài trời' : 'Light Mode, Crisp white & athletic blue daylight interface',
                    builder: (selected) => _UnitOptionTile(
                      icon: Icons.light_mode_rounded,
                      title: isVi ? 'Sáng (Trắng xanh)' : 'Light Mode',
                      subtitle: isVi
                          ? 'Nền sáng trắng xanh rõ nét ngoài trời'
                          : 'Crisp white & athletic blue daylight interface',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                  (
                    id: ThemeMode.system,
                    label: isVi ? 'Tự động theo hệ thống, Tự động đổi theo chế độ sáng/tối của thiết bị' : 'System Default, Follow device OS light/dark schedule',
                    builder: (selected) => _UnitOptionTile(
                      icon: Icons.brightness_auto_rounded,
                      title: isVi ? 'Tự động theo hệ thống' : 'System Default',
                      subtitle: isVi
                          ? 'Tự động đổi theo chế độ sáng/tối của thiết bị'
                          : 'Follow device OS light/dark schedule',
                      isSelected: selected,
                      onTap: () {},
                    ),
                  ),
                ],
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

  Future<void> _setNotificationsEnabled(bool value) async {
    setState(() => _notificationsEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kNotificationsPrefKey, value);
    ref.invalidate(notificationsPreferenceProvider);
    ref.invalidate(notificationSettingsProvider);

    final lang = ref.read(appLanguageProvider);
    final workouts = ref.read(workoutListProvider).valueOrNull ?? [];
    final activeGoal = ref.read(userGoalProvider).valueOrNull;
    final streak = ref.read(streakProvider).currentStreak;
    final useMetric = _useMetricUnits;

    final workoutReminders = prefs.getBool(kWorkoutRemindersPrefKey) ?? true;
    final morningTime = prefs.getString(kMorningTimePrefKey) ?? '08:00';
    final goalProgress = prefs.getBool(kGoalProgressPrefKey) ?? true;
    final eveningCheckIn = prefs.getBool(kEveningCheckInPrefKey) ?? true;
    final eveningTime = prefs.getString(kEveningTimePrefKey) ?? '20:00';
    final achievement = prefs.getBool(kAchievementPrefKey) ?? true;
    final streakReminders = prefs.getBool(kStreakRemindersPrefKey) ?? true;
    final inactivityReminders =
        prefs.getBool(kInactivityRemindersPrefKey) ?? true;
    final quietHours = prefs.getBool(kQuietHoursPrefKey) ?? true;
    final quietStart = prefs.getString(kQuietHoursStartPrefKey) ?? '22:00';
    final quietEnd = prefs.getString(kQuietHoursEndPrefKey) ?? '07:00';

    NotificationScheduler.refreshSchedules(
      notificationsEnabled: value,
      workoutRemindersEnabled: workoutReminders,
      morningReminderTime: morningTime,
      goalProgressEnabled: goalProgress,
      eveningCheckInEnabled: eveningCheckIn,
      eveningCheckInTime: eveningTime,
      achievementEnabled: achievement,
      streakRemindersEnabled: streakReminders,
      inactivityRemindersEnabled: inactivityReminders,
      quietHoursEnabled: quietHours,
      quietHoursStart: quietStart,
      quietHoursEnd: quietEnd,
      lang: lang,
      workouts: workouts,
      activeGoal: activeGoal,
      currentStreak: streak,
      useMetricUnits: useMetric,
    );
  }

  Future<void> _setUseMetricUnits(bool value) async {
    setState(() => _useMetricUnits = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kMetricUnitsPrefKey, value);
    ref.invalidate(metricUnitsPreferenceProvider);
  }

  Future<void> _refreshPermissions() async {
    if (NotificationService.instance.shouldBypassOsBridgeInTest) {
      if (!mounted) return;
      setState(() {
        _loadingPermissions = false;
        _notificationStatus = PermissionStatus.denied;
        _cameraStatus = PermissionStatus.denied;
        _locationStatus = PermissionStatus.denied;
        _photosStatus = PermissionState.notDetermined;
        _notificationsEnabled = false;
      });
      return;
    }

    try {
      // 1. Notification Permission Check
      PermissionStatus notifStatus = PermissionStatus.denied;
      try {
        final osNotifState = await NotificationService.instance
            .getOsPermissionState();
        notifStatus = switch (osNotifState) {
          NotificationOsPermissionState.granted => PermissionStatus.granted,
          NotificationOsPermissionState.denied =>
            PermissionStatus.permanentlyDenied,
          NotificationOsPermissionState.notDetermined => PermissionStatus.denied,
        };
      } catch (_) {
        notifStatus = PermissionStatus.denied;
      }

      final skipOtherHardwareInTest =
          Platform.environment.containsKey('FLUTTER_TEST');

      // 2. Camera Permission Check
      PermissionStatus camStatus = PermissionStatus.denied;
      if (!skipOtherHardwareInTest) {
        try {
          camStatus = await Permission.camera.status;
        } catch (_) {
          camStatus = PermissionStatus.denied;
        }
      }

      // 3. Location (GPS) Permission Check - Query Geolocator first across all platforms
      PermissionStatus locStatus = PermissionStatus.denied;
      if (!skipOtherHardwareInTest) {
        try {
          final geoPerm = await Geolocator.checkPermission();
          if (geoPerm == LocationPermission.always ||
              geoPerm == LocationPermission.whileInUse) {
            locStatus = PermissionStatus.granted;
          } else if (geoPerm == LocationPermission.deniedForever) {
            locStatus = PermissionStatus.permanentlyDenied;
          } else {
            locStatus = PermissionStatus.denied;
          }
        } catch (_) {
          try {
            final s = await Permission.locationWhenInUse.status;
            locStatus = s;
          } catch (_) {
            locStatus = PermissionStatus.denied;
          }
        }
      }

      // 4. Photos Permission Check
      PermissionState photoState = PermissionState.notDetermined;
      if (!skipOtherHardwareInTest) {
        try {
          photoState = await PhotoManager.getPermissionState(
            requestOption: const PermissionRequestOption(
              iosAccessLevel: IosAccessLevel.readWrite,
            ),
          );
        } catch (_) {
          try {
            final p = await Permission.photos.status;
            photoState = (p.isGranted || p.isLimited)
                ? PermissionState.authorized
                : PermissionState.denied;
          } catch (_) {
            photoState = PermissionState.denied;
          }
        }
      }

      if (!mounted) return;
      final notifGranted = notifStatus.isGranted || notifStatus.isLimited;
      final prefs = await SharedPreferences.getInstance();
      final userPref = prefs.getBool(kNotificationsPrefKey) ?? true;
      setState(() {
        _notificationStatus = notifStatus;
        _cameraStatus = camStatus;
        _locationStatus = locStatus;
        _photosStatus = photoState;
        _notificationsEnabled = notifGranted && userPref;
        _loadingPermissions = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingPermissions = false;
      });
    }
  }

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

  Future<void> _toggleNotificationPermission(
    bool value,
    AppLanguage lang,
  ) async {
    final isTestBlocked =
        NotificationService.instance.shouldBypassOsBridgeInTest;
    if (value) {
      if (isTestBlocked) {
        await _setNotificationsEnabled(false);
        return;
      }
      final osBefore = await NotificationService.instance
          .getOsPermissionState();
      if (osBefore == NotificationOsPermissionState.denied) {
        await NotificationService.instance.openNotificationSettings();
        await _refreshPermissions();
        return;
      }
      final allowed = await NotificationService.instance.requestPermissions();
      await _refreshPermissions();
      if (allowed || _isNotificationGranted) {
        await _setNotificationsEnabled(true);
      } else {
        await _setNotificationsEnabled(false);
        await NotificationService.instance.openNotificationSettings();
      }
    } else {
      if (!isTestBlocked) {
        await NotificationService.instance.openNotificationSettings();
      }
    }
  }

  Future<void> _toggleCameraPermission(bool value, AppLanguage lang) async {
    if (value) {
      PermissionStatus status;
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        status = PermissionStatus.denied;
      } else {
        try {
          status = await Permission.camera.request();
        } catch (_) {
          status = PermissionStatus.denied;
        }
      }
      await _refreshPermissions();
      if (!status.isGranted && !status.isLimited && mounted) {
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          await openAppSettings();
        }
      }
    } else {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        await openAppSettings();
      }
    }
  }

  Future<void> _togglePhotoPermission(bool value, AppLanguage lang) async {
    if (value) {
      PermissionState status;
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        status = PermissionState.denied;
      } else {
        try {
          status = await PhotoManager.requestPermissionExtend(
            requestOption: const PermissionRequestOption(
              iosAccessLevel: IosAccessLevel.readWrite,
            ),
          );
        } catch (_) {
          status = PermissionState.denied;
        }
      }
      await _refreshPermissions();
      if (!status.isAuth && mounted) {
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          await openAppSettings();
        }
      }
    } else {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        await openAppSettings();
      }
    }
  }

  Future<void> _toggleLocationPermission(bool value, AppLanguage lang) async {
    if (value) {
      LocationPermission geoPerm;
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        geoPerm = LocationPermission.denied;
      } else {
        try {
          geoPerm = await Geolocator.requestPermission();
        } catch (_) {
          try {
            final status = await Permission.locationWhenInUse.request();
            geoPerm = (status.isGranted || status.isLimited)
                ? LocationPermission.whileInUse
                : LocationPermission.denied;
          } catch (_) {
            geoPerm = LocationPermission.denied;
          }
        }
      }
      await _refreshPermissions();
      if (geoPerm != LocationPermission.always &&
          geoPerm != LocationPermission.whileInUse &&
          mounted) {
        if (!Platform.environment.containsKey('FLUTTER_TEST')) {
          await openAppSettings();
        }
      }
    } else {
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        await openAppSettings();
      }
    }
  }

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
        await executeAccountDeletionWithDialog(
          context: context,
          lang: lang,
          onDelete: () async {
            ref.invalidate(workoutListProvider);
            ref.invalidate(userProfileProvider(user.id));
            ref.invalidate(currentAvatarDisplayProvider);
            ref.invalidate(userGoalProvider);

            await ref
                .read(userProfileRepositoryProvider)
                .deleteAccount(user.id);
          },
        );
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
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: MediaQuery.textScalerOf(context).scale(14) >= 21
                      ? const TextScaler.linear(1.5)
                      : MediaQuery.textScalerOf(context),
                ),
                child: KineticSettingsTopBar(
                  currentLang: currentLang,
                  appVersion: _appVersion,
                  showVersionPill: MediaQuery.textScalerOf(context).scale(14) < 21,
                ),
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

class _SettingsSelection<T> extends StatelessWidget {
  const _SettingsSelection({required this.current, required this.choices});
  final T current;
  final List<({T id, String label, Widget Function(bool) builder})> choices;

  @override
  Widget build(BuildContext context) {
    final height = math.min(
      MediaQuery.sizeOf(context).height * .5,
      choices.length * (72 + MediaQuery.textScalerOf(context).scale(30)),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: KineticDragSelection<T>(
        axis: Axis.vertical,
        scrollable: true,
        snapshot: SelectionSnapshot(
          items: [
            for (final choice in choices)
              SelectionItem(id: choice.id, label: choice.label),
          ],
          visualMatchIds: {current},
          lensAnchorId: current,
        ),
        notifySameValue: true,
        feedback: HapticFeedback.selectionClick,
        onCommit: (id) {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop(id);
        },
        itemBuilder: (context, view) => Container(
          key: view.layoutKey,
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          padding: const EdgeInsets.only(bottom: 10),
          child: choices
              .firstWhere((choice) => choice.id == view.id)
              .builder(view.isCommittedMatch),
        ),
      ),
    );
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
