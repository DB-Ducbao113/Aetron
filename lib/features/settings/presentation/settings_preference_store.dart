import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class SettingsPreferences {
  Future<void> load();
  ({bool? notifications, bool? metric}) readBoth();
  Future<bool?> readNotifications();
  Future<bool?> readMetricUnits();
  Future<void> writeNotifications(bool value);
  Future<void> writeMetricUnits(bool value);
  NotificationSettingsData notificationSettings(bool enabled);
}

final class SharedSettingsPreferences implements SettingsPreferences {
  SharedPreferences? _last;
  Future<SharedPreferences> _load() async =>
      _last = await SharedPreferences.getInstance();
  @override
  Future<void> load() async {
    await _load();
  }

  @override
  ({bool? notifications, bool? metric}) readBoth() {
    final prefs = _last!;
    return (
      notifications: prefs.getBool(kNotificationsPrefKey),
      metric: prefs.getBool(kMetricUnitsPrefKey),
    );
  }

  @override
  Future<bool?> readNotifications() async =>
      (await _load()).getBool(kNotificationsPrefKey);
  @override
  Future<bool?> readMetricUnits() async =>
      (await _load()).getBool(kMetricUnitsPrefKey);
  @override
  Future<void> writeNotifications(bool value) async {
    await (await _load()).setBool(kNotificationsPrefKey, value);
  }

  @override
  Future<void> writeMetricUnits(bool value) async {
    await (await _load()).setBool(kMetricUnitsPrefKey, value);
  }

  @override
  NotificationSettingsData notificationSettings(bool enabled) {
    final prefs = _last!;
    return NotificationSettingsData(
      notificationsEnabled: enabled,
      workoutRemindersEnabled: prefs.getBool(kWorkoutRemindersPrefKey) ?? true,
      morningTime: prefs.getString(kMorningTimePrefKey) ?? '08:00',
      goalProgressEnabled: prefs.getBool(kGoalProgressPrefKey) ?? true,
      eveningCheckInEnabled: prefs.getBool(kEveningCheckInPrefKey) ?? true,
      eveningTime: prefs.getString(kEveningTimePrefKey) ?? '20:00',
      achievementEnabled: prefs.getBool(kAchievementPrefKey) ?? true,
      streakRemindersEnabled: prefs.getBool(kStreakRemindersPrefKey) ?? true,
      inactivityRemindersEnabled:
          prefs.getBool(kInactivityRemindersPrefKey) ?? true,
      quietHoursEnabled: prefs.getBool(kQuietHoursPrefKey) ?? true,
      quietHoursStart: prefs.getString(kQuietHoursStartPrefKey) ?? '22:00',
      quietHoursEnd: prefs.getString(kQuietHoursEndPrefKey) ?? '07:00',
    );
  }
}
