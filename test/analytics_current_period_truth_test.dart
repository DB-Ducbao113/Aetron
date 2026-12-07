import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_performance_story_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/personal_records_trophy_wall.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Workouts extends WorkoutList {
  _Workouts(this.rows);
  final List<WorkoutSession> rows;

  @override
  Future<List<WorkoutSession>> build() async => rows;
}

class _English extends AppLanguageNotifier {
  _English() {
    state = AppLanguage.en;
  }
}

class _Vietnamese extends AppLanguageNotifier {
  _Vietnamese() {
    state = AppLanguage.vi;
  }
}

WorkoutSession _session(DateTime localDate, {String id = 'historical'}) =>
    WorkoutSession(
      id: id,
      userId: 'isolated-test-owner',
      activityType: 'running',
      startedAt: localDate,
      endedAt: localDate.add(const Duration(minutes: 20)),
      createdAt: localDate,
      durationSec: 1200,
      distanceKm: 4.0,
      steps: 2000,
      avgSpeedKmh: 12,
      caloriesKcal: 100,
      mode: 'outdoor',
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
    );

Future<void> _render(
  WidgetTester tester,
  TimePeriod period,
  List<WorkoutSession> sessions, {
  bool isVietnamese = false,
}) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appLanguageProvider.overrideWith(
          (ref) => isVietnamese ? _Vietnamese() : _English(),
        ),
        appConnectionProvider.overrideWith((ref) => Stream.value(true)),
        metricUnitsPreferenceProvider.overrideWith((ref) async => true),
        goalProgressProvider.overrideWithValue(null),
        selectedPeriodProvider.overrideWith((ref) => period),
        workoutListProvider.overrideWith(() => _Workouts(sessions)),
      ],
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const StatsScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {});

  testWidgets(
    'Vietnamese empty-period guidance must not say existing lifetime records are locked',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // The language notifier also loads persisted preferences asynchronously.
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
      await _render(tester, TimePeriod.week, [
        _session(DateTime(DateTime.now().year - 1, 5, 15, 8)),
      ], isVietnamese: true);
      expect(find.textContaining('Chưa có hoạt động'), findsOneWidget);
      expect(find.byType(PersonalRecordsTrophyWall), findsOneWidget);
      expect(find.textContaining('và kỷ lục cá nhân'), findsNothing);
    },
  );

  for (final period in TimePeriod.values) {
    testWidgets(
      '${period.name} empty current range never borrows an older workout',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final older = DateTime(DateTime.now().year - 1, 5, 15, 8);
        await _render(tester, period, [_session(older)]);
        expect(
          find.textContaining('No workouts in this period'),
          findsOneWidget,
          reason: 'This ${period.name} must reflect today, not a prior year',
        );
        expect(find.byType(KineticPerformanceStoryBento), findsNothing);
        expect(
          find.byType(PersonalRecordsTrophyWall),
          findsOneWidget,
          reason:
              'Lifetime Personal Bests must remain visible when only the current period is empty',
        );
        expect(
          find.text('Set your fitness goal'),
          findsOneWidget,
          reason: 'The goal CTA is independent of this period having workouts',
        );
      },
    );
  }

  testWidgets('year excludes future-dated workout within the same year', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final future = DateTime(now.year, 12, 31, 23, 59);
    if (!future.isAfter(now)) return;
    await _render(tester, TimePeriod.year, [_session(future)]);
    expect(find.textContaining('No workouts in this period'), findsOneWidget);
    expect(find.byType(KineticPerformanceStoryBento), findsNothing);
  });

  testWidgets('current workout is shown even with older and future entries', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    await _render(tester, TimePeriod.week, [
      _session(DateTime(now.year - 1, 5, 15, 8), id: 'old'),
      _session(now.subtract(const Duration(hours: 1)), id: 'current'),
      _session(now.add(const Duration(days: 14)), id: 'future'),
    ]);
    expect(find.byType(KineticPerformanceStoryBento), findsOneWidget);
    expect(find.textContaining('No workouts in this period'), findsNothing);
  });
}
