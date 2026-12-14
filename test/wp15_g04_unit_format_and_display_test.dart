import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_key_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_recent_activity_card.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_cell.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseStart = DateTime.utc(2026, 12, 1, 6, 0, 0);

  Widget wrapWidget(Widget child, {List<Override> overrides = const []}) {
    return ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  WorkoutSession buildSession({
    String id = 'wp15-test-session',
    String activityType = 'running',
    int durationSec = 1800,
    int movingTimeSec = 1800,
    double distanceKm = 5.0,
    int steps = 4500,
    double avgSpeedKmh = 10.0,
    double caloriesKcal = 320.0,
    String mode = 'outdoor',
    WorkoutGpsAnalysis gpsAnalysis = const WorkoutGpsAnalysis(),
    List<WorkoutLapSplit> lapSplits = const [],
    String routeMatchMetricsJson = '{}',
  }) {
    return WorkoutSession(
      id: id,
      userId: 'user-wp15',
      activityType: activityType,
      startedAt: baseStart,
      endedAt: baseStart.add(Duration(seconds: durationSec)),
      durationSec: durationSec,
      movingTimeSec: movingTimeSec,
      distanceKm: distanceKm,
      steps: steps,
      avgSpeedKmh: avgSpeedKmh,
      caloriesKcal: caloriesKcal,
      mode: mode,
      createdAt: baseStart.add(Duration(seconds: durationSec)),
      gpsAnalysis: gpsAnalysis,
      lapSplits: lapSplits,
      routeMatchMetricsJson: routeMatchMetricsJson,
    );
  }

  String makeCoverageMetadata(Map<String, Object?> coverage) =>
      jsonEncode(<String, Object?>{'coverage': coverage});

  group('T15-UNIT-FORMAT: Exact mile factor (1.609344) & formatter guards (D-M2-4)', () {
    test('kmToMi uses exact international mile 1.609344 km', () {
      expect(WorkoutFormatters.kmToMi(1.609344), closeTo(1.0, 1e-12));
      expect(
        WorkoutFormatters.kmToMi(1000.0),
        closeTo(1000.0 / 1.609344, 1e-12),
      );
      expect(
        WorkoutFormatters.kmToMi(42.195),
        closeTo(42.195 / 1.609344, 1e-12),
      );
    });

    test('formatSplitPace guards <= 0 and non-finite inputs without throwing', () {
      for (final invalid in [
        0.0,
        -1.5,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          WorkoutFormatters.formatSplitPace(invalid, useMetric: true),
          '--',
          reason: 'metric invalid pace=$invalid',
        );
        expect(
          WorkoutFormatters.formatSplitPace(invalid, useMetric: false),
          '--',
          reason: 'imperial invalid pace=$invalid',
        );
      }
      expect(WorkoutFormatters.formatSplitPace(5.0, useMetric: true), '5:00/km');
      expect(
        WorkoutFormatters.formatSplitPace(5.0, useMetric: false),
        '8:03/mi',
      );
    });

    test('formatPaceFromSecondsPerKm and formatPaceFromSpeedKmh guard non-finite values', () {
      for (final invalid in [
        0.0,
        -10.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          WorkoutFormatters.formatPaceFromSecondsPerKm(invalid, useMetric: true),
          '--',
        );
        expect(
          WorkoutFormatters.formatPaceFromSecondsPerKm(invalid, useMetric: false),
          '--',
        );
        expect(
          WorkoutFormatters.formatPaceFromSpeedKmh(invalid, useMetric: true),
          '--',
        );
        expect(
          WorkoutFormatters.formatPaceFromSpeedKmh(invalid, useMetric: false),
          '--',
        );
      }
    });
  });

  group('D-M2-1: Remove distanceKm * 62 kcal fabrication in Details UI', () {
    testWidgets(
      'legacy row with distanceKm > 0 and caloriesKcal == 0 shows unavailable "--", never 62 kcal',
      (tester) async {
        final workout = buildSession(
          distanceKm: 1.0,
          durationSec: 600,
          movingTimeSec: 0,
          caloriesKcal: 0,
          routeMatchMetricsJson: '{}',
        );

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('62 kcal'), findsNothing);
        expect(find.text('Calories'), findsOneWidget);
        expect(find.text('—'), findsWidgets);
      },
    );

    testWidgets(
      'valid coverage with unavailable calories shows "--", while confirmed_zero available shows "0 kcal"',
      (tester) async {
        final unavailableCoverage = makeCoverageMetadata({
          'coverage_version': 1,
          'elapsed_active_ms': 21000,
          'manual_paused_ms': 0,
          'supported_moving_ms': 0,
          'confirmed_stationary_ms': 0,
          'unknown_active_ms': 21000,
          'coverage_completeness': 'unavailable',
          'moving_availability': 'unavailable',
          'moving_support_sources': ['none'],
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
            'calories': 'unavailable',
            'max_speed': 'unavailable',
          },
          'weight_kg_used': 60.0,
          'weight_provenance': 'default_fallback_60kg',
          'energy_basis': 'unavailable',
          'met_code_used': null,
          'met_value_used': null,
        });

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: buildSession(
                activityType: 'walking',
                distanceKm: 1.0,
                durationSec: 21,
                movingTimeSec: 0,
                caloriesKcal: 0,
                steps: 40,
                routeMatchMetricsJson: unavailableCoverage,
              ),
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('62 kcal'), findsNothing);
        expect(find.text('0 kcal'), findsNothing);

        final confirmedZeroCoverage = makeCoverageMetadata({
          'coverage_version': 1,
          'elapsed_active_ms': 60000,
          'manual_paused_ms': 0,
          'supported_moving_ms': 0,
          'confirmed_stationary_ms': 60000,
          'unknown_active_ms': 0,
          'coverage_completeness': 'confirmed_zero',
          'moving_availability': 'confirmed_zero',
          'moving_support_sources': ['none'],
          'stationary_evidence_basis': 'gps_stationary_sensor_policy',
          'clock_basis': {
            'elapsed_clock': 'monotonic_stopwatch',
            'capture_clock_mapping': 'compatible_utc_wall',
            'wall_clock_reversal_observed': false,
          },
          'distance_time_alignment': 'not_applicable',
          'metric_availability': {
            'distance': 'available',
            'avg_speed': 'unavailable',
            'avg_pace': 'unavailable',
            'moving_speed': 'unavailable',
            'moving_pace': 'unavailable',
            'cadence': 'unavailable',
            'calories': 'available',
            'max_speed': 'unavailable',
          },
          'weight_kg_used': 70.0,
          'weight_provenance': 'user_profile',
          'energy_basis': 'gross_compendium_2024_1kcal_per_kg_h',
          'met_code_used': null,
          'met_value_used': null,
        });

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: buildSession(
                activityType: 'walking',
                distanceKm: 0.0,
                durationSec: 60,
                movingTimeSec: 0,
                caloriesKcal: 0,
                steps: 0,
                avgSpeedKmh: 0,
                routeMatchMetricsJson: confirmedZeroCoverage,
              ),
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        final caloriesTile = find.ancestor(
          of: find.text('Calories'),
          matching: find.byType(Column),
        );
        expect(
          find.descendant(of: caloriesTile.first, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: caloriesTile.first, matching: find.text('kcal')),
          findsOneWidget,
        );
      },
    );
  });

  group('D-M2-2: Remove avgSpeedKmh * 1.35 fabricated Cycling max speed', () {
    testWidgets(
      'Cycling Summary shows unavailable or measured max speed without an estimate',
      (tester) async {
        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'cycling',
              durationSeconds: 3600,
              movingTimeSeconds: 3600,
              avgSpeedKmh: 20.0,
              calories: 500,
              steps: 0,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        final maxCell = find.ancestor(
          of: find.text('Max speed'),
          matching: find.byType(KineticTelemetryMetricCell),
        );
        expect(maxCell, findsOneWidget);
        final unavailable = tester.widget<KineticTelemetryMetricCell>(maxCell);
        expect(unavailable.label, 'Max speed');
        expect(unavailable.value, '—');
        expect(unavailable.unit, isNull);
        expect(unavailable.subtitle, 'Unavailable');
        expect(
          find.descendant(of: maxCell, matching: find.text('—')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: maxCell, matching: find.text('Unavailable')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: maxCell, matching: find.text('km/h')),
          findsNothing,
        );
        final movingCell = find.ancestor(
          of: find.text('Moving time'),
          matching: find.byType(KineticTelemetryMetricCell),
        );
        expect(movingCell, findsOneWidget);
        expect(
          tester.widget<KineticTelemetryMetricCell>(movingCell).value,
          '1h 0m',
        );
        expect(
          find.descendant(of: movingCell, matching: find.text('1h 0m')),
          findsOneWidget,
        );
        expect(find.text('20.0'), findsOneWidget);
        // Must NEVER synthesize 20.0 * 1.35 = 27.0
        expect(find.text('27.0'), findsNothing);
        expect(find.text('Peak estimate'), findsNothing);

        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'cycling',
              durationSeconds: 3600,
              movingTimeSeconds: 3600,
              avgSpeedKmh: 20.0,
              maxSpeedKmh: 38.5,
              calories: 500,
              steps: 0,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        final measured = tester.widget<KineticTelemetryMetricCell>(maxCell);
        expect(measured.value, '38.5');
        expect(measured.unit, 'km/h');
        expect(measured.subtitle, isNull);
        expect(
          find.descendant(of: maxCell, matching: find.text('38.5')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: maxCell, matching: find.text('km/h')),
          findsOneWidget,
        );
        expect(find.text('27.0'), findsNothing);
        expect(find.text('Peak estimate'), findsNothing);
      },
    );
  });

  group('D-M2-3: Gross vs. Active energy terminology', () {
    testWidgets('Summary grid labels Compendium kcal truthfully as gross estimate in EN and VI', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWidget(
          const KineticSummaryTelemetryGrid(
            activityType: 'running',
            durationSeconds: 1800,
            movingTimeSeconds: 1800,
            avgSpeedKmh: 10.0,
            calories: 320,
            steps: 4500,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      );

      expect(find.text('Active burn'), findsNothing);
      expect(find.text('Est. calories (gross)'), findsOneWidget);

      await tester.pumpWidget(
        wrapWidget(
          const KineticSummaryTelemetryGrid(
            activityType: 'running',
            durationSeconds: 1800,
            movingTimeSeconds: 1800,
            avgSpeedKmh: 10.0,
            calories: 320,
            steps: 4500,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Calo hoạt động'), findsNothing);
      expect(find.text('Calo ước tính (tổng)'), findsOneWidget);
    });
  });

  group('D-M2-4: Three imperial unit conversion bugs', () {
    testWidgets(
      'Live HUD converts Cycling speed delta to mph when useMetricUnits is false',
      (tester) async {
        // 24.14016 km/h = 15.0 mph; 16.09344 km/h = 10.0 mph; delta = +5.0 mph (NOT +8.0 mph)
        await tester.pumpWidget(
          wrapWidget(
            const KineticLiveMetricsHud(
              distanceMeters: 1609.344,
              durationSeconds: 360,
              movingTimeSeconds: 360,
              speedKmh: 24.14016,
              avgSpeedKmh: 16.09344,
              calories: 120,
              stepCount: 0,
              activityType: 'cycling',
              useMetricUnits: false,
              isVi: false,
            ),
          ),
        );

        expect(find.text('15.0'), findsOneWidget);
        expect(find.text('+5.0 mph vs avg'), findsOneWidget);
        expect(find.textContaining('+8.0 mph'), findsNothing);
      },
    );

    testWidgets(
      'Recent Activity card converts pace to min/mi in imperial and ignores effectivePaceSecPerKm override',
      (tester) async {
        // 1.609344 km in 480 s = 8:00/mi (and 4:58/km).
        // Conflicting audit effectivePaceSecPerKm = 300 s/km (5:00/km) must NOT appear as 5'00" in imperial!
        final session = buildSession(
          id: 'recent-imp-1',
          activityType: 'running',
          distanceKm: 1.609344,
          durationSec: 480,
          movingTimeSec: 480,
          avgSpeedKmh: 12.07008,
          gpsAnalysis: const WorkoutGpsAnalysis(
            effectivePaceSecPerKm: 300.0,
            validDistanceKm: 1.609344,
            validityFlag: WorkoutValidityFlag.verified,
          ),
        );

        await tester.pumpWidget(
          wrapWidget(
            KineticRecentActivityCard(
              workouts: [session],
              useMetricUnits: false,
              isVi: false,
              showMapTiles: false,
              onSeeAllTap: () {},
              onWorkoutTap: (_) {},
              onStartFirstWorkoutTap: () {},
            ),
            overrides: [
              workoutRoutePresentationProvider('recent-imp-1').overrideWith(
                (_) async => const WorkoutRoutePresentation(
                  routePoints: [],
                  routeSegments: [],
                  source: 'empty',
                  matchStatus: 'none',
                ),
              ),
            ],
          ),
        );
        await tester.pump();

        expect(find.text("5'00”"), findsNothing);
        expect(find.text('8:00/mi'), findsOneWidget);
      },
    );

    testWidgets(
      'Summary and Details splits cards preserve 1.0 km split basis in imperial ("0.62 mi"), never "Mi 1"',
      (tester) async {
        const splits = [
          WorkoutLapSplit(
            index: 1,
            distanceKm: 1.0,
            durationSeconds: 300,
            paceMinPerKm: 5.0,
          ),
          WorkoutLapSplit(
            index: 2,
            distanceKm: 1.0,
            durationSeconds: 310,
            paceMinPerKm: 5.1666667,
          ),
        ];

        await tester.pumpWidget(
          wrapWidget(
            const KineticSummarySplitsCard(
              lapSplits: splits,
              useMetricUnits: false,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('Mi 1'), findsNothing);
        expect(find.text('Mi 2'), findsNothing);
        expect(find.text('0.62 mi'), findsNWidgets(2));
        expect(find.text('8:03/mi'), findsOneWidget);

        await tester.pumpWidget(
          wrapWidget(
            const KineticDetailsSplitsCard(
              lapSplits: splits,
              useMetricUnits: false,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('MI 1'), findsNothing);
        expect(find.text('MI 2'), findsNothing);
        expect(find.text('2 MI'), findsNothing);
        expect(find.text('0.62 mi'), findsNWidgets(2));
        expect(find.text('8:03/mi'), findsOneWidget);
      },
    );
  });

  group('D-M2-5: Canonical distance, primary speed/pace & Cycling share card', () {
    test('displayDistanceKm never silently overrides canonical distanceKm with validDistanceKm', () {
      final session = buildSession(
        distanceKm: 2.5,
        gpsAnalysis: const WorkoutGpsAnalysis(
          validDistanceKm: 4.1,
          validityFlag: WorkoutValidityFlag.partial,
        ),
        routeMatchMetricsJson: '{}',
      );

      expect(session.displayDistanceKm, 2.5);
      expect(session.gpsAnalysis.validDistanceKm, 4.1);
    });

    testWidgets(
      'Summary, Details, and History card ignore effectivePaceSecPerKm and show elapsed-active primary pace',
      (tester) async {
        // Canonical: 5.0 km in 1800 s => avgSpeedKmh = 10.0 km/h, primary pace = 6:00/km.
        // Audit effectivePaceSecPerKm = 270 s/km (4:30/km) must NOT override primary pace!
        final workout = buildSession(
          distanceKm: 5.0,
          durationSec: 1800,
          movingTimeSec: 1500,
          avgSpeedKmh: 10.0,
          gpsAnalysis: const WorkoutGpsAnalysis(
            effectivePaceSecPerKm: 270.0,
            validDistanceKm: 6.67,
            validityFlag: WorkoutValidityFlag.verified,
          ),
        );

        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'running',
              durationSeconds: 1800,
              movingTimeSeconds: 1500,
              avgSpeedKmh: 10.0,
              effectivePaceSecPerKm: 270.0,
              calories: 320,
              steps: 4500,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.text('6:00/km'), findsOneWidget);
        expect(find.text('4:30/km'), findsNothing);

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.text('6:00/km'), findsOneWidget);
        expect(find.text('4:30/km'), findsNothing);

        await tester.pumpWidget(
          wrapWidget(
            KineticWorkoutHistoryCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.text('6:00/km'), findsOneWidget);
        expect(find.text('4:30/km'), findsNothing);
      },
    );

    testWidgets(
      'Cycling share card displays Avg speed (km/h or mph), never Avg pace',
      (tester) async {
        tester.view.physicalSize = const Size(480, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          wrapWidget(
            const WorkoutShareCardSheet(
              activityType: 'cycling',
              distanceKm: 25.0,
              durationSeconds: 3600,
              avgSpeedKmh: 25.0,
              calories: 600,
              steps: 0,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Avg speed'), findsOneWidget);
        expect(find.text('25.0 km/h'), findsOneWidget);
        expect(find.text('Avg pace'), findsNothing);

        await tester.pumpWidget(
          wrapWidget(
            const WorkoutShareCardSheet(
              activityType: 'cycling',
              distanceKm: 25.0,
              durationSeconds: 3600,
              avgSpeedKmh: 25.0,
              calories: 600,
              steps: 0,
              useMetricUnits: false,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Avg speed'), findsOneWidget);
        expect(find.text('15.5 mph'), findsOneWidget);
        expect(find.text('Avg pace'), findsNothing);
      },
    );
  });

  group('D-M2-6: Honest Motion Time, Stationary (not Rest Time), Cadence & Elapsed Time', () {
    testWidgets(
      'Summary grid never substitutes durationSeconds when movingTimeSeconds == 0',
      (tester) async {
        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'walking',
              durationSeconds: 600,
              movingTimeSeconds: 0,
              avgSpeedKmh: 5.0,
              calories: 0,
              steps: 800,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        final movingCell = find.ancestor(
          of: find.text('Moving time'),
          matching: find.byType(KineticTelemetryMetricCell),
        );
        expect(movingCell, findsOneWidget);
        final moving = tester.widget<KineticTelemetryMetricCell>(movingCell);
        expect(moving.value, '—');
        expect(moving.unit, isNull);
        expect(moving.subtitle, 'Elapsed: 10m');
        expect(
          find.descendant(of: movingCell, matching: find.text('—')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: movingCell, matching: find.text('10m')),
          findsNothing,
        );
        expect(
          find.descendant(of: movingCell, matching: find.text('Elapsed: 10m')),
          findsOneWidget,
        );
        final stepsCell = find.ancestor(
          of: find.text('Steps'),
          matching: find.byType(KineticTelemetryMetricCell),
        );
        expect(stepsCell, findsOneWidget);
        final steps = tester.widget<KineticTelemetryMetricCell>(stepsCell);
        expect(steps.value, '800');
        expect(steps.unit, 'steps');
        expect(steps.subtitle, 'Cadence: —');
        expect(
          find.descendant(of: stepsCell, matching: find.text('800')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: stepsCell, matching: find.text('steps')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: stepsCell, matching: find.text('Cadence: —')),
          findsOneWidget,
        );
        // Must not compute cadence from fallback 600 s (80 spm)
        expect(find.textContaining('80 spm'), findsNothing);
      },
    );

    testWidgets(
      'Details card never substitutes totalDurationSec or invents Rest Time from unknown coverage',
      (tester) async {
        final partialCoverage = makeCoverageMetadata({
          'coverage_version': 1,
          'elapsed_active_ms': 600000,
          'manual_paused_ms': 0,
          'supported_moving_ms': 200000,
          'confirmed_stationary_ms': 100000,
          'unknown_active_ms': 300000,
          'coverage_completeness': 'partial',
          'moving_availability': 'partial',
          'moving_support_sources': ['oak_estimated_positive_intervals'],
          'stationary_evidence_basis': 'gps_stationary_sensor_policy',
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
            'cadence': 'partial_estimate',
            'calories': 'partial_estimate',
            'max_speed': 'unavailable',
          },
          'weight_kg_used': 70.0,
          'weight_provenance': 'user_profile',
          'energy_basis': 'gross_compendium_2024_1kcal_per_kg_h',
          'met_code_used': '17190',
          'met_value_used': 3.8,
        });

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: buildSession(
                activityType: 'walking',
                distanceKm: 1.0,
                durationSec: 600,
                movingTimeSec: 200,
                steps: 400,
                avgSpeedKmh: 6.0,
                caloriesKcal: 25,
                routeMatchMetricsJson: partialCoverage,
              ),
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('Rest Time'), findsNothing);
        await tester.tap(find.text('Recording details'));
        await tester.pumpAndSettle();
        expect(find.text('Stationary'), findsOneWidget);
        // Only confirmed_stationary_ms = 100s (1m 40s), NOT 600-200=400s (6m 40s)!
        expect(find.text('1m 40s'), findsOneWidget);
        expect(find.text('6m 40s'), findsNothing);
        // Moving pace unavailable because alignment is unaligned_partial_or_aggregate
        expect(find.text('Moving Pace'), findsOneWidget);
        expect(find.text('3:20/km'), findsNothing);
      },
    );

    testWidgets(
      'Cadence threshold is standardized across Summary and Details (20s moving -> 150 spm, clamped <= 270)',
      (tester) async {
        // 50 steps in 20 s = 150 spm (previously hidden by >60 in Summary and >=30 in Details!)
        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'running',
              durationSeconds: 20,
              movingTimeSeconds: 20,
              avgSpeedKmh: 9.0,
              calories: 10,
              steps: 50,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.textContaining('150 spm'), findsOneWidget);

        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: buildSession(
                activityType: 'running',
                durationSec: 20,
                movingTimeSec: 20,
                distanceKm: 0.05,
                steps: 50,
                avgSpeedKmh: 9.0,
                caloriesKcal: 10,
              ),
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        await tester.tap(find.text('Recording details'));
        await tester.pumpAndSettle();
        expect(find.text('150 spm'), findsOneWidget);

        // Extreme cadence clamped to 270 spm (1000 steps in 20 s = 3000 -> 270)
        await tester.pumpWidget(
          wrapWidget(
            KineticDetailsTelemetryListCard(
              workout: buildSession(
                activityType: 'running',
                durationSec: 20,
                movingTimeSec: 20,
                distanceKm: 0.05,
                steps: 1000,
                avgSpeedKmh: 9.0,
                caloriesKcal: 10,
              ),
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.text('270 spm'), findsOneWidget);
        expect(find.text('3000 spm'), findsNothing);
      },
    );

    testWidgets(
      'Analytics KeyTelemetryBento labels summed durationSec as Elapsed time, not Active time',
      (tester) async {
        await tester.pumpWidget(
          wrapWidget(
            KineticKeyTelemetryBento(
              workouts: [buildSession(durationSec: 1800)],
              useMetricUnits: true,
              isVi: false,
            ),
          ),
        );

        expect(find.text('Active time'), findsNothing);
        expect(find.text('Elapsed time'), findsOneWidget);
      },
    );
  });

  group('D-M2-7: Truthful default WorkoutGpsAnalysis validity & Summary Hero visibility', () {
    test('WorkoutGpsAnalysis defaults and missing/unknown JSON never claim verified', () {
      expect(
        const WorkoutGpsAnalysis().validityFlag,
        WorkoutValidityFlag.unverified,
      );
      expect(
        WorkoutGpsAnalysis.fromJson(const {}).validityFlag,
        WorkoutValidityFlag.unverified,
      );
      expect(
        WorkoutGpsAnalysis.fromJson({'validityFlag': null}).validityFlag,
        WorkoutValidityFlag.unverified,
      );
      expect(
        WorkoutGpsAnalysis.fromJson({'validityFlag': 'unknown'}).validityFlag,
        WorkoutValidityFlag.unverified,
      );
      expect(
        WorkoutGpsAnalysis.fromJson({'validityFlag': 'verified'}).validityFlag,
        WorkoutValidityFlag.verified,
      );
      expect(
        WorkoutGpsAnalysis.fromJson({'validityFlag': 'partial'}).validityFlag,
        WorkoutValidityFlag.partial,
      );
      expect(
        WorkoutGpsAnalysis.fromJson({'validityFlag': 'unverified'}).validityFlag,
        WorkoutValidityFlag.unverified,
      );
    });

    testWidgets(
      'KineticSummaryHeroDistance defaults to unverified and visibly honors validityFlag',
      (tester) async {
        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryHeroDistance(
              distanceKm: 5.0,
              activityType: 'running',
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.text('Unverified'), findsOneWidget);
        expect(find.text('Verified'), findsNothing);

        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryHeroDistance(
              distanceKm: 5.0,
              activityType: 'running',
              useMetricUnits: true,
              validityFlag: WorkoutValidityFlag.partial,
              currentLang: AppLanguage.vi,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.text('Một phần'), findsOneWidget);
      },
    );
  });

  group('Extended P6-M2 / D3 Contract & Coverage Verification', () {
    test('primary avgSpeedKmh and primary paceMinPerKm are exact reciprocals on positive finite values', () {
      for (final (distKm, sec) in [
        (0.5, 300),
        (1.609344, 480),
        (5.0, 1800),
        (10.0, 3000),
        (21.0975, 5400),
        (42.195, 10800),
      ]) {
        final speed = WorkoutFormatters.computePrimaryAvgSpeedKmh(
          distanceKm: distKm,
          elapsedActiveSec: sec,
        )!;
        final pace = WorkoutFormatters.computePrimaryPaceMinPerKm(
          distanceKm: distKm,
          elapsedActiveSec: sec,
        )!;
        expect(speed * pace, closeTo(60.0, 1e-12));
        expect(
          WorkoutFormatters.miToKm(WorkoutFormatters.kmToMi(distKm)),
          closeTo(distKm, 1e-12),
        );
        expect(
          WorkoutFormatters.mphToKmh(WorkoutFormatters.kmhToMph(speed)),
          closeTo(speed, 1e-12),
        );
      }

      for (final invalidDist in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          WorkoutFormatters.computePrimaryAvgSpeedKmh(
            distanceKm: invalidDist,
            elapsedActiveSec: 600,
          ),
          isNull,
        );
        expect(
          WorkoutFormatters.computePrimaryPaceMinPerKm(
            distanceKm: invalidDist,
            elapsedActiveSec: 600,
          ),
          isNull,
        );
      }
      expect(
        WorkoutFormatters.computePrimaryAvgSpeedKmh(
          distanceKm: 5.0,
          elapsedActiveSec: 0,
        ),
        isNull,
      );
      expect(
        WorkoutFormatters.computePrimaryPaceMinPerKm(
          distanceKm: 5.0,
          elapsedActiveSec: 0,
        ),
        isNull,
      );
    });

    test('ScientificResultMetadata preserves nested coverage across fromRemote and keeps auditValidDistanceKm separate', () {
      final rawCoverage = <String, Object?>{
        'coverage_version': 1,
        'elapsed_active_ms': 60000,
        'manual_paused_ms': 0,
        'supported_moving_ms': 0,
        'confirmed_stationary_ms': 60000,
        'unknown_active_ms': 0,
        'coverage_completeness': 'confirmed_zero',
        'moving_availability': 'confirmed_zero',
        'moving_support_sources': ['none'],
        'stationary_evidence_basis': 'gps_stationary_sensor_policy',
        'clock_basis': {
          'elapsed_clock': 'monotonic_stopwatch',
          'capture_clock_mapping': 'compatible_utc_wall',
          'wall_clock_reversal_observed': false,
        },
        'distance_time_alignment': 'not_applicable',
        'metric_availability': {
          'distance': 'available',
          'avg_speed': 'unavailable',
          'avg_pace': 'unavailable',
          'moving_speed': 'unavailable',
          'moving_pace': 'unavailable',
          'cadence': 'unavailable',
          'calories': 'available',
          'max_speed': 'unavailable',
        },
        'weight_kg_used': 70.0,
        'weight_provenance': 'user_profile',
        'energy_basis': 'gross_compendium_2024_1kcal_per_kg_h',
        'met_code_used': null,
        'met_value_used': null,
      };

      final remoteMetadataJson = ScientificResultMetadata.fromRemote({
        'processing_status': 'client_finalized',
        'route_match_metrics_json': <String, Object?>{},
        'client_research_result_json': <String, Object?>{
          'version': 1,
          'coverage': rawCoverage,
        },
      });

      final resolved = ScientificResultMetadata.resolveCoverage(
        remoteMetadataJson,
        storedDurationSec: 60,
        storedMovingTimeSec: 0,
        activityType: 'walking',
      );
      expect(resolved.isValid, isTrue);
      expect(
        resolved.coverage!.movingAvailability,
        MovingAvailability.confirmedZero,
      );

      final malformed = ScientificResultMetadata.resolveCoverage(
        jsonEncode({'coverage': {'coverage_version': 99}}),
      );
      expect(malformed.isMalformed, isTrue);

      final session = buildSession(
        distanceKm: 2.5,
        gpsAnalysis: const WorkoutGpsAnalysis(validDistanceKm: 4.1),
      );
      expect(session.displayDistanceKm, 2.5);
      expect(session.auditValidDistanceKm, 4.1);
    });

    test('WorkoutShareCardSheet.buildShareCaption uses Avg Speed for Cycling and Avg Pace for Running', () {
      final cycleEnMetric = WorkoutShareCardSheet.buildShareCaption(
        activityType: 'cycling',
        distanceKm: 25.0,
        durationSeconds: 3600,
        avgSpeedKmh: 25.0,
        calories: 600,
        useMetricUnits: true,
        currentLang: AppLanguage.en,
      );
      expect(cycleEnMetric, contains('Avg Speed: 25.0 km/h'));
      expect(cycleEnMetric, isNot(contains('Avg Pace')));

      final cycleViImperial = WorkoutShareCardSheet.buildShareCaption(
        activityType: 'cycling',
        distanceKm: 25.0,
        durationSeconds: 3600,
        avgSpeedKmh: 25.0,
        calories: 600,
        useMetricUnits: false,
        currentLang: AppLanguage.vi,
      );
      expect(cycleViImperial, contains('Tốc độ TB: 15.5 mph'));
      expect(cycleViImperial, isNot(contains('Nhịp độ')));

      final runEnImperial = WorkoutShareCardSheet.buildShareCaption(
        activityType: 'running',
        distanceKm: 1.609344,
        durationSeconds: 480,
        avgSpeedKmh: 12.07008,
        calories: 120,
        useMetricUnits: false,
        currentLang: AppLanguage.en,
      );
      expect(runEnImperial, contains('Avg Pace: 8:00/mi'));
    });

    testWidgets(
      'Summary grid displays 0:00 moving time only for confirmed_zero coverage and fails closed on malformed coverage',
      (tester) async {
        final confirmedZero = parseMeasurementCoverage({
          'coverage_version': 1,
          'elapsed_active_ms': 60000,
          'manual_paused_ms': 0,
          'supported_moving_ms': 0,
          'confirmed_stationary_ms': 60000,
          'unknown_active_ms': 0,
          'coverage_completeness': 'confirmed_zero',
          'moving_availability': 'confirmed_zero',
          'moving_support_sources': ['none'],
          'stationary_evidence_basis': 'gps_stationary_sensor_policy',
          'clock_basis': {
            'elapsed_clock': 'monotonic_stopwatch',
            'capture_clock_mapping': 'compatible_utc_wall',
            'wall_clock_reversal_observed': false,
          },
          'distance_time_alignment': 'not_applicable',
          'metric_availability': {
            'distance': 'available',
            'avg_speed': 'unavailable',
            'avg_pace': 'unavailable',
            'moving_speed': 'unavailable',
            'moving_pace': 'unavailable',
            'cadence': 'unavailable',
            'calories': 'available',
            'max_speed': 'unavailable',
          },
          'weight_kg_used': 70.0,
          'weight_provenance': 'user_profile',
          'energy_basis': 'gross_compendium_2024_1kcal_per_kg_h',
          'met_code_used': null,
          'met_value_used': null,
        }).coverage!;

        await tester.pumpWidget(
          wrapWidget(
            KineticSummaryTelemetryGrid(
              activityType: 'walking',
              durationSeconds: 60,
              movingTimeSeconds: 0,
              avgSpeedKmh: 0,
              coverage: confirmedZero,
              calories: 0,
              steps: 0,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('0:00'), findsOneWidget);
        expect(find.text('Elapsed: 1m'), findsOneWidget);

        await tester.pumpWidget(
          wrapWidget(
            const KineticSummaryTelemetryGrid(
              activityType: 'cycling',
              durationSeconds: 600,
              movingTimeSeconds: 600,
              avgSpeedKmh: 20.0,
              maxSpeedKmh: 30.0,
              isCoverageMalformed: true,
              calories: 200,
              steps: 0,
              useMetricUnits: true,
              currentLang: AppLanguage.en,
            ),
          ),
        );

        expect(find.text('20.0'), findsNothing);
        expect(find.text('30.0'), findsNothing);
        expect(find.text('200'), findsNothing);
        expect(find.text('—'), findsNWidgets(4));
      },
    );

    testWidgets(
      'AppTranslations exposes distinct VI and EN keys for P6-M2 truthful telemetry labels',
      (tester) async {
        for (final key in [
          'est_calories_gross',
          'metric_unavailable',
          'elapsed_time',
          'stationary_time',
        ]) {
          final vi = AppTranslations.get(key, AppLanguage.vi);
          final en = AppTranslations.get(key, AppLanguage.en);
          expect(vi.isNotEmpty, isTrue);
          expect(en.isNotEmpty, isTrue);
          expect(vi, isNot(equals(en)));
        }
      },
    );
  });
}
