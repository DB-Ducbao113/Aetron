import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/daily_workout_list.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Language extends AppLanguageNotifier {
  _Language(AppLanguage language) {
    state = language;
  }
}

class _Workouts extends WorkoutList {
  _Workouts(this.sessions);
  final List<WorkoutSession> sessions;
  @override
  Future<List<WorkoutSession>> build() async => sessions;
}

String _coverage({required bool partial}) => jsonEncode({
  'coverage': {
    'coverage_version': 1,
    'elapsed_active_ms': 600000,
    'manual_paused_ms': 0,
    'supported_moving_ms': partial ? 200000 : 0,
    'confirmed_stationary_ms': 0,
    'unknown_active_ms': partial ? 400000 : 600000,
    'coverage_completeness': partial ? 'partial' : 'unavailable',
    'moving_availability': partial ? 'partial' : 'unavailable',
    'moving_support_sources': partial
        ? ['oak_estimated_positive_intervals']
        : ['none'],
    'stationary_evidence_basis': 'none',
    'clock_basis': {
      'elapsed_clock': 'monotonic_stopwatch',
      'capture_clock_mapping': 'compatible_utc_wall',
      'wall_clock_reversal_observed': false,
    },
    'distance_time_alignment': 'unaligned_partial_or_aggregate',
    'metric_availability': {
      'distance': 'available',
      'avg_speed': 'available',
      'avg_pace': 'available',
      'moving_speed': 'unavailable',
      'moving_pace': 'unavailable',
      'cadence': 'unavailable',
      'calories': partial ? 'partial_estimate' : 'unavailable',
      'max_speed': 'unavailable',
    },
    'weight_kg_used': partial ? 70.0 : 60.0,
    'weight_provenance': partial ? 'user_profile' : 'default_fallback_60kg',
    'energy_basis': partial
        ? 'gross_compendium_2024_1kcal_per_kg_h'
        : 'unavailable',
    'met_code_used': partial ? '17190' : null,
    'met_value_used': partial ? 3.8 : null,
  },
});

WorkoutSession _workout(String id, bool partial) {
  final now = DateTime.now();
  return WorkoutSession(
    id: id,
    userId: 'fixture',
    activityType: partial ? 'walking' : 'running',
    startedAt: now.subtract(Duration(minutes: partial ? 10 : 30)),
    endedAt: now,
    durationSec: 600,
    movingTimeSec: partial ? 200 : 0,
    distanceKm: partial ? 1.0 : 2.0,
    steps: 500,
    avgSpeedKmh: 6,
    caloriesKcal: partial ? 0.2 : 0,
    mode: 'outdoor',
    createdAt: now,
    routeMatchMetricsJson: _coverage(partial: partial),
  );
}

