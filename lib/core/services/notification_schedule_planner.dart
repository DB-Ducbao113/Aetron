import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:timezone/timezone.dart' as tz;

/// Pure time-window and goal-progress calculations shared by notification scheduling.
final class NotificationSchedulePlanner {
  const NotificationSchedulePlanner._();

  static ({int hour, int minute}) parseHourMinute(
    String value, {
    required int fallbackHour,
    int fallbackMinute = 0,
  }) {
    final parts = value.split(':');
    final hour = parts.isNotEmpty
        ? (int.tryParse(parts[0]) ?? fallbackHour)
        : fallbackHour;
    final minute = parts.length > 1
        ? (int.tryParse(parts[1]) ?? fallbackMinute)
        : fallbackMinute;
    return (hour: hour, minute: minute);
  }

  static (double?, double) calculateGoalProgress(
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

  static String goalUnitLabel(GoalType type, bool useMetric) {
    switch (type) {
      case GoalType.distance:
        return useMetric ? 'km' : 'mi';
      case GoalType.workouts:
        return 'workouts';
      case GoalType.calories:
        return 'kcal';
    }
  }

  static tz.TZDateTime computeNextDate({
    required int hour,
    required int minute,
    required bool quietHoursEnabled,
    required String quietStart,
    required String quietEnd,
    required DateTime now,
  }) {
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
      final start = parseHourMinute(quietStart, fallbackHour: 22);
      final end = parseHourMinute(quietEnd, fallbackHour: 7);

      final schedMinutes = scheduled.hour * 60 + scheduled.minute;
      final startMinutes = start.hour * 60 + start.minute;
      final endMinutes = end.hour * 60 + end.minute;

      final bool inQuietHours = startMinutes <= endMinutes
          ? schedMinutes >= startMinutes && schedMinutes < endMinutes
          : schedMinutes >= startMinutes || schedMinutes < endMinutes;

      if (inQuietHours) {
        var shifted = tz.TZDateTime(
          tz.local,
          scheduled.year,
          scheduled.month,
          scheduled.day,
          end.hour,
          end.minute,
        );
        if (startMinutes > endMinutes && schedMinutes >= startMinutes) {
          shifted = tz.TZDateTime(
            tz.local,
            shifted.year,
            shifted.month,
            shifted.day + 1,
            end.hour,
            end.minute,
          );
        } else if (shifted.isBefore(localNow)) {
          shifted = tz.TZDateTime(
            tz.local,
            shifted.year,
            shifted.month,
            shifted.day + 1,
            end.hour,
            end.minute,
          );
        }
        scheduled = shifted;
      }
    }

    return scheduled;
  }
}
