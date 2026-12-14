import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';

/// Checkpoint scheduling, admission, and local write ownership.
/// The caller prepares the immutable snapshot after live metrics are flushed.
final class RecordCheckpointFeature {
  RecordCheckpointFeature({
    required RecordTimerRegistry timers,
    required RecordCheckpointStore store,
    required WorkoutSessionState Function() readSession,
    required bool Function() isMounted,
    required RecordingPersistence<WorkoutSessionFinalization> Function() queue,
    required bool Function() pauseSaved,
    required WorkoutSessionFinalization Function() prepareSnapshot,
    required WorkoutRepository Function() repository,
    required void Function() markPauseSaved,
    Future<Map<String, dynamic>> Function()? captureEvidence,
  }) : _timers = timers,
       _store = store,
       _readSession = readSession,
       _isMounted = isMounted,
       _queue = queue,
       _pauseSaved = pauseSaved,
       _prepareSnapshot = prepareSnapshot,
       _repository = repository,
       _markPauseSaved = markPauseSaved,
       _captureEvidence = captureEvidence;

  final RecordTimerRegistry _timers;
  final RecordCheckpointStore _store;
  final WorkoutSessionState Function() _readSession;
  final bool Function() _isMounted;
  final RecordingPersistence<WorkoutSessionFinalization> Function() _queue;
  final bool Function() _pauseSaved;
  final WorkoutSessionFinalization Function() _prepareSnapshot;
  final WorkoutRepository Function() _repository;
  final void Function() _markPauseSaved;
  final Future<Map<String, dynamic>> Function()? _captureEvidence;

  static bool shouldPersist({
    required WorkoutSessionState state,
    required bool mounted,
    required bool queueSealed,
    required bool pending,
    required bool pauseSaved,
    required bool force,
  }) {
    if (!mounted ||
        queueSealed ||
        (!force && pending) ||
        (!force && state.status == RecordingState.paused && pauseSaved) ||
        (state.status != RecordingState.active &&
            state.status != RecordingState.paused)) {
      return false;
    }
    return state.durationSeconds > 0 ||
        state.distanceMeters > 0 ||
        state.stepCount > 0;
  }

  void start() {
    _timers.start(RecordTimerKind.checkpoint, const Duration(seconds: 5), (_) {
      unawaited(persist());
    });
  }

  Future<void> persist({bool force = false}) async {
    final queue = _queue();
    final session = _readSession();
    if (!shouldPersist(
      state: session,
      mounted: _isMounted(),
      queueSealed: queue.isSealed,
      pending: queue.hasPendingCheckpoint,
      pauseSaved: _pauseSaved(),
      force: force,
    )) {
      return;
    }
    try {
      final isPauseSnapshot = session.status == RecordingState.paused;
      final finalized = _prepareSnapshot();
      final evidence = await _captureEvidence?.call();
      final snapshot = evidence == null
          ? finalized.session
          : finalized.session.copyWith(
              routeMatchMetricsJson: jsonEncode({
                ...ScientificResultMetadata.decode(
                  finalized.session.routeMatchMetricsJson,
                ),
                'checkpoint_evidence': evidence,
              }),
            );
      await _store.persist(
        queue: queue,
        repository: _repository(),
        finalizedSession: snapshot,
        isPauseSnapshot: isPauseSnapshot,
        force: force,
        onPauseSaved: _markPauseSaved,
        onError: (error, stack) {
          debugPrint(
            '[Workout] Checkpoint write failed; next tick/pause retries: '
            '$error\n$stack',
          );
        },
      );
    } catch (error) {
      debugPrint('[Workout] Checkpoint persist error: $error');
    }
  }
}
