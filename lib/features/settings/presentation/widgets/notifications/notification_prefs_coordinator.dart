import 'dart:async' show unawaited;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:flutter/foundation.dart' show immutable, kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class NotificationPrefsSnapshot {
  const NotificationPrefsSnapshot({
    this.masterEnabled = true,
    this.workoutAndStreakEnabled = true,
    this.morningTime = '08:00',
    this.goalsAndMilestonesEnabled = true,
    this.quietHours = true,
    this.quietStart = '22:00',
    this.quietEnd = '07:00',
    this.isOsAllowed = true,
    this.osPermissionState = NotificationOsPermissionState.granted,
  });

  final bool masterEnabled;
  final bool workoutAndStreakEnabled;
  final String morningTime;
  final bool goalsAndMilestonesEnabled;
  final bool quietHours;
  final String quietStart;
  final String quietEnd;
  final bool isOsAllowed;
  final NotificationOsPermissionState osPermissionState;

  NotificationPrefsSnapshot copyWith({
    bool? masterEnabled,
    bool? workoutAndStreakEnabled,
    String? morningTime,
    bool? goalsAndMilestonesEnabled,
    bool? quietHours,
    String? quietStart,
    String? quietEnd,
    bool? isOsAllowed,
    NotificationOsPermissionState? osPermissionState,
  }) => NotificationPrefsSnapshot(
    masterEnabled: masterEnabled ?? this.masterEnabled,
    workoutAndStreakEnabled:
        workoutAndStreakEnabled ?? this.workoutAndStreakEnabled,
    morningTime: morningTime ?? this.morningTime,
    goalsAndMilestonesEnabled:
        goalsAndMilestonesEnabled ?? this.goalsAndMilestonesEnabled,
    quietHours: quietHours ?? this.quietHours,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    isOsAllowed: isOsAllowed ?? this.isOsAllowed,
    osPermissionState: osPermissionState ?? this.osPermissionState,
  );
}

Future<NotificationOsPermissionState> _resolveOsPermissionState(
  bool? osPermissionOverride,
) async {
  try {
    if (osPermissionOverride != null) {
      return osPermissionOverride
          ? NotificationOsPermissionState.granted
          : NotificationOsPermissionState.denied;
    }
    return await NotificationService.instance.getOsPermissionState();
  } catch (_) {
    return NotificationOsPermissionState.granted;
  }
}

Future<NotificationPrefsSnapshot> loadNotificationPrefs({
  bool? osPermissionOverride,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final osState = await _resolveOsPermissionState(osPermissionOverride);
  final allowed = osState == NotificationOsPermissionState.granted;
  final userPref = prefs.getBool(kNotificationsPrefKey) ?? true;
  final workout = prefs.getBool(kWorkoutRemindersPrefKey) ?? true;
  final streak = prefs.getBool(kStreakRemindersPrefKey) ?? true;
  final inactivity = prefs.getBool(kInactivityRemindersPrefKey) ?? true;
  final goal = prefs.getBool(kGoalProgressPrefKey) ?? true;
  final achievements = prefs.getBool(kAchievementPrefKey) ?? true;
  final evening = prefs.getBool(kEveningCheckInPrefKey) ?? true;

  return NotificationPrefsSnapshot(
    osPermissionState: osState,
    isOsAllowed: allowed,
    masterEnabled: allowed && userPref,
    workoutAndStreakEnabled: workout || streak || inactivity,
    morningTime: prefs.getString(kMorningTimePrefKey) ?? '08:00',
    goalsAndMilestonesEnabled: goal || achievements || evening,
    quietHours: prefs.getBool(kQuietHoursPrefKey) ?? true,
    quietStart: prefs.getString(kQuietHoursStartPrefKey) ?? '22:00',
    quietEnd: prefs.getString(kQuietHoursEndPrefKey) ?? '07:00',
  );
}

Future<bool> ensureOsNotificationPermission({
  required NotificationPrefsSnapshot current,
  required bool? osPermissionOverride,
}) async {
  if (current.isOsAllowed) {
    return true;
  }
  final isTestBlocked = NotificationService.instance.shouldBypassOsBridgeInTest;
  if (isTestBlocked) {
    return osPermissionOverride ?? true;
  }
  if (current.osPermissionState == NotificationOsPermissionState.denied) {
    await NotificationService.instance.openNotificationSettings();
    return false;
  }
  var allowed = await NotificationService.instance.requestPermissions();
  if (!allowed) {
    allowed = await NotificationService.instance.areNotificationsAllowed();
  }
  if (!allowed) {
    await NotificationService.instance.openNotificationSettings();
  }
  return allowed;
}

Future<void> saveMasterNotificationPref(bool value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kNotificationsPrefKey, value);
}

