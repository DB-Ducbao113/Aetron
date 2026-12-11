part of 'record_providers.dart';

extension _RecordSessionLifecycle on WorkoutSessionNotifier {
  void _startWorkoutInternal(String activityType, {Position? startupGpsLock}) {
    if (_processingState.status == RecordingState.active ||
        _processingState.status == RecordingState.paused ||
        _processingState.status == RecordingState.stopping ||
        _processingState.status == RecordingState.error ||
        _processingState.status == RecordingState.initializing) {
      return; // Never replace an unfinished or unsaved recording.
    }
    final sessionId = const Uuid().v4();
    final stride = computeStrideLength(
      activityType: activityType,
      heightCm: _heightCm,
      gender: _gender,
    );
    final startPlan = _sessionStarter.createPlan(
      sessionId: sessionId,
      activityType: activityType,
      requiresGps: _requiresGpsTracking(activityType),
      strideLengthMeters: stride,
      startedAt: _clock.now(),
      outdoorMode: kOutdoorMode,
      indoorMode: kIndoorMode,
      recordingSource: _defaultRecordingSource(activityType),
    );
    _prepareStartRuntime(startPlan, activityType);
    startupGpsLock = _admitStartupGpsLock(
      startupGpsLock,
      startPlan,
      activityType,
    );
    final startupLockPoint = startupGpsLock == null
        ? null
        : LatLng(startupGpsLock.latitude, startupGpsLock.longitude);

    _initializeStartState(startPlan, startupGpsLock, startupLockPoint);
    _startRecordingClocks();

    _processingState = _sessionLifecycle
        .activate(
          current: _processingState,
          recordingSource: startPlan.recordingSource,
        )
        .copyWith(
          elapsedActiveMs: 0,
          liveCaloriesAvailable:
              UserProfile.compendiumDistanceMet(activityType: activityType) ==
              null,
        );
    _seedStartupGpsEvidence(startPlan, startupGpsLock, startupLockPoint);
    _syncLiveActivityState();

    debugPrint(
      '[Workout] startWorkout $activityType — stride=${stride.toStringAsFixed(2)}m startupLock=${startupLockPoint != null}',
    );

    _startAcquisitionAfterSessionStart(startPlan);
  }

  void _prepareStartRuntime(
    WorkoutSessionStartPlan startPlan,
    String activityType,
  ) {
    _resetRuntimeTrackingState();
    _sourceArbiter = AdaptiveSourceArbiter(
      activityType: startPlan.activityType,
    );
    if (_requiresGpsTracking(startPlan.activityType)) {
      _distanceLedger = AdaptiveDistanceLedger(
        activityType: startPlan.activityType,
      );
    }
    _gpsSmoothingService = _ref.read(gpsSmoothingFactoryProvider)(
      startPlan.activityType,
    );
    _recordingOwnerId = _ref.read(currentUserIdProvider) ?? 'local_user';
    LocalDB.registerRecording(startPlan.sessionId);
    if (kEnableTrajectoryPreprocessing ||
        kEnableTrajectoryPreprocessingShadowMode) {
      _gpsEvidence.installStreamingProcessor(
        TrajectoryPreprocessor.forActivity(
          activityType,
          debugLocationMode: kDebugLocationMode,
        ).createStreamingSession(
          enableQualityGate: kEnableGpsQualityGate,
          enableShadowMode: kEnableGpsQualityGateShadowMode,
        ),
      );
    }
  }

  Position? _admitStartupGpsLock(
    Position? startupGpsLock,
    WorkoutSessionStartPlan startPlan,
    String activityType,
  ) {
    // A UI-supplied lock must obey the same admission and freshness bounds as a
    // streamed first fix.
    if (startupGpsLock != null &&
        (startupGpsLock.timestamp.isAfter(
              startPlan.startedAt.add(const Duration(seconds: 1)),
            ) ||
            startPlan.startedAt.difference(startupGpsLock.timestamp) >
                const Duration(seconds: 10) ||
            _trackingEngine
                    .evaluateGpsUpdate(
                      position: startupGpsLock,
                      activityType: activityType,
                      routePoints: const [],
                      currentLatLng: null,
                      distanceAnchorPoint: null,
                      lastAcceptedPositionTime: null,
                      shouldResetAnchorOnResume: false,
                      usesSpeedDistance:
                          _gpsSmoothingService.algorithm ==
                          GpsFilterAlgorithm.adaptiveIirSpeed,
                    )
                    .type !=
                TrackingGpsDecisionType.seedRoute)) {
      return null;
    }
    return startupGpsLock;
  }