void main() {
  testWidgets(
    'large History selectors reveal keyboard focus without selection',
    (tester) async {
      final previous = FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy = previous);
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(640, 1600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.vi)),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          workoutListProvider.overrideWith(
            () => _Workouts([
              _workout('partial', true),
              _workout('unavailable', false),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focus = find.byKey(const ValueKey('kinetic-selection-focus'));
        expect(focus, findsOneWidget);
        expect(
          const Rect.fromLTWH(0, 0, 320, 800).contains(tester.getCenter(focus)),
          isTrue,
        );
        expect(container.read(historyRangeProvider), HistoryRange.all);
        expect(container.read(historyActivityFilterProvider), 'all');
      }
    },
  );
  for (final width in [320.0, 390.0]) {
    for (final direction in TextDirection.values) {
      for (final language in AppLanguage.values) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('History $width $direction $language ${scale}x', (
            tester,
          ) async {
            tester.view.devicePixelRatio = 2;
            tester.view.physicalSize = Size(width * 2, 1600);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final partial = _workout('partial', true);
            final unavailable = _workout('unavailable', false);
            expect(partial.displayCaloriesKcal, 0.2);
            expect(unavailable.displayCaloriesKcal, isNull);
            final workouts = _Workouts([partial, unavailable]);
            final container = ProviderContainer(
              overrides: [
                appLanguageProvider.overrideWith((_) => _Language(language)),
                appConnectionProvider.overrideWith((_) => Stream.value(true)),
                metricUnitsPreferenceProvider.overrideWith((_) async => true),
                workoutListProvider.overrideWith(() => workouts),
              ],
            );
            addTearDown(container.dispose);
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  theme: KineticTheme.lightTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: Directionality(
                      textDirection: direction,
                      child: child!,
                    ),
                  ),
                  home: const CalendarScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final header = language == AppLanguage.vi
                ? 'Tổng quan giai đoạn'
                : 'Period telemetry matrix';
            final filter = language == AppLanguage.vi
                ? 'Lọc theo môn'
                : 'Filter by sport';
            expect(find.text(header), findsOneWidget);
            expect(find.text(filter), findsOneWidget);
            final telemetry = find.byType(KineticHistoryTelemetryBento);
            expect(
              find.descendant(
                of: telemetry,
                matching: find.text(
                  language == AppLanguage.vi ? '2 hoạt động' : '2 workouts',
                ),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: telemetry,
                matching: find.text('<1 kcal'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: telemetry,
                matching: find.text(
                  language == AppLanguage.vi
                      ? 'Tổng một phần · 1 chưa có dữ liệu · gồm 1 buổi <1 kcal'
                      : 'Partial total · 1 unavailable · includes 1 workout <1 kcal',
                ),
              ),
              findsOneWidget,
            );
            final headerWidget = tester.widget<Text>(find.text(header));
            expect(headerWidget.overflow, isNot(TextOverflow.ellipsis));
            expect(
              MediaQuery.textScalerOf(tester.element(telemetry)).scale(1),
              scale,
            );
            await tester.scrollUntilVisible(
              find.byType(DailyWorkoutList),
              220,
              scrollable: find
                  .descendant(
                    of: find.byType(CalendarScreen),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.pumpAndSettle();
            expect(find.byType(KineticWorkoutHistoryCard), findsNWidgets(2));
            expect(find.text('1.00'), findsOneWidget);
            expect(find.text('2.00'), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  for (final language in AppLanguage.values) {
    testWidgets(
      'partial and unavailable disclosures plus card navigation $language',
      (tester) async {
        final partial = _workout('partial', true);
        final unavailable = _workout('unavailable', false);
        final workouts = _Workouts([partial, unavailable]);
        final container = ProviderContainer(
          overrides: [
            appLanguageProvider.overrideWith((_) => _Language(language)),
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((_) async => true),
            workoutListProvider.overrideWith(() => workouts),
            workoutProvider('partial').overrideWith((ref) async => partial),
            workoutRoutePresentationProvider('partial').overrideWith(
              (ref) async => const WorkoutRoutePresentation(
                routePoints: [],
                routeSegments: [],
                source: 'empty',
                matchStatus: 'none',
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: KineticTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: KineticWorkoutHistoryCard(
                    workout: partial,
                    useMetricUnits: true,
                    currentLang: language,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byType(KineticWorkoutHistoryCard));
        await tester.pumpAndSettle();
        final details = tester.widget<WorkoutDetailsScreen>(
          find.byType(WorkoutDetailsScreen),
        );
        expect(details.workoutId, 'partial');
        expect(details.initialWorkout, partial);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: KineticDetailsTelemetryListCard(
                  workout: partial,
                  useMetricUnits: true,
                  currentLang: language,
                ),
              ),
            ),
          ),
        );
        expect(find.text('<1 kcal'), findsWidgets);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: KineticDetailsTelemetryListCard(
                  workout: unavailable,
                  useMetricUnits: true,
                  currentLang: language,
                ),
              ),
            ),
          ),
        );
        expect(find.text('--'), findsWidgets);
        expect(find.text('0 kcal'), findsNothing);
      },
    );
  }
}
