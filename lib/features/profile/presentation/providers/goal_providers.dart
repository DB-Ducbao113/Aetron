import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/core/constants/db_tables.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

final _goalMutationQueues = Expando<_GoalMutationQueue>();

class _GoalMutationQueue {
  final _tails = <String, Future<void>>{};
  final _pending = <String, int>{};

  bool hasPending(String owner) => (_pending[owner] ?? 0) != 0;

  Future<void> run(String owner, Future<void> Function() operation) {
    final previous = _tails[owner] ?? Future<void>.value();
    final release = Completer<void>();
    _tails[owner] = release.future;
    _pending[owner] = (_pending[owner] ?? 0) + 1;
    return () async {
      try {
        await previous;
        await operation();
      } finally {
        final remaining = _pending[owner]! - 1;
        if (remaining == 0) {
          _pending.remove(owner);
        } else {
          _pending[owner] = remaining;
        }
        if (identical(_tails[owner], release.future)) _tails.remove(owner);
        release.complete();
      }
    }();
  }
}

// Goal state
final StateNotifierProvider<UserGoalNotifier, AsyncValue<UserGoal?>>
userGoalProvider =
    StateNotifierProvider<UserGoalNotifier, AsyncValue<UserGoal?>>((ref) {
      try {
        final client = ref.watch(supabaseClientProvider);
        final hub = ref.read(refreshMutationHubProvider);
        final notifier = UserGoalNotifier(
          client,
          sampler: ref.watch(refreshDataViewSamplerProvider),
          lane: ref.watch(refreshOwnerDomainLaneProvider),
          onMutation: hub.notify,
        );
        final subscription = client.auth.onAuthStateChange.listen(
          (_) => notifier.observeAuth(),
        );
        ref.onDispose(() => unawaited(subscription.cancel()));
        return notifier;
      } catch (_) {
        return UserGoalNotifier(null);
      }
    });

class UserGoalNotifier extends StateNotifier<AsyncValue<UserGoal?>> {
  UserGoalNotifier(
    this._supabase, {
    DataViewSampler? sampler,
    OwnerDomainLane? lane,
    AppRefreshCoordinator Function()? coordinator,
    void Function(OperationStamp)? onMutation,
  }) : _sampler =
           sampler ??
           LiveDataViewSampler(
             () => _supabase?.auth.currentSession,
             () => _supabase?.auth.currentUser?.id,
           ),
       _coordinator = coordinator,
       _onMutation = onMutation,
       super(const AsyncValue.loading()) {
    _lane = lane ?? SharedOwnerDomainLane(_sampler);
    _load();
  }

  final SupabaseClient? _supabase;
  final DataViewSampler _sampler;
  late final OwnerDomainLane _lane;
  final AppRefreshCoordinator Function()? _coordinator;
  final void Function(OperationStamp)? _onMutation;
  DataView? _publishedView;

  _GoalMutationQueue get _goalWrites =>
      _goalMutationQueues[_lane] ??= _GoalMutationQueue();

  bool _acceptsMutation(OperationStamp op, {String? entityOwner}) =>
      mounted &&
      _sampler.accepts(op.view, op.view.ownerId, entityOwner: entityOwner) &&
      _lane.mutationGeneration(op.view.ownerId, op.domain) == op.mutation;

  bool _accepts(OperationStamp op, {String? entityOwner}) =>
      mounted && _lane.accepts(op, op.view.ownerId, entityOwner: entityOwner);

  void observeAuth() => _discardForeignState();