  void _initializeStartState(
    WorkoutSessionStartPlan startPlan,
    Position? startupGpsLock,
    LatLng? startupLockPoint,
  ) {
    _processingState = _sessionLifecycle.createInitializingState(
      sessionId: startPlan.sessionId,
      activityType: startPlan.activityType,
      trackingMode: startPlan.trackingMode,
      environmentHint: startPlan.environmentHint,
      recordingSource: startPlan.recordingSource,
      modeDecisionLocked: startPlan.modeDecisionLocked,
      strideLengthMeters: startPlan.strideLengthMeters,
      startedAt: startPlan.startedAt,
    );
    if (startupLockPoint != null) {
      _gpsTimeline.setDistanceAnchor(startupLockPoint);
      _gpsTimeline.accepted(startupGpsLock?.timestamp);
      _processingState = _processingState.copyWith(
        initialPosition: startupLockPoint,
        currentLatLng: startupLockPoint,
        smoothedCurrentLatLng: startupLockPoint,
        filteredRoutePoints: [startupLockPoint],
        smoothedRoutePoints: [startupLockPoint],
        routePoints: [startupLockPoint],
        routeSegments: [
          [startupLockPoint],
        ],
        smoothedRouteSegments: [
          [startupLockPoint],
        ],
        gpsConfidence: GpsConfidence.high,
      );
    }
  }

  void _startRecordingClocks() {
    // 1. Immediately start stopwatch, UI ticker, calorie and checkpoint timers synchronously
    // so the duration and HUD live metrics are guaranteed to run right away from second 0.
    _stopwatch.reset();
    _stopwatch.start();
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _startTicker();
    _startCalorieTimer();
    _startCheckpointTimer();
  }

  void _seedStartupGpsEvidence(
    WorkoutSessionStartPlan startPlan,
    Position? startupGpsLock,
    LatLng? startupLockPoint,
  ) {
    if (startupGpsLock != null && startupLockPoint != null) {
      _rawSignalContinuity.observe(startupGpsLock.timestamp);
      _rawSignalContinuity.acknowledgeRouteAnchor();
      _gpsPipeline.seedRoute(startupLockPoint);
      _flushRouteBufferToState(force: true);
      _gpsSmoothingService.seedAnchor(
        point: startupLockPoint,
        accuracyMeters: startupGpsLock.accuracy,
        speedMs: startupGpsLock.speed,
      );
      _gpsEvidence.process(
        TrajectoryRawSample(
          index: _gpsEvidence.nextSequence(),
          timestamp: startupGpsLock.timestamp,
          point: startupLockPoint,
          altitudeMeters: startupGpsLock.altitude,
          sensorSpeedMs: startupGpsLock.speed,
          accuracyMeters: startupGpsLock.accuracy,
          sensorHeadingDeg: startupGpsLock.heading,
          deviceSource: 'startup_gps_lock',
        ),
      );
      _recordingCoordinator.bufferRawGpsPoint(
        startupGpsLock,
        workoutId: startPlan.sessionId,
        deviceSource: 'startup_gps_lock',
        receivedAt: startPlan.startedAt,
      );
      _gpsEvidence.append(startupGpsLock);
      _ref
          .read(iodControllerProvider.notifier)
          .onPositionUpdate(startupGpsLock);
      _motionAccounting.recordGpsAnchor(
        startupGpsLock.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      );
      _observeGpsMeasurement(startupGpsLock, valid: true);
    }
  }

  void _startAcquisitionAfterSessionStart(WorkoutSessionStartPlan startPlan) {
    // 2. Initialize background GPS and step tracking asynchronously without blocking UI timers
    unawaited(_initServicesInBackground(startPlan));
    unawaited(
      _recordingCoordinator.createRemoteWorkoutShell(
        sessionId: startPlan.sessionId,
        startedAt: startPlan.startedAt,
        activityType: startPlan.activityType,
        mode: startPlan.trackingMode,
      ),
    );

    // 3. Supply current IOD sensor epochs to the rule-based environment
    // classifier. Prediction/model output cannot override the canonical hint.
    if (startPlan.activityType.toLowerCase() != 'cycling') {
      unawaited(_motionSub?.cancel());
      _motionSub = _ref.read(iodAcquisitionServiceProvider).motionStream.listen(
        (sample) {
          if (_processingState.status == RecordingState.active &&
              !sample.timestamp.isBefore(
                _motionTimeline.resumedAt ?? _processingState.startedAt!,
              )) {
            _stepMotionGate.observe(sample);
          }
        },
      );
      _ref
          .read(iodControllerProvider.notifier)
          .startSession(startPlan.sessionId, ruleBasedWorkout: true);
    }
  }

