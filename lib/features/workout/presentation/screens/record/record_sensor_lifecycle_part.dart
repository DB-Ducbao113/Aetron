part of 'record_providers.dart';

extension _RecordSensorLifecycle on WorkoutSessionNotifier {
  Future<void> _initServicesInBackground(
    WorkoutSessionStartPlan startPlan,
  ) async {
    try {
      if (startPlan.requiresGps) {
        try {
          if (startPlan.activityType.toLowerCase() != 'cycling') {
            await _environmentController.start(
              activityType: startPlan.activityType,
              onEvent: _onEnvironmentChanged,
            );
          }
        } catch (e) {
          debugPrint('[Workout] environment controller init error: $e');
        }
        if (mounted) {
          _processingState = _sessionStarter.applyGpsBootstrap(
            _processingState,
          );
        }
        unawaited(_startGpsBackground(startPlan.activityType));
      } else if (mounted) {
        try {
          await _environmentController.stop();
        } catch (_) {}
        final locationService = _ref.read(locationTrackingServiceProvider);
        final lastKnown = await _sensorController.getLastKnownPosition(
          locationService,
        );
        final seededState = lastKnown == null
            ? _processingState
            : _sensorBootstrapper.applyLastKnownPosition(
                current: _processingState,
                latitude: lastKnown.latitude,
                longitude: lastKnown.longitude,
              );
        _processingState = _sessionStarter.applyIndoorBootstrap(seededState);
        _refreshIndoorWatchdog();
      }
      if (startPlan.activityType.toLowerCase() != 'cycling') {
        unawaited(_startStepCounterBackground());
        _refreshIndoorWatchdog();
      }
      debugPrint(
        '[Workout] sensors and tracking successfully initiated in background',
      );
    } catch (e, stack) {
      debugPrint(
        '[Workout] Error initializing sensors in background: $e\n$stack',
      );
    }
  }

  // GPS

  Future<void> _startGpsBackground(String activityType) async {
    debugPrint('[Workout] GPS startup begin at ${_clock.now()}');
    final locationService = _ref.read(locationTrackingServiceProvider);

    final lastKnown = await _sensorController.getLastKnownPosition(
      locationService,
    );
    if (lastKnown != null &&
        mounted &&
        _processingState.initialPosition == null &&
        _processingState.routePoints.isEmpty) {
      _processingState = _sensorBootstrapper.applyLastKnownPosition(
        current: _processingState,
        latitude: lastKnown.latitude,
        longitude: lastKnown.longitude,
      );
    }

    try {
      await _locationSub?.cancel();
      _locationSub = await _sensorController.startGpsTracking(
        locationService: locationService,
        activityType: activityType,
        onPosition: _onPosition,
        onError: (error, stackTrace) {
          debugPrint('[Workout] GPS stream error: $error');
          _logGpsHealthEvent(
            eventType: kGpsStreamErrorEvent,
            message: kGpsStreamErrorMessage,
            reason: 'stream_error',
            logLevel: 'error',
            error: error,
          );
          unawaited(_recoverGpsStream(activityType, reason: 'stream_error'));
        },
        onDone: () {
          debugPrint('[Workout] GPS stream done unexpectedly');
          _logGpsHealthEvent(
            eventType: kGpsStreamDoneEvent,
            message: kGpsStreamDoneMessage,
            reason: 'stream_done',
            logLevel: 'warning',
          );
          unawaited(_recoverGpsStream(activityType, reason: 'stream_done'));
        },
      );
      _lastRecoveryAttemptTime = null;
      _isAwaitingRecoveryEvidence = false;
      _pendingRecoveryReason = null;
      _lastGpsEventTime = _clock.now();
      _startGpsHealthWatchdog(activityType);
      debugPrint(
        '[Workout] GPS position subscription started (Algorithm: ${_gpsSmoothingService.algorithmName})',
      );
    } catch (e) {
      debugPrint('[Workout] GPS error: $e');
      if (mounted) {
        _processingState = _sensorBootstrapper.applyGpsStartupFailure(
          _processingState,
          e.toString().replaceAll('Exception: ', ''),
        );
        _reconcileDistanceSource();
        _refreshIndoorWatchdog();
        _startCalorieTimer();
      }
    }
  }

  void _startGpsHealthWatchdog(String activityType) {
    _gpsHealthTimer?.cancel();
    _gpsHealthTimer = Timer.periodic(WorkoutSessionNotifier._kGpsHealthCheckTick, (
      _,
    ) {
      if (!mounted || _processingState.status != RecordingState.active) return;
      if (!_requiresGpsTracking(_processingState.activityType)) return;

      final lastGpsEventTime = _lastGpsEventTime;
      if (lastGpsEventTime == null) return;
      final silence = _clock.now().difference(lastGpsEventTime);
      if (silence < WorkoutSessionNotifier._kGpsStreamStaleThreshold) return;

      if (!_processingState.isGpsSignalWeak) {
        final fallbackGapMarker =
            _processingState.currentLatLng ??
            (_processingState.routePoints.isNotEmpty
                ? _processingState.routePoints.last
                : null);
        _processingState = _processingState.copyWith(
          isGpsSignalWeak: true,
          gpsGapMarker: fallbackGapMarker,
        );
      }

      debugPrint(
        '[Workout] GPS watchdog detected stalled stream after ${silence.inSeconds}s',
      );
      _logGpsHealthEvent(
        eventType: kGpsStreamStalledEvent,
        message: kGpsStreamStalledMessage,
        reason: 'stale_stream',
        logLevel: 'warning',
        silence: silence,
      );

      final lastAttempt = _lastRecoveryAttemptTime;
      if (lastAttempt != null &&
          _clock.now().difference(lastAttempt) <
              WorkoutSessionNotifier._kRecoveryCooldown) {
        debugPrint(
          '[Workout] GPS recovery on cooldown (${silence.inSeconds}s stalled, '
          'cooldown ${WorkoutSessionNotifier._kRecoveryCooldown.inSeconds}s)',
        );
        return;
      }

      unawaited(_recoverGpsStream(activityType, reason: 'stale_stream'));
    });
  }

