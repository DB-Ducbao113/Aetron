import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_your_week_bento.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedWorkouts extends WorkoutList {
  _FixedWorkouts(this.workouts);

  final List<WorkoutSession> workouts;

  @override
  Future<List<WorkoutSession>> build() async => workouts;
}

class _FixedLanguage extends AppLanguageNotifier {
  _FixedLanguage(AppLanguage lang) {
    state = lang;
  }
}

class _FixedUserGoalNotifier extends UserGoalNotifier {
  _FixedUserGoalNotifier(UserGoal? goal) : super(null) {
    state = AsyncValue.data(goal);
  }
}

String _validCreditMetadata({
  required double distanceKm,
  required int durationSec,
}) => jsonEncode({
  'achievement_eligibility': {
    'version': 1,
    'authority': 'server',
    'status': 'valid',
    'evidence': {
      'credit_contract': {
        'version': 1,
        'distance': true,
        'duration': true,
        'steps': false,
        'calories': false,
        'workout': true,
        'personal_records': false,
        'distance_km': distanceKm,
        'duration_sec': durationSec,
        'steps_count': null,
        'calories_kcal': null,
      },
    },
  },
});

WorkoutSession _syntheticWorkout({
  required String id,
  required DateTime startedAt,
  required double distanceKm,
  int durationSec = 1800,
}) => WorkoutSession(
  id: id,
  userId: 'seam-synthetic-owner',
  activityType: 'running',
  startedAt: startedAt,
  endedAt: startedAt.add(Duration(seconds: durationSec)),
  createdAt: startedAt,
  durationSec: durationSec,
  distanceKm: distanceKm,
  steps: 0,
  avgSpeedKmh: 10.0,
  caloriesKcal: 0,
  mode: 'outdoor',
  routeMatchMetricsJson: _validCreditMetadata(
    distanceKm: distanceKm,
    durationSec: durationSec,
  ),
);

UserGoal _distanceGoal({required GoalPeriod period, double target = 20}) =>
    UserGoal(
      id: 'seam-goal-${period.name}',
      userId: 'seam-synthetic-owner',
      goalType: GoalType.distance,
      targetValue: target,
      period: period,
      createdAt: DateTime(2026, 11, 1),
      updatedAt: DateTime(2026, 11, 1),
    );

