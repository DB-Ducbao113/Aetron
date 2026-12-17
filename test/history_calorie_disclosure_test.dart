import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_master_scroll_pane.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_split_layout.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_workout_detail_preview.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Synthetic presentation fixtures; no calorie calculation or field data.
WorkoutSession _session({
  String id = 'synthetic-calorie',
  double kcal = 0,
  String status = 'partial_estimate',
  bool stationary = false,
  bool malformed = false,
}) {
  final partial = status == 'partial_estimate';
  final unavailable = status == 'unavailable';
  final moving = stationary || unavailable ? 0 : (partial ? 30000 : 60000);
  final start = DateTime.utc(2026, 1, 1);
  final coverage = <String, Object?>{
    'coverage_version': 1,
    'elapsed_active_ms': 60000,
    'manual_paused_ms': 0,
    'supported_moving_ms': moving,
    'confirmed_stationary_ms': stationary ? 60000 : 0,
    'unknown_active_ms': stationary ? 0 : 60000 - moving,
    'coverage_completeness': stationary
        ? 'confirmed_zero'
        : unavailable
        ? 'unavailable'
        : partial
        ? 'partial'
        : 'complete_positive',
    'moving_availability': stationary
        ? 'confirmed_zero'
        : unavailable
        ? 'unavailable'
        : partial
        ? 'partial'
        : 'complete',
    'moving_support_sources': [moving > 0 ? 'gps_accepted_edge_ticks' : 'none'],
    'stationary_evidence_basis': stationary
        ? 'gps_stationary_sensor_policy'
        : 'none',
    'clock_basis': {
      'elapsed_clock': 'monotonic_stopwatch',
      'capture_clock_mapping': 'compatible_utc_wall',
      'wall_clock_reversal_observed': false,
    },
    'distance_time_alignment': moving > 0
        ? (partial ? 'unaligned_partial_or_aggregate' : 'aligned_gps_edges')
        : 'not_applicable',
    'metric_availability': {
      'distance': 'available',
      'avg_speed': moving > 0 ? 'available' : 'unavailable',
      'avg_pace': moving > 0 ? 'available' : 'unavailable',
      'moving_speed': 'unavailable',
      'moving_pace': 'unavailable',
      'cadence': 'unavailable',
      'calories': status,
      'max_speed': 'unavailable',
    },
    'weight_kg_used': 70.0,
    'weight_provenance': 'user_profile',
    'energy_basis': unavailable
        ? 'unavailable'
        : 'gross_compendium_2024_1kcal_per_kg_h',
    'met_code_used': moving > 0 ? '17190' : null,
    'met_value_used': moving > 0 ? 3.8 : null,
  };
  return WorkoutSession(
    id: id,
    userId: 'synthetic-owner',
    activityType: 'walking',
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 1)),
    createdAt: start,
    durationSec: 60,
    movingTimeSec: moving ~/ 1000,
    distanceKm: stationary ? 0 : 0.05,
    steps: stationary ? 0 : 60,
    avgSpeedKmh: stationary ? 0 : 3,
    caloriesKcal: kcal,
    mode: 'outdoor',
    routeMatchMetricsJson: jsonEncode({
      'coverage': malformed ? 'invalid' : coverage,
    }),
  );
}

