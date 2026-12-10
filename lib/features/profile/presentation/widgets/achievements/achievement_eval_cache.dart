import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart' show listEquals;

class AchievementBadgeSummary {
  const AchievementBadgeSummary({
    required this.workouts,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalDistanceKm,
    required this.badges,
    required this.unlockedCount,
    required this.nextMilestone,
  });

  final List<WorkoutSession> workouts;
  final int currentStreak;
  final int longestStreak;
  final double totalDistanceKm;
  final List<AchievementBadge> badges;
  final int unlockedCount;
  final AchievementBadge? nextMilestone;
}

class AchievementEvaluationCache {
  String? _userId;
  AchievementBadgeSummary? _badgeCache;
  List<WorkoutSession>? _recordsWorkouts;
  String? _recordActivity;
  DetailedPersonalRecords? _records;

  void clear() {
    _userId = null;
    _badgeCache = null;
    _recordsWorkouts = null;
    _recordActivity = null;
    _records = null;
  }

  void _syncUserScope(String? userId) {
    if (_userId != userId) {
      clear();
      _userId = userId;
    }
  }

  double _sumDisplayableDistanceKm(List<WorkoutSession> workouts) {
    var total = 0.0;
    for (final workout in workouts) {
      final resolution = workout.measurementCoverage;
      final distance = workout.displayDistanceKm;
      final visible = WorkoutFormatters.canDisplayDistance(
        distanceKm: distance,
        distanceAvailability: resolution.coverage?.metricAvailability.distance,
        isCoverageMalformed: resolution.isMalformed,
      );
      if (!visible || distance <= 0) {
        continue;
      }
      final next = total + distance;
      if (next.isFinite) {
        total = next;
      }
    }
    return total;
  }

  (int unlockedCount, AchievementBadge? nextMilestone) _summarizeBadges(
    List<AchievementBadge> badges,
  ) {
    var unlockedCount = 0;
    AchievementBadge? nearest;
    for (final badge in badges) {
      if (badge.isUnlocked) {
        unlockedCount += 1;
        continue;
      }
      if (nearest == null ||
          safeBadgeProgress(badge) > safeBadgeProgress(nearest)) {
        nearest = badge;
      }
    }
    return (unlockedCount, nearest);
  }

  AchievementBadgeSummary evaluateBadges(
    List<WorkoutSession> workouts,
    StreakData streak, {
    String? userId,
  }) {
    _syncUserScope(userId);
    final existing = _badgeCache;
    final matches =
        existing != null &&
        existing.currentStreak == streak.currentStreak &&
        existing.longestStreak == streak.longestStreak &&
        listEquals(existing.workouts, workouts);
    if (matches) {
      return existing;
    }
    final snapshot = List<WorkoutSession>.unmodifiable(workouts);
    final totalDistanceKm = _sumDisplayableDistanceKm(snapshot);
    final badges = AchievementEvaluator.evaluateAchievements(
      workouts: snapshot,
      currentStreak: streak.currentStreak,
      longestStreak: streak.longestStreak,
      totalDistanceKm: totalDistanceKm,
    );
    final (unlockedCount, nearest) = _summarizeBadges(badges);
    final computed = AchievementBadgeSummary(
      workouts: snapshot,
      currentStreak: streak.currentStreak,
      longestStreak: streak.longestStreak,
      totalDistanceKm: totalDistanceKm,
      badges: badges,
      unlockedCount: unlockedCount,
      nextMilestone: nearest,
    );
    _badgeCache = computed;
    return computed;
  }

  DetailedPersonalRecords evaluateRecords(
    List<WorkoutSession> workouts,
    String activityType, {
    String? userId,
  }) {
    _syncUserScope(userId);
    final normalizedActivity = activityType.toLowerCase();
    final existing = _records;
    final matches =
        existing != null &&
        _recordActivity == normalizedActivity &&
        listEquals(_recordsWorkouts, workouts);
    if (matches) {
      return existing;
    }
    final snapshot = List<WorkoutSession>.unmodifiable(workouts);
    final scoped = snapshot
        .where((w) => w.activityType.toLowerCase() == normalizedActivity)
        .toList();
    final computed = DetailedPersonalRecords.fromWorkouts(scoped);
    _recordsWorkouts = snapshot;
    _recordActivity = normalizedActivity;
    _records = computed;
    return computed;
  }
}
