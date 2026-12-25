import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/notification_message_builder.dart';
import 'package:fitness_exercise_application/core/services/notification_schedule_planner.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

typedef ScheduleNotification =
    Future<void> Function({
      required int id,
      required String title,
      required String body,
      required tz.TZDateTime scheduledDate,
      required String payload,
      bool isAchievement,
    });
typedef ShowNotification =
    Future<void> Function({
      required int id,
      required String title,
      required String body,
      required String payload,
    });

typedef _CheckedExecutor =
    Future<void> Function(Future<void> Function() action, {bool achievement});

/// Delivery boundary keeps schedule decisions testable without an OS bridge.
class NotificationDelivery {
  NotificationDelivery({
    ScheduleNotification? scheduleZoned,
    ShowNotification? showInstant,
    Future<void> Function(int)? cancel,
    Future<void> Function()? cancelAll,
  }) : scheduleZoned =
           scheduleZoned ?? NotificationService.instance.scheduleZoned,
       showInstant = showInstant ?? NotificationService.instance.showInstant,
       cancel = cancel ?? NotificationService.instance.cancel,
       cancelAll = cancelAll ?? NotificationService.instance.cancelAll;

  final ScheduleNotification scheduleZoned;
  final ShowNotification showInstant;
  final Future<void> Function(int) cancel;
  final Future<void> Function() cancelAll;
}

/// Stateful, epoch-serialized notification scheduling engine.
/// Instantiable for isolated testing and dependency injection.
class NotificationSchedulerEngine {
  int _epoch = 0;
  Completer<void> _epochChanged = Completer<void>();
  Future<void> _queue = Future<void>.value();
  Future<void> Function(bool repair)? _latestWork;
  int _scheduleRepairVersion = 0;
  int _scheduleRepairedVersion = 0;
  int _achievementRepairVersion = 0;
  int _achievementRepairedVersion = 0;

  bool get _needsScheduleRepair =>
      _scheduleRepairedVersion < _scheduleRepairVersion;
  bool get _needsAchievementRepair =>
      _achievementRepairedVersion < _achievementRepairVersion;
  String? _owner;
  bool _hasOwner = false;
  String? _deliveredAchievementOwner;
  ({String title, String body, String payload})? _deliveredAchievementContent;

  void _clearDeliveredAchievement() {
    _deliveredAchievementOwner = null;
    _deliveredAchievementContent = null;
  }

  int _nextEpoch() {
    _epochChanged.complete();
    _epochChanged = Completer<void>();
    return ++_epoch;
  }

  // A superseded OS call cannot be interrupted. Release its queue turn, then
  // reconcile the current owner's schedules when that call eventually settles.
  Future<bool> _enqueue(int epoch, Future<void> Function() work) {
    final invalidated = _epochChanged.future;
    final result = Completer<bool>();
    _queue = _queue.then((_) async {
      if (epoch != _epoch) {
        result.complete(false);
        return;
      }
      final pending = Future<void>.sync(work);
      pending.then((_) => result.complete(true), onError: result.completeError);
      await Future.any<void>([
        pending.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        invalidated,
      ]);
    });
    return result.future;
  }

  Future<void> _submit(Future<void> Function(int, bool repair) evaluate) async {
    final epoch = _nextEpoch();
    Future<void> work(bool repair) => evaluate(epoch, repair);
    _latestWork = work;
    try {
      await _enqueue(epoch, () => work(false));
    } on _StaleNotificationRequest {
      // Any settled OS damage remains in the independent repair versions.
    }
    // A skipped queue turn repairs nothing; only active reconciliation drains
    // versions. Always use the latest request, including after another auth change.
    while (_needsScheduleRepair || _needsAchievementRepair) {
      final current = _epoch;
      final latest = _latestWork;
      if (latest == null) return;
      try {
        final executed = await _enqueue(current, () => latest(true));
        if (!executed) continue;
      } on _StaleNotificationRequest {
        // A superseded repair retains both kinds of outstanding damage.
      }
    }
  }

  Future<void> invalidateAndCancelForAuthChange({
    NotificationDelivery? delivery,
  }) => _submit((epoch, _) async {
    final service = delivery ?? NotificationDelivery();
    _clearDeliveredAchievement();
    _hasOwner = false;
    _owner = null;
    NotificationStateStore.instance.setUser(null);
    await _cancelAll(epoch, service);
  });

