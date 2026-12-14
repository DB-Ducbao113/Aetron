import 'dart:convert';
import 'package:fitness_exercise_application/features/home/presentation/widgets/recent_workout_item.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_models.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';

import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_eval_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedWorkouts extends WorkoutList {
  _FixedWorkouts(this.workouts);

  final List<WorkoutSession> workouts;

  @override
  Future<List<WorkoutSession>> build() async => workouts;
}

void main() {
  independentFeatureCreditTests();
  test(
    'TodayStats counts bound metrics without unverified recorded totals',
    () async {
      final now = DateTime.now();
      WorkoutSession saved({
        required String id,
        required double distanceKm,
        required int durationSec,
        required int steps,
        required double caloriesKcal,
        required String metadata,
      }) => WorkoutSession(
        id: id,
        userId: 'today-owner',
        activityType: 'running',
        startedAt: now,
        endedAt: now.add(Duration(seconds: durationSec)),
        createdAt: now,
        durationSec: durationSec,
        distanceKm: distanceKm,
        steps: steps,
        avgSpeedKmh: 200,
        caloriesKcal: caloriesKcal,
        mode: 'outdoor',
        routeMatchMetricsJson: metadata,
      );

      final verified = saved(
        id: 'verified',
        distanceKm: 5,
        durationSec: 1800,
        steps: 10000,
        caloriesKcal: 900,
        metadata: jsonEncode({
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
                'distance_km': 5,
                'duration_sec': 1800,
                'steps_count': null,
                'calories_kcal': null,
              },
            },
          },
        }),
      );
      final unverified = saved(
        id: 'unverified',
        distanceKm: 900,
        durationSec: 36000,
        steps: 100000,
        caloriesKcal: 100000,
        metadata: jsonEncode({
          'achievement_eligibility': {
            'version': 1,
            'authority': 'server',
            'status': 'unverified',
          },
        }),
      );
      final container = ProviderContainer(
        overrides: [
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([verified, unverified]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);

      final stats = container.read(todayStatsProvider);
      expect(stats.distanceKm, 5);
      expect(stats.durationSec, 1800);
      expect(stats.steps, 0);
      expect(stats.caloriesKcal, 0);
      expect(stats.workoutCount, 1);
      expect(verified.distanceKm, 5);
      expect(unverified.distanceKm, 900);
    },
  );
}

WorkoutSession _creditedSession({String id = 'bound', bool duration = true}) {
  final now = DateTime.now();
  return WorkoutSession(
    id: id,
    userId: 'today-owner',
    activityType: 'running',
    startedAt: now,
    endedAt: now.add(const Duration(minutes: 30)),
    createdAt: now,
    durationSec: 1800,
    movingTimeSec: 30,
    distanceKm: 5,
    steps: 5000,
    avgSpeedKmh: 10,
    caloriesKcal: 900,
    mode: 'outdoor',
    routeMatchMetricsJson: jsonEncode({
      'achievement_eligibility': {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': duration,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': 5,
            'duration_sec': duration ? 1800 : null,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      },
    }),
  );
}

