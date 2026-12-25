import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/home/domain/weekly_distance_goal.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class HomeWeeklyStats {
  final DateTime startOfWeek;
  final double weeklyDistanceKm;
  final double? weeklyCalories;
  final bool caloriesEstimated;
  final int weeklyWorkoutsDurationSec;
  final int workoutCount;
  final Set<int> activeWeekdays;

  const HomeWeeklyStats({
    required this.startOfWeek,
    required this.weeklyDistanceKm,
    required this.weeklyCalories,
    this.caloriesEstimated = false,
    required this.weeklyWorkoutsDurationSec,
    required this.workoutCount,
    required this.activeWeekdays,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeWeeklyStats &&
          other.startOfWeek == startOfWeek &&
          other.weeklyDistanceKm == weeklyDistanceKm &&
          other.weeklyCalories == weeklyCalories &&
          other.caloriesEstimated == caloriesEstimated &&
          other.weeklyWorkoutsDurationSec == weeklyWorkoutsDurationSec &&
          other.workoutCount == workoutCount &&
          setEquals(other.activeWeekdays, activeWeekdays);

  @override
  int get hashCode => Object.hash(
    startOfWeek,
    weeklyDistanceKm,
    weeklyCalories,
    caloriesEstimated,
    weeklyWorkoutsDurationSec,
    workoutCount,
    Object.hashAllUnordered(activeWeekdays),
  );
}

@immutable
class HomeWeeklyHeroData {
  final double? current;
  final double target;
  final String unit;
  final double distanceTargetKm;
  final bool estimated;

  const HomeWeeklyHeroData({
    required this.current,
    required this.target,
    required this.unit,
    required this.distanceTargetKm,
    this.estimated = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeWeeklyHeroData &&
          other.current == current &&
          other.target == target &&
          other.unit == unit &&
          other.distanceTargetKm == distanceTargetKm &&
          other.estimated == estimated;

  @override
  int get hashCode =>
      Object.hash(current, target, unit, distanceTargetKm, estimated);
}

@immutable
class HomeActiveDates {
  final Set<DateTime> dates;

  const HomeActiveDates(this.dates);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeActiveDates && setEquals(other.dates, dates);

  @override
  int get hashCode => Object.hashAllUnordered(dates);
}

DateTime startOfHomeWeek(DateTime date) {
  final local = DateTimeHelper.localDateOnly(date);
  return DateTime(local.year, local.month, local.day - local.weekday + 1);
}

String formatHomeWeekDateRange(DateTime startOfWeek) {
  final endOfWeek = DateTime(
    startOfWeek.year,
    startOfWeek.month,
    startOfWeek.day + 6,
  );
  final startDay = startOfWeek.day.toString().padLeft(2, '0');
  final startMonth = startOfWeek.month.toString().padLeft(2, '0');
  final endDay = endOfWeek.day.toString().padLeft(2, '0');
  final endMonth = endOfWeek.month.toString().padLeft(2, '0');
  return '$startDay/$startMonth – $endDay/$endMonth';
}

double monthlyTargetToWeeklyTarget(double monthlyTarget, DateTime startOfWeek) {
  final monthStart = DateTime(startOfWeek.year, startOfWeek.month, 1);
  final nextMonth = DateTime(monthStart.year, monthStart.month + 1, 1);
  final daysInMonth = DateTime.utc(
    nextMonth.year,
    nextMonth.month,
    1,
  ).difference(DateTime.utc(monthStart.year, monthStart.month, 1)).inDays;
  return monthlyTarget / (daysInMonth / 7.0);
}

String localizeHomeActivityType(String activityType, bool isVi) {
  final trimmed = activityType.trim();
  return switch (trimmed.toLowerCase()) {
    'cycling' || 'bike' => isVi ? 'Đạp xe' : 'Cycling',
    'running' || 'run' => isVi ? 'Chạy bộ' : 'Running',
    'walking' || 'walk' => isVi ? 'Đi bộ' : 'Walking',
    '' => isVi ? 'Buổi tập' : 'Workout',
    _ =>
      isVi ? 'Buổi tập' : '${trimmed[0].toUpperCase()}${trimmed.substring(1)}',
  };
}

(double?, String) _resolveGoalMetric({
  required GoalType goalType,
  required HomeWeeklyStats weekly,
  required bool useMetricUnits,
  required AppLanguage language,
}) {
  switch (goalType) {
    case GoalType.distance:
      final current = useMetricUnits
          ? weekly.weeklyDistanceKm
          : WorkoutFormatters.kmToMi(weekly.weeklyDistanceKm);
      final unit = WorkoutFormatters.distanceUnitLabel(
        useMetric: useMetricUnits,
      );
      return (current, unit);
    case GoalType.workouts:
      final unit = language == AppLanguage.vi ? 'buổi' : 'sessions';
      return (weekly.workoutCount.toDouble(), unit);
    case GoalType.calories:
      return (weekly.weeklyCalories, 'kcal');
  }
}

final homeWeeklyStatsProvider = Provider<HomeWeeklyStats>((ref) {
  final workouts =
      ref.watch(workoutListProvider.select((async) => async.valueOrNull)) ??
      const <WorkoutSession>[];
  final start = startOfHomeWeek(ref.watch(localDateProvider));
  final end = DateTime(start.year, start.month, start.day + 6);

  final weeklyWorkouts = workouts.where((workout) {
    final date = DateTimeHelper.localDateOnly(workout.startedAt);
    return !date.isBefore(start) && !date.isAfter(end);
  }).toList()..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  final credited = WorkoutEligibility.credited(weeklyWorkouts);
  final distance = WorkoutEligibility.credited(
    weeklyWorkouts,
    metric: FitnessCreditMetric.distance,
  );
  final duration = WorkoutEligibility.credited(
    weeklyWorkouts,
    metric: FitnessCreditMetric.duration,
  );
  final energy = PersonalCalories.summarize(
    workouts,
    ownerId: _calorieOwner(ref),
    startLocalDate: start,
    endLocalDate: ref.watch(localDateProvider),
    resolveDisplay: (w) => SavedCalorieProjection.resolve(
      w,
      proof: LocalCalorieProofStore.resolveForWorkout(w),
    ),
  );
  return HomeWeeklyStats(
    startOfWeek: start,
    weeklyDistanceKm: distance.fold<double>(
      0,
      (sum, workout) => sum + workout.distanceKm,
    ),
    weeklyCalories: energy.totalKcal.toDouble(),
    caloriesEstimated: energy.includesPartialEstimates,
    weeklyWorkoutsDurationSec: duration.fold<int>(
      0,
      (sum, workout) => sum + workout.durationSec,
    ),
    workoutCount: credited.length,
    activeWeekdays: Set<int>.unmodifiable(
      credited.map((w) => w.startedAt.toLocal().weekday),
    ),
  );
});

final homeWeeklyHeroProvider = Provider<HomeWeeklyHeroData>((ref) {
  final currentLang = ref.watch(appLanguageProvider);
  final weekly = ref.watch(homeWeeklyStatsProvider);
  final goalTuple = ref.watch(
    userGoalProvider.select(
      (async) => switch (async.valueOrNull) {
        final goal? => (goal.goalType, goal.targetValue, goal.period),
        null => null,
      },
    ),
  );
  final useMetricUnits = ref.watch(
    metricUnitsPreferenceProvider.select((async) => async.value ?? true),
  );

  if (goalTuple != null) {
    final (goalType, targetValue, period) = goalTuple;
    final (current, unit) = _resolveGoalMetric(
      goalType: goalType,
      weekly: weekly,
      useMetricUnits: useMetricUnits,
      language: currentLang,
    );
    final rawTarget = period == GoalPeriod.weekly
        ? targetValue
        : monthlyTargetToWeeklyTarget(targetValue, weekly.startOfWeek);
    final scaledTarget = goalType == GoalType.distance && !useMetricUnits
        ? WorkoutFormatters.kmToMi(rawTarget)
        : rawTarget;
    final target = scaledTarget <= 0 ? 1.0 : scaledTarget;
    final distanceTargetKm = goalType == GoalType.distance
        ? rawTarget
        : kFallbackWeeklyDistanceTargetKm;
    return HomeWeeklyHeroData(
      current: current,
      estimated: goalType == GoalType.calories && weekly.caloriesEstimated,
      target: target,
      unit: unit,
      distanceTargetKm: distanceTargetKm,
    );
  }

  final distance = useMetricUnits
      ? weekly.weeklyDistanceKm
      : WorkoutFormatters.kmToMi(weekly.weeklyDistanceKm);
  final distanceUnit = WorkoutFormatters.distanceUnitLabel(
    useMetric: useMetricUnits,
  );
  return HomeWeeklyHeroData(
    current: distance,
    target: fallbackWeeklyDistanceTargetDisplay(useMetricUnits: useMetricUnits),
    unit: distanceUnit,
    distanceTargetKm: kFallbackWeeklyDistanceTargetKm,
  );
});

final homeStreakActiveDatesProvider = Provider<HomeActiveDates>((ref) {
  final workouts =
      ref.watch(workoutListProvider.select((async) => async.valueOrNull)) ??
      const <WorkoutSession>[];
  final dates = Set<DateTime>.unmodifiable(
    WorkoutEligibility.credited(
      workouts,
    ).map((workout) => DateTimeHelper.localDateOnly(workout.startedAt)),
  );
  return HomeActiveDates(dates);
});

String _calorieOwner(Ref ref) {
  try {
    return ref.watch(currentUserIdProvider) ?? '';
  } catch (_) {
    return '';
  }
}