  Future<void> _pauseWorkoutInternal() async {
    if (_processingState.status != RecordingState.active || _isStopping) return;
    final pendingSteps = _ref
        .read(stepTrackingServiceProvider)
        .flushPendingWalkingSteps();
    if (pendingSteps != null) {
      await pendingSteps;
      if (!mounted ||
          _processingState.status != RecordingState.active ||
          _isStopping) {
        return;
      }
    }
    _refreshExperimentalMotion(finish: true);
    _allowOfflineReconstruction = false;
    _flushRouteBufferToState(force: true);
    _stopwatch.stop();
    _pauseStopwatch.start();
    _nativeDistanceAuthority.changeLane(null, _clock.now());
    _stepMotionGate.clearObservationWindow();
    _motionTimeline.clearMotionCapture();
    _sourceArbiter.reset();
    _motionAccounting.clearStationaryAnchor();
    _timers.cancel(RecordTimerKind.uiTicker);
    _timers.cancel(RecordTimerKind.indoorWatchdog);
    _timers.cancel(RecordTimerKind.calories);
    _timers.cancel(RecordTimerKind.gpsHealth);
    _timers.cancel(RecordTimerKind.checkpoint);

    _processingState = _sessionLifecycle
        .pause(
          current: _processingState.copyWith(
            elapsedActiveMs: _stopwatch.elapsedMilliseconds,
            durationSeconds: math.max(
              _processingState.durationSeconds,
              _stopwatch.elapsed.inSeconds,
            ),
          ),
          pauseAutoStopRemainingSeconds:
              WorkoutSessionNotifier._kPauseAutoStopDelay.inSeconds,
        )
        .copyWith(currentCadenceSpm: 0);
    // Capture the pause boundary before any asynchronous sensor shutdown.
    _pauseCheckpointSaved = false;
    final checkpoint = _persistCheckpoint(force: true);
    _startCheckpointTimer(); // Retry a failed pause checkpoint while paused.
    final pause = () async {
      try {
        final locationService = _ref.read(locationTrackingServiceProvider);
        await _sensorController.stopGpsTracking(
          locationService: locationService,
          subscription: _locationSub,
        );
        _locationSub = null;
        final stepService = _ref.read(stepTrackingServiceProvider);
        _sensorController.pauseStepTracking(stepService);
      } catch (error, stack) {
        debugPrint('[Workout] Pause sensor shutdown failed: $error\n$stack');
      }
      await checkpoint;
    }();
    _pauseOperation = pause;
    try {
      await pause;
    } finally {
      _pauseOperation = null;
      if (mounted && _processingState.status == RecordingState.paused) {
        _syncLiveActivityState();
        _startPauseAutoStopCountdown();
      }
    }
  }

  Future<void> _resumeWorkoutInternal() async {
    if (_processingState.status != RecordingState.paused || _isStopping) return;
    await _pauseOperation;
    if (!mounted ||
        _processingState.status != RecordingState.paused ||
        _isStopping) {
      return;
    }
    _cancelPauseAutoStopCountdown();
    _nativeDistanceAuthority.resume(_clock.now());
    _stepMotionGate.clearObservationWindow();
    _motionTimeline.clearMotionCapture();
    final stepService = _ref.read(stepTrackingServiceProvider);
    _sensorController.resumeStepTracking(stepService);
    _speedWindow.clear();
    _gpsTimeline.stationary(null);
    _motionAccounting.clearStationaryAnchor();
    _gpsTimeline.requestAnchorReset();
    _gpsEvidence.resetStreamingProcessor();
    _gpsSmoothingService.reset();
    _gpsTimeline.receivedAt(_clock.now());
    _startTicker();
    _startCalorieTimer();
    _startCheckpointTimer();
    if (_requiresGpsTracking(_processingState.activityType)) {
      unawaited(_startGpsBackground(_processingState.activityType));
    }
    _motionTimeline.markResumed(_clock.now());
    _oakTimeline.clear();
    _processingState = _sessionLifecycle.resume(_processingState);
    // The ledger must open the active epoch before its duration clock runs.
    _pauseStopwatch.stop();
    _stopwatch.start();
    _refreshIndoorWatchdog();
    _syncLiveActivityState();
  }

