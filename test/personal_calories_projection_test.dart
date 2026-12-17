import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_weekly_goal_section.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_goal_progress_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'f2_share_dates_notifications_fixes_test.dart' as fixture;

final day = DateTime(2026, 12, 16);

class _Workouts extends WorkoutList {
  _Workouts(this.rows);
  final List<WorkoutSession> rows;
  @override
  Future<List<WorkoutSession>> build() async => rows;
}

class _Goal extends UserGoalNotifier {
  _Goal(GoalPeriod period) : super(null) {
    state = AsyncData(
      UserGoal(
        id: 'goal',
        userId: 'owner',
        goalType: GoalType.calories,
        targetValue: 100,
        period: period,
        createdAt: day,
        updatedAt: day,
      ),
    );
  }
}

Map<String, dynamic> metadata({bool credit = false, String status = 'valid'}) =>
    {
      'achievement_eligibility': {
        'version': 1,
        'authority': 'server',
        'status': status,
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': credit,
            'workout': true,
            'personal_records': false,
            'distance_km': 0.05,
            'duration_sec': 60,
            'steps_count': null,
            'calories_kcal': credit ? 7 : null,
          },
        },
      },
      'coverage': fixture
          .coverage(MetricAvailabilityStatus.partialEstimate)
          .toJson(),
      'calorie_scope': 'supported_gps_edges_only',
      'calorie_supported_gps_distance_m': 30.0,
      'calorie_supported_gps_moving_ms': 30000,
      'step_distance_m': 0.0,
      'adaptive_tracking': {'calories_available': true},
    };
