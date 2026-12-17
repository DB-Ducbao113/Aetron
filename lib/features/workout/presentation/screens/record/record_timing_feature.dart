import 'dart:async';

import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';

/// One monotonic axis owns active time, pauses and lifecycle boundaries.
/// Stopwatch views preserve sensor/timer callers without independent sampling.
final class RecordSessionTimeline {
  RecordSessionTimeline(this._clock, this._now);
  final Stopwatch _clock;
  final DateTime Function() _now;
  late final Stopwatch active = _TimelineWatch(this, false);
  late final Stopwatch paused = _TimelineWatch(this, true);
  DateTime? origin;
  int _offsetUs = 0;
  int _pausedUs = 0;
  int? _pauseAtUs;
  int? _endUs;
  bool get running => origin != null && _endUs == null;
  int get totalUs =>
      origin == null ? 0 : _endUs ?? _offsetUs + _clock.elapsedMicroseconds;
  int _pausedAt(int total) =>
      _pausedUs + (_pauseAtUs == null ? 0 : total - _pauseAtUs!);
  int get pausedUs => _pausedAt(totalUs);
  int get activeUs {
    final total = totalUs;
    return total - _pausedAt(total);
  }

  int? controlBoundaryUs;

  void start(DateTime at) {
    _clock
      ..stop()
      ..reset()
      ..start();
    origin = at;
    final wall = _now();
    _offsetUs = math.max(
      0,
      wall.difference(at).inMicroseconds - _clock.elapsedMicroseconds,
    );
    _pausedUs = 0;
    _pauseAtUs = null;
    _endUs = null;
    controlBoundaryUs = null;
  }

  int pause() {
    final boundary = totalUs;
    _pauseAtUs ??= boundary;
    return controlBoundaryUs = boundary;
  }

  int resume() {
    final boundary = totalUs;
    if (_pauseAtUs != null) _pausedUs += boundary - _pauseAtUs!;
    _pauseAtUs = null;
    return controlBoundaryUs = boundary;
  }

  int freeze() {
    _endUs ??= totalUs;
    _clock.stop();
    return controlBoundaryUs = _endUs!;
  }

  void reset() {
    _clock
      ..stop()
      ..reset();
    origin = null;
    _endUs = null;
    _pausedUs = 0;
    _pauseAtUs = null;
    controlBoundaryUs = null;
  }
}

final class _TimelineWatch implements Stopwatch {
  _TimelineWatch(this.timeline, this.isPause);
  final RecordSessionTimeline timeline;
  final bool isPause;
  @override
  Duration get elapsed => Duration(microseconds: elapsedMicroseconds);
  @override
  int get elapsedMicroseconds =>
      isPause ? timeline.pausedUs : timeline.activeUs;
  @override
  int get elapsedMilliseconds => elapsedMicroseconds ~/ 1000;
  @override
  bool get isRunning =>
      timeline.running && (isPause == (timeline._pauseAtUs != null));
  @override
  int get elapsedTicks => elapsedMicroseconds;
  @override
  int get frequency => 1000000;
  @override
  void start() {}
  @override
  void stop() {
    if (isRunning) timeline.freeze();
  }

  @override
  void reset() {}
}

/// Live timers and metrics own their publication inputs explicitly, without
/// inheriting private fields from WorkoutSessionNotifier via Dart parts.
final class RecordTimingFeature {
  RecordTimingFeature({
    required RecordTimerRegistry timers,
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required bool Function() isMounted,
    required DateTime Function() now,
    required Stopwatch stopwatch,
    required RecordMotionTimeline motionTimeline,
    required RecordOakActivityTimeline oakTimeline,
    required GpsRawSignalContinuity rawSignalContinuity,
    required RecordGpsTimeline gpsTimeline,
    required WorkoutMotionAccounting motionAccounting,
    required WorkoutTrackingEngine trackingEngine,
    required WorkoutSessionLifecyclePort sessionLifecycle,
    required WorkoutEnvironmentController environmentController,
    required void Function() reconcileDistanceSource,
    required void Function() refreshExperimentalMotion,
    required ({int value, bool available}) Function() computeCalories,
    required double Function() weightKg,
    required bool Function() cadenceAvailable,
    required void Function() syncLiveActivityState,
    required Future<void> Function() stopWorkout,
  }) : _timers = timers,
       _readState = readState,
       _publish = publish,
       _isMounted = isMounted,
       _now = now,
       _stopwatch = stopwatch,
       _motionTimeline = motionTimeline,
       _oakTimeline = oakTimeline,
       _rawSignalContinuity = rawSignalContinuity,
       _gpsTimeline = gpsTimeline,
       _motionAccounting = motionAccounting,
       _trackingEngine = trackingEngine,
       _sessionLifecycle = sessionLifecycle,
       _environmentController = environmentController,
       _reconcileDistanceSource = reconcileDistanceSource,
       _refreshExperimentalMotion = refreshExperimentalMotion,
       _computeCalories = computeCalories,
       _weightKg = weightKg,
       _cadenceAvailable = cadenceAvailable,
       _syncLiveActivityState = syncLiveActivityState,
       _stopWorkout = stopWorkout;