  Future<void> _cancelAll(int epoch, NotificationDelivery service) async {
    final targetS = _scheduleRepairVersion;
    final targetA = _achievementRepairVersion;
    await _checked(epoch, service.cancelAll, clearsAll: true);
    _checkEpoch(epoch);
    _clearDeliveredAchievement();
    // Damage raised while cancellation was in flight needs another pass.
    if (_scheduleRepairedVersion < targetS) {
      _scheduleRepairedVersion = targetS;
    }
    if (_achievementRepairedVersion < targetA) {
      _achievementRepairedVersion = targetA;
    }
  }

  void _checkEpoch(int epoch) {
    if (epoch != _epoch) throw const _StaleNotificationRequest();
  }

  Future<void> _checked(
    int epoch,
    Future<void> Function() action, {
    bool affectsSchedules = false,
    bool affectsAchievement = false,
    bool clearsAll = false,
  }) async {
    _checkEpoch(epoch);
    try {
      await action();
    } finally {
      if (epoch != _epoch) {
        if (affectsSchedules || clearsAll) _scheduleRepairVersion++;
        if (affectsAchievement || clearsAll) _achievementRepairVersion++;
        throw const _StaleNotificationRequest();
      }
    }
  }

  Future<void> refreshSchedules({
    required bool notificationsEnabled,
    required bool workoutRemindersEnabled,
    required String morningReminderTime,
    required bool goalProgressEnabled,
    required bool eveningCheckInEnabled,
    required String eveningCheckInTime,
    required bool achievementEnabled,
    required bool streakRemindersEnabled,
    required bool inactivityRemindersEnabled,
    required bool quietHoursEnabled,
    required String quietHoursStart,
    required String quietHoursEnd,
    required AppLanguage lang,
    required List<WorkoutSession> workouts,
    required UserGoal? activeGoal,
    required int currentStreak,
    required bool useMetricUnits,
    String? userId,
    bool isAuthenticated = true,
    bool hasLoadedWorkouts = true,
    DateTime? referenceTime,
    NotificationDelivery? delivery,
    NotificationStateStore? stateStore,
  }) => _submit((epoch, repair) async {
    Future<void> checked(
      Future<void> Function() action, {
      bool achievement = false,
    }) => _checked(
      epoch,
      action,
      affectsSchedules: !achievement,
      affectsAchievement: achievement,
    );

    final service = delivery ?? NotificationDelivery();
    if (!isAuthenticated) {
      _clearDeliveredAchievement();
      _hasOwner = false;
      _owner = null;
      NotificationStateStore.instance.setUser(null);
      await _cancelAll(epoch, service);
      return;
    }
    // Same-owner refreshes and repairs must retain delivered achievements.
    if (!_hasOwner || _owner != userId) {
      _clearDeliveredAchievement();
      await _cancelAll(epoch, service);
      _checkEpoch(epoch);
      _owner = userId;
      _hasOwner = true;
    }
    NotificationStateStore.instance.setUser(userId);
    final store = stateStore ?? NotificationStateStore(userId: userId);
    store.setUser(userId);
    await _checked(epoch, store.init);

    if (!notificationsEnabled) {
      _clearDeliveredAchievement();
      await _cancelAll(epoch, service);
      debugPrint(
        '[NotificationScheduler] Notifications disabled. Cancelled all.',
      );
      return;
    }

    final now = (referenceTime ?? DateTime.now()).toLocal();
    final completedWorkoutToday =
        WorkoutEligibility.credited(workouts, ownerId: userId).any((w) {
          final date = w.startedAt.toLocal();
          return date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        });

    final targetScheduleVersion = _scheduleRepairVersion;
    await _syncWorkoutReminder(
      enabled: workoutRemindersEnabled,
      completedWorkoutToday: completedWorkoutToday,
      morningReminderTime: morningReminderTime,
      quietHoursEnabled: quietHoursEnabled,
      quietHoursStart: quietHoursStart,
      quietHoursEnd: quietHoursEnd,
      lang: lang,
      now: now,
      userId: userId,
      store: store,
      service: service,
      checked: checked,
    );
    await _syncGoalProgress(
      enabled: goalProgressEnabled,
      activeGoal: activeGoal,
      workouts: workouts,
      useMetricUnits: useMetricUnits,
      quietHoursEnabled: quietHoursEnabled,
      quietHoursStart: quietHoursStart,
      quietHoursEnd: quietHoursEnd,
      lang: lang,
      now: now,
      userId: userId,
      store: store,
      service: service,
      checked: checked,
    );
    await _syncEveningCheckIn(
      enabled: eveningCheckInEnabled,
      streakRemindersEnabled: streakRemindersEnabled,
      currentStreak: currentStreak,
      completedWorkoutToday: completedWorkoutToday,
      eveningCheckInTime: eveningCheckInTime,
      activeGoal: activeGoal,
      workouts: workouts,
      quietHoursEnabled: quietHoursEnabled,
      quietHoursStart: quietHoursStart,
      quietHoursEnd: quietHoursEnd,
      lang: lang,
      now: now,
      userId: userId,
      store: store,
      service: service,
      checked: checked,
    );
    await _syncInactivityReminder(
      hasLoadedWorkouts: hasLoadedWorkouts,
      enabled: inactivityRemindersEnabled,
      workouts: workouts,
      quietHoursEnabled: quietHoursEnabled,
      quietHoursStart: quietHoursStart,
      quietHoursEnd: quietHoursEnd,
      lang: lang,
      now: now,
      userId: userId,
      store: store,
      service: service,
      checked: checked,
    );

    _checkEpoch(epoch);
    if (_scheduleRepairedVersion < targetScheduleVersion) {
      _scheduleRepairedVersion = targetScheduleVersion;
    }

    await _syncAchievement(
      epoch: epoch,
      repair: repair,
      enabled: achievementEnabled,
      activeGoal: activeGoal,
      workouts: workouts,
      lang: lang,
      now: now,
      userId: userId,
      store: store,
      service: service,
      checked: checked,
    );
  });

