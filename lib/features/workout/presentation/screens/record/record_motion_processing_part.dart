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
    final preflight = _stepPreflight.classify(
      update: update,
      activityType: _processingState.activityType,
      isActive: _processingState.status == RecordingState.active,
      isPaused: _processingState.status == RecordingState.paused,
      resumedAt: _motionTimeline.resumedAt,
      lastObservedActiveSteps: _stepEpoch.lastObservedActiveSteps,
      now: _clock.now,
      policy: _stepObservationPolicy,
    );
    switch (preflight.kind) {
      case RecordStepAdmissionKind.excludedActivity:
      case RecordStepAdmissionKind.ignore:
      case RecordStepAdmissionKind.staleTotal:
      case RecordStepAdmissionKind.inactive:
        return null;
      case RecordStepAdmissionKind.oakWindow:
        _nativeDistanceAuthority.reset();
        if (update.source == StepSensorSource.forestOak && !update.isPaused) {
          _observeOakActivity(
            update.oakActivity!,
            capturedAt: update.capturedAt,
          );
        }
        return null;
      case RecordStepAdmissionKind.xuEvidence:
        _recordXuObservation(update.observedXuSteps, update.timestamp);
        return null;
      case RecordStepAdmissionKind.paused:
        _nativeDistanceAuthority.changeLane(null, _clock.now());
        _stepEpoch.observeNativeWhilePaused(update.activeSessionSteps);
        _processingState = _processingState.copyWith(currentCadenceSpm: 0);
        return null;
      case RecordStepAdmissionKind.preResume:
        _stepEpoch.consumeHistoricalNative(update.activeSessionSteps);
        return null;
      case RecordStepAdmissionKind.active:
        break;
    }
    final capturedAt = update.capturedAt;
    final receipt = preflight.receivedAt!;
    final elapsedActiveUs = _stopwatch.elapsedMicroseconds;
    _motionAccounting.observeWallClock(
      receipt,
      elapsedActiveUs: elapsedActiveUs,
    );
    if (update.source != StepSensorSource.unknown) {
      if (_motionTimeline.observeSource(update.source)) {
        _oakTimeline.clear();
        _motionTimeline.clearMotionCapture();
        _stepMotionGate.clearObservationWindow();
      }
      _motionAccounting.observeStepSource(_motionTimeline.source);
    }
    _motionTimeline.setNativeDistanceAvailable(
      update.source == StepSensorSource.iosCoreMotion &&
          update.nativeDistanceDeltaMeters != null &&
          update.nativeDistanceDeltaMeters!.isFinite &&
          update.nativeDistanceDeltaMeters! >= 0 &&
          update.nativeDistanceStartedAt != null &&
          capturedAt != null &&
          capturedAt.isAfter(update.nativeDistanceStartedAt!) &&
          !capturedAt.isAfter(receipt),
    );
    if (update.source != StepSensorSource.iosCoreMotion &&
        update.source != StepSensorSource.androidStepCounter) {
      // A non-native producer cannot complete a native distance interval.
      _nativeDistanceAuthority.reset();
    }
    final rawDelta = _stepEpoch.acceptNative(
      totalSessionSteps: update.totalSessionSteps,
      activeSessionSteps: update.activeSessionSteps,
    );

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
    final capturedAt = admission.capturedAt;
    final stationaryLock =
        _requiresGpsTracking(_processingState.activityType) &&
        _hasFreshStationaryDistanceEvidence(capturedAt ?? update.timestamp);
    final result = _motionEvidenceValidator.validate(
      input: RecordMotionEvidenceInput(
        update: update,
        rawDelta: admission.rawDelta,
        capturedAt: capturedAt,
        receivedAt: admission.receipt,
        activityType: _processingState.activityType,
        startedAt: _processingState.startedAt,
        sessionId: _processingState.sessionId,
        currentMovingTimeSeconds: _processingState.movingTimeSeconds,
        stationaryGpsLock: stationaryLock,
        isOutdoor: _processingState.environmentHint == 'outdoor',
        pedestrianStepMeters: _pedestrianStepMeters,
      ),
      elapsedActiveUs: () => _stopwatch.elapsedMicroseconds,
      elapsedSeconds: () => _stopwatch.elapsed.inSeconds,
    );
    if (_stepMotionGate.experimentalPolicy != null) {
      _onExperimentalNativeUpdate(update, result.validation);
      return null;
    }
    if (result.validation.decision == MotionDecision.rejected ||
        result.excessiveDistance) {
      _nativeDistanceAuthority.reset();
      if (result.excessiveDistance &&
          capturedAt != null &&
          _processingState.startedAt != null) {
        _distanceLedger?.rejectThrough(
          capturedAt.difference(_processingState.startedAt!).inMicroseconds,
          offered: DistanceSource.motion,
        );
      }
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }
    return (movingTime: result.movingTime, validation: result.validation);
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
      lastAcceptedPositionTime: _gpsTimeline.lastAcceptedCapture,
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
      if (delta > 0) _motionTimeline.recordSupportedStep(receipt);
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
          if (nativeDistanceMeters > 0) {
            _motionTimeline.recordSupportedStep(receipt);
          }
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
      (_motionTimeline.source == StepSensorSource.forestOak ||
          _motionTimeline.source == StepSensorSource.unknown);

  void _observeOakActivity(OakActivityEpoch activity, {DateTime? capturedAt}) {
    _oakTimeline.observe(
      activity: activity,
      capturedAt: capturedAt,
      now: _clock.now(),
      activeSince: _motionTimeline.resumedAt ?? _processingState.startedAt,
      enabled:
          _usesOakTiming && _processingState.status == RecordingState.active,
    );
  }

  bool _resolveOakAutoPause(DateTime now) => _oakTimeline.isAutoPaused(
    now: now,
    previousAutoPaused: _processingState.isAutoPaused,
    threshold: WorkoutSessionNotifier._kStepAutoPause,
  );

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
      final platform = _motionTimeline.source == StepSensorSource.iosCoreMotion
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
