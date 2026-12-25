import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';

export 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';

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

final Provider<AppRefreshCoordinator> appRefreshCoordinatorProvider =
    Provider<AppRefreshCoordinator>((ref) {
      var disposed = false;
      final sampler = ref.watch(refreshDataViewSamplerProvider);
      final lane = ref.watch(refreshOwnerDomainLaneProvider);
      final goal = ref.watch(goalRefreshHandlerProvider);
      final workout = ref.watch(workoutRefreshHandlerProvider);
      final hub = ref.watch(refreshMutationHubProvider);
      final coordinator = CoordinatedAppRefresh(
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
            ref.read(appRefreshStateStoreProvider.notifier).state = state;
          }
        },
      );
      hub.attach(coordinator.afterMutation);
      ref.onDispose(() {
        disposed = true;
        hub.detach(coordinator.afterMutation);
      });
      return coordinator;
    });
