part of 'record_providers.dart';

extension _RecordEnvironment on WorkoutSessionNotifier {
  void _ingestIodEnvironmentSample(IodState iod) {
    if (!mounted ||
        _processingState.status != RecordingState.active ||
        !_requiresGpsTracking(_processingState.activityType) ||
        _processingState.activityType.toLowerCase() == 'cycling' ||
        _processingState.sessionId == null ||
        !iod.isRecording ||
        iod.sessionId != _processingState.sessionId) {
      return;
    }
    final snapshot = iod.latestSnapshot;
    final startedAt = _processingState.startedAt;
    if (snapshot == null ||
        startedAt == null ||
        snapshot.timestamp.isBefore(startedAt)) {
      return;
    }
    final now = _clock.now();
    final age = now.difference(snapshot.timestamp);
    if (age.isNegative || age > WorkoutEnvironmentController.iodMaxAge) {
      return;
    }
    _environmentController.addSensorSnapshot(snapshot, now: now);
  }

  void _onEnvironmentChanged(ClassifierEvent event) {
    if (!mounted ||
        _processingState.status != RecordingState.active ||
        _processingState.activityType.toLowerCase() == 'cycling') {
      return;
    }
    _processingState = _processingState.copyWith(
      environmentHint: switch (event.environment) {
        TrackingEnvironment.outdoor => 'outdoor',
        TrackingEnvironment.indoor => 'indoor',
        TrackingEnvironment.detecting => 'detecting',
      },
    );
    _reconcileDistanceSource();
  }

  void _reconcileDistanceSource() {
    if (!_requiresGpsTracking(_processingState.activityType) ||
        _processingState.status != RecordingState.active) {
      return;
    }
    final source = _sourceArbiter.resolve(
      now: _clock.now(),
      environment: switch (_processingState.environmentHint) {
        'indoor' => MeasurementEnvironment.indoor,
        'outdoor' => MeasurementEnvironment.outdoor,
        _ => MeasurementEnvironment.uncertain,
      },
      motionAvailable: _hasMotionDistance,
      active: true,
    );
    final lane = switch (source) {
      DistanceSource.gps => 'gps',
      DistanceSource.motion => 'step_fallback',
      DistanceSource.unavailable => 'unavailable',
    };
    if (lane == _processingState.recordingSource) return;
    // New source epochs cannot inherit a coordinate chord or native batch.
    _shouldResetGpsAnchorOnResume = true;
    _gpsSmoothingService.reset();
    _speedSamples.clear();
    _processingState = _processingState.copyWith(
      recordingSource: lane,
      gpsFallbackActive: source == DistanceSource.motion,
      trackingMode: source == DistanceSource.motion
          ? kIndoorMode
          : kOutdoorMode,
      modeDecisionLocked: true,
      speedKmh: 0,
    );
    _refreshIndoorWatchdog();
  }
}
