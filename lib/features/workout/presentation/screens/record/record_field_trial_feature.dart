import 'dart:async';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Observer journal only; reference values never enter measurement decisions.
final class RecordFieldTrialFeature {
  RecordFieldTrialFeature({
    required this.ref,
    required this.readState,
    required this.ownerId,
    required this.now,
  });
  final Ref ref;
  final WorkoutSessionState Function() readState;
  final String? Function() ownerId;
  final DateTime Function() now;
  FieldTrialSetup? _next;
  FieldTrialJournal? _trial;

  void prepare(FieldTrialSetup setup) {
    if (kFieldBenchmarkMode) _next = setup;
  }

  void start({
    required String sessionId,
    required String owner,
    required String activity,
    required DateTime startedAt,
  }) {
    if (!kFieldBenchmarkMode) return;
    _trial = FieldTrialJournal(
      workoutId: sessionId,
      ownerId: owner,
      activity: activity,
      startedAt: startedAt,
      setup: _next ?? const FieldTrialSetup(),
    );
    _next = null;
  }

  void reset() => _trial = null;

  void observe(WorkoutSessionState next) {
    final trial = _trial;
    if (trial == null || trial.workoutId != next.sessionId) return;
    trial.observe(
      at: now(),
      status: next.status.name,
      environment: next.environmentHint,
      source: next.status == RecordingState.active
          ? next.recordingSource
          : 'inactive',
    );
  }

  bool mark(GroundTruthEnvironment environment) {
    final trial = _trial;
    final current = readState();
    if (trial == null ||
        current.status != RecordingState.active ||
        trial.workoutId != current.sessionId ||
        ownerId() != ref.read(currentUserIdProvider)) {
      return false;
    }
    final at = now();
    trial.markGroundTruth(environment.code, at);
    final iod = ref.read(iodControllerProvider);
    if (iod.isRecording && iod.sessionId == trial.workoutId) {
      unawaited(
        ref
            .read(iodControllerProvider.notifier)
            .markGroundTruth(environment, markedAt: at),
      );
    }
    return true;
  }

  Future<void> recordIodOutcome() async {
    final trial = _trial;
    if (trial == null) return;
    final iodState = ref.read(iodControllerProvider);
    if (iodState.sessionId != trial.workoutId) return;
    final iod = ref.read(iodControllerProvider.notifier);
    await iod.drained;
    trial.recordIodOutcome(
      samples: iodState.totalSamplesCount,
      writeFailed: iod.writeFailed,
    );
  }

  Future<void> finish(DateTime at) async => _trial?.finish(at: at);
}
