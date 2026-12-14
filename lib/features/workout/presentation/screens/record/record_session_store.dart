import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class RecordSessionStore {
  String currentOwnerId();
  void registerRecording(String sessionId);
  Future<WorkoutRepository> saveFinalLocally(
    WorkoutSessionFinalization finalization,
    RecordingPersistence<WorkoutSessionFinalization> queue,
  );
  KeepAliveLink keepAlive();
  void invalidateHistory();
}

final class RiverpodRecordSessionStore implements RecordSessionStore {
  const RiverpodRecordSessionStore(this.ref, this.coordinator);
  final Ref ref;
  final WorkoutRecordingCoordinator coordinator;

  @override
  String currentOwnerId() => ref.read(currentUserIdProvider) ?? 'local_user';
  @override
  void registerRecording(String sessionId) =>
      LocalDB.registerRecording(sessionId);
  @override
  KeepAliveLink keepAlive() => ref.keepAlive();
  @override
  void invalidateHistory() {
    ref.invalidate(workoutListProvider);
    ref.invalidate(recoverableInterruptedSessionProvider);
  }

  @override
  Future<WorkoutRepository> saveFinalLocally(
    WorkoutSessionFinalization finalization,
    RecordingPersistence<WorkoutSessionFinalization> queue,
  ) async {
    void requireOwner() {
      if (currentOwnerId() != finalization.session.userId) {
        throw StateError('Recording owner changed before save');
      }
    }

    final repo = ref.read(workoutRepositoryProvider);
    await coordinator.drainLocalWrites();
    requireOwner();
    await queue.saveFinal((pending) async {
      requireOwner();
      await repo.cacheSessionLocal(pending.session, isSynced: false);
      requireOwner();
    });
    requireOwner();
    LocalDB.unregisterRecording(finalization.sessionId);
    try {
      ref
          .read(workoutListProvider.notifier)
          .insertLocalSession(finalization.session);
    } catch (error, stack) {
      debugPrint('[Workout] History refresh failed: $error\n$stack');
    }
    try {
      requireOwner();
    } catch (_) {
      LocalDB.registerRecording(finalization.sessionId);
      rethrow;
    }
    return repo;
  }
}