  void _discardForeignState() {
    final previous = _publishedView;
    if (!mounted || previous == null) return;
    final current = _sampler.sample(previous.ownerId);
    if (current == null || current.ownerSegment != previous.ownerSegment) {
      _publishedView = null;
      state = const AsyncValue.data(null);
    } else {
      _publishedView = current;
    }
  }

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
    final owner = _supabase?.auth.currentUser?.id;
    final view = owner == null ? null : _sampler.sample(owner);
    _discardForeignState();
    if (view == null) {
      if (mounted && _publishedView == null) {
        state = const AsyncValue.data(null);
      }
      return;
    }
    await refreshStamped(_lane.beginRead(view, RefreshDomain.goal));
  }

  Future<DomainResult> refreshStamped(OperationStamp stamp) async {
    _discardForeignState();
    if (!_accepts(stamp) || _goalWrites.hasPending(stamp.view.ownerId)) {
      return _invalidated;
    }
    try {
      final goal = await _fetchGoal(stamp.view.ownerId);
      if (!_accepts(stamp, entityOwner: goal?.userId) ||
          _goalWrites.hasPending(stamp.view.ownerId)) {
        return _invalidated;
      }
      _publishedView = stamp.view;
      state = AsyncValue.data(goal);
      return DomainResult(
        fetch: goal == null ? FetchOutcome.empty : FetchOutcome.success,
        publication: PublishOutcome.remote,
        persistence: PersistOutcome.notApplicable,
      );
    } catch (error, stack) {
      if (!_accepts(stamp)) return _invalidated;
      if (_publishedView == null) state = AsyncValue.error(error, stack);
      return const DomainResult(
        fetch: FetchOutcome.error,
        publication: PublishOutcome.none,
        persistence: PersistOutcome.notApplicable,
        safeErrorCode: SafeErrorCode.remoteFailure,
      );
    }
  }

  static const _invalidated = DomainResult(
    fetch: FetchOutcome.invalidated,
    publication: PublishOutcome.none,
    persistence: PersistOutcome.notApplicable,
    invalidation: InvalidationReason.superseded,
  );

  Future<void> refresh() => _load();

  Future<void> saveGoal(UserGoal goal) async {
    final view = _sampler.sample(goal.userId);
    _discardForeignState();
    if (_supabase == null || view == null) {
      throw StateError('Goal session unavailable');
    }
    final coordinator = _coordinator?.call();
    final stamp = _lane.beginMutation(view, RefreshDomain.goal);
    return _goalWrites.run(view.ownerId, () async {
      var outcome = PersistOutcome.failed;
      try {
        if (!mounted ||
            !_sampler.accepts(view, goal.userId, entityOwner: goal.userId)) {
          return;
        }
        await _upsertGoal(goal);
        outcome = PersistOutcome.notApplicable;
        if (_acceptsMutation(stamp, entityOwner: goal.userId)) {
          _publishedView = view;
          state = AsyncValue.data(goal);
        }
      } catch (error, stack) {
        if (_acceptsMutation(stamp, entityOwner: goal.userId)) {
          if (_publishedView == null) state = AsyncValue.error(error, stack);
        }
        rethrow;
      } finally {
        _lane.finishMutation(stamp, outcome);
        _onMutation?.call(stamp);
        coordinator?.afterMutation(stamp);
      }
    });
  }

  Future<void> deleteGoal() async {
    final client = _supabase;
    final owner = client?.auth.currentUser?.id;
    final view = owner == null ? null : _sampler.sample(owner);
    _discardForeignState();
    if (client == null || owner == null || view == null) return;
    final coordinator = _coordinator?.call();
    final stamp = _lane.beginMutation(view, RefreshDomain.goal);
    return _goalWrites.run(owner, () async {
      var outcome = PersistOutcome.failed;
      try {
        if (!mounted || !_sampler.accepts(view, owner)) return;
        await client.from(DbTables.userGoals).delete().eq('user_id', owner);
        outcome = PersistOutcome.notApplicable;
        if (_acceptsMutation(stamp)) {
          _publishedView = view;
          state = const AsyncValue.data(null);
        }
      } catch (error, stack) {
        if (_acceptsMutation(stamp)) {
          if (_publishedView == null) state = AsyncValue.error(error, stack);
        }
        rethrow;
      } finally {
        _lane.finishMutation(stamp, outcome);
        _onMutation?.call(stamp);
        coordinator?.afterMutation(stamp);
      }
    });
  }
}

// Goal progress
class GoalProgress {
  final double current;
  final double target;
  final String unit;
  final bool available;
  final bool includesPartialEstimates;
  final int subOneCalorieWorkouts;
  final bool singleWorkoutLessThanOne;