  Future<void> _syncWorkoutReminder({
    required bool enabled,
    required bool completedWorkoutToday,
    required String morningReminderTime,
    required bool quietHoursEnabled,
    required String quietHoursStart,
    required String quietHoursEnd,
    required AppLanguage lang,
    required DateTime now,
    required String? userId,
    required NotificationStateStore store,
    required NotificationDelivery service,
    required _CheckedExecutor checked,
  }) async {
    if (enabled &&
        !completedWorkoutToday &&
        !store.isWorkoutReminderSentToday(userId: userId)) {
      final morning = NotificationSchedulePlanner.parseHourMinute(
        morningReminderTime,
        fallbackHour: 8,
      );
      final targetDate = NotificationSchedulePlanner.computeNextDate(
        hour: morning.hour,
        minute: morning.minute,
        quietHoursEnabled: quietHoursEnabled,
        quietStart: quietHoursStart,
        quietEnd: quietHoursEnd,
        now: now,
      );
      final content = NotificationMessageBuilder.buildWorkoutReminder(lang);
      await checked(
        () => service.scheduleZoned(
          id: NotificationScheduler.idWorkoutReminder,
          title: content.title,
          body: content.body,
          scheduledDate: targetDate,
          payload: content.payload,
        ),
      );
    } else {
      await checked(
        () => service.cancel(NotificationScheduler.idWorkoutReminder),
      );
    }
  }

  Future<void> _syncGoalProgress({
    required bool enabled,
    required UserGoal? activeGoal,
    required List<WorkoutSession> workouts,
    required bool useMetricUnits,
    required bool quietHoursEnabled,
    required String quietHoursStart,
    required String quietHoursEnd,
    required AppLanguage lang,
    required DateTime now,
    required String? userId,
    required NotificationStateStore store,
    required NotificationDelivery service,
    required _CheckedExecutor checked,
  }) async {
    if (enabled &&
        activeGoal != null &&
        !store.isGoalProgressSentToday(userId: userId)) {
      final (
        totalValue,
        targetValue,
      ) = NotificationSchedulePlanner.calculateGoalProgress(
        activeGoal,
        workouts,
        now,
        userId,
      );
      final remaining = totalValue == null
          ? 0.0
          : (targetValue - totalValue).clamp(0.0, 99999.0);
      final isGoalHit =
          totalValue != null && totalValue >= targetValue && targetValue > 0;

      if (!isGoalHit && remaining > 0) {
        final targetDate = NotificationSchedulePlanner.computeNextDate(
          hour: 14,
          minute: 0,
          quietHoursEnabled: quietHoursEnabled,
          quietStart: quietHoursStart,
          quietEnd: quietHoursEnd,
          now: now,
        );
        final unitLabel = NotificationSchedulePlanner.goalUnitLabel(
          activeGoal.goalType,
          useMetricUnits,
        );
        final content = NotificationMessageBuilder.buildGoalProgress(
          lang: lang,
          remainingValue:
              activeGoal.goalType == GoalType.distance && !useMetricUnits
              ? WorkoutFormatters.kmToMi(remaining)
              : remaining,
          unit: unitLabel,
        );

        await checked(
          () => service.scheduleZoned(
            id: NotificationScheduler.idGoalProgress,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
            isAchievement: true,
          ),
        );
        return;
      }
    }
    await checked(() => service.cancel(NotificationScheduler.idGoalProgress));
  }

