import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_permission_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_preference_store.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_actions_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_cache_action.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_dispatch.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_screen_body.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_selector_sheets.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  late final SettingsScrollEdgePair _scrollEdge;
  final SettingsPreferences _preferences = SharedSettingsPreferences();
  late final SettingsPermissionController _controller =
      SettingsPermissionController(
        platform: const NativeSettingsPermissionPlatform(),
        isMounted: () => mounted,
        publish: setState,
        readNotifications: _preferences.readNotifications,
        writeNotifications: _persistNotificationsEnabled,
        writeMetricUnits: _persistMetricUnits,
      );
  bool get _useMetricUnits => _controller.useMetricUnits;
  SettingsPermissionSnapshot get _permissions => SettingsPermissionSnapshot(
    notificationStatus: _controller.notification,
    cameraStatus: _controller.camera,
    locationStatus: _controller.location,
    photosStatus: _controller.photos,
    notificationsEnabled: _controller.notificationsEnabled,
    loading: _controller.loading,
  );
  String? _appVersion;
  String? _cacheSizeLabel;
  bool _isClearCacheBusy = false;
  bool _isClearingCache = false;
  bool _isPermissionBusy = false;
  bool _isAccountBusy = false;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollEdge = SettingsScrollEdgePair(
      isMounted: () => mounted,
      onChanged: (next) => setState(() => _scrolled = next),
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshAll());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollEdge.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _refreshAll() async {
    try {
      await _loadPreferences();
    } catch (_) {
      // Permission refresh still clears loading if preference loading fails.
    }
    if (!mounted) return;
    await _refreshPermissions();
    if (!mounted) return;
    final version = await loadInstalledSettingsVersion();
    if (mounted && version != null) {
      setState(() => _appVersion = version);
    }
    await _loadCacheSize();
  }

  Future<void> _loadPreferences() async {
    await _preferences.load();
    if (!mounted) return;
    setState(() {
      final prefs = _preferences.readBoth();
      _controller.notificationsEnabled =
          prefs.notifications ?? _controller.notificationsEnabled;
      _controller.useMetricUnits = prefs.metric ?? _controller.useMetricUnits;
    });
  }

  Future<void> _persistNotificationsEnabled(bool value) async {
    await _preferences.writeNotifications(value);
    if (!mounted) return;
    ref.invalidate(notificationsPreferenceProvider);
    ref.invalidate(notificationSettingsProvider);

    final lang = ref.read(appLanguageProvider);
    final workoutState = ref.read(workoutListProvider);
    final workouts = workoutState.valueOrNull ?? const [];
    final activeGoal = ref.read(userGoalProvider).valueOrNull;
    final streak = ref.read(streakProvider).currentStreak;
    final useMetric = _useMetricUnits;

    final settings = _preferences.notificationSettings(value);
    String? userId;
    var isAuthenticated = false;
    try {
      userId = ref.read(currentUserIdProvider);
      isAuthenticated = userId != null && userId.isNotEmpty;
    } catch (_) {
      userId = null;
    }

    NotificationScheduler.refreshSchedules(
      userId: userId,
      isAuthenticated: isAuthenticated,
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
      hasLoadedWorkouts:
          !workoutState.isLoading &&
          !workoutState.hasError &&
          workoutState.hasValue,
      activeGoal: activeGoal,
      currentStreak: streak,
      useMetricUnits: useMetric,
    );
  }

  Future<void> _persistMetricUnits(bool value) async {
    await _preferences.writeMetricUnits(value);
    if (mounted) ref.invalidate(metricUnitsPreferenceProvider);
  }

  Future<void> _loadCacheSize() async {
    final formatted = await estimateSettingsCacheSize();
    if (mounted && formatted != _cacheSizeLabel) {
      setState(() => _cacheSizeLabel = formatted);
    }
  }

  Future<void> _refreshPermissions() => _controller.refresh();

  Future<void> _runBusy(
    bool Function() read,
    ValueChanged<bool> write,
    Future<void> Function() task,
  ) async {
    if (read()) {
      return;
    }
    setState(() => write(true));
    try {
      await task();
    } finally {
      if (mounted) {
        setState(() => write(false));
      }
    }
  }

  Future<void> _handleEditName(User? user, AppLanguage lang) async {
    final ok = await editSettingsDisplayName(
      context: context,
      user: user,
      lang: lang,
    );
    if (ok && mounted) {
      setState(() {});
    }
  }

  Future<void> _handleUnits(AppLanguage lang) async {
    final next = await showSettingsUnitSheet(
      context,
      currentLang: lang,
      useMetricUnits: _useMetricUnits,
    );
    if (next != null && next != _useMetricUnits && mounted) {
      await _controller.setMetricUnits(next);
    }
  }

  Future<void> _openNotifications() async {
    await pushSettingsScreen<void>(context, const NotificationSettingsScreen());
    if (mounted) {
      await _loadPreferences();
      await _refreshPermissions();
    }
  }

  void _tapPermission(Future<void> Function() task) => unawaited(
    _runBusy(() => _isPermissionBusy, (v) => _isPermissionBusy = v, task),
  );

  void _tapHardware(SettingsHardwarePermission kind) => _tapPermission(
    () => switch (kind) {
      SettingsHardwarePermission.camera => _controller.toggleCamera(
        !_permissions.isCameraGranted,
      ),
      SettingsHardwarePermission.photos => _controller.togglePhotos(
        !_permissions.isPhotosGranted,
      ),
      SettingsHardwarePermission.location => _controller.toggleLocation(
        !_permissions.isLocationGranted,
      ),
    },
  );

  void _handleNotificationPermissionTap() => _tapPermission(
    () => _controller.toggleNotification(!_permissions.isNotificationGranted),
  );

  Future<void> _handleClearCache(AppLanguage lang) async {
    if (_isClearCacheBusy) {
      return;
    }
    _isClearCacheBusy = true;
    try {
      await confirmAndClearSettingsCache(
        context: context,
        lang: lang,
        onStart: () {
          if (mounted) {
            setState(() => _isClearingCache = true);
          }
        },
        onFinish: (remainingSize) {
          if (mounted) {
            setState(() {
              _isClearingCache = false;
              _cacheSizeLabel = remainingSize;
            });
          }
        },
      );
    } finally {
      _isClearCacheBusy = false;
    }
  }

  Future<void> _runAccount(Future<void> Function() task) =>
      _runBusy(() => _isAccountBusy, (v) => _isAccountBusy = v, task);

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLanguageProvider);
    final mode = ref.watch(themeModeProvider);
    final user = getSafeSettingsUser();
    Future<void> deleteTask() =>
        runSettingsDeleteAccount(context: context, ref: ref, lang: lang);
    return SettingsScreenBody(
      lang: lang,
      themeMode: mode,
      displayName: resolveSettingsDisplayName(user),
      email: user?.email,
      hasAuthenticatedUser: user != null,
      useMetricUnits: _useMetricUnits,
      permissions: _permissions,
      appVersion: _appVersion,
      cacheSizeLabel: _cacheSizeLabel,
      isClearingCache: _isClearingCache,
      isPermissionBusy: _isPermissionBusy,
      isAccountBusy: _isAccountBusy,
      scrolled: _scrolled,
      primaryController: _scrollEdge.primary,
      secondaryController: _scrollEdge.secondary,
      onRefresh: () async {
        await _refreshPermissions();
        await _loadCacheSize();
      },
      onEditName: () => unawaited(_handleEditName(user, lang)),
      onLanguageTap: () =>
          unawaited(pickAndSaveSettingsLanguage(context, ref, lang)),
      onUnitsTap: () => unawaited(_handleUnits(lang)),
      onThemeTap: () => unawaited(
        pickAndSaveSettingsTheme(
          context,
          ref,
          currentLang: lang,
          currentMode: mode,
        ),
      ),
      onRemindersTap: () => unawaited(_openNotifications()),
      onNotificationPermissionTap: _handleNotificationPermissionTap,
      onCameraPermissionTap: () =>
          _tapHardware(SettingsHardwarePermission.camera),
      onPhotosPermissionTap: () =>
          _tapHardware(SettingsHardwarePermission.photos),
      onLocationPermissionTap: () =>
          _tapHardware(SettingsHardwarePermission.location),
      onClearCacheTap: () => unawaited(_handleClearCache(lang)),
      onPrivacyTap: () => unawaited(
        pushSettingsScreen<void>(context, const PrivacyPolicyScreen()),
      ),
      onTermsTap: () => unawaited(
        pushSettingsScreen<void>(context, const TermsOfServiceScreen()),
      ),
      onSecurityTap: () => unawaited(
        openSettingsSecuritySheet(
          context: context,
          user: user,
          lang: lang,
          onDeleteAccount: () => _runAccount(deleteTask),
        ),
      ),
      onSignOutTap: () => unawaited(
        _runAccount(() => runSettingsSignOut(context: context, lang: lang)),
      ),
      onDeleteAccountTap: () => unawaited(_runAccount(deleteTask)),
    );
  }
}
