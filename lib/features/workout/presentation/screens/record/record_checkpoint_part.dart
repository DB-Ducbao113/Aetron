part of 'record_providers.dart';

extension _RecordCheckpoint on WorkoutSessionNotifier {
  void _startCheckpointTimer() {
    _timers.cancel(RecordTimerKind.checkpoint);
    _timers.start(RecordTimerKind.checkpoint, const Duration(seconds: 5), (_) {
      unawaited(_persistCheckpoint());
    });
  }

  Future<void> _persistCheckpoint({bool force = false}) async {
    if (!mounted ||
        _persistence.isSealed ||
        (!force && _persistence.hasPendingCheckpoint) ||
        (!force &&
            _processingState.status == RecordingState.paused &&
            _pauseCheckpointSaved) ||
        (_processingState.status != RecordingState.active &&
            _processingState.status != RecordingState.paused)) {
      return;
    }
    // Save early, not only after a long run; an empty session is not a workout.
    if (_processingState.durationSeconds <= 0 &&
        _processingState.distanceMeters <= 0 &&
        _processingState.stepCount <= 0) {
      return;
    }

    _refreshExperimentalMotion();
    try {
      final isPauseSnapshot = _processingState.status == RecordingState.paused;
      final userId = _recordingOwnerId ??=
          _ref.read(currentUserIdProvider) ?? 'local_user';
      _flushRouteBufferToState(force: true);
      final finalization = _finalizationComposer.compose(
        state: _processingState,
        userId: userId,
        finishedAt: _clock.now(),
        caloriesBurned: _processingState.caloriesBurned,
        weightKg: _weightKg,
        heightCm: _heightCm,
        gender: _gender,
        weightProvenance: _weightProvenance,
        trackingEngine: _trackingEngine,
        rawGpsPositions: _gpsEvidence.snapshot(),
        gpsAlgorithm: _gpsSmoothingService.algorithmName,
        reconstructTrajectory: false,
        motionCoverage: _motionAccounting.buildSnapshot(
          elapsedActiveUs: _stopwatch.elapsedMicroseconds,
          manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
        ),
        distanceLedger: _distanceLedger,
        motionValidation: _motionValidationSnapshot,
        motionDistanceSources: _motionDistanceSources,
        runningCalibrationReference: _ref
            .read(androidRunningCalibrationProvider)
            ?.profile
            .evidenceRevision,
        hasUnallocatableLapJump: _hasUnallocatableLapJump,
      );

      final repo = _ref.read(workoutRepositoryProvider);
      await _checkpointStore.persist(
        queue: _persistence,
        repository: repo,
        finalizedSession: finalization.session,
        isPauseSnapshot: isPauseSnapshot,
        force: force,
        onPauseSaved: () => _pauseCheckpointSaved = true,
        onError: (error, stack) {
          debugPrint(
            '[Workout] Checkpoint write failed; next tick/pause retries: $error\n$stack',
          );
        },
      );
    } catch (e) {
      debugPrint('[Workout] Checkpoint persist error: $e');
    }
  }
}
