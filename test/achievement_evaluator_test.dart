import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AchievementEvaluator Tests', () {
    test('Empty workouts returns all badges locked', () {
      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [],
        currentStreak: 0,
        longestStreak: 0,
        totalDistanceKm: 0.0,
      );

      expect(badges.length, 18);
      expect(badges.every((b) => !b.isUnlocked), isTrue);
    });

    test('distance achievement cannot imply credited session or calories', () {
      final now = DateTime.utc(2026, 12, 7);
      final measured = WorkoutSession(
        id: 'distance-only',
        userId: 'u1',
        activityType: 'running',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 30)),
        createdAt: now,
        durationSec: 1800,
        distanceKm: 25,
        steps: 2500,
        avgSpeedKmh: 50,
        caloriesKcal: 900,
        mode: 'outdoor',
        routeMatchMetricsJson: jsonEncode({
          'achievement_eligibility': {
            'version': 1,
            'status': 'valid',
            'authority': 'server',
            'evidence': {
              'credit_contract': {
                'version': 1,
                'distance': true,
                'duration': false,
                'steps': false,
                'calories': false,
                'workout': true,
                'personal_records': false,
                'distance_km': 25,
                'duration_sec': null,
                'steps_count': null,
                'calories_kcal': null,
              },
            },
          },
        }),
      );
      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [measured],
        currentStreak: 1,
        longestStreak: 1,
        totalDistanceKm: 25,
      );
      expect(
        badges.firstWhere((b) => b.id == 'distance_25k').isUnlocked,
        isTrue,
      );
      expect(
        badges.firstWhere((b) => b.id == 'first_signal').isUnlocked,
        isTrue,
      );
      expect(
        badges.firstWhere((b) => b.id == 'calorie_reactor').isUnlocked,
        isFalse,
      );
      expect(
        badges.firstWhere((b) => b.id == 'pace_breaker').isUnlocked,
        isFalse,
      );
    });

    test(
      'pace credit uses bound duration even when coverage claims less time',
      () {
        final now = DateTime.utc(2026, 12, 7);
        final session = WorkoutSession(
          id: 'pace-bound',
          userId: 'u1',
          activityType: 'running',
          startedAt: now,
          endedAt: now.add(const Duration(minutes: 30)),
          createdAt: now,
          durationSec: 1800,
          distanceKm: 3,
          steps: 3000,
          avgSpeedKmh: 18,
          caloriesKcal: 100,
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
                  'duration': true,
                  'steps': false,
                  'calories': false,
                  'workout': true,
                  'personal_records': true,
                  'distance_km': 3,
                  'duration_sec': 1800,
                  'steps_count': null,
                  'calories_kcal': null,
                },
              },
            },
            'coverage': {
              'coverage_version': 1,
              'elapsed_active_ms': 600000,
              'manual_paused_ms': 0,
              'supported_moving_ms': 600000,
              'confirmed_stationary_ms': 0,
              'unknown_active_ms': 0,
              'coverage_completeness': 'complete_positive',
              'moving_availability': 'complete',
              'moving_support_sources': ['gps_accepted_edge_ticks'],
              'stationary_evidence_basis': 'none',
              'clock_basis': {
                'elapsed_clock': 'monotonic_stopwatch',
                'capture_clock_mapping': 'compatible_utc_wall',
                'wall_clock_reversal_observed': false,
              },
              'distance_time_alignment': 'aligned_gps_edges',
              'metric_availability': {
                'distance': 'available',
                'avg_speed': 'available',
                'avg_pace': 'available',
                'moving_speed': 'available',
                'moving_pace': 'available',
                'cadence': 'available',
                'calories': 'unavailable',
                'max_speed': 'unavailable',
              },
              'weight_kg_used': null,
              'weight_provenance': 'unavailable',
              'energy_basis': 'unavailable',
              'met_code_used': null,
              'met_value_used': null,
            },
          }),
        );
        final badges = AchievementEvaluator.evaluateAchievements(
          workouts: [session],
          currentStreak: 1,
          longestStreak: 1,
          totalDistanceKm: 3,
        );
        expect(
          badges.firstWhere((b) => b.id == 'first_signal').isUnlocked,
          isTrue,
        );
        expect(
          badges.firstWhere((b) => b.id == 'pace_breaker').isUnlocked,
          isFalse,
        );
      },
    );

    test('1 workout unlocks First Signal badge', () {
      final now = DateTime.now();
      final workout = WorkoutSession(
        id: 'w1',
        userId: 'u1',
        activityType: 'running',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 20)),
        durationSec: 1200,
        distanceKm: 3.5,
        steps: 3000,
        avgSpeedKmh: 10.5,
        caloriesKcal: 250,
        mode: 'gps',
        createdAt: now,
        gpsAnalysis: const WorkoutGpsAnalysis(validDistanceKm: 3.5),
        routeMatchMetricsJson:
            '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
      );

      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [workout],
        currentStreak: 1,
        longestStreak: 1,
        totalDistanceKm: 3.5,
      );

      final firstSignal = badges.firstWhere((b) => b.id == 'first_signal');
      final gpsLocked = badges.firstWhere((b) => b.id == 'gps_locked');
      final pioneer5k = badges.firstWhere((b) => b.id == 'pioneer_5k');

      expect(firstSignal.isUnlocked, isTrue);
      expect(gpsLocked.isUnlocked, isTrue);
      expect(pioneer5k.isUnlocked, isFalse);
    });

    test(
      'Cycling does not unlock running-specific pace or half marathon achievements',
      () {
        final now = DateTime(2026, 8, 20);
        final workout = WorkoutSession(
          id: 'cycling',
          userId: 'u1',
          activityType: 'cycling',
          startedAt: now,
          endedAt: now.add(const Duration(hours: 1)),
          durationSec: 3600,
          distanceKm: 25,
          steps: 0,
          avgSpeedKmh: 25,
          caloriesKcal: 250,
          mode: 'gps',
          createdAt: now,
          routeMatchMetricsJson:
              '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
        );
        final badges = AchievementEvaluator.evaluateAchievements(
          workouts: [workout],
          currentStreak: 1,
          longestStreak: 1,
          totalDistanceKm: 25,
        );
        expect(
          badges.firstWhere((b) => b.id == 'half_marathon_21k').isUnlocked,
          isFalse,
        );
        expect(
          badges.firstWhere((b) => b.id == 'pace_breaker').isUnlocked,
          isFalse,
        );
        expect(
          badges.firstWhere((b) => b.id == 'distance_25k').isUnlocked,
          isTrue,
        );
      },
    );

    test('claimed streak cannot unlock badges without seven credited days', () {
      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [],
        currentStreak: 7,
        longestStreak: 7,
        totalDistanceKm: 15.0,
      );

      final spark3 = badges.firstWhere((b) => b.id == '3day_spark');
      final ignite7 = badges.firstWhere((b) => b.id == 'weekly_ignite');
      final orbit14 = badges.firstWhere((b) => b.id == '14day_orbit');

      expect(spark3.isUnlocked, isFalse);
      expect(ignite7.isUnlocked, isFalse);
      expect(orbit14.isUnlocked, isFalse);
    });

    test('Distance formatting and tier badges work correctly in VI and EN', () {
      final badge = AchievementBadge(
        id: 'test',
        tier: BadgeTier.gold,
        category: BadgeCategory.distance,
        titleVi: 'Thám Hiểm 100K',
        titleEn: 'Century Explorer',
        descriptionVi: 'Chinh phục 100 km',
        descriptionEn: 'Conquer 100 km',
        quoteVi: '100 km kiên cường',
        quoteEn: '100 km conquered',
        icon: BadgeTier.gold.tierIcon,
        currentValue: 45.5,
        targetValue: 100.0,
        unitVi: 'km',
        unitEn: 'km',
        isUnlocked: false,
      );

      expect(badge.tier.label(AppLanguage.vi), 'Vàng');
      expect(badge.tier.label(AppLanguage.en), 'Gold');
      expect(badge.progressPercent, 46);
      expect(badge.formattedProgress(AppLanguage.vi), '45.5 / 100 km');
      expect(badge.remainingText(AppLanguage.vi), 'Còn 54.5 km');
      expect(badge.remainingText(AppLanguage.en), '54.5 km left');
    });
  });
}