void main() {
  final fixedDec1Noon = DateTime(2026, 12, 1, 12, 0);
  final fixedDec1UtcNoon = DateTime.utc(2026, 12, 1, 12, 0);

  test(
    'todayStatsProvider uses calendarNowProvider local day and reacts to override updates',
    () async {
      // Dec 1 UTC 08:00, Nov 30 local 23:59, and Dec 2 local 00:01.
      final dec1Morning = _syntheticWorkout(
        id: 'w-dec1',
        startedAt: DateTime.utc(2026, 12, 1, 8, 0),
        distanceKm: 5.0,
      );
      final nov30Late = _syntheticWorkout(
        id: 'w-nov30',
        startedAt: DateTime(2026, 11, 30, 23, 59),
        distanceKm: 3.0,
      );
      final dec2Early = _syntheticWorkout(
        id: 'w-dec2',
        startedAt: DateTime(2026, 12, 2, 0, 1),
        distanceKm: 7.0,
      );

      final container = ProviderContainer(
        overrides: [
          calendarNowProvider.overrideWithValue(() => fixedDec1UtcNoon),
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([nov30Late, dec1Morning, dec2Early]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);

      final dec1Stats = container.read(todayStatsProvider);
      expect(dec1Stats.distanceKm, 5.0);
      expect(dec1Stats.workoutCount, 1);

      // Update override to Dec 2: ref.watch recomputes todayStatsProvider.
      container.updateOverrides([
        calendarNowProvider.overrideWithValue(() => DateTime(2026, 12, 2, 12)),
        workoutListProvider.overrideWith(
          () => _FixedWorkouts([nov30Late, dec1Morning, dec2Early]),
        ),
      ]);
      final dec2Stats = container.read(todayStatsProvider);
      expect(dec2Stats.distanceKm, 7.0);
      expect(dec2Stats.workoutCount, 1);
    },
  );

  test(
    'goalProgressProvider uses calendarNowProvider for weekly and monthly period starts',
    () async {
      // 2026-12-01 is Tuesday -> week starts Mon 2026-11-30; month starts 2026-12-01.
      final priorWeekSun = _syntheticWorkout(
        id: 'w-nov29',
        startedAt: DateTime(2026, 11, 29, 10, 0),
        distanceKm: 11.0,
      );
      final mondayThisWeek = _syntheticWorkout(
        id: 'w-nov30',
        startedAt: DateTime(2026, 11, 30, 10, 0),
        distanceKm: 4.0,
      );
      final tuesdayDec1 = _syntheticWorkout(
        id: 'w-dec1',
        startedAt: DateTime(2026, 12, 1, 8, 0),
        distanceKm: 6.0,
      );

      final weeklyContainer = ProviderContainer(
        overrides: [
          calendarNowProvider.overrideWithValue(() => fixedDec1Noon),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          userGoalProvider.overrideWith(
            (_) => _FixedUserGoalNotifier(_distanceGoal(period: GoalPeriod.weekly)),
          ),
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([priorWeekSun, mondayThisWeek, tuesdayDec1]),
          ),
        ],
      );
      addTearDown(weeklyContainer.dispose);
      await weeklyContainer.read(workoutListProvider.future);
      await weeklyContainer.read(metricUnitsPreferenceProvider.future);

      final weekly = weeklyContainer.read(goalProgressProvider);
      expect(weekly, isNotNull);
      // Includes Mon Nov 30 (4) + Tue Dec 1 (6), excludes Sun Nov 29 (11).
      expect(weekly!.current, 10.0);

      final monthlyContainer = ProviderContainer(
        overrides: [
          calendarNowProvider.overrideWithValue(() => fixedDec1Noon),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          userGoalProvider.overrideWith(
            (_) => _FixedUserGoalNotifier(_distanceGoal(period: GoalPeriod.monthly)),
          ),
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([priorWeekSun, mondayThisWeek, tuesdayDec1]),
          ),
        ],
      );
      addTearDown(monthlyContainer.dispose);
      await monthlyContainer.read(workoutListProvider.future);
      await monthlyContainer.read(metricUnitsPreferenceProvider.future);

      final monthly = monthlyContainer.read(goalProgressProvider);
      expect(monthly, isNotNull);
      // Monthly starts Dec 1: includes only Tue Dec 1 (6), excludes Nov 29 & Nov 30.
      expect(monthly!.current, 6.0);
    },
  );

  testWidgets(
    'HomeScreen uses calendarNowProvider for weekly stats window and date range',
    (tester) async {
      final priorWeekWorkout = _syntheticWorkout(
        id: 'home-nov29',
        startedAt: DateTime(2026, 11, 29, 9, 0),
        distanceKm: 13.0,
      );
      final dec1Workout = _syntheticWorkout(
        id: 'home-dec1',
        startedAt: DateTime(2026, 12, 1, 8, 0),
        distanceKm: 5.5,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarNowProvider.overrideWithValue(() => fixedDec1Noon),
            appLanguageProvider.overrideWith((_) => _FixedLanguage(AppLanguage.vi)),
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((_) async => true),
            currentUserIdProvider.overrideWithValue(null),
            workoutListProvider.overrideWith(
              () => _FixedWorkouts([priorWeekWorkout, dec1Workout]),
            ),
            recoverableInterruptedSessionProvider.overrideWith((_) async => null),
            userGoalProvider.overrideWith((_) => _FixedUserGoalNotifier(null)),
            currentAvatarDisplayProvider.overrideWithValue(
              const AvatarDisplayState(),
            ),
            streakProvider.overrideWithValue(
              const StreakData(currentStreak: 1, longestStreak: 1),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const HomeScreen(showMapTiles: false),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      final bento = tester.widget<KineticYourWeekBento>(
        find.byType(KineticYourWeekBento),
      );
      // Week of Tuesday 2026-12-01 is Monday 30/11 – Sunday 06/12.
      expect(bento.dateRangeText, '30/11 – 06/12');
      // Weekly total includes only Dec 1 (5.5 km), excluding Nov 29 (13.0 km).
      expect(bento.weeklyDistanceKm, 5.5);
      expect(bento.workoutCount, 1);
      expect(bento.activeWeekdays, const {2});
      expect(find.text('5.5'), findsOneWidget);
    },
  );

  testWidgets(
    'CalendarScreen filters week/month/year against calendarNowProvider and skips call on all',
    (tester) async {
      var calls = 0;
      final dec2Future = _syntheticWorkout(
        id: 'cal-dec2',
        startedAt: DateTime(2026, 12, 2, 10, 0),
        distanceKm: 9.0,
      );
      final dec1 = _syntheticWorkout(
        id: 'cal-dec1',
        startedAt: DateTime(2026, 12, 1, 8, 0),
        distanceKm: 4.0,
      );
      final nov15 = _syntheticWorkout(
        id: 'cal-nov15',
        startedAt: DateTime(2026, 11, 15, 8, 0),
        distanceKm: 6.0,
      );
      final jan10 = _syntheticWorkout(
        id: 'cal-jan10',
        startedAt: DateTime(2026, 1, 10, 8, 0),
        distanceKm: 8.0,
      );
      final old2024 = _syntheticWorkout(
        id: 'cal-2024',
        startedAt: DateTime(2024, 6, 1, 8, 0),
        distanceKm: 12.0,
      );

      final container = ProviderContainer(
        overrides: [
          calendarNowProvider.overrideWithValue(() {
            calls++;
            return fixedDec1Noon;
          }),
          appLanguageProvider.overrideWith((_) => _FixedLanguage(AppLanguage.vi)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([dec2Future, dec1, nov15, jan10, old2024]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // HistoryRange.all returns all 5 workouts without invoking calendarNow.
      expect(find.text('5 buổi'), findsOneWidget);
      expect(calls, 0);

      // Week (<= 7d, not after Dec 1): only dec1.
      container.read(historyRangeProvider.notifier).state = HistoryRange.week;
      await tester.pumpAndSettle();
      expect(find.text('1 buổi'), findsOneWidget);
      expect(calls, greaterThanOrEqualTo(1));

      // Month (<= 30d, not after Dec 1): dec1 + nov15.
      final callsAfterWeek = calls;
      container.read(historyRangeProvider.notifier).state = HistoryRange.month;
      await tester.pumpAndSettle();
      expect(find.text('2 buổi'), findsOneWidget);
      expect(calls, greaterThan(callsAfterWeek));

      // Year (<= 365d, not after Dec 1): dec1 + nov15 + jan10 (excludes dec2Future & old2024).
      final callsAfterMonth = calls;
      container.read(historyRangeProvider.notifier).state = HistoryRange.year;
      await tester.pumpAndSettle();
      expect(find.text('3 buổi'), findsOneWidget);
      expect(calls, greaterThan(callsAfterMonth));
    },
  );
}