  static const pauseAutoStopDelay = Duration(minutes: 15);
  static const indoorWatchdogTick = Duration(seconds: 2);
  static const motionSpeedExpiry = Duration(seconds: 3);
  static const indoorSpeedExpiry = Duration(seconds: 8);
  static const pauseCountdownUiThrottleSec = 10;

  final RecordTimerRegistry _timers;
  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final bool Function() _isMounted;
  final DateTime Function() _now;
  final Stopwatch _stopwatch;
  final RecordMotionTimeline _motionTimeline;
  final RecordOakActivityTimeline _oakTimeline;
  final GpsRawSignalContinuity _rawSignalContinuity;
  final RecordGpsTimeline _gpsTimeline;
  final WorkoutMotionAccounting _motionAccounting;
  final WorkoutTrackingEngine _trackingEngine;
  final WorkoutSessionLifecyclePort _sessionLifecycle;
  final WorkoutEnvironmentController _environmentController;
  final void Function() _reconcileDistanceSource;
  final void Function() _refreshExperimentalMotion;
  final ({int value, bool available}) Function() _computeCalories;
  final double Function() _weightKg;
  final bool Function() _cadenceAvailable;
  final void Function() _syncLiveActivityState;
  final Future<void> Function() _stopWorkout;

  WorkoutSessionState get _processingState => _readState();
  set _processingState(WorkoutSessionState next) => _publish(next);

  bool get _usesOakTiming =>
      _processingState.activityType.toLowerCase() == 'walking' &&
      (_motionTimeline.source == StepSensorSource.forestOak ||
          _motionTimeline.source == StepSensorSource.unknown);

  bool _motionSpeedIsExpired(DateTime now) {
    if (_usesOakTiming) {
      return _oakTimeline.speedIsExpired(
        now: now,
        threshold: motionSpeedExpiry,
      );
    }
    if (_motionTimeline.hasNativeSource) {
      return !_motionTimeline.nativeDisplayIsFresh(now);
    }
    final lastStep = _motionTimeline.lastSupportedStepAt;
    return lastStep != null && now.difference(lastStep) >= motionSpeedExpiry;
  }

  static bool _requiresGps(String activityType) => const {
    'running',
    'walking',
    'cycling',
  }.contains(activityType.toLowerCase());

  void startCalorieTimer() {
    _timers.cancel(RecordTimerKind.calories);
    _timers.start(RecordTimerKind.calories, const Duration(seconds: 5), (_) {
      if (!_isMounted()) return;
      if (_processingState.status != RecordingState.active) return;
      final kcal = _computeCalories();
      _processingState = _processingState.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
      debugPrint(
        '[Calories] ${kcal.value}kcal — dist=${(_processingState.distanceMeters / 1000).toStringAsFixed(2)}km weight=${_weightKg()}kg',
      );
    });
  }

  void startPauseAutoStopCountdown() {
    cancelPauseAutoStopCountdown();
    final deadline = _now().add(pauseAutoStopDelay);
    _timers.start(RecordTimerKind.pauseAutoStop, const Duration(seconds: 1), (
      timer,
    ) {
      if (!_isMounted()) {
        timer.cancel();
        return;
      }
      if (_processingState.status != RecordingState.paused) {
        timer.cancel();
        return;
      }

      final remaining = deadline.difference(_now()).inSeconds;
      if (remaining <= 0) {
        timer.cancel();
        _processingState = _processingState.copyWith(
          pausedAutoStopRemainingSeconds: 0,
        );
        debugPrint('[Workout] pause timeout reached, auto-finishing workout');
        unawaited(_stopWorkout());
        return;
      }

      if (remaining % pauseCountdownUiThrottleSec == 0 || remaining <= 10) {
        _processingState = _processingState.copyWith(
          pausedAutoStopRemainingSeconds: remaining,
        );
      }
    });
  }

  void cancelPauseAutoStopCountdown() {
    _timers.cancel(RecordTimerKind.pauseAutoStop);
  }