  Future<void> _syncEveningCheckIn({
    required bool enabled,
    required bool streakRemindersEnabled,
    required int currentStreak,
    required bool completedWorkoutToday,
    required String eveningCheckInTime,
    required UserGoal? activeGoal,
    required List<WorkoutSession> workouts,
    required bool quietHoursEnabled,
    required String quietHoursStart,
    required String quietHoursEnd,
    required AppLanguage lang,
    required DateTime now,
    required String? userId,
    required NotificationStateStore store,
    required NotificationDelivery service,
    required _CheckedExecutor checked,
  }) async {
    if (enabled &&
        !completedWorkoutToday &&
        !store.isEveningNotificationSentToday(userId: userId)) {
      final evening = NotificationSchedulePlanner.parseHourMinute(
        eveningCheckInTime,
        fallbackHour: 20,
      );
      final targetDate = NotificationSchedulePlanner.computeNextDate(
        hour: evening.hour,
        minute: evening.minute,
        quietHoursEnabled: quietHoursEnabled,
        quietStart: quietHoursStart,
        quietEnd: quietHoursEnd,
        now: now,
      );

      if (streakRemindersEnabled &&
          currentStreak > 0 &&
          !completedWorkoutToday) {
        final content = NotificationMessageBuilder.buildStreakReminder(
          lang: lang,
          currentStreak: currentStreak,
        );
        await checked(
          () => service.scheduleZoned(
            id: NotificationScheduler.idEveningCheckIn,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
          ),
        );
        return;
      }
      if (activeGoal != null) {
        final (
          totalVal,
          targetVal,
        ) = NotificationSchedulePlanner.calculateGoalProgress(
          activeGoal,
          workouts,
          now,
          userId,
        );
        final pct = totalVal == null || targetVal <= 0
            ? null
            : ((totalVal / targetVal) * 100).clamp(0, 100).round();
        if (pct != null && pct < 100) {
          final content = NotificationMessageBuilder.buildEveningCheckIn(
            lang: lang,
            progressPercentage: pct,
          );
          await checked(
            () => service.scheduleZoned(
              id: NotificationScheduler.idEveningCheckIn,
              title: content.title,
              body: content.body,
              scheduledDate: targetDate,
              payload: content.payload,
            ),
          );
          return;
        }
      }
    }
    await checked(() => service.cancel(NotificationScheduler.idEveningCheckIn));
  }

  Future<void> _syncInactivityReminder({
    required bool hasLoadedWorkouts,
    required bool enabled,
    required List<WorkoutSession> workouts,
    required bool quietHoursEnabled,
    required String quietHoursStart,
    required String quietHoursEnd,
    required AppLanguage lang,
    required DateTime now,
    required String? userId,
    required NotificationStateStore store,
    required NotificationDelivery service,
    required _CheckedExecutor checked,
  }) async {
    if (hasLoadedWorkouts &&
        enabled &&
        !store.isInactivityCooldownActive(cooldownHours: 12, userId: userId)) {
      final lastWorkoutDate = workouts.fold<DateTime?>(null, (latest, workout) {
        final date = workout.startedAt;
        return latest == null || date.isAfter(latest) ? date : latest;
      });
      final hoursInactive = lastWorkoutDate == null
          ? 72
          : now.difference(lastWorkoutDate).inHours;

      if (hoursInactive >= 48) {
        final targetDate = NotificationSchedulePlanner.computeNextDate(
          hour: 10,
          minute: 0,
          quietHoursEnabled: quietHoursEnabled,
          quietStart: quietHoursStart,
          quietEnd: quietHoursEnd,
          now: now,
        );
        final content = NotificationMessageBuilder.buildInactivityReminder(
          lang,
        );

        await checked(
          () => service.scheduleZoned(
            id: NotificationScheduler.idInactivityReminder,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
          ),
        );
        return;
      }
    }
    await checked(
      () => service.cancel(NotificationScheduler.idInactivityReminder),
    );
  }

