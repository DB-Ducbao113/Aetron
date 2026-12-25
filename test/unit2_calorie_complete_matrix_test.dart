import 'dart:convert';
import 'dart:io';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_your_week_bento.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Rows extends WorkoutList {
  _Rows([this.supplied]);
  final List<WorkoutSession>? supplied;
  @override
  Future<List<WorkoutSession>> build() async {
    if (supplied != null) return supplied!;
    final now = DateTime.now();
    return [
      WorkoutSession(
        id: 'one',
        userId: 'owner',
        activityType: 'walking',
        startedAt: now,
        endedAt: now,
        createdAt: now,
        durationSec: 60,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 0,
        mode: 'indoor',
      ),
    ];
  }
}

class _Language extends AppLanguageNotifier {
  _Language(AppLanguage language) {
    state = language;
  }
}

class _Goal extends UserGoalNotifier {
  _Goal(UserGoal goal) : super(null) {
    state = AsyncValue.data(goal);
  }
}

void main() {
  for (final lang in AppLanguage.values) {
    for (final screen in [false, true]) {
      testWidgets('mixed sub-one and missing ${lang.name} screen=$screen', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        try {
          final vi = lang == AppLanguage.vi;
          if (screen) {
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: lang.name,
            });
            final path =
                '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial/row.json';
            final original = WorkoutSessionModel.fromJson(
              jsonDecode(File(path).readAsStringSync()),
            ).toEntity();
            final meta =
                jsonDecode(original.routeMatchMetricsJson)
                    as Map<String, dynamic>;
            final coverage = meta['coverage'] as Map<String, dynamic>;
            (coverage['metric_availability']
                    as Map<String, dynamic>)['calories'] =
                'partial_estimate';
            coverage['energy_basis'] = 'gross_compendium_2024_1kcal_per_kg_h';
            coverage['met_code_used'] = '17152';
            coverage['met_value_used'] = 2.8;
            final now = DateTime.now();
            final available = original.copyWith(
              id: 'sub-one',
              startedAt: now,
              endedAt: now.add(const Duration(seconds: 61)),
              caloriesKcal: 0.239,
              routeMatchMetricsJson: jsonEncode(meta),
            );
            final missing = available.copyWith(
              id: 'missing',
              routeMatchMetricsJson: '{bad',
            );
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  appLanguageProvider.overrideWith((ref) => _Language(lang)),
                  appConnectionProvider.overrideWith(
                    (ref) => Stream.value(true),
                  ),
                  metricUnitsPreferenceProvider.overrideWith(
                    (ref) async => true,
                  ),
                  workoutListProvider.overrideWith(
                    () => _Rows([available, missing]),
                  ),
                ],
                child: MaterialApp(
                  theme: KineticTheme.darkTheme,
                  home: const CalendarScreen(),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
          } else {
            await tester.pumpWidget(
              MaterialApp(
                theme: KineticTheme.darkTheme,
                home: Scaffold(
                  body: KineticHistoryTelemetryBento(
                    currentLang: lang,
                    useMetricUnits: true,
                    summary: const HistorySummaryData(
                      workouts: 2,
                      distanceKm: 1,
                      durationSec: 60,
                      calories: 0,
                      caloriesEstimated: true,
                      missingCalorieWorkouts: 1,
                      subOneCalorieWorkouts: 1,
                      singleWorkoutLessThanOne: true,
                      steps: 0,
                    ),
                  ),
                ),
              ),
            );
          }
          expect(find.text('<1 kcal'), findsWidgets);
          expect(
            find.text(
              vi
                  ? 'Tổng một phần · 1 chưa có dữ liệu · gồm 1 buổi <1 kcal'
                  : 'Partial total · 1 unavailable · includes 1 workout <1 kcal',
            ),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(
              vi
                  ? 'Tổng calo: dưới 1 kilocalo. Tổng một phần, 1 chưa có dữ liệu, gồm 1 buổi dưới 1 kilocalo'
                  : 'Total calories: less than 1 kilocalorie. Partial total, 1 unavailable, includes 1 workout less than 1 kilocalorie',
            ),
            findsOneWidget,
          );
        } finally {
          handle.dispose();
        }
      });
    }
  }
  for (final lang in AppLanguage.values) {
    testWidgets('mixed history subtotal ${lang.name}', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: KineticHistoryTelemetryBento(
                currentLang: lang,
                useMetricUnits: true,
                summary: const HistorySummaryData(
                  workouts: 2,
                  distanceKm: 1,
                  durationSec: 60,
                  calories: 4,
                  caloriesEstimated: true,
                  missingCalorieWorkouts: 1,
                  steps: 0,
                ),
              ),
            ),
          ),
        );
        expect(find.text('4 kcal'), findsOneWidget);
        expect(
          find.text(
            lang == AppLanguage.vi
                ? 'Tổng một phần · 1 chưa có dữ liệu'
                : 'Partial total · 1 unavailable',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            lang == AppLanguage.vi
                ? 'Tổng calo: 4 kilocalo. Tổng một phần, 1 chưa có dữ liệu'
                : 'Total calories: 4 kilocalories. Partial total, 1 unavailable',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
    testWidgets('multi sub-one is rounded subtotal ${lang.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: KineticHistoryTelemetryBento(
              currentLang: lang,
              useMetricUnits: true,
              summary: const HistorySummaryData(
                workouts: 2,
                distanceKm: 1,
                durationSec: 60,
                calories: 0,
                caloriesEstimated: true,
                subOneCalorieWorkouts: 2,
                steps: 0,
              ),
            ),
          ),
        ),
      );
      expect(find.text('0 kcal'), findsOneWidget);
      expect(find.text('<1 kcal'), findsNothing);
      expect(
        find.text(
          lang == AppLanguage.vi
              ? 'Tổng một phần · gồm 2 buổi <1 kcal'
              : 'Partial total · includes 2 workouts <1 kcal',
        ),
        findsOneWidget,
      );
    });
  }
  testWidgets('one English workout', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: KineticHistoryTelemetryBento(
            currentLang: AppLanguage.en,
            useMetricUnits: true,
            summary: const HistorySummaryData(
              workouts: 1,
              distanceKm: 1,
              durationSec: 60,
              calories: 0,
              caloriesEstimated: true,
              subOneCalorieWorkouts: 1,
              steps: 0,
            ),
          ),
        ),
      ),
    );
    expect(find.text('1 workout'), findsOneWidget);
    expect(
      find.text('Partial total · includes 1 workout <1 kcal'),
      findsOneWidget,
    );
  });
  testWidgets('Vietnamese weekly header wraps at 320 and 200 percent', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 1000),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: KineticYourWeekBento(
                weeklyDistanceKm: 0,
                workoutCount: 2,
                targetDistanceKm: 30,
                dateRangeText: 'Tuần này',
                isVi: true,
                goalUnit: 'kcal',
                goalCurrent: 8,
                goalTarget: 500,
                includesPartialEstimates: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Gồm ước tính một phần'), findsOneWidget);
  });
  for (final lang in AppLanguage.values) {
    testWidgets('HomeScreen sums two rounded partial workouts ${lang.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: lang.name});
      final path =
          '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial/row.json';
      final row =
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
      final original = WorkoutSessionModel.fromJson(row).toEntity();
      final meta =
          jsonDecode(original.routeMatchMetricsJson) as Map<String, dynamic>;
      final coverage = meta['coverage'] as Map<String, dynamic>;
      (coverage['metric_availability'] as Map<String, dynamic>)['calories'] =
          'partial_estimate';
      coverage['energy_basis'] = 'gross_compendium_2024_1kcal_per_kg_h';
      coverage['met_code_used'] = '17152';
      coverage['met_value_used'] = 2.8;
      meta['achievement_eligibility'] = {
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
            'distance_km': original.distanceKm,
            'duration_sec': original.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      final now = DateTime(2026, 12, 22, 12);
      final first = original.copyWith(
        id: 'first',
        startedAt: now,
        endedAt: now.add(const Duration(seconds: 61)),
        caloriesKcal: 3.5853,
        routeMatchMetricsJson: jsonEncode(meta),
      );
      final second = first.copyWith(id: 'second');
      final goal = UserGoal(
        id: 'goal',
        userId: first.userId,
        goalType: GoalType.calories,
        targetValue: 500,
        period: GoalPeriod.weekly,
        createdAt: now,
        updatedAt: now,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarNowProvider.overrideWithValue(() => now),
            currentUserIdProvider.overrideWithValue(first.userId),
            appLanguageProvider.overrideWith((ref) => _Language(lang)),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutListProvider.overrideWith(() => _Rows([first, second])),
            recoverableInterruptedSessionProvider.overrideWith(
              (ref) async => null,
            ),
            userGoalProvider.overrideWith((ref) => _Goal(goal)),
            currentAvatarDisplayProvider.overrideWithValue(
              const AvatarDisplayState(),
            ),
            streakProvider.overrideWithValue(
              const StreakData(currentStreak: 1, longestStreak: 1),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const HomeScreen(showMapTiles: false),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      final bento = tester.widget<KineticYourWeekBento>(
        find.byType(KineticYourWeekBento),
      );
      expect(bento.goalCurrent, 8);
      expect(bento.includesPartialEstimates, isTrue);
      expect(
        find.textContaining(
          lang == AppLanguage.vi
              ? 'Gồm ước tính một phần'
              : 'Includes partial estimates',
        ),
        findsOneWidget,
      );
    });
  }
  for (final lang in AppLanguage.values) {
    testWidgets('CalendarScreen mixed supported and unavailable ${lang.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: lang.name});
      final now = DateTime.now();
      final available = WorkoutSession(
        id: 'available',
        userId: 'owner',
        activityType: 'walking',
        startedAt: now,
        endedAt: now,
        createdAt: now,
        durationSec: 60,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 4,
        mode: 'indoor',
      );
      final missing = available.copyWith(
        id: 'missing',
        routeMatchMetricsJson: '{bad',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith((ref) => _Language(lang)),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutListProvider.overrideWith(() => _Rows([available, missing])),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final bento = tester.widget<KineticHistoryTelemetryBento>(
        find.byType(KineticHistoryTelemetryBento),
      );
      expect(bento.summary.calories, 4);
      expect(bento.summary.missingCalorieWorkouts, 1);
      expect(
        find.text(
          lang == AppLanguage.vi
              ? 'Tổng một phần · 1 chưa có dữ liệu'
              : 'Partial total · 1 unavailable',
        ),
        findsOneWidget,
      );
    });
  }
  for (final lang in AppLanguage.values) {
    for (final kind in ['unavailable', 'single', 'multi']) {
      testWidgets('analytics $kind ${lang.name}', (tester) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: lang.name,
        });
        final handle = tester.ensureSemantics();
        try {
          final progress = kind == 'unavailable'
              ? const GoalProgress(
                  current: 0,
                  target: 500,
                  unit: 'kcal',
                  available: false,
                )
              : GoalProgress(
                  current: 0,
                  target: 500,
                  unit: 'kcal',
                  includesPartialEstimates: true,
                  singleWorkoutLessThanOne: kind == 'single',
                  subOneCalorieWorkouts: kind == 'single' ? 1 : 2,
                );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appLanguageProvider.overrideWith((ref) => _Language(lang)),
                appConnectionProvider.overrideWith((ref) => Stream.value(true)),
                metricUnitsPreferenceProvider.overrideWith((ref) async => true),
                goalProgressProvider.overrideWithValue(progress),
                workoutListProvider.overrideWith(() => _Rows()),
              ],
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                home: const StatsScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          final value = kind == 'unavailable'
              ? '— / 500 kcal'
              : kind == 'single'
              ? '<1 / 500 kcal'
              : '0 / 500 kcal';
          expect(find.text(value), findsOneWidget);
          final qualifier = progress.calorieQualifier(
            isVi: lang == AppLanguage.vi,
          )!;
          expect(find.text(qualifier), findsOneWidget);
          expect(
            find.bySemanticsLabel(
              progress.calorieSemantics(
                isVi: lang == AppLanguage.vi,
                heading: AppTranslations.get('goal_progress', lang),
              ),
            ),
            findsOneWidget,
          );
          if (kind == 'unavailable') expect(find.text('—'), findsNWidgets(2));
        } finally {
          handle.dispose();
        }
      });
    }
  }
  test('goal sub-one and unavailable labels', () {
    const single = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      singleWorkoutLessThanOne: true,
      includesPartialEstimates: true,
    );
    const multi = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      subOneCalorieWorkouts: 2,
      includesPartialEstimates: true,
    );
    const missing = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      available: false,
    );
    expect(single.currentLabel, '<1');
    expect(multi.currentLabel, '0');
    expect(
      multi.calorieQualifier(isVi: false),
      'Includes partial estimates & 2 workouts <1 kcal',
    );
    expect(missing.calorieQualifier(isVi: true), 'Chưa có dữ liệu calo');
  });
}
