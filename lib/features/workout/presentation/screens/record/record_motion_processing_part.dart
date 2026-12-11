part of 'record_providers.dart';

typedef _StepAdmission = ({
  int rawDelta,
  DateTime? capturedAt,
  DateTime receipt,
});
typedef _StepEvidence = ({int movingTime, MotionValidationResult validation});

extension _RecordMotionProcessing on WorkoutSessionNotifier {
  void _onStepUpdate(WorkoutStepUpdate update) {
    final admission = _admitStepObservation(update);
    if (admission == null) return;
    final evidence = _validateStepEvidence(update, admission);
    if (evidence == null) return;
    _applyValidatedStep(update, admission, evidence);
  }

  _StepAdmission? _admitStepObservation(WorkoutStepUpdate update) {
    if (_processingState.activityType.toLowerCase() == 'cycling') return null;
    if (update.oakActivity case final activity?) {
      _nativeDistanceAuthority.reset();
      if (update.source == StepSensorSource.forestOak && !update.isPaused) {
        _observeOakActivity(activity, capturedAt: update.capturedAt);
      }
      return null;
    }
    if (update.observedXuSteps > 0) {
      final capture = update.capturedAt ?? update.timestamp;
      final resumed = _resumedAt;
      if (_processingState.status == RecordingState.active &&
          !update.isPaused &&
          _stepObservationPolicy.hasPlausibleCapture(
            capture: capture,
            receipt: _clock.now(),
            resumedAt: resumed,
          )) {
        _recordXuObservation(update.observedXuSteps, update.timestamp);
      }
      return null;
    }
    // StepTrackingService rebases raw counter resets within the same workout.
    // A lower active-session total is an older or unsupported publication.
    if (_stepObservationPolicy.isOutdatedTotal(
      observed: update.activeSessionSteps,
      lastObserved: _lastObservedActiveSensorSteps,
    )) {
      return null;
    }
    if (_processingState.status == RecordingState.paused) {
      _nativeDistanceAuthority.changeLane(null, _clock.now());
      _lastObservedActiveSensorSteps = update.activeSessionSteps;
      _processingState = _processingState.copyWith(currentCadenceSpm: 0);
      return null;
    }

    if (_processingState.status != RecordingState.active) return null;
    final resumedAt = _resumedAt;
    final capturedAt = update.capturedAt;
    if (_stepObservationPolicy.capturedBeforeResume(
      resumedAt: resumedAt,
      capturedAt: capturedAt,
    )) {
      // A delayed cumulative observation closed before resume. Consume its
      // baseline so the same steps cannot be reintroduced on a later update.
      _lastObservedActiveSensorSteps = math.max(
        _lastObservedActiveSensorSteps,
        update.activeSessionSteps,
      );
      return null;
    }
    final receipt = _clock.now();
    final elapsedActiveUs = _stopwatch.elapsedMicroseconds;
    _motionAccounting.observeWallClock(
      receipt,
      elapsedActiveUs: elapsedActiveUs,
    );
    if (update.source != StepSensorSource.unknown) {
      if (_stepSource != StepSensorSource.unknown &&
          update.source != _stepSource) {
        _lastOakActivityAt = _oakQuietSince = null;
        _lastMotionCapture = null;
        _stepMotionGate.clearObservationWindow();
      }
      _stepSource = update.source;
      _motionAccounting.observeStepSource(_stepSource);
    }
    _hasNativeDistanceSupport =
        update.source == StepSensorSource.iosCoreMotion &&
        update.nativeDistanceDeltaMeters != null &&
        update.nativeDistanceDeltaMeters!.isFinite &&
        update.nativeDistanceDeltaMeters! >= 0 &&
        update.nativeDistanceStartedAt != null &&
        capturedAt != null &&
        capturedAt.isAfter(update.nativeDistanceStartedAt!) &&
        !capturedAt.isAfter(receipt);
    if (update.source != StepSensorSource.iosCoreMotion &&
        update.source != StepSensorSource.androidStepCounter) {
      // A non-native producer cannot complete a native distance interval.
      _nativeDistanceAuthority.reset();
    }
    final rawDelta = update.activeSessionSteps - _lastObservedActiveSensorSteps;
    _lastObservedActiveSensorSteps = update.activeSessionSteps;
    _lastSessionSteps = update.totalSessionSteps;

    if (update.source == StepSensorSource.xuRunning) {
      // Phone shake still produces Xu detections. Keep their evidence while
      // excluding this source from workout steps, cadence and GPS fallback.
      _recordXuObservation(rawDelta, update.timestamp);
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }

    // Oak reports one rounded, indivisible count per batch. Reconcile
    // only its own capture support, never the last GPS fix at receipt alone.
    if (_processingState.activityType.toLowerCase() == 'walking' &&
        update.source == StepSensorSource.forestOak &&
        rawDelta == update.deltaSteps &&
        capturedAt != null &&
        _motionAccounting.coversStationaryGpsBatch(
          update.motionIntervals,
          capturedAt: capturedAt,
          receivedAt: receipt,
          elapsedActiveUs: elapsedActiveUs,
        )) {
      if (rawDelta > 0) {
        _recordingCoordinator.bufferRawStepInterval(
          rawDelta,
          startedAt: _processingState.startedAt,
          workoutId: _processingState.sessionId,
          observationTime: update.timestamp,
          deviceSource: forestOakStationaryObservationSource,
        );
      }
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }

    return (rawDelta: rawDelta, capturedAt: capturedAt, receipt: receipt);
  }

