part of 'record_providers.dart';

extension _RecordTiming on WorkoutSessionNotifier {
  void _startCalorieTimer() {
    _timers.cancel(RecordTimerKind.calories);
    _timers.start(RecordTimerKind.calories, const Duration(seconds: 5), (_) {
      if (!mounted) return;
      if (_processingState.status != RecordingState.active) return;
      final kcal = _computeCalories();
      _processingState = _processingState.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
      debugPrint(
        '[Calories] ${kcal.value}kcal — dist=${(_processingState.distanceMeters / 1000).toStringAsFixed(2)}km weight=${_weightKg}kg',
      );
    });
  }

  void _startPauseAutoStopCountdown() {
    _cancelPauseAutoStopCountdown();
    final deadline = _clock.now().add(
      WorkoutSessionNotifier._kPauseAutoStopDelay,
    );
    _timers.start(RecordTimerKind.pauseAutoStop, const Duration(seconds: 1), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_processingState.status != RecordingState.paused) {
        timer.cancel();
        return;
      }

      final remaining = deadline.difference(_clock.now()).inSeconds;
      if (remaining <= 0) {
        timer.cancel();
        _processingState = _processingState.copyWith(
          pausedAutoStopRemainingSeconds: 0,
        );
        debugPrint('[Workout] pause timeout reached, auto-finishing workout');
        unawaited(stopWorkout());
        return;
      }

      if (remaining % WorkoutSessionNotifier._kPauseCountdownUiThrottleSec ==
              0 ||
          remaining <= 10) {
        _processingState = _processingState.copyWith(
          pausedAutoStopRemainingSeconds: remaining,
        );
      }
    });
  }

  void _cancelPauseAutoStopCountdown() {
    _timers.cancel(RecordTimerKind.pauseAutoStop);
  }

  void _refreshIndoorWatchdog() {
    _timers.cancel(RecordTimerKind.indoorWatchdog);

    final isIndoorFallbackActive =
        !_requiresGpsTracking(_processingState.activityType)
        ? _processingState.trackingMode == kIndoorMode
        : _processingState.gpsFallbackActive;
    if (_processingState.status != RecordingState.active ||
        !isIndoorFallbackActive) {
      return;
    }

    _timers.start(
      RecordTimerKind.indoorWatchdog,
      WorkoutSessionNotifier._kIndoorWatchdogTick,
      (_) {
        if (!mounted) return;
        final stillIndoorFallbackActive =
            !_requiresGpsTracking(_processingState.activityType)
            ? _processingState.trackingMode == kIndoorMode
            : _processingState.gpsFallbackActive;
        if (_processingState.status != RecordingState.active ||
            !stillIndoorFallbackActive) {
          _timers.cancel(RecordTimerKind.indoorWatchdog);

          return;
        }

        final now = _clock.now();
        final secondsSinceStep = _motionTimeline.lastSupportedStepAt == null
            ? 999
            : now.difference(_motionTimeline.lastSupportedStepAt!).inSeconds;
        if (!_usesOakTiming &&
            secondsSinceStep >=
                WorkoutSessionNotifier._kIndoorStallAutoPause.inSeconds) {
          _processingState = _processingState.copyWith(
            speedKmh: 0,
            isAutoPaused: true,
          );
          debugPrint(
            '[Workout][FALLBACK] indoor watchdog stall '
            '(steps=${secondsSinceStep}s)',
          );
        }
      },
    );
  }

  void _startTicker() {
    _timers.cancel(RecordTimerKind.uiTicker);
    _timers.start(RecordTimerKind.uiTicker, const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _refreshExperimentalMotion();
      final elapsedSec = _stopwatch.elapsed.inSeconds;
      var liveSpeedKmh = _processingState.speedKmh;
      var isAutoPaused = _processingState.isAutoPaused;

      final tickNow = _clock.now();
      if (_processingState.status == RecordingState.active) {
        _environmentController.heartbeat(tickNow);
        _reconcileDistanceSource();
      }
      if (_processingState.recordingSource == 'step_fallback') {
        if (_usesOakTiming) {
          isAutoPaused = _resolveOakAutoPause(tickNow);
        } else if (_motionTimeline.lastSupportedStepAt != null &&
            tickNow.difference(_motionTimeline.lastSupportedStepAt!) >=
                WorkoutSessionNotifier._kStepAutoPause) {
          isAutoPaused = true;
        }
        if (isAutoPaused) liveSpeedKmh = 0;
      }

      if (_processingState.recordingSource == 'gps') {
        final lastRawTime = _rawSignalContinuity.lastRawFixTimestamp;
        final hasRawGpsOutage =
            lastRawTime != null &&
            _clock.now().difference(lastRawTime).inSeconds >= 5;

        if (hasRawGpsOutage) {
          _processingState = _sessionLifecycle.markGpsSignalWeak(
            current: _processingState,
          );
          // Grace period: for the first 5 seconds of signal loss, hold motion.
          // Beyond 5 seconds without sensor evidence, do not assume continuous
          // movement indefinitely until GPS or steps recover.
          final outageSec = _clock.now().difference(lastRawTime).inSeconds;
          if (outageSec > 5) {
            liveSpeedKmh = 0;
          } else {
            liveSpeedKmh = _processingState.speedKmh;
          }
          isAutoPaused = false;
        } else if (_gpsTimeline.lastAcceptedCapture != null &&
            _clock
                    .now()
                    .difference(_gpsTimeline.lastAcceptedCapture!)
                    .inSeconds >=
                5) {
          // Raw stream is healthy, but fixes are filtered (stationary).
          // Do NOT mark GPS signal weak; user is stationary.
          liveSpeedKmh = 0;
          isAutoPaused = false;
        }
      }

      final elapsedUs = _stopwatch.elapsedMicroseconds;
      _motionAccounting.observeWallClock(tickNow, elapsedActiveUs: elapsedUs);
      if (_trackingEngine.isMoving(
        liveSpeedKmh,
        _processingState.activityType,
      )) {
        if (_processingState.recordingSource == 'gps') {
          _motionAccounting.addGpsMovementTick(
            tickNow,
            elapsedActiveUs: elapsedUs,
          );
        }
        isAutoPaused = false;
      }
      final movingTimeSec = math.min(
        elapsedSec,
        _motionAccounting.movingSeconds,
      );
      final calories = _computeCalories();

      final cadenceAvailable = _ref
          .read(stepTrackingServiceProvider)
          .isCadenceAvailable;
      final avg =
          WorkoutMetricsCalculator.computeAverageSpeedKmhFromMilliseconds(
            distanceKm: _processingState.distanceMeters / 1000.0,
            durationMs: elapsedUs ~/ Duration.microsecondsPerMillisecond,
          );

      _processingState = _processingState.copyWith(
        durationSeconds: elapsedSec,
        elapsedActiveMs: elapsedUs ~/ Duration.microsecondsPerMillisecond,
        movingTimeSeconds: movingTimeSec,
        speedKmh: liveSpeedKmh,
        avgSpeedKmh: avg,
        caloriesBurned: calories.value,
        liveCaloriesAvailable: calories.available,
        currentCadenceSpm: cadenceAvailable
            ? _processingState.currentCadenceSpm
            : 0,
        isAutoPaused: isAutoPaused,
      );
      _syncLiveActivityState();
    });
  }
}
