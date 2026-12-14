import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/notification_message_builder.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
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

class NotificationScheduler {
  const NotificationScheduler._();

  static int _epoch = 0;
  static Completer<void> _epochChanged = Completer<void>();
  static Future<void> _queue = Future<void>.value();
  static Future<void> Function(bool repair)? _latestWork;
  static int _scheduleRepairVersion = 0;
  static int _scheduleRepairedVersion = 0;
  static int _achievementRepairVersion = 0;
  static int _achievementRepairedVersion = 0;

  static bool get _needsScheduleRepair =>
      _scheduleRepairedVersion < _scheduleRepairVersion;
  static bool get _needsAchievementRepair =>
      _achievementRepairedVersion < _achievementRepairVersion;
  static String? _owner;
  static bool _hasOwner = false;
  static String? _deliveredAchievementOwner;
  static ({String title, String body, String payload})?
  _deliveredAchievementContent;

  static void _clearDeliveredAchievement() {
    _deliveredAchievementOwner = null;
    _deliveredAchievementContent = null;
  }

  static int _nextEpoch() {
    _epochChanged.complete();
    _epochChanged = Completer<void>();
    return ++_epoch;
  }

  // A superseded OS call cannot be interrupted. Release its queue turn, then
  // reconcile the current owner's schedules when that call eventually settles.
  static Future<bool> _enqueue(int epoch, Future<void> Function() work) {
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

  static Future<void> _submit(
    Future<void> Function(int, bool repair) evaluate,
  ) async {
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

  static Future<void> invalidateAndCancelForAuthChange({
    NotificationDelivery? delivery,
  }) => _submit((epoch, _) async {
    final service = delivery ?? NotificationDelivery();
    _clearDeliveredAchievement();
    _hasOwner = false;
    _owner = null;
    NotificationStateStore.instance.setUser(null);
    await _cancelAll(epoch, service);
  });

  static Future<void> _cancelAll(
    int epoch,
    NotificationDelivery service,
  ) async {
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

  static void _checkEpoch(int epoch) {
    if (epoch != _epoch) throw const _StaleNotificationRequest();
  }

  static Future<void> _checked(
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

  static const idWorkoutReminder = 101;
  static const idGoalProgress = 102;
  static const idEveningCheckIn = 103;
  static const idInactivityReminder = 104;
  static const idAchievement = 105;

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
    final todayWorkouts = WorkoutEligibility.credited(workouts, ownerId: userId)
        .where((w) {
          final date = w.startedAt.toLocal();
          return date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        })
        .toList();
    final completedWorkoutToday = todayWorkouts.isNotEmpty;

    final targetScheduleVersion = _scheduleRepairVersion;
    // --- 1. MORNING WORKOUT REMINDER ---
    if (workoutRemindersEnabled &&
        !completedWorkoutToday &&
        !store.isWorkoutReminderSentToday(userId: userId)) {
      final morningParts = morningReminderTime.split(':');
      final hour = int.tryParse(morningParts[0]) ?? 8;
      final minute = int.tryParse(morningParts[1]) ?? 0;
      final targetDate = _computeNextDate(
        hour,
        minute,
        quietHoursEnabled,
        quietHoursStart,
        quietHoursEnd,
        now,
      );
      final content = NotificationMessageBuilder.buildWorkoutReminder(lang);

      await checked(
        () => service.scheduleZoned(
          id: idWorkoutReminder,
          title: content.title,
          body: content.body,
          scheduledDate: targetDate,
          payload: content.payload,
        ),
      );
    } else {
      await checked(() => service.cancel(idWorkoutReminder));
    }

    // --- 2. GOAL PROGRESS NOTIFICATION (Evaluated at scheduled afternoon time) ---
    if (goalProgressEnabled &&
        activeGoal != null &&
        !store.isGoalProgressSentToday(userId: userId)) {
      final (totalValue, targetValue) = _calculateGoalProgress(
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
        final targetDate = _computeNextDate(
          14,
          0,
          quietHoursEnabled,
          quietHoursStart,
          quietHoursEnd,
          now,
        );
        final unitLabel = _goalUnitLabel(activeGoal.goalType, useMetricUnits);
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
            id: idGoalProgress,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
            isAchievement: true,
          ),
        );
      } else {
        await checked(() => service.cancel(idGoalProgress));
      }
    } else {
      await checked(() => service.cancel(idGoalProgress));
    }

    // --- 3. EVENING CHECK-IN & STREAK REMINDER ---
    if (eveningCheckInEnabled &&
        !completedWorkoutToday &&
        !store.isEveningNotificationSentToday(userId: userId)) {
      final eveningParts = eveningCheckInTime.split(':');
      final hour = int.tryParse(eveningParts[0]) ?? 20;
      final minute = int.tryParse(eveningParts[1]) ?? 0;
      final targetDate = _computeNextDate(
        hour,
        minute,
        quietHoursEnabled,
        quietHoursStart,
        quietHoursEnd,
        now,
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
            id: idEveningCheckIn,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
          ),
        );
      } else if (activeGoal != null) {
        final (totalVal, targetVal) = _calculateGoalProgress(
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
              id: idEveningCheckIn,
              title: content.title,
              body: content.body,
              scheduledDate: targetDate,
              payload: content.payload,
            ),
          );
        } else {
          await checked(() => service.cancel(idEveningCheckIn));
        }
      } else {
        await checked(() => service.cancel(idEveningCheckIn));
      }
    } else {
      await checked(() => service.cancel(idEveningCheckIn));
    }

    // --- 4. INACTIVITY REMINDER (12H Cooldown + 48H Inactivity Threshold) ---
    if (hasLoadedWorkouts &&
        inactivityRemindersEnabled &&
        !store.isInactivityCooldownActive(cooldownHours: 12, userId: userId)) {
      final lastWorkoutDate = workouts.fold<DateTime?>(null, (latest, workout) {
        final date = workout.startedAt;
        return latest == null || date.isAfter(latest) ? date : latest;
      });
      final hoursInactive = lastWorkoutDate == null
          ? 72
          : now.difference(lastWorkoutDate).inHours;

      if (hoursInactive >= 48) {
        final targetDate = _computeNextDate(
          10,
          0,
          quietHoursEnabled,
          quietHoursStart,
          quietHoursEnd,
          now,
        );
        final content = NotificationMessageBuilder.buildInactivityReminder(
          lang,
        );

        await checked(
          () => service.scheduleZoned(
            id: idInactivityReminder,
            title: content.title,
            body: content.body,
            scheduledDate: targetDate,
            payload: content.payload,
          ),
        );
      } else {
        await checked(() => service.cancel(idInactivityReminder));
      }
    } else {
      await checked(() => service.cancel(idInactivityReminder));
    }

    _checkEpoch(epoch);
    if (_scheduleRepairedVersion < targetScheduleVersion) {
      _scheduleRepairedVersion = targetScheduleVersion;
    }

    final targetAchievementVersion = _achievementRepairVersion;
    // --- 5. INSTANT ACHIEVEMENT CHECK ---
    if (!repair &&
        achievementEnabled &&
        activeGoal != null &&
        !store.isAchievementSentToday(userId: userId)) {
      final (totalVal, targetVal) = _calculateGoalProgress(
        activeGoal,
        workouts,
        now,
        userId,
      );
      if (totalVal != null && totalVal >= targetVal && targetVal > 0) {
        final content = NotificationMessageBuilder.buildAchievement(lang);
        await checked(
          () => service.showInstant(
            id: idAchievement,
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
          achievementEnabled &&
          delivered != null) {
        // Restore delivery without marking the current owner sent a second time.
        await checked(
          () => service.showInstant(
            id: idAchievement,
            title: delivered.title,
            body: delivered.body,
            payload: delivered.payload,
          ),
          achievement: true,
        );
      } else {
        await checked(() => service.cancel(idAchievement), achievement: true);
      }
      _checkEpoch(epoch);
      if (_achievementRepairedVersion < targetAchievementVersion) {
        _achievementRepairedVersion = targetAchievementVersion;
      }
    }
  });

  static (double?, double) _calculateGoalProgress(
    UserGoal goal,
    List<WorkoutSession> workouts,
    DateTime now,
    String? userId,
  ) {
    final local = now.toLocal();
    final start = goal.period == GoalPeriod.weekly
        ? DateTime(local.year, local.month, local.day - local.weekday + 1)
        : DateTime(local.year, local.month, 1);
    final metric = switch (goal.goalType) {
      GoalType.distance => FitnessCreditMetric.distance,
      GoalType.workouts => FitnessCreditMetric.workout,
      GoalType.calories => FitnessCreditMetric.calories,
    };
    final filtered = WorkoutEligibility.credited(
      workouts,
      metric: metric,
      ownerId: userId,
    ).where((w) => !w.startedAt.toLocal().isBefore(start)).toList();
    switch (goal.goalType) {
      case GoalType.distance:
        return (
          filtered.fold<double>(0, (sum, w) => sum + w.distanceKm),
          goal.targetValue,
        );
      case GoalType.workouts:
        return (filtered.length.toDouble(), goal.targetValue);
      case GoalType.calories:
        final calories = filtered.fold<double?>(0, (sum, w) {
          final value = w.displayCaloriesKcal;
          return sum != null && value != null ? sum + value : null;
        });
        return (calories, goal.targetValue);
    }
  }

  static String _goalUnitLabel(GoalType type, bool useMetric) {
    switch (type) {
      case GoalType.distance:
        return useMetric ? 'km' : 'mi';
      case GoalType.workouts:
        return 'workouts';
      case GoalType.calories:
        return 'kcal';
    }
  }

  static tz.TZDateTime _computeNextDate(
    int hour,
    int minute,
    bool quietHoursEnabled,
    String quietStart,
    String quietEnd,
    DateTime now,
  ) {
    final localNow = tz.TZDateTime.from(now, tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );

    if (scheduled.isBefore(localNow)) {
      scheduled = tz.TZDateTime(
        tz.local,
        scheduled.year,
        scheduled.month,
        scheduled.day + 1,
        hour,
        minute,
      );
    }

    if (quietHoursEnabled) {
      final startParts = quietStart.split(':');
      final endParts = quietEnd.split(':');
      final startH = int.tryParse(startParts[0]) ?? 22;
      final startM = startParts.length > 1
          ? (int.tryParse(startParts[1]) ?? 0)
          : 0;
      final endH = int.tryParse(endParts[0]) ?? 7;
      final endM = endParts.length > 1 ? (int.tryParse(endParts[1]) ?? 0) : 0;

      final schedMinutes = scheduled.hour * 60 + scheduled.minute;
      final startMinutes = startH * 60 + startM;
      final endMinutes = endH * 60 + endM;

      bool inQuietHours;
      if (startMinutes <= endMinutes) {
        // Same-day window: e.g. 12:00 -> 13:00
        inQuietHours =
            schedMinutes >= startMinutes && schedMinutes < endMinutes;
      } else {
        // Overnight window: e.g. 22:00 -> 07:00
        inQuietHours =
            schedMinutes >= startMinutes || schedMinutes < endMinutes;
      }

      if (inQuietHours) {
        // Postpone notification to exactly when quiet hours end
        var shifted = tz.TZDateTime(
          tz.local,
          scheduled.year,
          scheduled.month,
          scheduled.day,
          endH,
          endM,
        );
        // If scheduled time was already >= startMinutes on an overnight window,
        // quiet end is on the NEXT calendar day.
        if (startMinutes > endMinutes && schedMinutes >= startMinutes) {
          shifted = tz.TZDateTime(
            tz.local,
            shifted.year,
            shifted.month,
            shifted.day + 1,
            endH,
            endM,
          );
        } else if (shifted.isBefore(localNow)) {
          shifted = tz.TZDateTime(
            tz.local,
            shifted.year,
            shifted.month,
            shifted.day + 1,
            endH,
            endM,
          );
        }
        scheduled = shifted;
      }
    }

    return scheduled;
  }
}

class _StaleNotificationRequest implements Exception {
  const _StaleNotificationRequest();
}
