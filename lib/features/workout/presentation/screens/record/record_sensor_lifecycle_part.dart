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
      await _subscriptions.replaceGps(
        locationService: locationService,
        activityType: activityType,
        onPosition: _onPosition,
        onError: (error, stackTrace) {
          debugPrint('[Workout] GPS stream error: $error');
          _gpsDiagnostics.logHealthEvent(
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
          _gpsDiagnostics.logHealthEvent(
            eventType: kGpsStreamDoneEvent,
            message: kGpsStreamDoneMessage,
            reason: 'stream_done',
            logLevel: 'warning',
          );
          unawaited(_recoverGpsStream(activityType, reason: 'stream_done'));
        },
      );
      _gpsTimeline.startStream(_clock.now());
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
    _timers.cancel(RecordTimerKind.gpsHealth);
    _timers.start(
      RecordTimerKind.gpsHealth,
      WorkoutSessionNotifier._kGpsHealthCheckTick,
      (_) {
        if (!mounted || _processingState.status != RecordingState.active) {
          return;
        }
        if (!_requiresGpsTracking(_processingState.activityType)) return;

        final lastGpsEventTime = _gpsTimeline.lastReceivedAt;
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
        _gpsDiagnostics.logHealthEvent(
          eventType: kGpsStreamStalledEvent,
          message: kGpsStreamStalledMessage,
          reason: 'stale_stream',
          logLevel: 'warning',
          silence: silence,
        );

        final lastAttempt = _gpsTimeline.lastRecoveryAttempt;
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
      },
    );
  }

  Future<void> _recoverGpsStream(
    String activityType, {
    required String reason,
  }) => _gpsRecovery.recover(activityType, reason: reason);

  Future<void> _subscribeRecoveredGpsStream(String activityType) async {
    final locationService = _ref.read(locationTrackingServiceProvider);
    await _subscriptions.startGps(
      locationService: locationService,
      activityType: activityType,
      onPosition: _onPosition,
      onError: (error, stackTrace) {
        debugPrint('[Workout] GPS stream error during recovery: $error');
        _gpsDiagnostics.logHealthEvent(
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
        _gpsDiagnostics.logHealthEvent(
          eventType: kGpsStreamDoneEvent,
          message: kGpsStreamDoneMessage,
          reason: 'stream_done_during_recovery',
          logLevel: 'warning',
        );
        unawaited(_recoverGpsStream(activityType, reason: 'stream_done'));
      },
    );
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
      await _subscriptions.cancelStepStream();
      if (!ownsRecording()) return;
      await _subscriptions.startWorkoutSteps(
        stepService: stepService,
        activityType: _processingState.activityType,
        onStep: (update) {
          if (ownsRecording()) _onStepUpdate(update);
        },
      );
      if (!ownsRecording()) {
        await _subscriptions.cancelStepStream();
        return;
      }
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
