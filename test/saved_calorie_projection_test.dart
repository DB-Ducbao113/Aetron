import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_workout_detail_preview.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Synthetic saved witness; raw measurements are deliberately independent of its stale scalar.
WorkoutSession _saved({
  double raw = 0,
  String activity = 'cycling',
  double weight = 75,
  int movingMs = 60000,
  double metres = 200,
}) {
  final at = DateTime.utc(2026, 1, 1);
  final c = <String, Object?>{
    'coverage_version': 1,
    'elapsed_active_ms': 120000,
    'manual_paused_ms': 0,
    'supported_moving_ms': movingMs,
    'confirmed_stationary_ms': 0,
    'unknown_active_ms': 120000 - movingMs,
    'coverage_completeness': 'partial',
    'moving_availability': 'partial',
    'moving_support_sources': ['gps_accepted_edge_ticks'],
    'stationary_evidence_basis': 'none',
    'clock_basis': {
      'elapsed_clock': 'monotonic_stopwatch',
      'capture_clock_mapping': 'compatible_utc_wall',
      'wall_clock_reversal_observed': false,
    },
    'distance_time_alignment': 'unaligned_partial_or_aggregate',
    'metric_availability': {
      'distance': 'available',
      'avg_speed': 'partial_estimate',
      'avg_pace': 'partial_estimate',
      'moving_speed': 'unavailable',
      'moving_pace': 'unavailable',
      'cadence': 'unavailable',
      'calories': 'partial_estimate',
      'max_speed': 'unavailable',
    },
    'weight_kg_used': weight,
    'weight_provenance': 'user_profile',
    'energy_basis': 'gross_compendium_2024_1kcal_per_kg_h',
    'met_code_used': '01010',
    'met_value_used': 4,
  };
  return WorkoutSession(
    id: 'saved-witness',
    userId: 'saved-owner',
    activityType: activity,
    startedAt: at,
    endedAt: at.add(const Duration(minutes: 2)),
    createdAt: at,
    durationSec: 120,
    movingTimeSec: movingMs ~/ 1000,
    distanceKm: 0.4,
    steps: 0,
    avgSpeedKmh: 12,
    caloriesKcal: raw,
    mode: 'outdoor',
    routeMatchMetricsJson: jsonEncode({
      'coverage': c,
      'calorie_scope': 'supported_gps_edges_only',
      'calorie_supported_gps_distance_m': metres,
      'calorie_supported_gps_moving_ms': movingMs,
      'gps_live_distance_m': 400,
      'step_distance_m': 0,
      'adaptive_tracking': {
        'version': 1,
        'validation_version': 1,
        'session_id': 'saved-witness',
        'activity_type': activity,
        'calories_available': true,
        'end_us': 120000000,
        'epochs': [
          {
            'start_us': 0,
            'end_us': 120000000,
            'paused': false,
            'source': 'gps',
          },
        ],
        'intervals': [
          {
            'epoch': 0,
            'start_us': 0,
            'end_us': movingMs * 1000,
            'meters': 400,
            'source': 'gps',
          },
        ],
      },
    }),
  );
}

WorkoutSession _mutate(
  WorkoutSession workout,
  void Function(Map<String, dynamic>) change,
) {
  final data =
      jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
  change(data);
  return workout.copyWith(routeMatchMetricsJson: jsonEncode(data));
}

WorkoutSession _credited(WorkoutSession workout) => _mutate(
  workout,
  (d) => d['achievement_eligibility'] = {
    'version': 1,
    'status': 'valid',
    'authority': 'server',
    'evidence': {
      'credit_contract': {
        'version': 1,
        'distance': true,
        'duration': true,
        'steps': false,
        'calories': true,
        'workout': true,
        'personal_records': true,
        'distance_km': workout.distanceKm,
        'duration_sec': workout.durationSec,
        'steps_count': null,
        'calories_kcal': workout.caloriesKcal,
      },
    },
  },
);

