import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/constants/db_tables.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

// Goal state
final userGoalProvider =
    StateNotifierProvider<UserGoalNotifier, AsyncValue<UserGoal?>>((ref) {
      try {
        return UserGoalNotifier(ref.watch(supabaseClientProvider));
      } catch (_) {
        return UserGoalNotifier(null);
      }
    });

class UserGoalNotifier extends StateNotifier<AsyncValue<UserGoal?>> {
  UserGoalNotifier(this._supabase) : super(const AsyncValue.loading()) {
    _load();
  }

  final SupabaseClient? _supabase;
  int _generation = 0;

  Future<UserGoal?> _fetchGoal(String userId) async {
    final client = _supabase;
    if (client == null) return null;
    final row = await client
        .from(DbTables.userGoals)
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return UserGoal.fromMap(row);
  }

  Future<void> _upsertGoal(UserGoal goal) async {
    final client = _supabase;
    if (client == null) return;
    final data = <String, dynamic>{...goal.toMap()};
    if (goal.id.isNotEmpty) {
      data['id'] = goal.id;
    }
    await client.from(DbTables.userGoals).upsert(data, onConflict: 'user_id');
  }

  Future<void> _load() async {
    final generation = ++_generation;
    state = const AsyncValue.loading();
    if (kDebugBypassAuth) {
      state = AsyncValue.data(
        UserGoal(
          id: 'debug-goal-1',
          userId: 'debug-user',
          goalType: GoalType.distance,
          targetValue: 30.0,
          period: GoalPeriod.weekly,
          createdAt: DateTime.now().subtract(const Duration(days: 30)),
          updatedAt: DateTime.now(),
        ),
      );
      return;
    }
    final client = _supabase;
    if (client == null) {
      state = const AsyncValue.data(null);
      return;
    }
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      state = const AsyncValue.data(null);
      return;
    }
    try {
      final goal = await _fetchGoal(userId);
      if (mounted && generation == _generation) state = AsyncValue.data(goal);
    } catch (e, st) {
      if (mounted && generation == _generation) state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() => _load();

  /// Save or update the goal.
  Future<void> saveGoal(UserGoal goal) async {
    final generation = ++_generation;
    try {
      await _upsertGoal(goal);
      if (mounted && generation == _generation) state = AsyncValue.data(goal);
    } catch (e, st) {
      if (mounted && generation == _generation) state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> deleteGoal() async {
    final generation = ++_generation;
    final client = _supabase;
    if (client == null) return;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    await client.from(DbTables.userGoals).delete().eq('user_id', userId);
    if (mounted && generation == _generation) {
      state = const AsyncValue.data(null);
    }
  }
}

// Goal progress
class GoalProgress {
  final double current;
  final double target;
  final String unit;
  final bool available;
  final bool estimated;

  const GoalProgress({
    required this.current,
    required this.target,
    required this.unit,
    this.available = true,
    this.estimated = false,
  });

  double get ratio => target > 0 ? (current / target).clamp(0.0, 1.0) : 0;
  int get percent => (ratio * 100).round();
  bool get isAchieved => available && current >= target;

  String get currentLabel {
    if (!available) return '—';
    if (unit == 'km' || unit == 'mi') return current.toStringAsFixed(1);
    return current.toInt().toString();
  }

  String get targetLabel {
    if (unit == 'km' || unit == 'mi') return target.toStringAsFixed(0);
    return target.toInt().toString();
  }
}

/// Computes goal progress from cached workouts.
final goalProgressProvider = Provider<GoalProgress?>((ref) {
  final today = ref.watch(localDateProvider);
  final goalAsync = ref.watch(userGoalProvider);
  final workoutsAsync = ref.watch(workoutListProvider);
  final useMetricUnits = ref.watch(metricUnitsPreferenceProvider).value ?? true;

  final goal = goalAsync.valueOrNull;
  final workouts = workoutsAsync.valueOrNull;

  if (goal == null || workouts == null) return null;

  // Period start
  final now = today;
  final periodStart = goal.period == GoalPeriod.weekly
      ? DateTime(now.year, now.month, now.day - now.weekday + 1)
      : DateTime(now.year, now.month, 1);

  final creditMetric = switch (goal.goalType) {
    GoalType.distance => FitnessCreditMetric.distance,
    GoalType.workouts => FitnessCreditMetric.workout,
    GoalType.calories => FitnessCreditMetric.calories,
  };
  final relevant = WorkoutEligibility.credited(workouts, metric: creditMetric)
      .where(
        (w) => !DateTimeHelper.localDateOnly(w.startedAt).isBefore(periodStart),
      )
      .toList();

  double current;
  var available = true;
  var estimated = false;
  switch (goal.goalType) {
    case GoalType.distance:
      current = relevant.fold(0.0, (s, w) => s + w.distanceKm);
      break;
    case GoalType.workouts:
      current = relevant.length.toDouble();
      break;
    case GoalType.calories:
      final energy = PersonalCalories.summarize(
        workouts,
        start: periodStart,
        end: today,
      );
      available = energy.kcal != null;
      current = energy.kcal ?? 0;
      estimated = energy.includesPartialEstimates;
      break;
  }

  return GoalProgress(
    available: available,
    estimated: estimated,
    current: goal.goalType == GoalType.distance && !useMetricUnits
        ? WorkoutFormatters.kmToMi(current)
        : current,
    target: goal.goalType == GoalType.distance && !useMetricUnits
        ? WorkoutFormatters.kmToMi(goal.targetValue)
        : goal.targetValue,
    unit: goal.goalType == GoalType.distance
        ? WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits)
        : goal.unit,
  );
});
