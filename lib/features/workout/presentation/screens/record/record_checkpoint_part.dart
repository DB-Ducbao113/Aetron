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
      final currentProfile = UserProfile(
        id: 'active-session',
        userId: userId,
        weightKg: _weightKg,
        heightCm: (_heightCm ?? 170).clamp(50.0, 250.0),
        legacyAge: 0,
        gender: _gender ?? 'male',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
      final finalization = _sessionFinalizer.finalize(
        state: _processingState,
        userId: userId,
        finishedAt: _clock.now(),
        caloriesBurned: _processingState.caloriesBurned,
        fallbackStrideLengthMeters: _processingState.strideLengthMeters,
        trackingEngine: _trackingEngine,
        rawGpsPositions: _gpsEvidence.snapshot(),
        filteredRouteSegments: List<List<LatLng>>.unmodifiable(
          (_processingState.smoothedRouteSegments.isNotEmpty
                  ? _processingState.smoothedRouteSegments
                  : _processingState.routeSegments)
              .where((segment) => segment.isNotEmpty)
              .map((segment) => List<LatLng>.unmodifiable(segment)),
        ),
        gpsAlgorithm: _gpsSmoothingService.algorithmName,
        enableTrajectoryReconstruction: false,
        userProfile: currentProfile,
        weightProvenance: _weightProvenance,
        motionCoverage: _motionAccounting.buildSnapshot(
          elapsedActiveUs: _stopwatch.elapsedMicroseconds,
          manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
        ),
        distanceLedger: _distanceLedger,
        motionValidation: _motionValidationSnapshot,
        motionDistanceSources: Map.unmodifiable(_motionDistanceSources),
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