WorkoutSession workout({
  String id = 'one',
  String owner = 'owner',
  Map<String, dynamic>? audit,
  DateTime? date,
  double kcal = 7,
}) => WorkoutSession(
  id: id,
  userId: owner,
  activityType: 'walking',
  startedAt: date ?? day,
  endedAt: (date ?? day).add(const Duration(minutes: 1)),
  createdAt: date ?? day,
  durationSec: 60,
  movingTimeSec: 30,
  distanceKm: 0.05,
  steps: 40,
  avgSpeedKmh: 3,
  caloriesKcal: kcal,
  mode: 'outdoor',
  routeMatchMetricsJson: jsonEncode(audit ?? metadata()),
);
Future<ProviderContainer> container(
  List<WorkoutSession> rows, {
  GoalPeriod period = GoalPeriod.weekly,
}) async {
  final c = ProviderContainer(
    overrides: [
      metricUnitsPreferenceProvider.overrideWith((_) async => true),
      workoutListProvider.overrideWith(() => _Workouts(rows)),
      localDateClockProvider.overrideWithValue(
        () => day.add(const Duration(hours: 12)),
      ),
      userGoalProvider.overrideWith((_) => _Goal(period)),
    ],
  );
  c.listen(workoutListProvider, (_, _) {});
  addTearDown(c.dispose);
  await c.read(workoutListProvider.future);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  test(
    'valid partial estimate reaches personal today week and goal without granting credit',
    () async {
      final row = workout();
      expect(row.measurementCoverage.isValid, isTrue);
      expect(row.displayCaloriesKcal, 7);
      expect(
        WorkoutEligibility.countsTowardMetric(
          row,
          FitnessCreditMetric.calories,
        ),
        isFalse,
      );
      final c = await container([row, row]);
      expect(c.read(todayStatsProvider).caloriesKcal, 7);
      expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 7);
      expect(c.read(goalProgressProvider)!.current, 7);
      expect(c.read(homeWeeklyHeroProvider).current, 7);
      expect(c.read(homeWeeklyStatsProvider).caloriesEstimated, isTrue);
      expect(c.read(goalProgressProvider)!.estimated, isTrue);
      expect(c.read(homeWeeklyHeroProvider).estimated, isTrue);
      expect(
        WorkoutEligibility.credited([
          row,
        ], metric: FitnessCreditMetric.calories),
        isEmpty,
      );
    },
  );
  for (final period in GoalPeriod.values) {
    test(
      'personal calorie ${period.name} respects local period and excludes future dates',
      () async {
        final c = await container([
          workout(),
          workout(id: 'old', date: DateTime(2026, 11, 30)),
          workout(id: 'future', date: day.add(const Duration(days: 1))),
        ], period: period);
        expect(c.read(goalProgressProvider)!.current, 7);
        expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 7);
      },
    );
  }
  test(
    'pending invalid unverified malformed and absent evidence are excluded',
    () async {
      final rows = [
        for (final status in ['pending', 'invalid', 'unverified', 'legacy'])
          workout(
            id: status,
            audit: metadata(status: status)..remove('coverage'),
          ),
        workout(id: 'missing', audit: metadata()..remove('coverage')),
        workout(
          id: 'unsupported',
          audit: metadata()..remove('calorie_supported_gps_moving_ms'),
        ),
        workout(
          id: 'future-version',
          audit: metadata()..['coverage'] = {'coverage_version': 2},
        ),
        workout(
          id: 'clock',
          audit: metadata()..['calorie_supported_gps_moving_ms'] = 40000,
        ),
      ];
      // Explicit legacy retains pre-existing grandfathered behavior.
      rows.removeWhere(
        (w) => WorkoutEligibility.status(w) == WorkoutEligibilityStatus.legacy,
      );
      final c = await container(rows);
      expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 0);
      expect(c.read(goalProgressProvider)!.current, 0);
    },
  );
  test(
    'conflicting duplicates and mixed owners cannot blend estimates',
    () async {
      final row = workout();
      final c = await container([row, workout(kcal: 8)]);
      expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 0);
      final mixed = await container([
        row,
        workout(id: 'other', owner: 'other'),
      ]);
      expect(mixed.read(homeWeeklyStatsProvider).weeklyCalories, 0);
    },
  );
  test('unavailable credited calories stay null while empty is zero', () async {
    final row = workout(
      audit: metadata(credit: true)..['coverage'] = {'coverage_version': 99},
    );
    final c = await container([row]);
    expect(c.read(homeWeeklyStatsProvider).weeklyCalories, isNull);
    expect(c.read(goalProgressProvider)!.available, isFalse);
    final empty = await container([]);
    expect(empty.read(homeWeeklyStatsProvider).weeklyCalories, 0);
    expect(empty.read(goalProgressProvider)!.available, isTrue);
  });

  test('mixed disjoint GPS/native partial estimate is personal only', () async {
    final m = metadata()..remove('calorie_scope');
    (m['coverage'] as Map)['moving_support_sources'] = [
      'gps_accepted_edge_ticks',
      'native_pedometer_gait',
    ];
    m['calorie_supported_gps_moving_ms'] = 20000;
    m['calorie_supported_step_moving_ms'] = 10000;
    m['calorie_supported_step_distance_m'] = 10.0;
    m['step_distance_m'] = 10.0;
    final row = workout(audit: m);
    expect(row.displayCaloriesKcal, 7);
    final c = await container([row]);
    expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 7);
    expect(c.read(goalProgressProvider)!.estimated, isTrue);
    expect(
      WorkoutEligibility.countsTowardMetric(row, FitnessCreditMetric.calories),
      isFalse,
    );
    final over = await container([
      workout(audit: m..['calorie_supported_step_moving_ms'] = 20000),
    ]);
    expect(over.read(homeWeeklyStatsProvider).weeklyCalories, 0);
  });
  test('full authorized calories and legacy credit remain available', () async {
    final full = workout(
      audit: metadata(credit: true)
        ..remove('coverage')
        ..remove('calorie_supported_gps_moving_ms'),
    );
    final legacy = workout(
      id: 'legacy',
      audit: metadata(status: 'legacy')..remove('coverage'),
    );
    final c = await container([full, full, legacy]);
    expect(c.read(todayStatsProvider).caloriesKcal, 14);
    expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 14);
    expect(c.read(goalProgressProvider)!.current, 14);
    expect(c.read(goalProgressProvider)!.estimated, isFalse);
  });
  test(
    'monthly total includes month start while weekly starts Monday',
    () async {
      final c = await container([
        workout(),
        workout(id: 'month-start', date: DateTime(2026, 12, 1)),
        workout(id: 'week-start', date: DateTime(2026, 12, 14)),
        workout(id: 'prior', date: DateTime(2026, 11, 30)),
      ], period: GoalPeriod.monthly);
      expect(c.read(goalProgressProvider)!.current, 21);
      expect(c.read(homeWeeklyStatsProvider).weeklyCalories, 14);
      expect(c.read(todayStatsProvider).caloriesKcal, 7);
    },
  );
  for (final lang in AppLanguage.values) {
    testWidgets(
      'actual Home weekly and analytics personal goal disclose estimate ${lang.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: lang.name,
        });
        final c = await container([workout()]);
        final vi = lang == AppLanguage.vi;
        await tester.runAsync(
          () => c.read(appLanguageProvider.notifier).setLanguage(lang),
        );
        Widget shell(Widget child) => UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [child, const Text('AETRON © — Private QA')],
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(shell(const HomeWeeklyGoalSection()));
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.textContaining(vi ? 'ước tính một phần' : 'partial estimate'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          shell(
            AnalyticsGoalProgressCard(
              progress: c.read(goalProgressProvider),
              currentLang: lang,
              goalPeriod: GoalPeriod.weekly,
            ),
          ),
        );
        await tester.pump();
        expect(
          find.textContaining(vi ? 'ước tính một phần' : 'partial estimate'),
          findsOneWidget,
        );
        expect(find.text('7 / 100 kcal'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        c.dispose();
        await tester.pump(Duration.zero);
      },
    );
  }
}
