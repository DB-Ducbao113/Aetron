import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:flutter/foundation.dart';

/// Remote terminal write boundary. A shell is not marked synced until raw
/// evidence flush and idempotent processing enqueue have both succeeded.
abstract interface class RecordRemoteSessionSync {
  Future<void> sync({
    required WorkoutSessionFinalization finalization,
    required String resolvedUserId,
    required WorkoutRepository repository,
    required WorkoutRecordingCoordinator coordinator,
    required void Function() onSessionsChanged,
  });
}

final class DefaultRecordRemoteSessionSync implements RecordRemoteSessionSync {
  const DefaultRecordRemoteSessionSync({bool isWeb = kIsWeb}) : _isWeb = isWeb;
  final bool _isWeb;

  @override
  Future<void> sync({
    required WorkoutSessionFinalization finalization,
    required String resolvedUserId,
    required WorkoutRepository repository,
    required WorkoutRecordingCoordinator coordinator,
    required void Function() onSessionsChanged,
  }) async {
    // Mobile finalization uses the durable local outbox after Record disposal.
    if (!_isWeb) {
      if (resolvedUserId != 'local_user') {
        await _retryPending(repository, onSessionsChanged);
      }
      return;
    }
    var savedRemotely = false;
    if (resolvedUserId != 'local_user') {
      try {
        await repository
            .saveSessionRemote(finalization.session)
            .timeout(const Duration(seconds: 10));
        savedRemotely = true;
        debugPrint('[Workout] Remote session save succeeded in background');
      } catch (error) {
        debugPrint(
          '[Workout] Remote session save failed or timed out for '
          '${finalization.sessionId}: $error',
        );
      }
    } else {
      debugPrint(
        '[Workout] Session kept local only — no authenticated user '
        '(userId=$resolvedUserId, session=${finalization.sessionId}). '
        'It is NOT in Supabase yet and will sync on next sign-in.',
      );
    }

    if (savedRemotely) {
      try {
        coordinator.markRemoteWorkoutShellReady();
        final drained = await coordinator
            .flushForFinalization(finalization.sessionId)
            .timeout(const Duration(seconds: 15));
        if (!drained) throw StateError('Raw workout upload still pending');
        await coordinator.enqueueProcessingForSession(finalization.session);
        await coordinator.enqueueRouteCorrectionForSession(
          finalization.session,
        );
        await repository.cacheSessionLocal(
          finalization.session,
          isSynced: true,
        );
        onSessionsChanged();
        return;
      } catch (error) {
        debugPrint('[Workout] Finalization upload/queue pending: $error');
      }
    }

    // Retry the original UUID from the local cache. Neither a failed raw
    // upload nor a failed queue marks this session synced.
    if (resolvedUserId != 'local_user') {
      unawaited(_retryPending(repository, onSessionsChanged));
    }
  }

  Future<void> _retryPending(
    WorkoutRepository repository,
    void Function() onSessionsChanged,
  ) async {
    try {
      await repository.syncPendingData();
      debugPrint('[Workout] Pending-session retry sync finished');
      onSessionsChanged();
    } catch (error) {
      debugPrint('[Workout] Pending-session retry sync failed: $error');
    }
  }
}
