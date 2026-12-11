part of 'record_providers.dart';

extension _RecordSessionPersistence on WorkoutSessionNotifier {
  Future<void> _shutdownTrackingInfrastructure() async {
    final locationService = _ref.read(locationTrackingServiceProvider);
    final stepService = _ref.read(stepTrackingServiceProvider);

    _stopwatch.stop();
    _pauseStopwatch.stop();
    _timers.cancelRecordingTimers();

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
    _gpsTimeline.reset();
    _gpsEvidence.reset();
    _gpsPipeline.reset();
    _lastRouteSnapshotTime = null;
    _speedWindow.clear();
    _motionAccounting.clearStationaryAnchor();
    _rawSignalContinuity.reset();
    _oakTimeline.clear();
    _motionAccounting.reset();
    _stepMotionGate.reset();
    _nativeDistanceAuthority.reset();
    _motionDistanceSources.clear();
    _distanceLedger = null;
    _frozenCoverageSnapshot = null;
    _frozenWeight = null;
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _stepEpoch.reset();
    _motionTimeline.reset();
    _recordingCoordinator.reset();
    _lapTracker.reset();
    _isStopping = false;
    _gpsSmoothingService.reset();
  }
}
