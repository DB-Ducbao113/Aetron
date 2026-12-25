import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';

final refreshDataViewSamplerProvider = Provider<DataViewSampler>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  final sampler = LiveDataViewSampler(
    () => auth.currentSession,
    () => auth.currentUser?.id,
  );
  final subscription = auth.onAuthStateChange.listen(
    (_) => sampler.onSdkEvent(),
  );
  ref.onDispose(() => unawaited(subscription.cancel()));
  return sampler;
});

// The registry has its own app lifetime; invalidating the public lane provider
// does not discard outstanding native writes or quarantines.
final _refreshLaneRegistryProvider = Provider<OwnerDomainLane>(
  (ref) => SharedOwnerDomainLane(ref.watch(refreshDataViewSamplerProvider)),
);
final refreshOwnerDomainLaneProvider = Provider<OwnerDomainLane>(
  (ref) => ref.watch(_refreshLaneRegistryProvider),
);

final Provider<DomainRefresh?> goalRefreshHandlerProvider =
    Provider<DomainRefresh?>((ref) {
      try {
        ref.read(supabaseClientProvider);
        final notifier = ref.read(userGoalProvider.notifier);
        return notifier.refreshStamped;
      } catch (_) {
        return null;
      }
    });
final workoutRefreshHandlerProvider = Provider<DomainRefresh?>((ref) {
  var disposed = false;
  ref.onDispose(() => disposed = true);
  final lane = ref.watch(refreshOwnerDomainLaneProvider);
  return (stamp) async {
    final repository = ref.read(workoutRepositoryProvider);
    if (repository is! WorkoutRepositoryImpl) {
      return const DomainResult(
        fetch: FetchOutcome.unavailable,
        publication: PublishOutcome.none,
        persistence: PersistOutcome.notApplicable,
      );
    }
    final snapshot = await repository.refreshStamped(stamp);
    if (snapshot.sessions != null && lane.accepts(stamp, stamp.view.ownerId)) {
      Timer.run(() {
        if (!disposed && lane.accepts(stamp, stamp.view.ownerId)) {
          ref.invalidate(workoutListProvider);
        }
      });
    }
    return snapshot.result;
  };
});

// Exposes cycle publications to UI without starting a refresh.
final _appRefreshStateStoreProvider = StateProvider<RefreshResult?>(
  (ref) => null,
);
final appRefreshStateProvider = Provider<RefreshResult?>(
  (ref) => ref.watch(_appRefreshStateStoreProvider),
);

final Provider<AppRefreshCoordinator> appRefreshCoordinatorProvider =
    Provider<AppRefreshCoordinator>((ref) {
      var disposed = false;
      ref.onDispose(() => disposed = true);
      final sampler = ref.watch(refreshDataViewSamplerProvider);
      final lane = ref.watch(refreshOwnerDomainLaneProvider);
      final goal = ref.watch(goalRefreshHandlerProvider);
      final workout = ref.watch(workoutRefreshHandlerProvider);
      return CoordinatedAppRefresh(
        sampler,
        lane,
        {
          RefreshDomain.profile: (stamp) async {
            final result = await ref
                .read(userProfileRepositoryProvider)
                .refreshProfile(stamp);
            final fresh =
                result.fetch == FetchOutcome.success &&
                result.persistence == PersistOutcome.committed;
            if (fresh &&
                lane.accepts(
                  stamp,
                  stamp.view.ownerId,
                  entityOwner: result.profile?.userId,
                )) {
              ref.invalidate(userProfileProvider(stamp.view.ownerId));
            }
            return DomainResult(
              fetch: result.fetch,
              publication: fresh
                  ? PublishOutcome.remote
                  : result.profile == null
                  ? PublishOutcome.none
                  : PublishOutcome.eligibleCache,
              persistence: result.persistence,
              safeErrorCode: result.fetch == FetchOutcome.error
                  ? SafeErrorCode.remoteFailure
                  : result.persistence == PersistOutcome.failed ||
                        result.persistence == PersistOutcome.unknown ||
                        result.persistence == PersistOutcome.quarantined
                  ? SafeErrorCode.storageFailure
                  : null,
            );
          },
          RefreshDomain.goal: ?goal,
          RefreshDomain.workouts: ?workout,
        },
        onState: (state) {
          if (!disposed) {
            ref.read(_appRefreshStateStoreProvider.notifier).state = state;
          }
        },
      );
    });