  Future<void> _syncAchievement({
    required int epoch,
    required bool repair,
    required bool enabled,
    required UserGoal? activeGoal,
    required List<WorkoutSession> workouts,
    required AppLanguage lang,
    required DateTime now,
    required String? userId,
    required NotificationStateStore store,
    required NotificationDelivery service,
    required _CheckedExecutor checked,
  }) async {
    final targetAchievementVersion = _achievementRepairVersion;
    if (!repair &&
        enabled &&
        activeGoal != null &&
        !store.isAchievementSentToday(userId: userId)) {
      final (
        totalVal,
        targetVal,
      ) = NotificationSchedulePlanner.calculateGoalProgress(
        activeGoal,
        workouts,
        now,
        userId,
      );
      if (totalVal != null && totalVal >= targetVal && targetVal > 0) {
        final content = NotificationMessageBuilder.buildAchievement(lang);
        await checked(
          () => service.showInstant(
            id: NotificationScheduler.idAchievement,
            title: content.title,
            body: content.body,
            payload: content.payload,
          ),
          achievement: true,
        );
        _checkEpoch(epoch);
        if (_achievementRepairedVersion < targetAchievementVersion) {
          _achievementRepairedVersion = targetAchievementVersion;
        }
        _deliveredAchievementOwner = userId;
        _deliveredAchievementContent = (
          title: content.title,
          body: content.body,
          payload: content.payload,
        );
        await _checked(
          epoch,
          () => store.markAchievementSentToday(userId: userId),
        );
        _checkEpoch(epoch);
        return;
      }
    }

    if (_needsAchievementRepair) {
      final delivered = _deliveredAchievementContent;
      if (_deliveredAchievementOwner == userId &&
          enabled &&
          delivered != null) {
        // Restore delivery without marking the current owner sent a second time.
        await checked(
          () => service.showInstant(
            id: NotificationScheduler.idAchievement,
            title: delivered.title,
            body: delivered.body,
            payload: delivered.payload,
          ),
          achievement: true,
        );
      } else {
        await checked(
          () => service.cancel(NotificationScheduler.idAchievement),
          achievement: true,
        );
      }
      _checkEpoch(epoch);
      if (_achievementRepairedVersion < targetAchievementVersion) {
        _achievementRepairedVersion = targetAchievementVersion;
      }
    }
  }
}

class NotificationScheduler {
  const NotificationScheduler._();

  static NotificationSchedulerEngine _engine = NotificationSchedulerEngine();

  @visibleForTesting
  static void resetForTest() {
    _engine = NotificationSchedulerEngine();
  }

  static const idWorkoutReminder = 101;
  static const idGoalProgress = 102;
  static const idEveningCheckIn = 103;
  static const idInactivityReminder = 104;
  static const idAchievement = 105;

  static Future<void> invalidateAndCancelForAuthChange({
    NotificationDelivery? delivery,
  }) => _engine.invalidateAndCancelForAuthChange(delivery: delivery);

  /// Main state-aware scheduler evaluator called on app launch, resume, or state change.
  static Future<void> refreshSchedules({
    required bool notificationsEnabled,
    required bool workoutRemindersEnabled,
    required String morningReminderTime, // '08:00'
    required bool goalProgressEnabled,
    required bool eveningCheckInEnabled,
    required String eveningCheckInTime, // '20:00'
    required bool achievementEnabled,
    required bool streakRemindersEnabled,
    required bool inactivityRemindersEnabled,
    required bool quietHoursEnabled,
    required String quietHoursStart, // '22:00'
    required String quietHoursEnd, // '07:00'
    required AppLanguage lang,
    required List<WorkoutSession> workouts,
    required UserGoal? activeGoal,
    required int currentStreak,
    required bool useMetricUnits,
    String? userId,
    bool isAuthenticated = true,
    bool hasLoadedWorkouts = true,
    DateTime? referenceTime,
    NotificationDelivery? delivery,
    NotificationStateStore? stateStore,
  }) => _engine.refreshSchedules(
    notificationsEnabled: notificationsEnabled,
    workoutRemindersEnabled: workoutRemindersEnabled,
    morningReminderTime: morningReminderTime,
    goalProgressEnabled: goalProgressEnabled,
    eveningCheckInEnabled: eveningCheckInEnabled,
    eveningCheckInTime: eveningCheckInTime,
    achievementEnabled: achievementEnabled,
    streakRemindersEnabled: streakRemindersEnabled,
    inactivityRemindersEnabled: inactivityRemindersEnabled,
    quietHoursEnabled: quietHoursEnabled,
    quietHoursStart: quietHoursStart,
    quietHoursEnd: quietHoursEnd,
    lang: lang,
    workouts: workouts,
    activeGoal: activeGoal,
    currentStreak: currentStreak,
    useMetricUnits: useMetricUnits,
    userId: userId,
    isAuthenticated: isAuthenticated,
    hasLoadedWorkouts: hasLoadedWorkouts,
    referenceTime: referenceTime,
    delivery: delivery,
    stateStore: stateStore,
  );
}

class _StaleNotificationRequest implements Exception {
  const _StaleNotificationRequest();
}