void main() {
  test(
    'saved personal projection preserves authorized achievement calories',
    () {
      final raw = _credited(_saved(raw: 1));
      final before = WorkoutSessionModel.fromEntity(raw).toJson();
      expect(raw.displayCaloriesKcal, 5);
      final badge = AchievementEvaluator.evaluateAchievements(
        workouts: [raw],
        currentStreak: 0,
        longestStreak: 0,
        totalDistanceKm: 0,
      ).singleWhere((b) => b.id == 'calorie_reactor');
      expect(badge.currentValue, 1);
      expect(badge.isUnlocked, isFalse);
      final day = DateTime(2026, 1, 1);
      expect(
        PersonalCalories.summarize([raw], start: day, end: day).roundedKcal,
        5,
      );
      expect(WorkoutSessionModel.fromEntity(raw).toJson(), before);
    },
  );

  test(
    'saved personal projection preserves authorized calorie personal record',
    () {
      final raw = _credited(_saved(raw: 1));
      expect(raw.displayCaloriesKcal, 5);
      final record = DetailedPersonalRecords.fromWorkouts([raw]).maxCalories;
      expect(record.numericValue, 1);
      expect(record.isUnlocked, isTrue);
      expect(raw.caloriesKcal, 1);
    },
  );

  test(
    'saved credit retains legitimate unlocks and unavailable or invalid controls',
    () {
      final valid = _credited(_saved(raw: 750));
      final legacy = _mutate(
        valid,
        (d) => d['achievement_eligibility']['status'] = 'legacy',
      );
      for (final raw in [valid, legacy]) {
        expect(raw.displayCaloriesKcal, 5);
        final badge = AchievementEvaluator.evaluateAchievements(
          workouts: [raw],
          currentStreak: 0,
          longestStreak: 0,
          totalDistanceKm: 0,
        ).singleWhere((b) => b.id == 'calorie_reactor');
        expect(badge.currentValue, 500);
        expect(badge.isUnlocked, isTrue);
        expect(
          DetailedPersonalRecords.fromWorkouts([raw]).maxCalories.numericValue,
          750,
        );
      }
      for (final raw in [
        valid.copyWith(caloriesKcal: 751),
        _mutate(
          valid,
          (d) =>
              d['coverage']['metric_availability']['calories'] = 'unavailable',
        ),
        _mutate(
          valid,
          (d) => d['achievement_eligibility']['status'] = 'invalid',
        ),
        _mutate(valid, (d) {
          d['achievement_eligibility']['evidence']['credit_contract']['calories'] =
              false;
          d['achievement_eligibility']['evidence']['credit_contract']['calories_kcal'] =
              null;
        }),
      ]) {
        final badge = AchievementEvaluator.evaluateAchievements(
          workouts: [raw],
          currentStreak: 0,
          longestStreak: 0,
          totalDistanceKm: 0,
        ).singleWhere((b) => b.id == 'calorie_reactor');
        expect(badge.currentValue, 0);
        expect(badge.isUnlocked, isFalse);
        expect(
          DetailedPersonalRecords.fromWorkouts([raw]).maxCalories.isUnlocked,
          isFalse,
        );
      }
    },
  );

  test('analytics cache follows canonical distance projection bounds', () {
    final raw = _saved();
    final before = WorkoutSessionModel.fromEntity(raw).toJson();
    final cache = WorkoutCoverageLruCache();
    final warm = cache.resolve(raw);
    expect(warm.displayCaloriesKcal, 5);
    expect(identical(cache.resolve(raw.copyWith()), warm), isTrue);
    for (final distance in [
      0.0,
      0.1,
      0.2,
      0.4,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      final changed = raw.copyWith(distanceKm: distance);
      expect(
        cache.resolve(changed).displayCaloriesKcal,
        changed.displayCaloriesKcal,
        reason: 'canonical km $distance',
      );
      final current = cache.resolve(changed);
      expect(identical(cache.resolve(changed.copyWith()), current), isTrue);
    }
    expect(WorkoutSessionModel.fromEntity(raw).toJson(), before);
  });

  test('analytics external coverage map cannot substitute another session', () {
    final raw = _saved();
    final warm = WorkoutCoverageLruCache().resolve(raw);
    final other = raw.copyWith(id: 'other-session');
    expect(other.displayCaloriesKcal, 0);
    expect(matchingCachedCoverage(other, {other.id: warm}), isNull);
    expect(matchingCachedCoverage(raw, {raw.id: warm}), same(warm));
  });

  test(
    'analytics cache preserves direct guarded availability on capture and native bounds',
    () {
      final capture = _mutate(_saved(), (d) {
        d['calorie_scope'] = 'accepted_capture_edges_under_tick_budget_v1';
        d['calorie_evidence'] = {
          'version': 1,
          'basis':
              'accepted_capture_edges_corroborated_by_positive_timer_events',
          'selection': 'chronological_whole_edge_under_supported_moving_budget',
          'capture_duration_us': 60000000,
          'selected_edge_count': 1,
        };
      });
      final native = _mutate(_saved(activity: 'walking'), (d) {
        d['coverage']['moving_support_sources'] = ['native_pedometer_gait'];
        d['calorie_scope'] = 'supported_step_intervals_only';
        d['calorie_supported_step_distance_m'] = d.remove(
          'calorie_supported_gps_distance_m',
        );
        d['calorie_supported_step_moving_ms'] = d.remove(
          'calorie_supported_gps_moving_ms',
        );
        d['step_distance_m'] = 400;
        d['adaptive_tracking']['epochs'][0]['source'] = 'motion';
        d['adaptive_tracking']['intervals'][0]['source'] = 'motion';
      });
      for (final raw in [capture, native]) {
        final cache = WorkoutCoverageLruCache();
        expect(raw.displayCaloriesKcal, isNotNull);
        expect(cache.resolve(raw).displayCaloriesKcal, raw.displayCaloriesKcal);
        final invalid = raw.copyWith(distanceKm: 0.1);
        expect(invalid.displayCaloriesKcal, isNull);
        expect(cache.resolve(invalid).displayCaloriesKcal, isNull);
        expect(cache.resolve(raw).displayCaloriesKcal, raw.displayCaloriesKcal);
      }
    },
  );

  test(
    'analytics cache follows every existing current projection dependency',
    () {
      final raw = _saved();
      final changes = [
        raw.copyWith(userId: 'other-owner'),
        raw.copyWith(endedAt: raw.endedAt.add(const Duration(seconds: 1))),
        raw.copyWith(durationSec: 1),
        raw.copyWith(movingTimeSec: 1),
        raw.copyWith(activityType: 'walking'),
        raw.copyWith(caloriesKcal: double.nan),
        raw.copyWith(caloriesKcal: -1),
        raw.copyWith(routeMatchMetricsJson: '{"coverage":"invalid"}'),
        _mutate(raw, (d) => d['coverage']['weight_kg_used'] = 60),
        _mutate(
          raw,
          (d) =>
              d['coverage']['metric_availability']['calories'] = 'unavailable',
        ),
        _mutate(
          raw,
          (d) => d['coverage']['clock_basis']['wall_clock_reversal_observed'] =
              true,
        ),
        _mutate(
          raw,
          (d) => d['adaptive_tracking']['epochs'][0]['paused'] = true,
        ),
      ];
      final cache = WorkoutCoverageLruCache();
      for (final changed in changes) {
        cache.resolve(raw);
        final actual = cache.resolve(changed);
        expect(actual.displayCaloriesKcal, changed.displayCaloriesKcal);
        expect(
          actual.isCoverageMalformed,
          changed.measurementCoverage.isMalformed,
        );
        expect(actual.elapsedActiveMs, changed.elapsedActiveMs);
        expect(identical(cache.resolve(changed.copyWith()), actual), isTrue);
      }
      cache.clear();
      expect(cache.resolve(raw).displayCaloriesKcal, 5);
    },
  );

  test(
    'History capture availability recovers when canonical bound becomes valid',
    () {
      final raw = _mutate(_saved(), (d) {
        d['calorie_scope'] = 'accepted_capture_edges_under_tick_budget_v1';
        d['calorie_evidence'] = {
          'version': 1,
          'basis':
              'accepted_capture_edges_corroborated_by_positive_timer_events',
          'selection': 'chronological_whole_edge_under_supported_moving_budget',
          'capture_duration_us': 60000000,
          'selected_edge_count': 1,
        };
      });
      final cache = HistoryCoverageCache();
      expect(
        cache
            .calorieMetric(raw.copyWith(distanceKm: 0.1), AppLanguage.en)
            .available,
        isFalse,
      );
      expect(raw.displayCaloriesKcal, 5);
      expect(
        cache.calorieMetric(raw, AppLanguage.en).available,
        HistoryCoverageCache().calorieMetric(raw, AppLanguage.en).available,
      );
    },
  );

  test(
    'current saved projection is idempotent and never changes outbound raw scalar or audit',
    () {
      final raw = _saved();
      final before = WorkoutSessionModel.fromEntity(raw).toJson();
      final isarBefore = LocalWorkout.fromEntity(raw, isSynced: true);
      final result = raw.savedCalorieProjection;
      expect(result.recomputed, isTrue);
      expect(result.kcal, 5);
      expect(result.calculation!.unroundedKcal, 5);
      expect(result.sourceMetres, 200);
      expect(result.sourceMovingMs, 60000);
      expect(result.weightKg, 75);
      expect(SavedCalorieProjection.calculationVersion, isNotEmpty);
      expect(raw.displayCaloriesKcal, 5);
      expect(raw.savedCalorieProjection.kcal, 5);
      expect(raw.caloriesKcal, 0);
      expect(WorkoutSessionModel.fromEntity(raw).toJson(), before);
      final isarAfter = LocalWorkout.fromEntity(raw, isSynced: true);
      expect(isarAfter.caloriesKcal, isarBefore.caloriesKcal);
      expect(isarAfter.routeMatchMetricsJson, isarBefore.routeMatchMetricsJson);
      expect(HistoryCoverageCache().computeSummary([raw]).calories, 5);
      expect(WorkoutCoverageLruCache().resolve(raw).displayCaloriesKcal, 5);
      // Incoming stale scalar never replaces the deterministic current result.
      expect(raw.copyWith(caloriesKcal: 99).displayCaloriesKcal, 5);
      expect(_saved(weight: 60).displayCaloriesKcal, 4);
      expect(_saved(weight: 90).displayCaloriesKcal, 6);
    },
  );

  test(
    'source, identity, clock and ownership corruption cannot trigger recomputation',
    () {
      final raw = _saved(raw: 2);
      for (final change in <void Function(Map<String, dynamic>)>[
        (d) => d.remove('calorie_supported_gps_moving_ms'),
        (d) => d['calorie_supported_gps_moving_ms'] = 60000.5,
        (d) => d['calorie_supported_gps_moving_ms'] = 120001,
        (d) => d['calorie_supported_gps_distance_m'] = 401,
        (d) => d['gps_live_distance_m'] = 100,
        (d) => d['calorie_scope'] = 'unknown_scope',
        (d) => d['adaptive_tracking']['session_id'] = 'other',
        (d) => d['adaptive_tracking']['activity_type'] = 'running',
        (d) => d['adaptive_tracking']['calories_available'] = false,
        (d) => d['adaptive_tracking']['epochs'][0]['paused'] = true,
        (d) => d['adaptive_tracking']['epochs'][0]['source'] = 'motion',
        (d) => d['adaptive_tracking']['intervals'].add(
          Map.of(d['adaptive_tracking']['intervals'][0]),
        ),
        (d) =>
            d['coverage']['clock_basis']['wall_clock_reversal_observed'] = true,
        (d) => d['coverage']['weight_provenance'] = 'fallback_60kg',
        (d) => d['coverage']['weight_kg_used'] = null,
        (d) =>
            d['coverage']['moving_support_sources'] = ['native_pedometer_gait'],
        (d) => d['calorie_supported_step_distance_m'] = 1,
      ]) {
        final changed = _mutate(raw, change);
        expect(
          changed.savedCalorieProjection.recomputed,
          isFalse,
          reason: changed.savedCalorieProjection.reason,
        );
        expect(changed.displayCaloriesKcal, anyOf(2, isNull));
        expect(changed.caloriesKcal, 2);
      }
      final absent = _mutate(raw, (d) {
        d.remove('calorie_supported_gps_distance_m');
        d.remove('calorie_supported_gps_moving_ms');
      });
      expect(absent.savedCalorieProjection.reason, 'legacy_evidence_absent');
      expect(absent.displayCaloriesKcal, 2);
      final unavailable = _mutate(
        raw,
        (d) => d['coverage']['metric_availability']['calories'] = 'unavailable',
      );
      expect(unavailable.displayCaloriesKcal, isNull);
      final malformed = raw.copyWith(
        routeMatchMetricsJson: '{"coverage":"invalid"}',
      );
      expect(malformed.displayCaloriesKcal, isNull);
      expect(
        raw.copyWith(caloriesKcal: double.nan).displayCaloriesKcal,
        isNull,
      );
    },
  );

  test(
    'personal numeric display retains existing validity, dates and duplicates',
    () {
      final raw = _saved();
      final day = DateTime(2026, 1, 1);
      expect(
        PersonalCalories.summarize([raw], start: day, end: day).roundedKcal,
        0,
      );
      final valid = _mutate(
        raw,
        (d) => d['achievement_eligibility'] = {
          'version': 1,
          'status': 'valid',
          'authority': 'server',
          'evidence': {
            'credit_contract': {
              'version': 1,
              'distance': true,
              'duration': true,
              'steps': false,
              'calories': false,
              'workout': true,
              'personal_records': true,
              'distance_km': 0.4,
              'duration_sec': 120,
              'steps_count': null,
              'calories_kcal': null,
            },
          },
        },
      );
      final personal = PersonalCalories.summarize(
        [valid, valid],
        start: day,
        end: day,
      );
      expect(personal.roundedKcal, 5);
      expect(personal.includesPartialEstimates, isTrue);
      expect(
        PersonalCalories.summarize(
          [valid],
          start: day.add(const Duration(days: 1)),
          end: day.add(const Duration(days: 1)),
        ).roundedKcal,
        0,
      );
      expect(valid.caloriesKcal, 0);
    },
  );

  test(
    'native and mixed witnesses reuse one aggregate calculation without double credit',
    () {
      final gps = _saved(activity: 'walking');
      final native = _mutate(gps, (d) {
        d['coverage']['moving_support_sources'] = ['native_pedometer_gait'];
        d['calorie_scope'] = 'supported_step_intervals_only';
        d['calorie_supported_step_distance_m'] = d.remove(
          'calorie_supported_gps_distance_m',
        );
        d['calorie_supported_step_moving_ms'] = d.remove(
          'calorie_supported_gps_moving_ms',
        );
        d['step_distance_m'] = 400;
        d['adaptive_tracking']['epochs'][0]['source'] = 'motion';
        d['adaptive_tracking']['intervals'][0]['source'] = 'motion';
      });
      expect(native.savedCalorieProjection.recomputed, isTrue);
      expect(native.displayCaloriesKcal, gps.displayCaloriesKcal);
      final mixed = _mutate(gps, (d) {
        d.remove('calorie_scope');
        d['coverage']['moving_support_sources'] = [
          'gps_accepted_edge_ticks',
          'native_pedometer_gait',
        ];
        d['calorie_supported_gps_distance_m'] = 100;
        d['calorie_supported_gps_moving_ms'] = 30000;
        d['calorie_supported_step_distance_m'] = 100;
        d['calorie_supported_step_moving_ms'] = 30000;
        d['step_distance_m'] = 200;
        d['gps_live_distance_m'] = 200;
        d['adaptive_tracking']['epochs'] = [
          {'start_us': 0, 'end_us': 30000000, 'paused': false, 'source': 'gps'},
          {
            'start_us': 30000000,
            'end_us': 120000000,
            'paused': false,
            'source': 'motion',
          },
        ];
        d['adaptive_tracking']['intervals'] = [
          {
            'epoch': 0,
            'start_us': 0,
            'end_us': 30000000,
            'meters': 200,
            'source': 'gps',
          },
          {
            'epoch': 1,
            'start_us': 30000000,
            'end_us': 60000000,
            'meters': 200,
            'source': 'motion',
          },
        ];
      });
      final result = mixed.savedCalorieProjection;
      expect(result.recomputed, isTrue);
      expect(result.kcal, gps.displayCaloriesKcal);
      expect(result.sources.length, 2);
      expect(result.sourceMetres, 200);
      expect(result.sourceMovingMs, 60000);
      final overlap = _mutate(
        mixed,
        (d) => d['adaptive_tracking']['intervals'][1]['start_us'] = 29000000,
      );
      expect(overlap.savedCalorieProjection.recomputed, isFalse);
      expect(
        native
            .copyWith(activityType: 'cycling')
            .savedCalorieProjection
            .recomputed,
        isFalse,
      );
    },
  );

  test(
    'existing capture validation remains authoritative and timer-only/zero never invent energy',
    () {
      final capture = _mutate(_saved(), (d) {
        d['calorie_scope'] = 'accepted_capture_edges_under_tick_budget_v1';
        d['calorie_evidence'] = {
          'version': 1,
          'basis':
              'accepted_capture_edges_corroborated_by_positive_timer_events',
          'selection': 'chronological_whole_edge_under_supported_moving_budget',
          'capture_duration_us': 60000000,
          'selected_edge_count': 1,
        };
      });
      expect(capture.savedCalorieProjection.recomputed, isTrue);
      expect(capture.displayCaloriesKcal, 5);
      final broken = _mutate(
        capture,
        (d) => d['calorie_evidence']['capture_duration_us'] = 59999999,
      );
      expect(broken.displayCaloriesKcal, isNull);
      final zero = _mutate(_saved(), (d) {
        d.remove('calorie_supported_gps_distance_m');
        d.remove('calorie_supported_gps_moving_ms');
        final c = d['coverage'];
        c['supported_moving_ms'] = 0;
        c['confirmed_stationary_ms'] = 120000;
        c['unknown_active_ms'] = 0;
        c['coverage_completeness'] = 'confirmed_zero';
        c['moving_availability'] = 'confirmed_zero';
        c['moving_support_sources'] = ['none'];
        c['stationary_evidence_basis'] = 'gps_stationary_sensor_policy';
        c['distance_time_alignment'] = 'not_applicable';
        c['metric_availability']['calories'] = 'available';
      }).copyWith(distanceKm: 0, movingTimeSec: 0);
      expect(zero.displayCaloriesKcal, 0);
      expect(zero.savedCalorieProjection.recomputed, isFalse);
      expect(
        HistoryCoverageCache().computeSummary([zero]).caloriesText,
        '0 kcal',
      );
    },
  );

  for (final lang in [AppLanguage.vi, AppLanguage.en]) {
    testWidgets(
      'actual saved genuine fraction keeps numeric1 and individual/single summary sub-one ${lang.name}',
      (tester) async {
        final raw = _saved(raw: 1, movingMs: 10000, metres: 30);
        expect(raw.savedCalorieProjection.recomputed, isTrue);
        expect(
          raw.savedCalorieProjection.calculation!.unroundedKcal,
          closeTo(5 / 6, 1e-12),
        );
        expect(raw.displayCaloriesKcal, 1);
        expect(raw.savedCalorieProjection.lessThanOne, isTrue);
        final cache = HistoryCoverageCache();
        final single = cache.computeSummary([raw]);
        expect(single.calories, 1);
        expect(single.caloriesText, '<1 kcal');
        final multiple = cache.computeSummary([raw, raw]);
        expect(multiple.calories, 2);
        expect(multiple.caloriesText, '~2 kcal');
        expect(
          WorkoutTelemetryResolver.fromSession(
            raw,
            useMetricUnits: true,
            currentLang: lang,
          ).caloriesWithUnit,
          '<1 kcal',
        );
        for (final widget in <Widget>[
          HistoryWorkoutDetailPreview(
            workout: raw,
            coverageCache: cache,
            useMetricUnits: true,
            currentLang: lang,
          ),
          KineticHistoryTelemetryBento(
            summary: single,
            useMetricUnits: true,
            currentLang: lang,
          ),
          KineticDetailsTelemetryListCard(
            workout: raw,
            useMetricUnits: true,
            currentLang: lang,
          ),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: KineticTheme.darkTheme,
              home: Scaffold(body: SingleChildScrollView(child: widget)),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('<1'), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