  const GoalProgress({
    required this.current,
    required this.target,
    required this.unit,
    this.available = true,
    bool estimated = false,
    bool? includesPartialEstimates,
    this.subOneCalorieWorkouts = 0,
    this.singleWorkoutLessThanOne = false,
  }) : includesPartialEstimates = includesPartialEstimates ?? estimated;

  bool get estimated => includesPartialEstimates;
  double get ratio => target > 0 ? (current / target).clamp(0.0, 1.0) : 0;
  int get percent => (ratio * 100).round();
  bool get isAchieved => available && current >= target;

  String get currentLabel {
    if (!available) return '—';
    if (unit == 'kcal' && singleWorkoutLessThanOne) return '<1';
    if (unit == 'km' || unit == 'mi') return current.toStringAsFixed(1);
    return current.toInt().toString();
  }

  String? calorieQualifier({required bool isVi}) {
    if (unit != 'kcal') return null;
    if (!available) {
      return isVi ? 'Chưa có dữ liệu calo' : 'Calories unavailable';
    }
    if (singleWorkoutLessThanOne) {
      if (includesPartialEstimates) {
        return isVi
            ? 'Gồm ước tính một phần (<1 kcal)'
            : 'Includes a partial estimate (<1 kcal)';
      }
      return isVi
          ? 'Gồm 1 buổi dưới 1 kcal'
          : 'Includes 1 workout less than 1 kcal';
    }
    if (subOneCalorieWorkouts > 0) {
      final count = subOneCalorieWorkouts;
      if (includesPartialEstimates) {
        return isVi
            ? 'Gồm ước tính một phần & $count buổi <1 kcal'
            : 'Includes partial estimates & $count ${count == 1 ? 'workout' : 'workouts'} <1 kcal';
      }
      return isVi
          ? 'Gồm $count buổi <1 kcal'
          : 'Includes $count ${count == 1 ? 'workout' : 'workouts'} <1 kcal';
    }
    if (includesPartialEstimates) {
      return isVi ? 'Gồm ước tính một phần' : 'Includes partial estimates';
    }
    return null;
  }

  String calorieSemantics({required bool isVi, required String heading}) {
    if (!available) {
      return isVi
          ? '$heading: chưa có dữ liệu calo. Mục tiêu $targetLabel kilocalo.'
          : '$heading: calories unavailable. Target $targetLabel kilocalories.';
    }
    final value = singleWorkoutLessThanOne
        ? (isVi ? 'dưới 1' : 'less than 1')
        : currentLabel;
    final base = isVi
        ? '$heading: $value / $targetLabel kilocalo, $percent% hoàn thành.'
        : '$heading: $value / $targetLabel kilocalories, $percent% complete.';
    final qualifier = calorieQualifier(isVi: isVi);
    return qualifier == null ? base : '$base $qualifier.';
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
  PersonalCalorieSummary? calories;
  switch (goal.goalType) {
    case GoalType.distance:
      current = relevant.fold(0.0, (s, w) => s + w.distanceKm);
      break;
    case GoalType.workouts:
      current = relevant.length.toDouble();
      break;
    case GoalType.calories:
      calories = PersonalCalories.summarize(
        workouts,
        ownerId: _calorieOwner(ref),
        startLocalDate: periodStart,
        endLocalDate: today,
        resolveDisplay: (w) => SavedCalorieProjection.resolve(
          w,
          proof: LocalCalorieProofStore.resolveForWorkout(w),
        ),
      );
      available = calories.available;
      current = calories.totalKcal.toDouble();
      break;
  }

  return GoalProgress(
    available: available,
    includesPartialEstimates: calories?.includesPartialEstimates ?? false,
    subOneCalorieWorkouts: calories?.subOneCalorieWorkouts ?? 0,
    singleWorkoutLessThanOne: calories?.singleWorkoutLessThanOne ?? false,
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

String _calorieOwner(Ref ref) {
  try {
    return ref.watch(currentUserIdProvider) ?? '';
  } catch (_) {
    return '';
  }
}