Future<void> saveWorkoutAndStreakPref(bool value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kWorkoutRemindersPrefKey, value);
  await prefs.setBool(kStreakRemindersPrefKey, value);
  await prefs.setBool(kInactivityRemindersPrefKey, value);
}

Future<void> saveGoalsAndMilestonesPref(bool value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kGoalProgressPrefKey, value);
  await prefs.setBool(kAchievementPrefKey, value);
  await prefs.setBool(kEveningCheckInPrefKey, value);
}

Future<void> saveQuietHoursPref(bool value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kQuietHoursPrefKey, value);
}

Future<void> saveMorningTimePref(String value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(kMorningTimePrefKey, value);
}

Future<void> saveQuietWindowPrefs({String? start, String? end}) async {
  final prefs = await SharedPreferences.getInstance();
  if (start != null) {
    await prefs.setString(kQuietHoursStartPrefKey, start);
  }
  if (end != null) {
    await prefs.setString(kQuietHoursEndPrefKey, end);
  }
}

void _logNotificationSchedulerError(Object error) {
  if (kDebugMode) {
    debugPrint('Notification scheduler error: ${error.runtimeType}');
  }
}

void triggerNotificationScheduler({
  required ProviderContainer container,
  required NotificationPrefsSnapshot state,
}) {
  try {
    container.invalidate(notificationSettingsProvider);
    container.invalidate(notificationsPreferenceProvider);
    final lang = container.read(appLanguageProvider);
    final workoutState = container.read(workoutListProvider);
    final workouts = workoutState.valueOrNull ?? const [];
    final activeGoal = container.read(userGoalProvider).valueOrNull;
    final streak = container.read(streakProvider).currentStreak;
    final useMetric =
        container.read(metricUnitsPreferenceProvider).valueOrNull ?? true;
    String? userId;
    var isAuthenticated = false;
    try {
      userId = container.read(currentUserIdProvider);
      isAuthenticated = userId != null && userId.isNotEmpty;
    } catch (_) {
      userId = null;
    }
    unawaited(
      NotificationScheduler.refreshSchedules(
        userId: userId,
        isAuthenticated: isAuthenticated,
        notificationsEnabled: state.masterEnabled,
        workoutRemindersEnabled: state.workoutAndStreakEnabled,
        morningReminderTime: state.morningTime,
        goalProgressEnabled: state.goalsAndMilestonesEnabled,
        eveningCheckInEnabled: state.goalsAndMilestonesEnabled,
        eveningCheckInTime: '20:00',
        achievementEnabled: state.goalsAndMilestonesEnabled,
        streakRemindersEnabled: state.workoutAndStreakEnabled,
        inactivityRemindersEnabled: state.workoutAndStreakEnabled,
        quietHoursEnabled: state.quietHours,
        quietHoursStart: state.quietStart,
        quietHoursEnd: state.quietEnd,
        lang: lang,
        workouts: workouts,
        hasLoadedWorkouts:
            !workoutState.isLoading &&
            !workoutState.hasError &&
            workoutState.hasValue,
        activeGoal: activeGoal,
        currentStreak: streak,
        useMetricUnits: useMetric,
      ).catchError(_logNotificationSchedulerError),
    );
  } catch (error) {
    _logNotificationSchedulerError(error);
  }
}
