import 'package:shared_preferences/shared_preferences.dart';

/// Delivery metadata is isolated by account; null retains legacy caller support.
class NotificationStateStore {
  NotificationStateStore({String? userId}) : _userId = userId;

  static final instance = NotificationStateStore();

  static const _workoutDate = 'notif_store.last_workout_reminder_date';
  static const _goalDate = 'notif_store.last_goal_progress_date';
  static const _eveningDate = 'notif_store.last_evening_date';
  static const _inactivityTime = 'notif_store.last_inactivity_timestamp';
  static const _achievementDate = 'notif_store.last_achievement_date';
  static const _keys = [
    _workoutDate,
    _goalDate,
    _eveningDate,
    _inactivityTime,
    _achievementDate,
  ];

  SharedPreferences? _prefs;
  String? _userId;

  void setUser(String? userId) => _userId = userId;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  String _key(String base, {String? userId}) {
    final owner = userId ?? _userId;
    return owner == null ? base : '$base.user.${Uri.encodeComponent(owner)}';
  }

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _markToday(String base, String? userId) async {
    // Pin the key before await so a user switch cannot redirect a pending write.
    final key = _key(base, userId: userId);
    final today = _todayString();
    await init();
    await _prefs!.setString(key, today);
  }

  bool _sentToday(String base, String? userId) =>
      _prefs?.getString(_key(base, userId: userId)) == _todayString();

  Future<void> markWorkoutReminderSentToday({String? userId}) =>
      _markToday(_workoutDate, userId);
  bool isWorkoutReminderSentToday({String? userId}) =>
      _sentToday(_workoutDate, userId);

  Future<void> markGoalProgressSentToday({String? userId}) =>
      _markToday(_goalDate, userId);
  bool isGoalProgressSentToday({String? userId}) =>
      _sentToday(_goalDate, userId);

  Future<void> markEveningNotificationSentToday({String? userId}) =>
      _markToday(_eveningDate, userId);
  bool isEveningNotificationSentToday({String? userId}) =>
      _sentToday(_eveningDate, userId);

  Future<void> markAchievementSentToday({String? userId}) =>
      _markToday(_achievementDate, userId);
  bool isAchievementSentToday({String? userId}) =>
      _sentToday(_achievementDate, userId);

  Future<void> markInactivityNotificationSent({String? userId}) async {
    final key = _key(_inactivityTime, userId: userId);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    await init();
    await _prefs!.setInt(key, timestamp);
  }

  bool isInactivityCooldownActive({int cooldownHours = 12, String? userId}) {
    final timestamp = _prefs?.getInt(_key(_inactivityTime, userId: userId));
    return timestamp != null &&
        DateTime.now().difference(
              DateTime.fromMillisecondsSinceEpoch(timestamp),
            ) <
            Duration(hours: cooldownHours);
  }

  /// Removes only this account's delivery state, keeping other accounts intact.
  Future<void> clearForUser(String userId) async {
    await init();
    for (final base in _keys) {
      await _prefs!.remove(_key(base, userId: userId));
    }
  }
}
