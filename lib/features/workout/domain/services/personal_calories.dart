import '../entities/workout_session.dart';
import 'saved_calorie_projection.dart';
import 'workout_eligibility.dart';

class PersonalCalorieSummary {
  const PersonalCalorieSummary({
    required this.totalKcal,
    required this.available,
    required this.includesPartialEstimates,
    required this.includedCalorieCount,
    required this.missingCalorieWorkouts,
    required this.subOneCalorieWorkouts,
  });
  final int totalKcal,
      includedCalorieCount,
      missingCalorieWorkouts,
      subOneCalorieWorkouts;
  final bool available, includesPartialEstimates;
  bool get singleWorkoutLessThanOne =>
      includedCalorieCount == 1 && subOneCalorieWorkouts == 1;
}

class HistoryCaloriesSummary {
  const HistoryCaloriesSummary({
    required this.totalKcal,
    required this.caloriesEstimated,
    required this.missingCalorieWorkouts,
    required this.subOneCalorieWorkouts,
    required this.includedCalorieCount,
  });
  final int? totalKcal;
  final bool caloriesEstimated;
  final int missingCalorieWorkouts, subOneCalorieWorkouts, includedCalorieCount;
  bool get singleWorkoutLessThanOne =>
      includedCalorieCount == 1 && subOneCalorieWorkouts == 1;
  static HistoryCaloriesSummary summarize(
    Iterable<WorkoutSession> workouts, {
    SavedCalorieDisplay Function(WorkoutSession)? resolveDisplay,
  }) {
    var sum = 0, missing = 0, sub = 0, included = 0;
    var partial = false;
    for (final w in workouts) {
      final d = resolveDisplay?.call(w) ?? SavedCalorieProjection.resolve(w);
      if (!d.available || d.roundedKcal == null) {
        missing++;
        continue;
      }
      sum += d.roundedKcal!;
      included++;
      if (d.lessThanOne) sub++;
      partial |= d.isPartial;
    }
    return HistoryCaloriesSummary(
      totalKcal: included == 0 ? null : sum,
      caloriesEstimated: partial || (included > 0 && missing > 0),
      missingCalorieWorkouts: missing,
      subOneCalorieWorkouts: sub,
      includedCalorieCount: included,
    );
  }
}

abstract final class PersonalCalories {
  static bool _sameFacts(WorkoutSession a, WorkoutSession b) =>
      a.userId == b.userId &&
      a.id == b.id &&
      a.routeMatchMetricsJson == b.routeMatchMetricsJson &&
      a.caloriesKcal == b.caloriesKcal &&
      a.distanceKm == b.distanceKm &&
      a.durationSec == b.durationSec &&
      a.movingTimeSec == b.movingTimeSec &&
      a.steps == b.steps &&
      a.activityType == b.activityType &&
      a.startedAt == b.startedAt &&
      a.endedAt == b.endedAt &&
      a.mode == b.mode &&
      a.filteredRouteJson == b.filteredRouteJson &&
      a.matchedRouteJson == b.matchedRouteJson &&
      a.routeDistanceSource == b.routeDistanceSource &&
      a.matchedDistanceKm == b.matchedDistanceKm;

  static PersonalCalorieSummary summarize(
    Iterable<WorkoutSession> workouts, {
    required String ownerId,
    required DateTime startLocalDate,
    required DateTime endLocalDate,
    SavedCalorieDisplay Function(WorkoutSession)? resolveDisplay,
  }) {
    final start = DateTime(
      startLocalDate.year,
      startLocalDate.month,
      startLocalDate.day,
    );
    final end = DateTime(
      endLocalDate.year,
      endLocalDate.month,
      endLocalDate.day,
    );
    final groups = <String, List<WorkoutSession>>{};
    if (ownerId.trim().isNotEmpty) {
      for (final w in workouts) {
        if (w.userId != ownerId || w.id.isEmpty) continue;
        groups.putIfAbsent(w.id, () => []).add(w);
      }
    }
    final unique = <WorkoutSession>[];
    for (final group in groups.values) {
      if (group.any((w) => !_sameFacts(w, group.first))) {
        continue;
      }
      final w = group.first;
      final local = w.startedAt.toLocal();
      final date = DateTime(local.year, local.month, local.day);
      if (WorkoutEligibility.status(w) != WorkoutEligibilityStatus.valid ||
          date.isBefore(start) ||
          date.isAfter(end)) {
        continue;
      }
      unique.add(w);
    }
    final h = HistoryCaloriesSummary.summarize(
      unique,
      resolveDisplay: resolveDisplay,
    );
    return PersonalCalorieSummary(
      totalKcal: h.totalKcal ?? 0,
      available: h.totalKcal != null,
      includesPartialEstimates: h.caloriesEstimated,
      includedCalorieCount: h.includedCalorieCount,
      missingCalorieWorkouts: h.missingCalorieWorkouts,
      subOneCalorieWorkouts: h.subOneCalorieWorkouts,
    );
  }
}
