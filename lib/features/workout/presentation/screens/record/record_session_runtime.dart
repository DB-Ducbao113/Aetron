import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Mutable state solely for one session's start/pause/stop and local save.
/// The GPS and motion pipelines retain ownership of sensor measurements.
final class RecordSessionRuntime {
  RecordingPersistence<WorkoutSessionFinalization> persistence =
      RecordingPersistence<WorkoutSessionFinalization>();
  DateTime? stopRequestedAt;
  WorkoutSessionState? frozenStopState;
  String? recordingOwnerId;
  bool pauseCheckpointSaved = false;
  Future<void>? pauseOperation;
  KeepAliveLink? recordingKeepAlive;
  bool allowOfflineReconstruction = true;
  MotionCoverageSnapshot? frozenCoverageSnapshot;
  ({double kg, WeightProvenance provenance})? frozenWeight;
  bool isStopping = false;
  GuidedRunTimeline? guidedRun;

  void resetForStart() {
    guidedRun = null;
    persistence = RecordingPersistence<WorkoutSessionFinalization>();
    stopRequestedAt = null;
    frozenStopState = null;
    recordingOwnerId = null;
    pauseCheckpointSaved = false;
    pauseOperation = null;
    allowOfflineReconstruction = true;
    frozenCoverageSnapshot = null;
    frozenWeight = null;
    isStopping = false;
  }
}
