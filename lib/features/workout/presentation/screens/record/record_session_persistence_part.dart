part of 'record_providers.dart';

extension _RecordSessionPersistence on WorkoutSessionNotifier {
  Future<void> _syncSessionRemoteInBackground({
    required WorkoutSessionFinalization finalization,
    required String resolvedUserId,
    required WorkoutRepository repo,
  }) async {
    bool savedRemotely = false;
    if (resolvedUserId != 'local_user') {
      try {
        await repo
            .saveSessionRemote(finalization.session)
            .timeout(const Duration(seconds: 10));
        savedRemotely = true;
        debugPrint('[Workout] Remote session save succeeded in background');
      } catch (e) {
        // Common real causes worth grepping for in the log:
        //  - 'invalid input syntax for type uuid'  -> bad session id
        //  - 'row-level security policy'           -> user_id != auth.uid()
        //  - TimeoutException                      -> slow network (retried by
        //                                             syncPendingData later)
        debugPrint(
          '[Workout] Remote session save failed or timed out for '
          '${finalization.sessionId}: $e',
        );
      }
    } else {
      // No authenticated user (or a session id that the server would reject):
      // the row stays in the local cache and will be pushed by syncPendingData()
      // once a real user signs in. Without a real auth uid Postgres RLS would
      // reject the insert anyway (auth.uid() must equal user_id).
      debugPrint(
        '[Workout] Session kept local only — no authenticated user '
        '(userId=$resolvedUserId, session=${finalization.sessionId}). '
        'It is NOT in Supabase yet and will sync on next sign-in.',
      );
    }

    if (savedRemotely) {
      try {
        _recordingCoordinator.markRemoteWorkoutShellReady();
        final drained = await _recordingCoordinator
            .flushForFinalization(finalization.sessionId)
            .timeout(const Duration(seconds: 15));
        if (!drained) {
          throw StateError('Raw workout upload still pending');
        }
        // saveSession already persisted the final filtered route and client
        // artifact. Don't send a live snapshot after finalization.
        await _recordingCoordinator.enqueueProcessingForSession(
          finalization.session,
        );
        await _recordingCoordinator.enqueueRouteCorrectionForSession(
          finalization.session,
        );
        await repo.cacheSessionLocal(finalization.session, isSynced: true);
        if (mounted) _ref.invalidate(workoutListProvider);
        return;
      } catch (e) {
        debugPrint('[Workout] Finalization upload/queue pending: $e');
      }
    }

    // Leave local session unsynced until raw upload and job enqueue succeed.
    // The normal sync pass retries the same UUID and idempotent raw records.
    if (resolvedUserId != 'local_user') unawaited(_retryRemoteSync(repo));
  }

  /// Best-effort retry of every session still waiting in the local cache.
  /// [WorkoutRepositoryImpl.syncPendingData] skips unauthorised users, so this
  /// is a no-op when nobody is signed in.
  Future<void> _retryRemoteSync(WorkoutRepository repo) async {
    try {
      await repo.syncPendingData();
      debugPrint('[Workout] Pending-session retry sync finished');
      if (mounted) _ref.invalidate(workoutListProvider);
    } catch (e) {
      debugPrint('[Workout] Pending-session retry sync failed: $e');
    }
  }

  Future<void> _shutdownTrackingInfrastructure() async {
    final locationService = _ref.read(locationTrackingServiceProvider);
    final stepService = _ref.read(stepTrackingServiceProvider);

    _stopwatch.stop();
    _pauseStopwatch.stop();
    _uiTicker?.cancel();
    _indoorDistanceTimer?.cancel();
    _calorieTimer?.cancel();
    _gpsHealthTimer?.cancel();
    _checkpointTimer?.cancel();
    _uiTicker = null;
    _indoorDistanceTimer = null;
    _calorieTimer = null;
    _gpsHealthTimer = null;
    _checkpointTimer = null;

    await _sensorController.stopGpsTracking(
      locationService: locationService,
      subscription: _locationSub,
    );
    _locationSub = null;

    await _sensorController.stopStepTracking(
      stepService: stepService,
      subscription: _stepSub,
    );
    _stepSub = null;

    await _environmentController.stop();
  }

  void _resetRuntimeTrackingState() {
    _persistence = RecordingPersistence<WorkoutSessionFinalization>();
    _stopRequestedAt = null;
    _frozenStopState = null;
    _recordingOwnerId = null;
    _pauseCheckpointSaved = false;
    _pauseOperation = null;
    _allowOfflineReconstruction = true;
    _gpsPipeline.reset();
    _lastRouteSnapshotTime = null;
    _speedSamples.clear();
    _lastAcceptedPositionTime = null;
    _stationaryDistanceFixAt = null;
    _motionAccounting.clearStationaryAnchor();
    _rawSignalContinuity.reset();
    _lastStepTime = null;
    _lastOakActivityAt = _oakQuietSince = null;
    _resumedAt = null;
    _stepSource = StepSensorSource.unknown;
    _motionAccounting.reset();
    _stepMotionGate.reset();
    _lastMotionCapture = null;
    _nativeDistanceAuthority.reset();
    _motionDistanceSources.clear();
    _distanceLedger = null;
    _hasNativeDistanceSupport = false;
    _motionDistanceSources.clear();
    _frozenCoverageSnapshot = null;
    _frozenWeight = null;
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _lastSessionSteps = 0;
    _lastObservedActiveSensorSteps = 0;
    _pausedStepsOffset = 0;
    _lastGpsEventTime = null;
    _distanceAnchorPoint = null;
    _recordingCoordinator.reset();
    _rawGpsPositions.clear();
    _lastSplitElapsedSec = 0;
    _lastSplitDistanceMeters = 0;
    _nextLapIndex = 1;
    _hasUnallocatableLapJump = false;
    _shouldResetGpsAnchorOnResume = false;
    _isStopping = false;
    _isRecoveringGpsStream = false;
    _isAwaitingRecoveryEvidence = false;
    _pendingRecoveryReason = null;
    _lastRecoveryAttemptTime = null;
    _gpsSmoothingService.reset();
    _streamingPreprocessor?.reset();
    _streamingPreprocessor = null;
    _rawPositionSequence = 0;
  }

  // Calories
}