  Future<void> _freezeStopForPersistence() async {
    if (_frozenStopState == null &&
        _processingState.status == RecordingState.active) {
      final pendingSteps = _ref
          .read(stepTrackingServiceProvider)
          .flushPendingWalkingSteps();
      if (pendingSteps != null) await pendingSteps;
    }
    if (_frozenStopState == null) _refreshExperimentalMotion(finish: true);
    _persistence.seal();
    if (_frozenStopState == null) {
      _stopwatch.stop();
      _pauseStopwatch.stop();
      _motionAccounting.clearStationaryAnchor();
      _timers.cancel(RecordTimerKind.checkpoint);
      _timers.cancel(RecordTimerKind.uiTicker);
      _flushRouteBufferToState(force: true);
      _cancelPauseAutoStopCountdown();
      final finalDurationSec = math.max(
        _processingState.durationSeconds,
        _stopwatch.elapsed.inSeconds,
      );
      final finalSplits = _finalizeLapSplits(
        totalDistanceMeters: _processingState.distanceMeters,
        finalDurationSec: finalDurationSec,
      );
      _frozenWeight = (kg: _weightKg, provenance: _weightProvenance);
      _processingState = _sessionLifecycle.stopping(
        _processingState.copyWith(
          elapsedActiveMs: _stopwatch.elapsedMilliseconds,
          durationSeconds: finalDurationSec,
          lapSplits: finalSplits,
        ),
      );
      _stopRequestedAt = _clock.now();
      _frozenCoverageSnapshot = _motionAccounting.buildSnapshot(
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
      );
      _frozenStopState = _processingState;
      // Pause shutdown may still be running; do not race sensor operations.
      await _pauseOperation;
      try {
        await _shutdownTrackingInfrastructure();
      } catch (error, stack) {
        debugPrint('[Workout] Error shutting down tracking: $error\n$stack');
      }
      try {
        _ref.read(iodControllerProvider.notifier).stopSession();
      } catch (error, stack) {
        debugPrint('[Workout] Error stopping IOD: $error\n$stack');
      }
    } else {
      _processingState = _sessionLifecycle.stopping(_frozenStopState!);
    }
  }

  WorkoutSessionFinalization _finalizeFrozenStop() {
    final currentOwnerId = _ref.read(currentUserIdProvider) ?? 'local_user';
    final resolvedUserId = _recordingOwnerId ??= currentOwnerId;
    if (resolvedUserId != currentOwnerId) {
      throw StateError('Recording owner changed before save');
    }

    final weight = _frozenWeight!;
    final currentProfile = UserProfile(
      id: 'active-session',
      userId: resolvedUserId,
      weightKg: weight.kg,
      heightCm: (_heightCm ?? 170).clamp(50.0, 250.0),
      legacyAge: 0,
      gender: _gender ?? 'male',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );

    final frozen = _frozenStopState!;
    final finalization = _persistence.freezeFinalization(
      () => _sessionFinalizer.finalize(
        state: frozen,
        userId: resolvedUserId,
        finishedAt: _stopRequestedAt!,
        caloriesBurned: _computeCalories(
          distanceMeters: frozen.distanceMeters,
          durationSec: frozen.durationSeconds,
        ).value,
        fallbackStrideLengthMeters: frozen.strideLengthMeters,
        trackingEngine: _trackingEngine,
        rawGpsPositions: _gpsEvidence.snapshot(),
        filteredRouteSegments: List<List<LatLng>>.unmodifiable(
          (frozen.smoothedRouteSegments.isNotEmpty
                  ? frozen.smoothedRouteSegments
                  : frozen.routeSegments)
              .where((segment) => segment.isNotEmpty)
              .map((segment) => List<LatLng>.unmodifiable(segment)),
        ),
        gpsAlgorithm: _gpsSmoothingService.algorithmName,
        enableTrajectoryReconstruction:
            kEnableTrajectoryReconstruction && _allowOfflineReconstruction,
        userProfile: currentProfile,
        weightProvenance: weight.provenance,
        motionCoverage: _frozenCoverageSnapshot,
        distanceLedger: _distanceLedger,
        motionValidation: _motionValidationSnapshot,
        motionDistanceSources: Map.unmodifiable(_motionDistanceSources),
        runningCalibrationReference: _ref
            .read(androidRunningCalibrationProvider)
            ?.profile
            .evidenceRevision,
        hasUnallocatableLapJump: _hasUnallocatableLapJump,
      ),
    );

    return finalization;
  }