  Future<void> _recoverGpsStream(
    String activityType, {
    required String reason,
  }) async {
    if (_isRecoveringGpsStream || _isStopping || !mounted) return;
    if (_processingState.status != RecordingState.active) return;

    final now = _clock.now();
    final lastAttempt = _lastRecoveryAttemptTime;
    if (lastAttempt != null &&
        now.difference(lastAttempt) <
            WorkoutSessionNotifier._kRecoveryCooldown) {
      debugPrint('[Workout] GPS recovery skipped (cooldown active)');
      return;
    }

    _isRecoveringGpsStream = true;
    _lastRecoveryAttemptTime = now;
    final locationService = _ref.read(locationTrackingServiceProvider);

    try {
      debugPrint('[Workout] attempting GPS recovery reason=$reason');
      _logGpsHealthEvent(
        eventType: kGpsRecoveryStartedEvent,
        message: kGpsRecoveryStartedMessage,
        reason: reason,
      );

      // Do NOT pass stale cached fallback (e.g. getLastKnownPosition).
      // Only accept fresh direct sensor readings with verified timestamp.
      final rescuePosition = await locationService
          .getCurrentPositionWithTimeout(timeout: const Duration(seconds: 4));
      if (rescuePosition != null && mounted) {
        final fixTime = rescuePosition.timestamp;
        final age = _clock.now().difference(fixTime).abs();
        final isRecent = age <= const Duration(seconds: 5);
        final isAfterWorkoutStart =
            _processingState.startedAt == null ||
            !fixTime.isBefore(_processingState.startedAt!);
        final isChronological =
            _rawSignalContinuity.lastRawFixTimestamp == null ||
            fixTime.isAfter(_rawSignalContinuity.lastRawFixTimestamp!);

        if (isRecent && isAfterWorkoutStart && isChronological) {
          _lastGpsEventTime = _clock.now();
          _onPosition(rescuePosition);
        } else {
          debugPrint(
            '[Workout] ignored stale rescue position: timestamp=$fixTime, age=${age.inSeconds}s',
          );
        }
      }

      await _locationSub?.cancel();
      _locationSub = null;
      if (!mounted ||
          _processingState.status != RecordingState.active ||
          _isStopping) {
        return;
      }

      _locationSub = await _sensorController.startGpsTracking(
        locationService: locationService,
        activityType: activityType,
        onPosition: _onPosition,
        onError: (error, stackTrace) {
          debugPrint('[Workout] GPS stream error during recovery: $error');
          _logGpsHealthEvent(
            eventType: kGpsStreamErrorEvent,
            message: kGpsStreamErrorMessage,
            reason: 'stream_error_during_recovery',
            logLevel: 'error',
            error: error,
          );
          unawaited(_recoverGpsStream(activityType, reason: 'stream_error'));
        },
        onDone: () {
          debugPrint('[Workout] GPS stream done during recovery');
          _logGpsHealthEvent(
            eventType: kGpsStreamDoneEvent,
            message: kGpsStreamDoneMessage,
            reason: 'stream_done_during_recovery',
            logLevel: 'warning',
          );
          unawaited(_recoverGpsStream(activityType, reason: 'stream_done'));
        },
      );

      // Set awaiting recovery evidence: recovery is only declared succeeded
      // once an actual fresh fix arrives from the restarted stream.
      _isAwaitingRecoveryEvidence = true;
      _pendingRecoveryReason = reason;
      debugPrint(
        '[Workout] GPS stream restarted, awaiting fresh fix evidence...',
      );
    } catch (e) {
      debugPrint('[Workout] GPS recovery failed: $e');
      _logGpsHealthEvent(
        eventType: kGpsRecoveryFailedEvent,
        message: kGpsRecoveryFailedMessage,
        reason: reason,
        logLevel: 'error',
        error: e,
      );
    } finally {
      _isRecoveringGpsStream = false;
    }
  }

  // Steps

  Future<void> _startStepCounterBackground() async {
    if (_processingState.activityType.toLowerCase() == 'cycling') return;
    final sessionId = _processingState.sessionId;
    bool ownsRecording() =>
        mounted &&
        _processingState.sessionId == sessionId &&
        (_processingState.status == RecordingState.active ||
            _processingState.status == RecordingState.paused);
    debugPrint('[Workout] pedometer startup begin at ${_clock.now()}');
    try {
      final stepService = _ref.read(stepTrackingServiceProvider);
      await _stepSub?.cancel();
      if (!ownsRecording()) return;
      final subscription = await _sensorController.startWorkoutStepTracking(
        stepService: stepService,
        activityType: _processingState.activityType,
        onStepUpdate: (update) {
          if (ownsRecording()) _onStepUpdate(update);
        },
      );
      if (!ownsRecording()) {
        await subscription.cancel();
        return;
      }
      _stepSub = subscription;
      debugPrint('[Workout] pedometer subscription active');
    } catch (e) {
      debugPrint('[Workout] pedometer error: $e');
      if (ownsRecording()) {
        _processingState = _sensorBootstrapper.applyStepStartupFailure(
          _processingState,
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  // Session control
}
