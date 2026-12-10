import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_top_bar.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_time_input_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_prefs_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_settings_body.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({
    super.key,
    this.osPermissionOverride,
    this.embeddedInSplitView = false,
  });

  @visibleForTesting
  final bool? osPermissionOverride;
  final bool embeddedInSplitView;

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  late final SettingsScrollEdgePair _scrollEdge;
  NotificationPrefsSnapshot _prefs = const NotificationPrefsSnapshot();
  bool _updatingMaster = false;
  bool _isPickingTime = false;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollEdge = SettingsScrollEdgePair(
      isMounted: () => mounted,
      onChanged: (next) => setState(() => _scrolled = next),
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadSettings());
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
      unawaited(_loadSettings());
    }
  }

  Future<void> _loadSettings() async {
    final loaded = await loadNotificationPrefs(
      osPermissionOverride: widget.osPermissionOverride,
    );
    if (mounted) {
      setState(() => _prefs = loaded);
    }
  }

  Future<void> _applyPref(
    NotificationPrefsSnapshot next,
    Future<void> Function() persist,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _prefs = next);
    await persist();
    if (mounted) {
      triggerNotificationScheduler(container: container, state: _prefs);
    }
  }

  Future<void> _updateMaster(bool value) async {
    if (_updatingMaster) {
      return;
    }
    _updatingMaster = true;
    try {
      if (!value) {
        await _applyPref(
          _prefs.copyWith(masterEnabled: false),
          () => saveMasterNotificationPref(false),
        );
        return;
      }
      final allowed = await ensureOsNotificationPermission(
        current: _prefs,
        osPermissionOverride: widget.osPermissionOverride,
      );
      if (!allowed || !mounted) {
        return;
      }
      await _applyPref(
        _prefs.copyWith(
          osPermissionState: NotificationOsPermissionState.granted,
          isOsAllowed: true,
          masterEnabled: true,
        ),
        () => saveMasterNotificationPref(true),
      );
    } finally {
      _updatingMaster = false;
    }
  }

  Future<void> _pickTime(
    String current,
    Future<void> Function(String) onPicked,
  ) async {
    if (_isPickingTime) {
      return;
    }
    _isPickingTime = true;
    try {
      final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
      final picked = await showKineticTimeInputSheet(
        context,
        initialTime: current,
        isVi: isVi,
      );
      if (picked != null && mounted) {
        await onPicked(picked);
      }
    } finally {
      _isPickingTime = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerInset = widget.embeddedInSplitView
        ? 0.0
        : estimateSettingsHeaderInset(context, hasEyebrow: true);
    final bottomPad =
        MediaQuery.viewPaddingOf(context).bottom + KineticTokens.spaceXL;
    final body = NotificationSettingsBody(
      isVi: isVi,
      embeddedInSplitView: widget.embeddedInSplitView,
      horizontalPadding: hPad,
      topPadding: headerInset + 8.0,
      bottomPadding: bottomPad,
      prefs: _prefs,
      primaryController: _scrollEdge.primary,
      secondaryController: _scrollEdge.secondary,
      onOpenSystemSettings: () =>
          unawaited(NotificationService.instance.openNotificationSettings()),
      onUpdateMaster: (v) => unawaited(_updateMaster(v)),
      onToggleWorkoutAndStreak: (v) => unawaited(
        _applyPref(
          _prefs.copyWith(workoutAndStreakEnabled: v),
          () => saveWorkoutAndStreakPref(v),
        ),
      ),
      onToggleGoalsAndMilestones: (v) => unawaited(
        _applyPref(
          _prefs.copyWith(goalsAndMilestonesEnabled: v),
          () => saveGoalsAndMilestonesPref(v),
        ),
      ),
      onToggleQuietHours: (v) => unawaited(
        _applyPref(_prefs.copyWith(quietHours: v), () => saveQuietHoursPref(v)),
      ),
      onPickMorningTime: () => unawaited(
        _pickTime(
          _prefs.morningTime,
          (v) => _applyPref(
            _prefs.copyWith(morningTime: v),
            () => saveMorningTimePref(v),
          ),
        ),
      ),
      onPickQuietStart: () => unawaited(
        _pickTime(
          _prefs.quietStart,
          (v) => _applyPref(
            _prefs.copyWith(quietStart: v),
            () => saveQuietWindowPrefs(start: v),
          ),
        ),
      ),
      onPickQuietEnd: () => unawaited(
        _pickTime(
          _prefs.quietEnd,
          (v) => _applyPref(
            _prefs.copyWith(quietEnd: v),
            () => saveQuietWindowPrefs(end: v),
          ),
        ),
      ),
    );
    if (widget.embeddedInSplitView) {
      return SafeArea(top: false, bottom: false, child: body);
    }
    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        showBottomScrim: false,
        child: Stack(
          children: [
            body,
            Positioned(
              top: 0.0,
              left: 0.0,
              right: 0.0,
              child: KineticSettingsTopBar(
                currentLang: currentLang,
                title: isVi ? 'Thông báo' : 'Notifications',
                subtitle: isVi ? 'Nhắc nhở luyện tập' : 'Smart Reminders',
                showVersionPill: false,
                scrolled: _scrolled,
                padding: EdgeInsets.fromLTRB(hPad, 8.0, hPad, 8.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