Widget _wrap(Widget child) => MaterialApp(
  theme: KineticTheme.darkTheme,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

// In-memory I/O boundary; the real WorkoutList and CalendarScreen stay active.
class _HistoryRepository extends Fake implements WorkoutRepository {
  _HistoryRepository(this.rows);
  final List<WorkoutSession> rows;
  int fetches = 0;
  @override
  Future<List<WorkoutSession>> getSessionsLocal(String userId) async =>
      List.of(rows);
  @override
  Future<List<WorkoutSession>> fetchSessionsRemote(String userId) async {
    fetches++;
    return List.of(rows);
  }

  @override
  Future<void> syncPendingData() async {}
  @override
  Future<void> syncFromCloud() async {}
  @override
  Future<void> replaceLocalCache(
    String userId,
    List<WorkoutSession> sessions,
  ) async {}
  @override
  Future<WorkoutSession?> getSessionById(String id) async =>
      rows.firstWhere((row) => row.id == id);
}

void main() {
  test(
    'summary retains known calories independently of missing rows and order',
    () {
      final known = _session(id: 'known', kcal: 4);
      final missing = _session(id: 'missing', kcal: 3, status: 'unavailable');
      final cache = HistoryCoverageCache();
      for (final rows in [
        [known, missing],
        [missing, known],
      ]) {
        final summary = cache.computeSummary(rows);
        expect(summary.calories, 4);
        expect(summary.missingCalorieWorkouts, 1);
        expect(summary.caloriesPartial, isTrue);
        expect(summary.caloriesEstimated, isTrue);
        expect(summary.workouts, 2);
        expect(summary.steps, 120);
        expect(summary.durationSec, 120);
      }
      expect(missing.caloriesKcal, 3);
      expect(cache.displayCalories(missing), isNull);
      expect(cache.computeSummary([missing]).calories, isNull);
      expect(cache.computeSummary([missing]).caloriesPartial, isFalse);
    },
  );

  test('summary preserves fractional kcal before formatting', () {
    final cache = HistoryCoverageCache();
    for (final status in ['available', 'partial_estimate']) {
      final first = _session(id: 'first', kcal: 0.6, status: status);
      final second = _session(id: 'second', kcal: 0.6, status: status);
      final one = cache.computeSummary([first]);
      final both = cache.computeSummary([first, second]);
      expect(one.calories, 0.6);
      expect(one.caloriesText, '<1 kcal');
      expect(both.calories, 1.2);
      expect(both.caloriesText, status == 'available' ? '1 kcal' : '~1 kcal');
    }
  });

  test(
    'true zero, missing data and rounded sub-one evidence remain distinct',
    () {
      final cache = HistoryCoverageCache();
      final zero = _session(id: 'zero', status: 'available', stationary: true);
      final missing = _session(id: 'missing', status: 'unavailable');
      final trueZero = cache.computeSummary([zero]);
      expect(trueZero.calories, 0);
      expect(trueZero.caloriesText, '0 kcal');
      expect(trueZero.caloriesPartial, isFalse);
      final mixedZero = cache.computeSummary([zero, missing]);
      expect(mixedZero.calories, 0);
      expect(mixedZero.caloriesText, '0 kcal');
      expect(mixedZero.caloriesPartial, isTrue);
      expect(mixedZero.missingCalorieWorkouts, 1);
      final fractional = _session(id: 'fractional', kcal: 0.25);
      expect(
        cache.computeSummary([fractional, fractional]).caloriesText,
        '<1 kcal',
      );
      expect(
        cache.computeSummary([fractional, _session()]).caloriesText,
        '>0 kcal',
      );
      expect(
        cache.computeSummary([_session(), zero, missing]).caloriesText,
        '>0 kcal',
      );
      for (final invalid in [
        _session(malformed: true),
        _session(kcal: -1),
        _session(kcal: double.nan),
        _session(kcal: double.infinity),
        _session(status: 'not_applicable'),
      ]) {
        expect(cache.computeSummary([invalid]).calories, isNull);
        expect(cache.computeSummary([zero, invalid]).calories, 0);
        expect(cache.computeSummary([zero, invalid]).caloriesPartial, isTrue);
      }
      expect(cache.computeSummary([]).calories, 0);
      expect(cache.computeSummary([]).caloriesPartial, isFalse);
    },
  );

  for (final lang in [AppLanguage.vi, AppLanguage.en]) {
    testWidgets('mixed summary visibly qualifies known subtotal ${lang.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final missing = _session(id: 'missing', status: 'unavailable');
      final cache = HistoryCoverageCache();
      for (final known in [
        _session(kcal: 19),
        _session(kcal: 0.6),
        _session(status: 'available', stationary: true),
      ]) {
        final summary = cache.computeSummary([known, missing]);
        await tester.pumpWidget(
          _wrap(
            KineticHistoryTelemetryBento(
              summary: summary,
              useMetricUnits: true,
              currentLang: lang,
            ),
          ),
        );
        expect(find.text(summary.caloriesText), findsOneWidget);
        expect(
          find.text(lang == AppLanguage.vi ? 'Tổng một phần' : 'Partial total'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            RegExp(lang == AppLanguage.vi ? 'Tổng một phần' : 'Partial total'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(
        _wrap(
          KineticHistoryTelemetryBento(
            summary: cache.computeSummary([missing]),
            useMetricUnits: true,
            currentLang: lang,
          ),
        ),
      );
      expect(find.text('—'), findsWidgets);
      expect(
        find.text(lang == AppLanguage.vi ? 'Tổng một phần' : 'Partial total'),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets(
      'actual History refresh scroll Details back and reopen ${lang.name}',
      (tester) async {
        tester.view.physicalSize = const Size(390, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final rows = [
          for (final (i, kcal) in [1, 2, 3, 4, 0, 2, 3, 4].indexed)
            _session(id: 'supported-$i', kcal: kcal.toDouble()),
          _session(id: 'missing', status: 'unavailable'),
        ];
        final before = [
          for (final row in rows)
            (
              row.caloriesKcal,
              row.routeMatchMetricsJson,
              row.steps,
              row.distanceKm,
            ),
        ];
        final repository = _HistoryRepository(rows);
        for (var opening = 0; opening < 2; opening++) {
          SharedPreferences.setMockInitialValues({
            kAppLanguagePrefKey: lang.name,
          });
          final container = ProviderContainer(
            overrides: [
              currentUserIdProvider.overrideWith((ref) => 'synthetic-owner'),
              workoutRepositoryProvider.overrideWithValue(repository),
              appConnectionProvider.overrideWith((ref) => Stream.value(false)),
              metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            ],
          );
          container.read(appLanguageProvider.notifier).state = lang;
          container.read(historyRangeProvider.notifier).state =
              HistoryRange.all;
          late ProviderSubscription<AsyncValue<List<WorkoutSession>>> keepAlive;
          await tester.runAsync(() async {
            keepAlive = container.listen(workoutListProvider, (_, _) {});
            await container.read(workoutListProvider.future);
          });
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
          expect(find.text('~19 kcal'), findsOneWidget);
          expect(
            find.text(
              lang == AppLanguage.vi ? 'Tổng một phần' : 'Partial total',
            ),
            findsOneWidget,
          );
          // Invoke the actual refresh callback, then check its real provider publication.
          final fetches = repository.fetches;
          final refresh = tester.widget<KineticPullToRefresh>(
            find.byType(KineticPullToRefresh),
          );
          await tester.runAsync(refresh.onRefresh);
          await tester.pumpAndSettle();
          expect(repository.fetches, greaterThan(fetches));
          expect(find.text('~19 kcal'), findsOneWidget);
          final scroll = find.byType(CustomScrollView).first;
          await tester.drag(scroll, const Offset(0, -500));
          await tester.pumpAndSettle();
          await tester.drag(scroll, const Offset(0, 700));
          await tester.pumpAndSettle();
          expect(find.text('~19 kcal'), findsOneWidget);
          // Open the actual detail screen without network map tiles, then pop back.
          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator),
          );
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => WorkoutDetailsScreen(
                workoutId: rows.first.id,
                initialWorkout: rows.first,
                showMapTiles: false,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(WorkoutDetailsScreen), findsOneWidget);
          final detailMetric = WorkoutTelemetryResolver.fromSession(
            rows.first,
            useMetricUnits: true,
            currentLang: lang,
          );
          expect(find.text(detailMetric.caloriesValue), findsWidgets);
          navigator.pop();
          await tester.pumpAndSettle();
          expect(find.text('~19 kcal'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          keepAlive.close();
          container.dispose();
        }
        expect([
          for (final row in rows)
            (
              row.caloriesKcal,
              row.routeMatchMetricsJson,
              row.steps,
              row.distanceKm,
            ),
        ], before);
      },
    );

    testWidgets(
      'saved measured fraction keeps sub-one disclosure ${lang.name}',
      (tester) async {
        final session = _session(kcal: 0.25);
        final cache = HistoryCoverageCache();
        final details = WorkoutTelemetryResolver.fromSession(
          session,
          useMetricUnits: true,
          currentLang: lang,
        );
        expect(details.caloriesWithUnit, '<1 kcal');
        await tester.pumpWidget(
          _wrap(
            HistoryWorkoutDetailPreview(
              workout: session,
              coverageCache: cache,
              useMetricUnits: true,
              currentLang: lang,
            ),
          ),
        );
        expect(find.text('<1 kcal'), findsOneWidget);
        await tester.pumpWidget(
          _wrap(
            KineticHistoryTelemetryBento(
              summary: cache.computeSummary([session]),
              useMetricUnits: true,
              currentLang: lang,
            ),
          ),
        );
        expect(find.text('<1 kcal'), findsOneWidget);
        expect(session.caloriesKcal, 0.25);
      },
    );

    for (final entry in <String, WorkoutSession>{
      '<1 kcal': _session(),
      '~4 kcal': _session(kcal: 4),
      '7 kcal': _session(kcal: 7, status: 'available'),
      '0 kcal': _session(status: 'available', stationary: true),
      '—': _session(kcal: 3, status: 'unavailable'),
    }.entries) {
      testWidgets(
        'History and Details saved disclosure ${entry.key} ${lang.name}',
        (tester) async {
          final session = entry.value;
          final cache = HistoryCoverageCache();
          expect(cache.resolve(session).isMalformed, isFalse);
          final details = WorkoutTelemetryResolver.fromSession(
            session,
            useMetricUnits: true,
            currentLang: lang,
          );
          expect(details.caloriesWithUnit, entry.key);
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(
            _wrap(
              HistoryWorkoutDetailPreview(
                workout: session,
                coverageCache: cache,
                useMetricUnits: true,
                currentLang: lang,
              ),
            ),
          );
          expect(find.text(entry.key), findsWidgets);
          expect(
            find.bySemanticsLabel(
              RegExp(RegExp.escape(details.caloriesSubtitle)),
            ),
            findsOneWidget,
          );
          await tester.pumpWidget(
            _wrap(
              KineticHistoryTelemetryBento(
                summary: cache.computeSummary([session]),
                useMetricUnits: true,
                currentLang: lang,
              ),
            ),
          );
          expect(find.text(entry.key), findsWidgets);
          if (entry.key.startsWith('~') || entry.key.startsWith('<')) {
            expect(
              find.bySemanticsLabel(
                RegExp(lang == AppLanguage.vi ? 'ước tính' : 'estimate'),
              ),
              findsOneWidget,
            );
          }
          semantics.dispose();
        },
      );
    }

    testWidgets(
      'History fails closed for malformed or invalid calories ${lang.name}',
      (tester) async {
        for (final session in [
          _session(malformed: true),
          _session(kcal: double.nan),
          _session(kcal: -1),
        ]) {
          final cache = HistoryCoverageCache();
          expect(cache.displayCalories(session), isNull);
          await tester.pumpWidget(
            _wrap(
              HistoryWorkoutDetailPreview(
                workout: session,
                coverageCache: cache,
                useMetricUnits: true,
                currentLang: lang,
              ),
            ),
          );
          expect(find.text('0 kcal'), findsNothing);
          expect(find.textContaining('<1'), findsNothing);
          await tester.pumpWidget(
            _wrap(
              KineticHistoryTelemetryBento(
                summary: cache.computeSummary([session]),
                useMetricUnits: true,
                currentLang: lang,
              ),
            ),
          );
          expect(find.text('—'), findsWidgets);
          expect(find.text('0 kcal'), findsNothing);
        }
      },
    );

    testWidgets(
      'multiple rounded sub-one workouts never imply aggregate below one ${lang.name}',
      (tester) async {
        final cache = HistoryCoverageCache();
        final partial = _session(id: 'one');
        final fullOne = _session(id: 'full-one', status: 'available');
        final fullTwo = _session(id: 'full-two', status: 'available');
        for (final rows in [
          [partial, _session(id: 'two')],
          [partial, fullOne, fullTwo],
          [fullTwo, fullOne, partial],
        ]) {
          final summary = cache.computeSummary(rows);
          expect(summary.calories, 0);
          await tester.pumpWidget(
            _wrap(
              KineticHistoryTelemetryBento(
                summary: summary,
                useMetricUnits: true,
                currentLang: lang,
              ),
            ),
          );
          expect(find.text('>0 kcal'), findsOneWidget);
          expect(find.text('<1 kcal'), findsNothing);
          expect(find.text('0 kcal'), findsNothing);
        }
      },
    );

    testWidgets(
      'eight integer stored values remain 19 with partial disclosure ${lang.name}',
      (tester) async {
        final rows = [1, 2, 3, 4, 0, 2, 3, 4].indexed
            .map(
              (entry) => _session(
                id: 'synthetic-${entry.$1}',
                kcal: entry.$2.toDouble(),
              ),
            )
            .toList();
        final summary = HistoryCoverageCache().computeSummary(rows);
        expect(summary.calories, 19);
        expect(summary.steps, 480);
        expect(summary.durationSec, 480);
        expect(summary.elapsedActiveMs, 480000);
        expect(summary.distanceKm, closeTo(0.4, 1e-12));
        await tester.pumpWidget(
          _wrap(
            KineticHistoryTelemetryBento(
              summary: summary,
              useMetricUnits: true,
              currentLang: lang,
            ),
          ),
        );
        expect(find.text('~19 kcal'), findsOneWidget);
      },
    );

    testWidgets(
      'real master and split callers preserve saved disclosure ${lang.name}',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _session();
        final cache = HistoryCoverageCache();
        final master = HistoryMasterScrollPane(
          sportFilteredAll: [session],
          filtered: [session],
          displayWorkouts: [session],
          coverageCache: cache,
          range: HistoryRange.all,
          activityFilter: 'all',
          displayedMonth: session.startedAt,
          selectedCalendarDay: null,
          isCalendarOpen: false,
          currentLang: lang,
          isOffline: false,
          useMetricUnits: true,
          isSplit: true,
          selectedWorkoutId: session.id,
          hPad: 12,
          bottomPad: 12,
          callbacks: HistoryMasterPaneCallbacks(
            onToggleCalendar: () {},
            onRangeChanged: (_) {},
            onActivityChanged: (_) {},
            onMonthChanged: (_) {},
            onDaySelected: (_) {},
            onTodayTap: () {},
            onClearDay: () {},
            onExpandRange: () {},
            onSelectWorkout: (_) {},
            onResetFilters: () {},
            onScrollNotification: (_) => false,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: HistorySplitLayout(
                metrics: const KineticLayoutMetrics(
                  posture: KineticPosture.regularSidebar,
                  size: Size(1200, 1200),
                  primaryPaneExtent: 600,
                  secondaryPaneExtent: 600,
                ),
                masterPane: master,
                selectedWorkout: session,
                coverageCache: cache,
                useMetricUnits: true,
                currentLang: lang,
                hPad: 12,
                bottomPad: 12,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('<1 kcal'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('cache refreshes changed coverage and never changes saved calories', () {
    final cache = HistoryCoverageCache();
    final partial = _session(kcal: 4);
    final complete = _session(kcal: 4, status: 'available');
    expect(
      cache.resolve(partial).coverage!.metricAvailability.calories.wireValue,
      'partial_estimate',
    );
    expect(
      cache.resolve(complete).coverage!.metricAvailability.calories.wireValue,
      'available',
    );
    expect(
      cache.resolve(partial).coverage!.metricAvailability.calories.wireValue,
      'partial_estimate',
    );
    expect(cache.displayCalories(partial), 4);
    expect(partial.caloriesKcal, 4);
    expect(complete.caloriesKcal, 4);
    expect(
      cache.computeSummary([partial, _session(status: 'unavailable')]).calories,
      4,
    );
    expect(cache.computeSummary([]).calories, 0);
  });
}