  _StepEvidence? _validateStepEvidence(
    WorkoutStepUpdate update,
    _StepAdmission admission,
  ) {
    final rawDelta = admission.rawDelta;
    final capturedAt = admission.capturedAt;
    final receipt = admission.receipt;
    var movingTime = _processingState.movingTimeSeconds;
    final stationaryLock =
        _requiresGpsTracking(_processingState.activityType) &&
        _hasFreshStationaryDistanceEvidence(capturedAt ?? update.timestamp);
    if (update.source == StepSensorSource.forestOak &&
        !stationaryLock &&
        update.motionIntervals.isNotEmpty) {
      final elapsedUs = _stopwatch.elapsedMicroseconds;
      var rejectedAnyInterval = false;
      for (final interval in update.motionIntervals) {
        if (!interval.end.isAfter(capturedAt ?? update.timestamp) &&
            !interval.end.isAfter(receipt)) {
          _motionAccounting.addOakInterval(
            interval,
            receipt,
            elapsedActiveUs: elapsedUs,
          );
        } else {
          rejectedAnyInterval = true;
        }
      }
      if (rawDelta > 0 && rejectedAnyInterval) {
        _motionAccounting.markUnsupportedAggregateSteps();
      }
      movingTime = math.min(
        _motionAccounting.movingSeconds,
        _stopwatch.elapsed.inSeconds,
      );
    } else if (update.source == StepSensorSource.forestOak &&
        !stationaryLock &&
        rawDelta > 0 &&
        update.motionIntervals.isEmpty) {
      _motionAccounting.markUnsupportedAggregateSteps();
    }
    if (rawDelta > 0) {
      _recordingCoordinator.bufferRawStepInterval(
        rawDelta,
        startedAt: _processingState.startedAt,
        workoutId: _processingState.sessionId,
        observationTime: update.timestamp,
        deviceSource: '${update.source.name}_observational',
      );
    }
    final motionStart = _lastMotionCapture;
    if (capturedAt != null && !capturedAt.isAfter(receipt)) {
      _lastMotionCapture = capturedAt;
    }
    final limits = KinematicLimits.forActivity(_processingState.activityType);
    final intervalStart = update.nativeDistanceStartedAt ?? motionStart;
    final intervalEnd = capturedAt;
    final meters =
        update.nativeDistanceDeltaMeters ??
        (rawDelta * (_pedestrianStepMeters ?? 0));
    final intervalSeconds = intervalStart != null && intervalEnd != null
        ? intervalEnd.difference(intervalStart).inMicroseconds / 1000000
        : 0.0;
    final excessiveDistance =
        intervalSeconds > 0 &&
        (!meters.isFinite ||
            meters < 0 ||
            meters / intervalSeconds > limits.maxSpeedMs);
    final motionResult = _stepMotionGate.validateInterval(
      steps: math.max(0, rawDelta),
      implausibleInterval: excessiveDistance,
      start: motionStart,
      end: capturedAt ?? update.timestamp,
      receivedAt: receipt,
      // The scene is distinct from source ownership. Indoor/treadmill motion
      // cannot be vetoed by a stationary location fix.
      stationaryGps:
          _processingState.environmentHint == 'outdoor' && stationaryLock,
      gpsMovement:
          motionStart != null &&
          capturedAt != null &&
          _hasGpsMotionSupport(motionStart, capturedAt),
    );
    if (_stepMotionGate.experimentalPolicy != null) {
      _onExperimentalNativeUpdate(update, motionResult);
      return null;
    }
    if (motionResult.decision == MotionDecision.rejected || excessiveDistance) {
      _nativeDistanceAuthority.reset();
      if (excessiveDistance &&
          intervalEnd != null &&
          _processingState.startedAt != null) {
        _distanceLedger?.rejectThrough(
          intervalEnd.difference(_processingState.startedAt!).inMicroseconds,
          offered: DistanceSource.motion,
        );
      }
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }
    return (movingTime: movingTime, validation: motionResult);
  }

