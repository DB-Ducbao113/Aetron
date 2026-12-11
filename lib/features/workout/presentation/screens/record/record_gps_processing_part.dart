part of 'record_providers.dart';

extension _RecordGpsProcessing on WorkoutSessionNotifier {
  void _onPosition(Position position) {
    final receivedAt = _clock.now();
    final rawSource = _prepareGpsPosition(position, receivedAt);
    if (rawSource == null) return;
    final livePoint = LatLng(position.latitude, position.longitude);
    final decision = _evaluateGpsPosition(position, livePoint, rawSource);
    _handleGpsDecision(position, decision);
  }

  String? _prepareGpsPosition(Position position, DateTime receivedAt) {
    final isGpsPrimary = _requiresGpsTracking(_processingState.activityType);
    _gpsTimeline.receivedAt(receivedAt);
    if (!_gpsObservationPolicy.hasUsableCoordinates(position)) {
      if (_processingState.status == RecordingState.active) {
        _recordingCoordinator.bufferRawGpsPoint(
          position,
          workoutId: _processingState.sessionId,
          deviceSource: 'geolocator_invalid_coordinates',
          receivedAt: receivedAt,
        );
        _gpsEvidence.append(position);
        _gpsTimeline.requestAnchorReset();
        _gpsSmoothingService.reset();
        final origin = _processingState.startedAt;
        if (origin != null && !position.timestamp.isAfter(receivedAt)) {
          _distanceLedger?.rejectThrough(
            position.timestamp.difference(origin).inMicroseconds,
            offered: DistanceSource.gps,
          );
        }
      }
      return null;
    }
    final livePoint = LatLng(position.latitude, position.longitude);
    final isFutureCapture = _gpsObservationPolicy.isFutureCapture(
      position,
      receivedAt,
    );
    final recoveryReason = _gpsTimeline.acknowledgeRecoveryEvidence(
      isFutureCapture: isFutureCapture,
    );
    if (recoveryReason != null) {
      debugPrint('[Workout] GPS recovery succeeded with verified fix');
      _gpsDiagnostics.logHealthEvent(
        eventType: kGpsRecoverySucceededEvent,
        message: kGpsRecoverySucceededMessage,
        reason: recoveryReason,
      );
    }
    final rawGpsDeviceSource = _gpsObservationPolicy.archiveSource(
      isSignalWeak: _processingState.isGpsSignalWeak,
      requiresAnchorReset: _gpsTimeline.needsAnchorReset,
      isFutureCapture: isFutureCapture,
    );

    // Multi-source IOD acquisition; neural advice is handled separately.
    _ref.read(iodControllerProvider.notifier).onPositionUpdate(position);

    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS] lat=${position.latitude}, lng=${position.longitude}, '
        'acc=${position.accuracy}, speed=${position.speed} '
        '| mode=${_processingState.trackingMode} env=${_processingState.environmentHint} '
        'source=${_processingState.recordingSource} fallback=${_processingState.gpsFallbackActive}',
      );
    }

    if (_processingState.status == RecordingState.paused) {
      if (isFutureCapture) return null;
      _rawSignalContinuity.reset();
      _rawSignalContinuity.observe(position.timestamp);
      _gpsTimeline.setDistanceAnchor(livePoint);
      _gpsTimeline.accepted(position.timestamp);
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: 0,
        isAutoPaused: false,
      );
      if (kDebugMode) {
        debugPrint('[GPS] paused live update only');
      }
      return null;
    }

    if (_processingState.status != RecordingState.active) {
      if (kDebugMode) {
        debugPrint(
          '[Workout][GPS] ignore reason=status_${_processingState.status.name}',
        );
      }
      return null;
    }

    _recordingCoordinator.bufferRawGpsPoint(
      position,
      workoutId: _processingState.sessionId,
      deviceSource: rawGpsDeviceSource,
      receivedAt: receivedAt,
    );
    _gpsEvidence.append(position);
    if (isFutureCapture) return null;
    _environmentController.addPosition(position);

    // Compare consecutive raw timestamps; rejected stationary fixes still
    // prove the GPS stream is healthy. Ignore stale samples for route updates.
    if (!_rawSignalContinuity.observe(position.timestamp)) {
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignored out-of-order/duplicate raw fix');
      }
      return null;
    }
    if (!isGpsPrimary && _processingState.trackingMode == kIndoorMode) {
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: _speedWindow.speedKmh,
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] indoor-only activity marker update');
      }
      return null;
    }

    if (_processingState.trackingMode == kAutoTrackingMode &&
        !_processingState.modeDecisionLocked) {
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: _speedWindow.speedKmh,
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignore reason=auto_detecting_without_lock');
      }
      return null;
    }

    // Expire existing support before this capture can refresh it. Recovery
    // must not depend on whether the periodic clock tick has already run.
    _reconcileDistanceSource();

    return rawGpsDeviceSource;
  }

  TrackingGpsDecision _evaluateGpsPosition(
    Position position,
    LatLng livePoint,
    String rawGpsDeviceSource,
  ) {
    final decision = _gpsEvaluator.evaluate(
      input: RecordGpsEvaluationInput(
        position: position,
        livePoint: livePoint,
        rawDeviceSource: rawGpsDeviceSource,
        activityType: _processingState.activityType,
        routePoints: _gpsPipeline.routePoints,
        currentPoint: _processingState.currentLatLng,
        distanceAnchor: _gpsTimeline.distanceAnchor,
        lastAcceptedCapture: _gpsTimeline.lastAcceptedCapture,
        pendingGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
        resetAnchor: _gpsTimeline.needsAnchorReset,
        signalWeak: _processingState.isGpsSignalWeak,
        algorithm: _gpsSmoothingService.algorithm,
        debugLocationMode: kDebugLocationMode,
        enablePreprocessing: kEnableTrajectoryPreprocessing,
        shadowPreprocessing: kEnableTrajectoryPreprocessingShadowMode,
      ),
      evidence: _gpsEvidence,
      onShadow: (index, legacy, processed) =>
          _gpsDiagnostics.logTrajectoryPreprocessingShadow(
            index: index,
            legacyDecision: legacy,
            processed: processed,
          ),
    );
    _processingState = _processingState.copyWith(
      currentLatLng: decision.previewPoint,
    );
    _recordGpsDecision(
      position: position,
      decision: decision,
      detail: decision.skipReason ?? 'accepted',
    );
    return decision;
  }

  void _handleGpsDecision(Position position, TrackingGpsDecision decision) {
    // Moving fixes must also pass P02 before authorizing GPS ownership.
    if (decision.type != TrackingGpsDecisionType.acceptRoute) {
      _observeGpsMeasurement(
        position,
        valid:
            decision.type != TrackingGpsDecisionType.skip ||
            decision.reason == GpsRejectReason.tinySegment,
      );
    }
    if (decision.type != TrackingGpsDecisionType.skip &&
        _processingState.recordingSource != 'gps') {
      return;
    }

    if (decision.type == TrackingGpsDecisionType.skip) {
      _handleSkippedGpsDecision(position, decision);
      return;
    }

    if (decision.type == TrackingGpsDecisionType.seedRoute) {
      _handleSeedGpsDecision(position, decision);
      return;
    }

    if (decision.type == TrackingGpsDecisionType.resetAnchor) {
      _handleResetGpsAnchor(position, decision);
      return;
    }

    _applyAcceptedGpsSegment(position, decision);
  }

  void _handleSkippedGpsDecision(
    Position position,
    TrackingGpsDecision decision,
  ) {
    if (decision.reason != GpsRejectReason.tinySegment) {
      final origin = _processingState.startedAt;
      if (origin != null) {
        _distanceLedger?.rejectThrough(
          position.timestamp.difference(origin).inMicroseconds,
          offered: DistanceSource.gps,
        );
      }
      _gpsTimeline.requestAnchorReset();
      _gpsSmoothingService.reset();
    }
    if (decision.reason == GpsRejectReason.lowAccuracy) {
      _motionAccounting.clearStationaryAnchor();
      _processingState = _processingState.copyWith(
        isGpsSignalWeak: true,
        isStationaryByGps: false,
        gpsGapMarker:
            _processingState.currentLatLng ??
            (_processingState.routePoints.isNotEmpty
                ? _processingState.routePoints.last
                : null),
      );
    } else if (decision.reason == GpsRejectReason.tinySegment) {
      final freezeMetrics = _recordStationaryDistanceEvidence(
        position,
        isStationaryByGps: true,
      );
      _processingState = _processingState.copyWith(
        isGpsSignalWeak: false,
        isStationaryByGps: true,
        speedKmh: freezeMetrics ? 0 : _processingState.speedKmh,
      );
    }
    if (kDebugMode) {
      debugPrint('[GPS-SKIP] ${decision.skipReason}');
    }
    return;
  }

  void _handleSeedGpsDecision(Position position, TrackingGpsDecision decision) {
    _gpsTimeline.acknowledgeAnchorReset();
    _gpsTimeline.stationary(null);
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.accepted(position.timestamp);
    _gpsSmoothingService.seedAnchor(
      point: decision.livePoint,
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
    );
    _gpsTimeline.setDistanceAnchor(decision.livePoint);
    _gpsPipeline.seedRoute(decision.livePoint);
    _flushRouteBufferToState(force: true);
    _processingState = _processingState.copyWith(
      initialPosition: _processingState.initialPosition ?? decision.livePoint,
      currentLatLng: decision.livePoint,
      smoothedCurrentLatLng: decision.livePoint,
      trackingMode: kOutdoorMode,
      recordingSource: 'gps',
      gpsFallbackActive: false,
      isIndoorSyntheticRoute: false,
      gpsConfidence: GpsConfidence.high,
      isStationaryByGps: false,
      isAutoPaused: false,
      speedKmh: 0,
    );
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      _clock.now(),
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
    );
    _motionAccounting.observeStationaryGps(
      position.timestamp,
      _clock.now(),
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      eligible:
          position.accuracy.isFinite &&
          position.accuracy > 0 &&
          position.speed.isFinite &&
          position.speed == 0 &&
          position.speedAccuracy.isFinite &&
          position.speedAccuracy > 0,
    );
    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS-ACCEPT] first route point seeded; gps pipeline active',
      );
    }
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: _processingState.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: _processingState.lastGpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
    return;
  }

  void _handleResetGpsAnchor(Position position, TrackingGpsDecision decision) {
    _gpsTimeline.stationary(null);
    _motionAccounting.clearStationaryAnchor();
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.acknowledgeAnchorReset();
    _gpsTimeline.setDistanceAnchor(decision.livePoint);
    _gpsTimeline.accepted(position.timestamp);
    _gpsSmoothingService.seedAnchor(
      point: decision.livePoint,
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
    );
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      _clock.now(),
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
    );
    if (_gpsPipeline.routePoints.isNotEmpty) {
      _gpsPipeline.appendAcceptedSegment(
        routeCandidate: decision.livePoint,
        displayRoutePoint: decision.livePoint,
        shouldBreakRouteForDisplay: true,
        gpsGapDurationSec: 0,
        shouldAppendSmoothedPoint: true,
      );
      _flushRouteBufferToState(force: true);
    }
    _processingState = _processingState.copyWith(
      currentLatLng: decision.livePoint,
      smoothedCurrentLatLng: decision.livePoint,
      speedKmh: 0,
      isAutoPaused: false,
    );
    if (kDebugMode) {
      debugPrint('[GPS] resume anchor reset');
    }
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: _processingState.sessionId,
      routeSegments: _processingState.routeSegments,
      lastGpsGapDurationSec: _processingState.lastGpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
    return;
  }

  bool _hasFreshStationaryDistanceEvidence(DateTime now) {
    return _trackingEngine.hasFreshStationaryDistanceEvidence(
      stationaryFixAt: _gpsTimeline.stationaryCapture,
      now: now,
    );
  }

  bool _recordStationaryDistanceEvidence(
    Position position, {
    required bool isStationaryByGps,
  }) {
    if (!_trackingEngine.hasStationaryDistanceEvidence(
      position: position,
      isStationaryByGps: isStationaryByGps,
    )) {
      _gpsTimeline.stationary(null);
      _motionAccounting.clearStationaryAnchor();
      return false;
    }
    _motionAccounting.observeStationaryGps(
      position.timestamp,
      _clock.now(),
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      eligible: true,
      maxSpanUs: 5 * Duration.microsecondsPerSecond,
    );
    _gpsTimeline.stationary(position.timestamp);
    _speedWindow.clear();
    return true;
  }

  void _observeGpsMeasurement(Position position, {required bool valid}) {
    final acceptedMotionAt = _stepMotionGate.lastAcceptedStepTime;
    final indoorStationaryGait =
        _processingState.environmentHint == 'indoor' &&
        acceptedMotionAt != null &&
        !position.timestamp.isBefore(acceptedMotionAt) &&
        position.timestamp.difference(acceptedMotionAt) <=
            StepMotionGate.kActiveBoutTimeout &&
        _hasFreshStationaryDistanceEvidence(position.timestamp);
    // A stationary geographic fix cannot measure indoor treadmill distance.
    // Feed availability into the existing arbiter, preserving its exclusive
    // handover and recovery rules.
    final usable =
        valid &&
        !indoorStationaryGait &&
        (_processingState.activityType.toLowerCase() != 'running' ||
            position.speed >= 0);
    _sourceArbiter.observeGps(
      capturedAt: position.timestamp,
      receivedAt: _clock.now(),
      valid: usable,
      strong:
          usable &&
          position.accuracy <=
              _trackingEngine.getInitialFixAccuracy(
                _processingState.activityType,
              ),
    );
    _reconcileDistanceSource();
  }

  void _applyAcceptedGpsSegment(
    Position position,
    TrackingGpsDecision decision,
  ) {
    final livePoint = decision.livePoint;
    final routeCandidate = decision.livePoint;
    final segmentMeters = decision.segmentMeters;
    final rawSegmentMeters = decision.rawSegmentMeters;
    final routeSegmentMeters = decision.routeSegmentMeters;
    var candidateSpeedKmh = decision.candidateSpeedKmh;
    var shouldAddDistance = decision.shouldAddDistance;
    var shouldBreakRouteForDisplay = decision.shouldBreakRouteForDisplay;
    final gpsGapDurationSec = decision.gpsGapDurationSec;
    final covarianceScale = decision.covarianceScale;
    final wasGpsLane = _motionAccounting.lane == 'gps';
    // The first recovered GPS edge spans a different owner even when native
    // distance was unavailable; never bridge that unmeasured fallback gap.
    final recoveringFromSteps = _processingState.gpsFallbackActive;
    if (recoveringFromSteps) {
      shouldAddDistance = false;
      shouldBreakRouteForDisplay = true;
    }
    final lastRoutePoint = _gpsPipeline.filteredRoutePoints.isNotEmpty
        ? _gpsPipeline.filteredRoutePoints.last
        : null;
    final lastSmoothedRoutePoint = _gpsPipeline.smoothedRoutePoints.isNotEmpty
        ? _gpsPipeline.smoothedRoutePoints.last
        : null;
    final timeDeltaSec = gpsGapDurationSec > 0
        ? gpsGapDurationSec
        : (_gpsTimeline.lastAcceptedCapture == null
              ? 0.0
              : position.timestamp
                        .difference(_gpsTimeline.lastAcceptedCapture!)
                        .inMilliseconds /
                    1000.0);
    final effectiveAccuracy = covarianceScale > 1.0
        ? position.accuracy * math.sqrt(covarianceScale)
        : position.accuracy;
    final resumedAfterStationarySkip =
        !shouldBreakRouteForDisplay &&
        _gpsSmoothingService.algorithm == GpsFilterAlgorithm.ekf4State &&
        gpsGapDurationSec == 0 &&
        timeDeltaSec > GpsSmoothingService.kGpsGapThresholdSec;
    final smoothingUpdate = _gpsSmoothingService.smoothAcceptedPoint(
      activityType: _processingState.activityType,
      acceptedPoint: routeCandidate,
      previousAcceptedPoint: lastRoutePoint,
      previousSmoothedPoint: _processingState.smoothedCurrentLatLng,
      lastSmoothedRoutePoint: lastSmoothedRoutePoint,
      accuracyMeters:
          _gpsSmoothingService.usesSelectedDistance &&
              !_gpsSmoothingService.usesP02BearingLedger
          ? position.accuracy
          : effectiveAccuracy,
      speedMs: position.speed,
      speedAccuracyMs: position.speedAccuracy,
      timeDeltaSec: timeDeltaSec,
      gpsGapDurationSec: gpsGapDurationSec,
      sensorHeadingDeg:
          position.headingAccuracy.isFinite &&
              position.headingAccuracy > 0 &&
              position.headingAccuracy <= 45
          ? position.heading
          : null,
      resetAnchor: shouldBreakRouteForDisplay || resumedAfterStationarySkip,
    );
    _observeGpsMeasurement(
      position,
      valid: smoothingUpdate.isMeasurementApplied,
    );
    if (!smoothingUpdate.isMeasurementApplied) {
      // Keep the rejected observation only in raw storage. The source change
      // resets the filter; the next suitable capture must establish an anchor.
      _gpsTimeline.requestAnchorReset();
      _gpsSmoothingService.reset();
      _motionAccounting.clearStationaryAnchor();
      _gpsTimeline.stationary(null);
      _speedWindow.clear();
      _processingState = _processingState.copyWith(
        speedKmh: 0,
        isGpsSignalWeak: true,
        isStationaryByGps: false,
      );
      return;
    }
    if (_processingState.recordingSource != 'gps') return;
    candidateSpeedKmh = smoothingUpdate.filteredSpeedMs == null
        ? candidateSpeedKmh
        : smoothingUpdate.filteredSpeedMs! * 3.6;
    final precedingStationaryFix = _gpsTimeline.stationaryCapture;
    final freezeMetrics = _recordStationaryDistanceEvidence(
      position,
      isStationaryByGps: smoothingUpdate.isStationary,
    );
    shouldAddDistance =
        shouldAddDistance &&
        !freezeMetrics &&
        !(_gpsSmoothingService.usesP02BearingLedger &&
            smoothingUpdate.isStationary) &&
        !_trackingEngine.shouldSuppressUnresolvedGpsEdge(
          position: position,
          rawSegmentMeters: rawSegmentMeters,
          captureDeltaSec: timeDeltaSec,
          isStationaryByGps: smoothingUpdate.isStationary,
        );
    final displayRoutePoint = shouldBreakRouteForDisplay
        ? routeCandidate
        : _gpsSmoothingService.usesSelectedDistance && !shouldAddDistance
        ? _processingState.smoothedCurrentLatLng ??
              smoothingUpdate.smoothedPoint
        : smoothingUpdate.smoothedPoint;

    // The selected causal filter supplies one geometry for both Haversine
    // accounting and display. Legacy research comparators keep their baseline.
    var distanceDelta = _gpsDistanceProposal.metres(
      shouldAddDistance: shouldAddDistance,
      usesSelectedDistance: _gpsSmoothingService.usesSelectedDistance,
      algorithm: _gpsSmoothingService.algorithm,
      previousFilteredPoint: _processingState.smoothedCurrentLatLng,
      displayRoutePoint: displayRoutePoint,
      legacySegmentMeters: segmentMeters,
      speedDistanceMeters: smoothingUpdate.speedDistanceMeters,
    );
    final credit = _gpsCredit.credit(
      request: RecordGpsCreditRequest(
        position: position,
        proposedMeters: distanceDelta,
        breakRoute: shouldBreakRouteForDisplay,
        gpsGapDurationSec: gpsGapDurationSec,
        speedDistanceMeters: smoothingUpdate.speedDistanceMeters,
        recoveringFromSteps: recoveringFromSteps,
        precedingStationaryFix: precedingStationaryFix,
        lastAcceptedCapture: _gpsTimeline.lastAcceptedCapture,
        rawGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
        activityType: _processingState.activityType,
        algorithm: _gpsSmoothingService.algorithm,
        usesSelectedDistance: _gpsSmoothingService.usesSelectedDistance,
        startedAt: _processingState.startedAt,
        receivedAt: _clock.now(),
      ),
      ledger: _distanceLedger,
    );
    distanceDelta = credit.distanceMeters;
    shouldBreakRouteForDisplay = credit.breakRoute;
    final captureReceipt = credit.receivedAt;
    final ledger = _distanceLedger;
    if (shouldAddDistance && distanceDelta > 0 && timeDeltaSec > 0) {
      _speedWindow.add(distanceDelta / timeDeltaSec * 3.6);
    }
    // Append to mutable GpsPipeline buffer O(1)
    _gpsPipeline.appendAcceptedSegment(
      routeCandidate: routeCandidate,
      displayRoutePoint: displayRoutePoint,
      shouldBreakRouteForDisplay: shouldBreakRouteForDisplay,
      gpsGapDurationSec: gpsGapDurationSec,
      shouldAppendSmoothedPoint: smoothingUpdate.shouldAppendRoutePoint,
    );

    final activeUs = _stopwatch.elapsedMicroseconds;
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      captureReceipt,
      elapsedActiveUs: activeUs,
      distanceMeters: distanceDelta,
      canSupportMotion:
          !shouldBreakRouteForDisplay &&
          gpsGapDurationSec == 0 &&
          _trackingEngine.isMoving(
            candidateSpeedKmh,
            _processingState.activityType,
          ),
    );
    final newDistanceM =
        ledger?.distanceMeters ??
        (_processingState.distanceMeters + distanceDelta);
    final newCalories = _computeCalories(
      distanceMeters: newDistanceM,
      durationSec: _processingState.durationSeconds,
    );
    _gpsTimeline.accepted(position.timestamp);
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.setDistanceAnchor(livePoint);

    // Update lightweight metrics _processingState (1Hz)
    _processingState = _distanceStateReducer.acceptGps(
      current: _processingState,
      canonicalDistanceMeters: newDistanceM,
      creditedGpsMeters: distanceDelta,
      livePoint: livePoint,
      displayedPoint: displayRoutePoint,
      routeCandidate: routeCandidate,
      breakDisplayRoute: shouldBreakRouteForDisplay,
      gpsConfidence: smoothingUpdate.confidence,
      stationary: smoothingUpdate.isStationary,
      speedKmh: shouldAddDistance ? _speedWindow.speedKmh : 0,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesKcal: newCalories.value,
      caloriesAvailable: newCalories.available,
      gpsGapDurationSec: gpsGapDurationSec,
    );

    if (!wasGpsLane && _motionAccounting.lane == 'gps') {
      _motionAccounting.recordGpsAnchor(
        position.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      );
    }

    // Periodic snapshot to _processingState every 5s or on route break
    final now = _clock.now();
    final lastSnap = _lastRouteSnapshotTime;
    final shouldSnapshot =
        shouldBreakRouteForDisplay ||
        lastSnap == null ||
        now.difference(lastSnap) >=
            WorkoutSessionNotifier._kRouteStateSnapshotInterval;
    if (shouldSnapshot) {
      _flushRouteBufferToState(force: true);
    }

    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS-ACCEPT] segment=${segmentMeters.toStringAsFixed(2)}m '
        'raw=${rawSegmentMeters.toStringAsFixed(2)}m '
        'route=${routeSegmentMeters.toStringAsFixed(2)}m '
        'total=${newDistanceM.toStringAsFixed(2)}m routePoints=${_gpsPipeline.totalRoutePointsCount} '
        'source=gps addDistance=$shouldAddDistance breakDisplay=$shouldBreakRouteForDisplay '
        'gap=${gpsGapDurationSec.toStringAsFixed(1)}s',
      );
    }
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: _processingState.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: gpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
  }

  void _recordGpsDecision({
    required Position position,
    required TrackingGpsDecision decision,
    required String detail,
  }) => _gpsDiagnostics.recordGpsDecision(
    position: position,
    decision: decision,
    detail: detail,
    previousAcceptedPositionTime: _gpsTimeline.lastAcceptedCapture,
  );
}
