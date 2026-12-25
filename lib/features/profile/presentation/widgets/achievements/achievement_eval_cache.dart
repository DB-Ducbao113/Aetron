import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:flutter/foundation.dart' show listEquals;

class AchievementBadgeSummary {
  const AchievementBadgeSummary({
    required this.workouts,
    required this.workoutCount,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalDistanceKm,
    required this.badges,
    required this.unlockedCount,
    required this.nextMilestone,
  });

  final List<WorkoutSession> workouts;
  final int workoutCount;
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

  double _sumCreditedDistanceKm(List<WorkoutSession> workouts) =>
      WorkoutEligibility.credited(
        workouts,
        metric: FitnessCreditMetric.distance,
      ).fold<double>(0, (sum, workout) => sum + workout.distanceKm);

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
    if (userId != null) {
      workouts = workouts
          .where((workout) => workout.userId == userId)
          .toList(growable: false);
    }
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
    final totalDistanceKm = _sumCreditedDistanceKm(snapshot);
    final badges = AchievementEvaluator.evaluateAchievements(
      workouts: snapshot,
      currentStreak: streak.currentStreak,
      longestStreak: streak.longestStreak,
      totalDistanceKm: totalDistanceKm,
    );
    final (unlockedCount, nearest) = _summarizeBadges(badges);
    final computed = AchievementBadgeSummary(
      workouts: snapshot,
      workoutCount: WorkoutEligibility.credited(
        snapshot,
        ownerId: userId,
      ).length,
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
    if (userId != null) {
      workouts = workouts
          .where((workout) => workout.userId == userId)
          .toList(growable: false);
    }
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