  void _applyValidatedStep(
    WorkoutStepUpdate update,
    _StepAdmission admission,
    _StepEvidence evidence,
  ) {
    final rawDelta = admission.rawDelta;
    final receipt = admission.receipt;
    final movingTime = evidence.movingTime;
    final motionResult = evidence.validation;
    final changedMovingTime = movingTime != _processingState.movingTimeSeconds;

    final requiresGps = _requiresGpsTracking(_processingState.activityType);
    final acceptedSteps = _processingState.stepCount + rawDelta;
    final stepDecision = _trackingEngine.evaluateStepUpdate(
      sessionSteps: acceptedSteps,
      currentStepCount: _processingState.stepCount,
      activityType: _processingState.activityType,
      requiresGpsTracking: requiresGps,
      gpsFallbackActive: _processingState.gpsFallbackActive,
      recordingSource: _processingState.recordingSource,
      lastAcceptedPositionTime: _lastAcceptedPositionTime,
      now: update.timestamp,
    );

    final delta = stepDecision.delta;

    _processingState = _processingState.copyWith(
      stepCount: acceptedSteps,
      movingTimeSeconds: movingTime,
      durationSeconds: changedMovingTime
          ? math.max(
              _processingState.durationSeconds,
              _stopwatch.elapsed.inSeconds,
            )
          : _processingState.durationSeconds,
      researchDetectedSteps:
          _processingState.researchDetectedSteps +
          (update.source == StepSensorSource.oxfordWpd
              ? math.max(0, delta)
              : 0),
      forestOakDetectedSteps:
          _processingState.forestOakDetectedSteps +
          (update.source == StepSensorSource.forestOak
              ? math.max(0, delta)
              : 0),
      currentCadenceSpm: update.isCadenceAvailable
          ? update.currentCadenceSpm
          : 0,
      avgCadenceSpm: 0,
    );

    if (changedMovingTime) {
      final kcal = _computeCalories();
      _processingState = _processingState.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
    }
    if (delta > 0) {
      _environmentController.addStepDelta(delta, now: _clock.now());
      _ref.read(iodControllerProvider.notifier).onStepDelta(delta);
    }

    if (requiresGps &&
        _processingState.environmentHint == 'outdoor' &&
        _hasFreshStationaryDistanceEvidence(update.timestamp)) {
      _nativeDistanceAuthority.reset();
      return;
    }

    _reconcileDistanceSource();

    // State listeners above may advance the ledger's source-control clock.
    // Admit distance after those controls, preserving their causal ordering.
    final distanceReceipt = _clock.now();
    if (!requiresGps || _processingState.gpsFallbackActive) {
      if (delta > 0) _lastStepTime = receipt;
      final nativeDistanceMeters = _nativeDistanceAuthority.accept(
        update,
        lane: _processingState.recordingSource,
        activityType: _processingState.activityType,
        active: true,
        receivedAt: distanceReceipt,
        metersPerStep: _pedestrianStepMeters,
      );
      if (nativeDistanceMeters != null) {
        final ledger = _distanceLedger;
        final start = _nativeDistanceAuthority.acceptedStart;
        final origin = _processingState.startedAt;
        if (ledger == null ||
            (start != null &&
                origin != null &&
                ledger.credit(
                  DistanceSource.motion,
                  startUs: start.difference(origin).inMicroseconds,
                  endUs: update.capturedAt!.difference(origin).inMicroseconds,
                  meters: nativeDistanceMeters,
                  supported: motionResult.decision == MotionDecision.accepted,
                  receivedAtUs: distanceReceipt
                      .difference(origin)
                      .inMicroseconds,
                ))) {
          if (nativeDistanceMeters > 0) _lastStepTime = receipt;
          _applyIndoorNativeDistance(nativeDistanceMeters);
        }
      }
    } else {
      _nativeDistanceAuthority.accept(
        update,
        lane: _processingState.recordingSource,
        activityType: _processingState.activityType,
        active: true,
        receivedAt: distanceReceipt,
      );
    }
  }

  void _onExperimentalNativeUpdate(
    WorkoutStepUpdate update,
    MotionValidationResult result,
  ) {
    if (result.decision == MotionDecision.rejected) {
      _refreshExperimentalMotion(finish: true);
      _nativeDistanceAuthority.reset();
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return;
    }
    // Native cadence can parameterize the existing Running estimate; it is
    // never independent locomotion proof and uncertain metres are held below.
    _processingState = _processingState.copyWith(
      currentCadenceSpm: update.isCadenceAvailable
          ? update.currentCadenceSpm
          : 0,
    );
    _refreshExperimentalMotion();
    _reconcileDistanceSource();
    final distance = _nativeDistanceAuthority.accept(
      update,
      lane: _processingState.recordingSource,
      activityType: _processingState.activityType,
      active: true,
      receivedAt: _clock.now(),
      metersPerStep: _pedestrianStepMeters,
    );
    final start = _nativeDistanceAuthority.acceptedStart;
    final ledger = _distanceLedger;
    if (distance != null &&
        start != null &&
        ledger != null &&
        update.capturedAt != null) {
      _nativeDistanceAuthority.deferDistance(
        capture: update.capturedAt!,
        start: start,
        end: update.capturedAt!,
        meters: distance,
        generation: ledger.generation,
      );
    }
    _refreshExperimentalMotion();
  }

