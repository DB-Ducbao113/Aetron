import 'package:fitness_exercise_application/core/services/notification_schedule_planner.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
  });

  group('NotificationSchedulePlanner.parseHourMinute', () {
    test('parses valid HH:MM strings', () {
      expect(
        NotificationSchedulePlanner.parseHourMinute('08:30', fallbackHour: 9),
        (hour: 8, minute: 30),
      );
    });

    test('falls back safely on malformed or missing minute strings', () {
      expect(
        NotificationSchedulePlanner.parseHourMinute(
          'bad',
          fallbackHour: 8,
          fallbackMinute: 15,
        ),
        (hour: 8, minute: 15),
      );
      expect(
        NotificationSchedulePlanner.parseHourMinute('19', fallbackHour: 8),
        (hour: 19, minute: 0),
      );
    });
  });

  group('NotificationSchedulePlanner.computeNextDate', () {
    test(
      'postpones overnight quiet-hours schedules to quiet-hours end next day',
      () {
        final now = DateTime.utc(2026, 12, 14, 21, 0);
        final scheduled = NotificationSchedulePlanner.computeNextDate(
          hour: 23,
          minute: 15,
          quietHoursEnabled: true,
          quietStart: '22:00',
          quietEnd: '07:00',
          now: now,
        );
        expect(scheduled.year, 2026);
        expect(scheduled.month, 12);
        expect(scheduled.day, 15);
        expect(scheduled.hour, 7);
        expect(scheduled.minute, 0);
      },
    );

    test('postpones same-day quiet-hours schedules to quiet-hours end', () {
      final now = DateTime.utc(2026, 12, 14, 11, 0);
      final scheduled = NotificationSchedulePlanner.computeNextDate(
        hour: 12,
        minute: 30,
        quietHoursEnabled: true,
        quietStart: '12:00',
        quietEnd: '13:30',
        now: now,
      );
      expect(scheduled.day, 14);
      expect(scheduled.hour, 13);
      expect(scheduled.minute, 30);
    });
  });

  group('NotificationSchedulePlanner.goalUnitLabel', () {
    test('formats metric and imperial units accurately', () {
      expect(
        NotificationSchedulePlanner.goalUnitLabel(GoalType.distance, true),
        'km',
      );
      expect(
        NotificationSchedulePlanner.goalUnitLabel(GoalType.distance, false),
        'mi',
      );
      expect(
        NotificationSchedulePlanner.goalUnitLabel(GoalType.workouts, true),
        'workouts',
      );
      expect(
        NotificationSchedulePlanner.goalUnitLabel(GoalType.calories, true),
        'kcal',
      );
    });
  });
}
