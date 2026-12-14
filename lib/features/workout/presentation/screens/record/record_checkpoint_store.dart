import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';

/// Only responsible for persisting a recoverable local summary.
///
/// This port never uploads, changes canonical distance, or controls sensors.
abstract interface class RecordCheckpointStore {
  Future<void> persist<T>({
    required RecordingPersistence<T> queue,
    required WorkoutRepository repository,
    required WorkoutSession finalizedSession,
    required bool isPauseSnapshot,
    required bool force,
    required void Function() onPauseSaved,
    required void Function(Object error, StackTrace stack) onError,
  });
}

final class LocalRecordCheckpointStore implements RecordCheckpointStore {
  const LocalRecordCheckpointStore();

  @override
  Future<void> persist<T>({
    required RecordingPersistence<T> queue,
    required WorkoutRepository repository,
    required WorkoutSession finalizedSession,
    required bool isPauseSnapshot,
    required bool force,
    required void Function() onPauseSaved,
    required void Function(Object error, StackTrace stack) onError,
  }) {
    final metrics =
        jsonDecode(finalizedSession.routeMatchMetricsJson)
            as Map<String, dynamic>;
    final checkpoint = finalizedSession.copyWith(
      routeMatchMetricsJson: jsonEncode({
        ...metrics,
        'recording_checkpoint': true,
        'raw_evidence_cutoff': finalizedSession.endedAt
            .toUtc()
            .toIso8601String(),
      }),
    );
    return queue.checkpoint(
      () async {
        await repository.cacheSessionLocal(checkpoint, isSynced: false);
        if (isPauseSnapshot) onPauseSaved();
      },
      force: force,
      onError: onError,
    );
  }
}
