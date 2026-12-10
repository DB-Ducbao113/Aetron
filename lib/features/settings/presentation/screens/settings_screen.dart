import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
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
  SettingsPermissionSnapshot _permissions = const SettingsPermissionSnapshot();
  bool _useMetricUnits = true;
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
    unawaited(_refreshPermissions());
    unawaited(_loadPreferences());
    final version = await loadInstalledSettingsVersion();
    if (mounted && version != null) {
      setState(() => _appVersion = version);
    }
    await _loadCacheSize();
  }

  Future<void> _loadPreferences() async {
    final result = await readSettingsLocalPrefs(
      fallbackNotifications: _permissions.notificationsEnabled,
      fallbackMetric: _useMetricUnits,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _permissions = _permissions.copyWith(
        notificationsEnabled: result.notificationsEnabled,
      );
      _useMetricUnits = result.useMetricUnits;
    });
  }

  Future<void> _loadCacheSize() async {
    final formatted = await estimateSettingsCacheSize();
    if (mounted && formatted != _cacheSizeLabel) {
      setState(() => _cacheSizeLabel = formatted);
    }
  }

  Future<SettingsPermissionSnapshot?> _refreshPermissions() async {
    final next = await fetchSettingsPermissionsSafe();
    if (!mounted) {
      return null;
    }
    setState(
      () => _permissions = next ?? _permissions.copyWith(loading: false),
    );
    return next;
  }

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
    final next = await pickAndSaveSettingsUnits(
      context,
      currentLang: lang,
      useMetricUnits: _useMetricUnits,
    );
    if (next != null && mounted) {
      setState(() => _useMetricUnits = next);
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
    () => dispatchHardwarePermission(
      kind: kind,
      snapshot: _permissions,
      refresh: _refreshPermissions,
      isMounted: () => mounted,
    ),
  );

  void _handleNotificationPermissionTap() => _tapPermission(
    () => dispatchNotificationPermission(
      context: context,
      snapshot: _permissions,
      useMetricUnits: _useMetricUnits,
      refresh: _refreshPermissions,
      isMounted: () => mounted,
      onLocalToggle: (enabled) {
        if (mounted) {
          setState(
            () => _permissions = _permissions.copyWith(
              notificationsEnabled: enabled,
            ),
          );
        }
      },
    ),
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
