part of 'record_providers.dart';

extension _RecordSessionPersistence on WorkoutSessionNotifier {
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
    _lapTracker.reset();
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
}