void independentFeatureCreditTests() {
  for (final segmentsOnly in [false, true]) {
    testWidgets(
      'recent map keeps isolated observations, segmentsOnly=$segmentsOnly',
      (tester) async {
        const segments = [
          [LatLng(10, 106)],
          [LatLng(10.01, 106.01)],
        ];
        final points = segmentsOnly ? <LatLng>[] : [segments.first.first];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workoutRoutePresentationProvider('bound').overrideWith(
                (ref) async => WorkoutRoutePresentation(
                  routePoints: points,
                  routeSegments: segmentsOnly ? segments : [],
                  source: 'filtered',
                  matchStatus: 'not_requested',
                ),
              ),
            ],
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: Scaffold(
                body: RecentWorkoutItem(
                  workout: _creditedSession(),
                  useMetricUnits: true,
                  isVi: false,
                  showMapTiles: false,
                  onTap: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final map = tester.widget<WorkoutRoutePreviewMap>(
          find.byType(WorkoutRoutePreviewMap),
        );
        expect(map.routePoints, points);
        expect(map.routeSegments, segmentsOnly ? segments : isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'activity mix uses distance and workout credit without duration or calories',
    () {
      final valid = _creditedSession(duration: false);
      final pending = valid.copyWith(
        id: 'pending',
        distanceKm: 900,
        routeMatchMetricsJson: '{}',
      );
      final segments = buildActivityMixSegments(
        workouts: [valid, pending],
        useMetricUnits: true,
        isVi: false,
        colors: KineticColors.dark,
      );
      expect(segments.first.distanceKm, 5);
      expect(segments.first.sessions, 1);
      expect(segments.first.displayPercent, 100);
    },
  );

  test(
    'weekly totals use independent credit and bound duration, with credited streak days',
    () async {
      final valid = _creditedSession();
      final pending = valid.copyWith(
        id: 'pending',
        distanceKm: 900,
        routeMatchMetricsJson: '{}',
      );
      final distanceOnly = _creditedSession(
        id: 'distance-only',
        duration: false,
      );
      final container = ProviderContainer(
        overrides: [
          workoutListProvider.overrideWith(
            () => _FixedWorkouts([valid, pending, distanceOnly]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);
      final stats = container.read(homeWeeklyStatsProvider);
      expect(stats.weeklyDistanceKm, 10);
      expect(stats.workoutCount, 2);
      expect(stats.weeklyWorkoutsDurationSec, 1800);
      expect(stats.weeklyCalories, 0);
      expect(container.read(homeStreakActiveDatesProvider).dates.length, 1);
      final snapshot = container.read(
        analyticsPeriodSnapshotProvider(TimePeriod.week),
      );
      expect(snapshot.filtered.map((w) => w.id), ['bound', 'distance-only']);
      expect(snapshot.comparison.currentDistanceKm, 10);
    },
  );

  test('pending-only week contributes no active dates or distance', () async {
    final pending = _creditedSession().copyWith(routeMatchMetricsJson: '{}');
    final container = ProviderContainer(
      overrides: [
        workoutListProvider.overrideWith(() => _FixedWorkouts([pending])),
      ],
    );
    addTearDown(container.dispose);
    await container.read(workoutListProvider.future);
    expect(container.read(homeStreakActiveDatesProvider).dates, isEmpty);
    expect(container.read(homeWeeklyStatsProvider).workoutCount, 0);
    expect(container.read(homeWeeklyStatsProvider).weeklyDistanceKm, 0);
  });

  test(
    'achievement cache invalidates eligibility changes for identical session id',
    () {
      final cache = AchievementEvaluationCache();
      final valid = _creditedSession();
      final rows = [valid];
      final first = cache.evaluateBadges(
        rows,
        const StreakData(currentStreak: 0, longestStreak: 0),
      );
      expect(first.totalDistanceKm, 5);
      expect(first.workoutCount, 1);
      rows[0] = valid.copyWith(routeMatchMetricsJson: '{}');
      final second = cache.evaluateBadges(
        rows,
        const StreakData(currentStreak: 0, longestStreak: 0),
      );
      expect(second.totalDistanceKm, 0);
      expect(second.workoutCount, 0);
      expect(identical(first, second), isFalse);
    },
  );

  test('story total and chart reject supplied uncredited totals', () {
    final valid = _creditedSession(duration: false);
    final pending = valid.copyWith(
      id: 'pending',
      distanceKm: 900,
      routeMatchMetricsJson: '{}',
    );
    final story = computeStoryBentoMetrics(
      workouts: [valid, pending],
      period: TimePeriod.week,
      currentDistanceKm: 905,
      previousDistanceKm: 0,
      useMetricUnits: true,
      isVi: false,
    );
    expect(story.safeCurrentDistanceKm, 5);
    expect(story.dayDistancesKm.reduce((a, b) => a + b), 5);
  });

  test('history keeps raw metrics and localized eligibility labels', () {
    final pending = _creditedSession().copyWith(routeMatchMetricsJson: '{}');
    final metrics = formatHistoryCardMetrics(
      workout: pending,
      useMetricUnits: true,
      currentLang: AppLanguage.en,
    );
    expect(metrics.distanceValue, '5.00');
    expect(metrics.semanticLabel, contains('Verification pending'));
    final valid = formatHistoryCardMetrics(
      workout: _creditedSession(),
      useMetricUnits: true,
      currentLang: AppLanguage.en,
    );
    expect(valid.semanticLabel, isNot(contains('Verification pending')));
  });
}