  void refreshIndoorWatchdog() {
    _timers.cancel(RecordTimerKind.indoorWatchdog);

    final isIndoorFallbackActive = !_requiresGps(_processingState.activityType)
        ? _processingState.trackingMode == 'indoor'
        : _processingState.gpsFallbackActive;
    if (_processingState.status != RecordingState.active ||
        !isIndoorFallbackActive) {
      return;
    }

    _timers.start(RecordTimerKind.indoorWatchdog, indoorWatchdogTick, (_) {
      if (!_isMounted()) return;
      final stillIndoorFallbackActive =
          !_requiresGps(_processingState.activityType)
          ? _processingState.trackingMode == 'indoor'
          : _processingState.gpsFallbackActive;
      if (_processingState.status != RecordingState.active ||
          !stillIndoorFallbackActive) {
        _timers.cancel(RecordTimerKind.indoorWatchdog);

        return;
      }

      final now = _now();
      final secondsSinceStep = _motionTimeline.lastSupportedStepAt == null
          ? 999
          : now.difference(_motionTimeline.lastSupportedStepAt!).inSeconds;
      if (!_usesOakTiming && secondsSinceStep >= indoorSpeedExpiry.inSeconds) {
        _processingState = _processingState.copyWith(speedKmh: 0);
        debugPrint(
          '[Workout][FALLBACK] indoor watchdog stall '
          '(steps=${secondsSinceStep}s)',
        );
      }
    });
  }

  int _gpsTimerGeneration = 0;

  void startTicker() {
    _timers.cancel(RecordTimerKind.uiTicker);
    final timerGeneration = ++_gpsTimerGeneration;
    if (_processingState.status == RecordingState.active &&
        _stopwatch.isRunning) {
      _motionAccounting.observeGpsTimerEvent(
        _now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        generation: timerGeneration,
        ordinal: 0,
        positive: false,
        running: true,
      );
    }
    _timers.start(RecordTimerKind.uiTicker, const Duration(seconds: 1), (
      timer,
    ) {
      if (!_isMounted() ||
          timerGeneration != _gpsTimerGeneration ||
          _processingState.status != RecordingState.active ||
          !_stopwatch.isRunning) {
        return;
      }
      _refreshExperimentalMotion();
      final elapsedSec = _stopwatch.elapsed.inSeconds;
      var liveSpeedKmh = _processingState.speedKmh;

      final tickNow = _now();
      if (_processingState.status == RecordingState.active) {
        _environmentController.heartbeat(tickNow);
        _reconcileDistanceSource();
      }
      if (_processingState.recordingSource == 'step_fallback') {
        if (_motionSpeedIsExpired(tickNow)) liveSpeedKmh = 0;
      }

      if (_processingState.recordingSource == 'gps') {
        final lastRawTime = _rawSignalContinuity.lastRawFixTimestamp;
        final hasRawGpsOutage =
            lastRawTime != null &&
            _now().difference(lastRawTime).inSeconds >= 5;

        if (hasRawGpsOutage) {
          _processingState = _sessionLifecycle.markGpsSignalWeak(
            current: _processingState,
          );
          // Grace period: for the first 5 seconds of signal loss, hold motion.
          // Beyond 5 seconds without sensor evidence, do not assume continuous
          // movement indefinitely until GPS or steps recover.
          final outageSec = _now().difference(lastRawTime).inSeconds;
          if (outageSec > 5) {
            liveSpeedKmh = 0;
          } else {
            liveSpeedKmh = _processingState.speedKmh;
          }
        } else if (_gpsTimeline.lastAcceptedCapture != null &&
            _now().difference(_gpsTimeline.lastAcceptedCapture!).inSeconds >=
                5) {
          // Raw stream is healthy, but fixes are filtered (stationary).
          // Do NOT mark GPS signal weak; user is stationary.
          liveSpeedKmh = 0;
        }
      }

      final elapsedUs = _stopwatch.elapsedMicroseconds;
      // Reconciliation may publish a lane and observe a later wall stamp.
      final evidenceNow = _now();
      _motionAccounting.observeWallClock(
        evidenceNow,
        elapsedActiveUs: elapsedUs,
      );
      _motionAccounting.observeGpsTimerEvent(
        evidenceNow,
        elapsedActiveUs: elapsedUs,
        generation: timerGeneration,
        ordinal: timer.tick,
        positive: _trackingEngine.isMoving(
          liveSpeedKmh,
          _processingState.activityType,
        ),
        running:
            _processingState.status == RecordingState.active &&
            _stopwatch.isRunning,
      );
      if (_trackingEngine.isMoving(
        liveSpeedKmh,
        _processingState.activityType,
      )) {
        if (_processingState.recordingSource == 'gps') {
          _motionAccounting.addGpsMovementTick(
            evidenceNow,
            elapsedActiveUs: elapsedUs,
          );
        }
      }
      final movingTimeSec = math.min(
        elapsedSec,
        _motionAccounting.movingSeconds,
      );
      final calories = _computeCalories();

      final cadenceAvailable = _cadenceAvailable();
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
      );
      _syncLiveActivityState();
    });
  }
}