  bool get _usesOakTiming =>
      _processingState.activityType.toLowerCase() == 'walking' &&
      (_stepSource == StepSensorSource.forestOak ||
          _stepSource == StepSensorSource.unknown);

  void _observeOakActivity(OakActivityEpoch activity, {DateTime? capturedAt}) {
    final end = activity.end;
    final start = end.subtract(const Duration(seconds: 1));
    final activeSince = _resumedAt ?? _processingState.startedAt;
    final previousEnd = _lastOakActivityAt;
    if (!_usesOakTiming ||
        _processingState.status != RecordingState.active ||
        capturedAt == null ||
        end.isAfter(capturedAt) ||
        capturedAt.isAfter(_clock.now()) ||
        (activeSince != null && start.isBefore(activeSince)) ||
        (previousEnd != null && start.isBefore(previousEnd))) {
      return;
    }
    // Any gap leaves the intervening motion unknown. A failed activity screen
    // contributes only its observed second to the live pause indication.
    if (activity.isQuiet) {
      _oakQuietSince =
          previousEnd != null && start.isAtSameMomentAs(previousEnd)
          ? _oakQuietSince ?? start
          : start;
    } else {
      _oakQuietSince = null;
    }
    _lastOakActivityAt = end;
  }

  bool _resolveOakAutoPause(DateTime now) {
    final end = _lastOakActivityAt;
    if (end == null) return false;
    // Silence after an observed stop is unknown. Resume only after a fresh
    // activity window, or when Record hands off to a different source.
    if (now.isBefore(end) ||
        now.difference(end) >= WorkoutSessionNotifier._kStepAutoPause) {
      return _processingState.isAutoPaused;
    }
    final since = _oakQuietSince;
    return since != null &&
        (_processingState.isAutoPaused ||
            end.difference(since) >= WorkoutSessionNotifier._kStepAutoPause);
  }

  void _recordXuObservation(int steps, DateTime timestamp) {
    if (steps <= 0) return;
    _recordingCoordinator.bufferRawStepInterval(
      steps,
      startedAt: _processingState.startedAt,
      workoutId: _processingState.sessionId,
      observationTime: timestamp,
      deviceSource: xuRunningObservationSource,
    );
    _processingState = _processingState.copyWith(
      xuDetectedSteps: _processingState.xuDetectedSteps + steps,
    );
  }

  void _applyIndoorNativeDistance(
    double nativeDistanceMeters, {
    bool? usedNativeDistance,
  }) {
    _allowOfflineReconstruction = false;
    if (nativeDistanceMeters > 0) {
      final platform = _stepSource == StepSensorSource.iosCoreMotion
          ? 'ios'
          : 'android';
      final source =
          (usedNativeDistance ?? _nativeDistanceAuthority.usedNativeDistance)
          ? 'ios_core_motion_device_estimate'
          : _processingState.activityType.toLowerCase() == 'walking'
          ? '${platform}_pratama_population_estimate'
          : _personalRunningStepMeters != null
          ? '${platform}_personally_calibrated_running_estimate'
          : '${platform}_rbds_height_cadence_running_development_estimate';
      _motionDistanceSources.update(
        source,
        (m) => m + nativeDistanceMeters,
        ifAbsent: () => nativeDistanceMeters,
      );
    }
    // CMPedometer measures cumulative metres, including distance-only events.
    // Packet cadence does not determine instantaneous speed or a route.
    final newDistanceM =
        _distanceLedger?.distanceMeters ??
        (_processingState.distanceMeters + nativeDistanceMeters);
    final autoPaused = nativeDistanceMeters == 0
        ? _processingState.isAutoPaused
        : _usesOakTiming && _processingState.isAutoPaused;
    final newCalories = _computeCalories(
      distanceMeters: newDistanceM,
      durationSec: _processingState.durationSeconds,
    );

    _processingState = _distanceStateReducer.acceptMotion(
      current: _processingState,
      canonicalDistanceMeters: newDistanceM,
      creditedMotionMeters: nativeDistanceMeters,
      isAutoPaused: autoPaused,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesKcal: newCalories.value,
      caloriesAvailable: newCalories.available,
    );
    // A step length has no measured geographic direction. Keep the last
    // genuine GNSS route and do not invent a geographic indoor path.
  }
}
