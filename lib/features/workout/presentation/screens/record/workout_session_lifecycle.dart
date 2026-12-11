import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';

/// One recording's ordered summary writes. Checkpoints protect the last
/// successfully written summary, not every raw sensor observation.
class RecordingPersistence<T> {
  Future<void> _tail = Future<void>.value();
  bool _sealed = false;
  int _queued = 0;
  T? _finalization;

  bool get hasPendingCheckpoint => _queued > 0;
  bool get isSealed => _sealed;
  Future<void> get drained => _tail;

  Future<void> checkpoint(
    Future<void> Function() write, {
    required void Function(Object, StackTrace) onError,
    bool force = false,
  }) {
    if (_sealed || (!force && hasPendingCheckpoint)) {
      return Future<void>.value();
    }
    _queued++;
    _tail = _tail.then((_) async {
      try {
        await write();
      } catch (error, stack) {
        onError(error, stack);
      } finally {
        _queued--;
      }
    });
    return _tail;
  }

  /// Prevent newly scheduled checkpoints from racing the terminal write.
  void seal() => _sealed = true;

  T freezeFinalization(T Function() finalize) {
    seal();
    return _finalization ??= finalize();
  }

  Future<void> saveFinal(Future<void> Function(T) write) async {
    seal();
    await _tail;
    final finalization = _finalization;
    if (finalization == null) {
      throw StateError('No frozen workout finalization');
    }
    await write(finalization);
  }
}

/// Pure state-transition boundary: no sensor, persistence or widget access.
abstract interface class WorkoutSessionLifecyclePort {
  WorkoutSessionState createInitializingState({
    required String sessionId,
    required String activityType,
    required String trackingMode,
    required String environmentHint,
    required String recordingSource,
    required bool modeDecisionLocked,
    required double strideLengthMeters,
    required DateTime startedAt,
  });

  WorkoutSessionState activate({
    required WorkoutSessionState current,
    required String recordingSource,
  });

  WorkoutSessionState pause({
    required WorkoutSessionState current,
    required int pauseAutoStopRemainingSeconds,
  });

  WorkoutSessionState resume(WorkoutSessionState current);
  WorkoutSessionState markGpsSignalWeak({required WorkoutSessionState current});
  WorkoutSessionState stopping(WorkoutSessionState current);
  WorkoutSessionState finish({
    required WorkoutSessionState current,
    required int caloriesBurned,
    required double avgSpeedKmh,
    required String sessionId,
    required WorkoutGpsAnalysis gpsAnalysis,
  });
}

class WorkoutSessionLifecycle implements WorkoutSessionLifecyclePort {
  const WorkoutSessionLifecycle();

  @override
  WorkoutSessionState createInitializingState({
    required String sessionId,
    required String activityType,
    required String trackingMode,
    required String environmentHint,
    required String recordingSource,
    required bool modeDecisionLocked,
    required double strideLengthMeters,
    required DateTime startedAt,
  }) {
    return WorkoutSessionState(
      status: RecordingState.initializing,
      sessionId: sessionId,
      activityType: activityType,
      trackingMode: trackingMode,
      environmentHint: environmentHint,
      recordingSource: recordingSource,
      gpsFallbackActive: false,
      modeDecisionLocked: modeDecisionLocked,
      strideLengthMeters: strideLengthMeters,
      startedAt: startedAt,
      pausedAutoStopRemainingSeconds: 0,
    );
  }

  @override
  WorkoutSessionState activate({
    required WorkoutSessionState current,
    required String recordingSource,
  }) {
    return current.copyWith(
      status: RecordingState.active,
      durationSeconds: 0,
      movingTimeSeconds: 0,
      distanceMeters: 0,
      gpsDistanceMeters: 0,
      stepDistanceMeters: 0,
      researchDetectedSteps: 0,
      forestOakDetectedSteps: 0,
      xuDetectedSteps: 0,
      adaptiveStepCount: 0,
      speedKmh: 0,
      stepCount: 0,
      caloriesBurned: 0,
      lapSplits: const [],
      isAutoPaused: false,
      pausedAutoStopRemainingSeconds: 0,
      recordingSource: recordingSource,
    );
  }

  @override
  WorkoutSessionState pause({
    required WorkoutSessionState current,
    required int pauseAutoStopRemainingSeconds,
  }) {
    return current.copyWith(
      status: RecordingState.paused,
      speedKmh: 0,
      isAutoPaused: false,
      pausedAutoStopRemainingSeconds: pauseAutoStopRemainingSeconds,
    );
  }

  @override
  WorkoutSessionState resume(WorkoutSessionState current) {
    return current.copyWith(
      status: RecordingState.active,
      speedKmh: 0,
      isAutoPaused: false,
      pausedAutoStopRemainingSeconds: 0,
    );
  }

  /// A missing or rejected GPS fix means signal quality is unknown, not that
  /// the athlete stopped moving. Keep the workout active and preserve the last
  /// confirmed speed until a later GPS update can revise it.
  @override
  WorkoutSessionState markGpsSignalWeak({
    required WorkoutSessionState current,
  }) {
    return current.copyWith(isGpsSignalWeak: true, isAutoPaused: false);
  }

  @override
  WorkoutSessionState stopping(WorkoutSessionState current) {
    return current.copyWith(
      status: RecordingState.stopping,
      speedKmh: 0,
      isAutoPaused: false,
      pausedAutoStopRemainingSeconds: 0,
    );
  }

  @override
  WorkoutSessionState finish({
    required WorkoutSessionState current,
    required int caloriesBurned,
    required double avgSpeedKmh,
    required String sessionId,
    required WorkoutGpsAnalysis gpsAnalysis,
  }) {
    return current.copyWith(
      status: RecordingState.finished,
      caloriesBurned: caloriesBurned,
      avgSpeedKmh: avgSpeedKmh,
      sessionId: sessionId,
      gpsAnalysis: gpsAnalysis,
      pausedAutoStopRemainingSeconds: 0,
    );
  }
}