  void _publishFinishedSession(WorkoutSessionFinalization finalization) {
    final frozen = _frozenStopState!;
    // 2. IMMEDIATELY transition _processingState to finished so UI navigates to Summary
    // without waiting on slow network or remote database roundtrips.
    if (mounted) {
      final endedState = _sessionLifecycle
          .finish(
            current: frozen,
            caloriesBurned: finalization.caloriesBurned,
            avgSpeedKmh: finalization.avgSpeedKmh,
            sessionId: finalization.sessionId,
            gpsAnalysis: finalization.gpsAnalysis,
          )
          .copyWith(
            distanceMeters:
                finalization.session.distanceKm == frozen.distanceMeters / 1000
                ? frozen.distanceMeters
                : finalization.session.distanceKm * 1000,
            elapsedActiveMs: frozen.elapsedActiveMs,
            durationSeconds: finalization.session.durationSec,
            movingTimeSeconds: finalization.session.movingTimeSec,
            liveCaloriesAvailable: finalization.caloriesAvailable,
            stepCount: finalization.session.steps,
            lapSplits: finalization.session.lapSplits,
            finalRouteMatchMetricsJson:
                finalization.session.routeMatchMetricsJson,
          );
      _processingState = endedState;
      try {
        unawaited(
          _endLiveActivity(endedState).catchError((
            Object error,
            StackTrace stack,
          ) {
            debugPrint('[Workout] Live activity end error: $error\n$stack');
          }),
        );
      } catch (e) {
        debugPrint('[Workout] Live activity end error: $e');
      }
    }
  }

  Future<WorkoutRepository> _persistStoppedSession(
    WorkoutSessionFinalization finalization,
  ) async {
    // 1. Wait for every accepted checkpoint to settle before writing the
    // immutable final session. A write failure must not mean "finished".
    final repo = _ref.read(workoutRepositoryProvider);
    await _recordingCoordinator.drainLocalWrites();
    await _persistence.saveFinal(
      (pending) => repo.cacheSessionLocal(pending.session, isSynced: false),
    );
    LocalDB.unregisterRecording(finalization.sessionId);

    try {
      _ref
          .read(workoutListProvider.notifier)
          .insertLocalSession(finalization.session);
    } catch (error, stack) {
      // History presentation is not the durability acknowledgement.
      debugPrint('[Workout] History refresh failed: $error\n$stack');
    }

    return repo;
  }

  Future<void> _stopWorkoutInternal() async {
    if (_isStopping) {
      debugPrint('[Workout] stopWorkout ignored — stop already in progress');
      return;
    }
    if (_processingState.status != RecordingState.active &&
        _processingState.status != RecordingState.paused &&
        _processingState.status != RecordingState.error) {
      return;
    }
    _isStopping = true;
    // Keep a terminal attempt (and failed retry data) alive even if the route
    // rebuilds. Active tracking itself must not be pinned across sign-out.
    _recordingKeepAlive ??= _ref.keepAlive();

    try {
      await _freezeStopForPersistence();

      final finalization = _finalizeFrozenStop();

      final repo = await _persistStoppedSession(finalization);

      _publishFinishedSession(finalization);

      // 3. Asynchronously synchronize remotely in the background without blocking UI
      unawaited(
        _remoteSessionSync
            .sync(
              finalization: finalization,
              resolvedUserId: finalization.session.userId,
              repository: repo,
              coordinator: _recordingCoordinator,
              onSessionsChanged: () {
                if (mounted) _ref.invalidate(workoutListProvider);
              },
            )
            .catchError((Object error, StackTrace stack) {
              debugPrint('[Workout] Background sync failed: $error\n$stack');
            }),
      );
      _recordingKeepAlive?.close();
      _recordingKeepAlive = null;
    } catch (e, stack) {
      debugPrint('[Workout] Error stopping workout: $e\n$stack');
      // The frozen finalization stays in memory for an idempotent retry. It
      // is not a durable save and must never trigger summary navigation.
      if (mounted && _processingState.status != RecordingState.finished) {
        _processingState = _processingState.copyWith(
          status: RecordingState.error,
          errorMessage: 'recording_save_failed',
        );
      }
    } finally {
      _isStopping = false;
    }
  }
}
