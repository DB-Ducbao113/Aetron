import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'cadence_calculator_service.dart';
import 'sensor/composite_step_sensor_adapter.dart';
import 'sensor/research_walking_step_sensor_adapter.dart';
import 'sensor/step_sensor_adapter.dart';
import 'sensor/step_sensor_types.dart';

final stepTrackingServiceProvider = Provider((ref) => StepTrackingService());

/// Legacy burst guard for counters without a native source contract.
const double _kMaxStepsPerSec = 4.5;

/// Emit throttle for integer step count stream.
const Duration _kEmitThrottle = Duration(milliseconds: 300);

/// Production-grade workout step and cadence tracking service.
///
/// Follows INTERLIVE validation guidelines:
/// - Isolates workout steps from all-day cumulative steps via baseline subtraction.
/// - Handles device reboots and counter resets without step count regressions.
/// - Accurately segregates paused interval steps from active workout steps.
/// - Rejects unrealistic physical spikes (> 4.5 steps/s).
/// - Calculates instantaneous windowed cadence and average active cadence.
///
/// NOTE ON PAUSE UNCERTAINTY:
/// Hardware step counters (e.g. Android Sensor.TYPE_STEP_COUNTER) deliver batched
/// cumulative counts rather than per-step timestamps. When a delayed batch arrives
/// near a pause/resume transition, individual steps within the batch cannot be
/// strictly partitioned between paused and active states with sub-second accuracy.
/// Native totals remain observational candidates. A first unpartitionable batch
/// after Resume has no capture support; Record retains it as uncertain and uses
/// its real capture time as the anchor for the next batch.
class StepTrackingService {
  final DateTime Function() _now;
  final StepSensorAdapter _osAdapter;
  late final ResearchWalkingStepSensorAdapter _researchAdapter;
  late final ResearchWalkingStepSensorAdapter _runningResearchAdapter;
  ResearchWalkingStepSensorAdapter? _activeResearchAdapter;
  StepSensorAdapter get _adapter => _activeResearchAdapter ?? _osAdapter;
  final CadenceCalculatorService _cadenceCalculator;

  // Stream controllers
  final _stepController = StreamController<int>.broadcast();
  final _updateController = StreamController<WorkoutStepUpdate>.broadcast();
  StreamSubscription<StepSensorSample>? _sensorSub;
  StreamSubscription<OakActivityObservation>? _oakActivitySub;
  Future<void> _pendingStop = Future<void>.value();
  int _trackingGeneration = 0;

  // Session state
  bool _isTracking = false;
  bool _isPaused = false;

  /// Baseline raw steps when workout started.
  int _baselineSteps = -1;
  bool _hasBaseline = false;

  /// Last raw step count seen from sensor.
  int _lastRawSteps = -1;

  /// Last valid cumulative native distance seen in this session.
  double? _lastRawDistanceMeters;
  DateTime? _lastRawDistanceAt;
  DateTime? _resumeCaptureBoundary;
  DateTime? _sessionCaptureBoundary;

  /// Total steps taken while paused (offset deducted from session total).
  int _pausedStepsOffset = 0;

  /// Cumulative active steps in current workout.
  int _activeWorkoutSteps = 0;

  /// Total steps (active + paused) since workout baseline.
  int _totalSessionSteps = 0;

  // Cadence state
  int _currentCadenceSpm = 0;
  bool _hasInstantCadence = false;
  int _avgCadenceSpm = 0;
  DateTime? _activeTrackingStartTime;
  int _accumulatedActiveDurationMs = 0;
  DateTime? _lastResumeTime;

  // Spike filter & throttle
  DateTime? _lastEventTime;
  DateTime? _lastReceivedTime;
  DateTime? _lastEmit;
  Future<void>? _pendingWalkingFlush;

  StepTrackingService({
    StepSensorAdapter? adapter,
    CadenceCalculatorService? cadenceCalculator,
    ResearchWalkingStepSensorAdapter? researchAdapter,
    ResearchWalkingStepSensorAdapter? runningResearchAdapter,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _osAdapter = adapter ?? CompositeStepSensorAdapter(),
       _cadenceCalculator = cadenceCalculator ?? CadenceCalculatorService() {
    _researchAdapter =
        researchAdapter ??
        ResearchWalkingStepSensorAdapter(fallback: _osAdapter);
    _runningResearchAdapter =
        runningResearchAdapter ??
        ResearchWalkingStepSensorAdapter(
          fallback: _osAdapter,
          running: true,
          preferOperatingSystem: true,
        );
  }

  /// Stream emitting active workout step counts (backward compatible).
  Stream<int> get stepStream => _stepController.stream;

  /// Stream emitting rich workout step & cadence telemetry.
  Stream<WorkoutStepUpdate> get updateStream => _updateController.stream;

  bool get isTracking => _isTracking;
  bool get isPaused => _isPaused;
  int get currentActiveSteps => _activeWorkoutSteps;
  int get currentCadenceSpm => _currentCadenceSpm;
  int get currentAvgCadenceSpm => _avgCadenceSpm;

  /// Max duration without any sensor events before cadence is considered unavailable/stale.
  static const Duration kSensorStaleThreshold = Duration(seconds: 15);

  /// Whether real-time cadence is currently available (sensor active, not stale,
  /// and an observation window or native cadence sample has been established).
  bool get isCadenceAvailable {
    if (!_isTracking ||
        !_hasBaseline ||
        _lastReceivedTime == null ||
        !_hasInstantCadence) {
      return false;
    }
    final now = _now();
    if (now.difference(_lastReceivedTime!).abs() > kSensorStaleThreshold) {
      return false;
    }
    return true;
  }

  // Permission check

  Future<void> ensurePermissionsOrThrow() async {
    if (kIsWeb) return;

    final permission = (!kIsWeb && Platform.isIOS)
        ? Permission.sensors
        : Permission.activityRecognition;

    // Permission requests belong to the visible recording preflight. Starting
    // acquisition asynchronously must respect a declined motion request.
    final status = await permission.status;

    if (status.isGranted || status.isLimited) {
      return;
    }

    if (status.isPermanentlyDenied || status.isRestricted) {
      throw Exception('activity_permission_denied_forever');
    }

    throw Exception('activity_permission_denied');
  }

  // Public Session Lifecycle

  /// Starts a new step tracking session.
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {
    if (_isTracking) {
      debugPrint('[Steps] startTracking ignored — already tracking');
      return;
    }

    // Select a single research source according to the workout mode.
    _activeResearchAdapter = useResearchImu
        ? switch (activityType?.toLowerCase()) {
            'walking' => _researchAdapter,
            'running' => _runningResearchAdapter,
            _ => null,
          }
        : null;
    final generation = ++_trackingGeneration;
    final adapter = _adapter;
    _isTracking = true;
    await _pendingStop;
    if (generation != _trackingGeneration) return;
    _isPaused = false;
    _baselineSteps = -1;
    _hasBaseline = false;
    _lastRawSteps = -1;
    _lastRawDistanceMeters = null;
    _lastRawDistanceAt = null;
    _resumeCaptureBoundary = null;
    _pausedStepsOffset = 0;
    _activeWorkoutSteps = 0;
    _totalSessionSteps = 0;
    _currentCadenceSpm = 0;
    _hasInstantCadence = false;
    _avgCadenceSpm = 0;
    _lastEventTime = null;
    _lastReceivedTime = null;
    _lastEmit = null;
    _activeTrackingStartTime = _now();
    // Native capture timestamps are represented in whole milliseconds.
    _sessionCaptureBoundary = DateTime.fromMillisecondsSinceEpoch(
      _activeTrackingStartTime!.millisecondsSinceEpoch,
      isUtc: true,
    );
    _lastResumeTime = _activeTrackingStartTime;
    _accumulatedActiveDurationMs = 0;

    _cadenceCalculator.reset();

    if (adapter.requiresSystemPermissions) {
      if (kIsWeb) {
        debugPrint('[Steps] step tracking hardware skipped on web');
        return;
      }

      try {
        await ensurePermissionsOrThrow();
      } catch (e) {
        if (generation == _trackingGeneration) _isTracking = false;
        debugPrint('[Steps] permission error on startTracking: $e');
        rethrow;
      }
    }

    if (generation != _trackingGeneration) return;
    StreamSubscription<StepSensorSample>? subscription;
    StreamSubscription<OakActivityObservation>? activitySubscription;
    try {
      subscription = adapter.sampleStream.listen(
        (sample) {
          if (generation == _trackingGeneration) _onSensorSample(sample);
        },
        onError: (err) {
          if (generation == _trackingGeneration) {
            debugPrint('[Steps] sensor stream error: $err');
          }
        },
        cancelOnError: false,
      );
      _sensorSub = subscription;
      if (identical(adapter, _researchAdapter)) {
        activitySubscription = _researchAdapter.oakActivityStream.listen((
          observation,
        ) {
          if (generation == _trackingGeneration && _isTracking && !_isPaused) {
            _emitUpdate(
              delta: 0,
              timestamp: observation.capturedAt,
              capturedAt: observation.capturedAt,
              source: StepSensorSource.forestOak,
              oakActivity: observation.epoch,
            );
          }
        });
        _oakActivitySub = activitySubscription;
      }
      await adapter.startStream();
      if (generation == _trackingGeneration) {
        debugPrint('[Steps] step sensor subscription active');
      }
    } catch (e) {
      if (generation == _trackingGeneration) {
        _sensorSub = null;
        _oakActivitySub = null;
        _isTracking = false;
        _pendingStop = _releaseSensor(
          adapter,
          subscription,
          activitySubscription,
        );
        await _pendingStop;
      }
      debugPrint('[Steps] adapter start failed: $e');
      rethrow;
    }
  }

  /// Pauses workout step accumulation. Steps taken while paused will not be
  /// counted as active workout steps.
  void pauseTracking([DateTime? timestamp]) {
    if (!_isTracking || _isPaused) return;

    _activeResearchAdapter?.flushWalkingBout();
    final now = timestamp ?? _lastEventTime ?? _now();
    _isPaused = true;
    _lastRawDistanceMeters = null;
    _lastRawDistanceAt = null;
    _activeResearchAdapter?.resetSegment();
    _currentCadenceSpm = 0;
    _hasInstantCadence = false;

    if (_lastResumeTime != null) {
      final diff = now.difference(_lastResumeTime!).inMilliseconds;
      if (diff > 0) {
        _accumulatedActiveDurationMs += diff;
      }
      _lastResumeTime = null;
    }

    debugPrint('[Steps] pauseTracking at rawSteps=$_lastRawSteps');
    _emitUpdate(delta: 0, timestamp: now, source: StepSensorSource.unknown);
  }

  /// Resumes workout step accumulation.
  void resumeTracking([DateTime? timestamp]) {
    if (!_isTracking || !_isPaused) return;

    _isPaused = false;
    _lastRawDistanceMeters = null;
    _lastRawDistanceAt = null;
    _resumeCaptureBoundary = timestamp ?? _now();
    _activeResearchAdapter?.resetSegment();
    _activeResearchAdapter?.resumeWalkingBouts();
    _lastResumeTime = timestamp;
    _hasInstantCadence = false;
    _cadenceCalculator.reset();

    debugPrint(
      '[Steps] resumeTracking at rawSteps=$_lastRawSteps (pausedOffset=$_pausedStepsOffset)',
    );
  }

  /// Stops tracking and releases resources.
  void stopTracking() {
    debugPrint(
      '[Steps] stopTracking (final active=$_activeWorkoutSteps, offset=$_pausedStepsOffset)',
    );
    _trackingGeneration++;
    _isTracking = false;
    _isPaused = false;
    final subscription = _sensorSub;
    _sensorSub = null;
    final activitySubscription = _oakActivitySub;
    _oakActivitySub = null;
    final adapter = _adapter;
    // An older stop can still own this adapter when stop is called again.
    _pendingStop = _pendingStop.then(
      (_) => _releaseSensor(adapter, subscription, activitySubscription),
    );

    _baselineSteps = -1;
    _hasBaseline = false;
    _lastRawSteps = -1;
    _lastRawDistanceMeters = null;
    _lastRawDistanceAt = null;
    _resumeCaptureBoundary = null;
    _pausedStepsOffset = 0;
    _activeWorkoutSteps = 0;
    _totalSessionSteps = 0;
    _currentCadenceSpm = 0;
    _hasInstantCadence = false;
    _avgCadenceSpm = 0;
    _lastEventTime = null;
    _lastReceivedTime = null;
    _lastEmit = null;
    _activeTrackingStartTime = null;
    _sessionCaptureBoundary = null;
    _lastResumeTime = null;
    _accumulatedActiveDurationMs = 0;
    _cadenceCalculator.reset();
  }

  Future<void> _releaseSensor(
    StepSensorAdapter adapter,
    StreamSubscription<StepSensorSample>? subscription,
    StreamSubscription<OakActivityObservation>? activitySubscription,
  ) async {
    try {
      await Future.wait<void>([
        if (subscription != null) subscription.cancel(),
        if (activitySubscription != null) activitySubscription.cancel(),
        adapter.stopStream(),
      ]);
    } catch (error) {
      debugPrint('[Steps] sensor stop failed: $error');
    }
  }

  /// Waits for the last detected steps to reach the workout subscriber before
  /// the caller pauses or freezes its persisted state.
  Future<void>? flushPendingWalkingSteps() {
    if (_pendingWalkingFlush != null) return _pendingWalkingFlush;
    if (!_isTracking ||
        _isPaused ||
        _activeResearchAdapter?.flushWalkingBout() != true) {
      return null;
    }
    return _pendingWalkingFlush = Future<void>.delayed(
      Duration.zero,
    ).whenComplete(() => _pendingWalkingFlush = null);
  }

  // Sample Processing

  void _onSensorSample(StepSensorSample sample) {
    if (!_isTracking) return;
    final capture = sample.capturedAt;
    final start = _sessionCaptureBoundary;
    final isNative =
        sample.source == StepSensorSource.androidStepCounter ||
        sample.source == StepSensorSource.iosCoreMotion;
    if (isNative &&
        capture != null &&
        start != null &&
        capture.isBefore(start)) {
      return;
    }

    if (sample.observedXuSteps > 0) {
      if (!_isPaused) {
        _emitUpdate(
          delta: 0,
          timestamp: sample.timestamp,
          capturedAt: sample.capturedAt,
          source: StepSensorSource.xuRunning,
          observedXuSteps: sample.observedXuSteps,
        );
      }
      return;
    }

    final rawSteps = sample.rawSteps;
    final now = sample.timestamp;
    final beforeResume =
        _resumeCaptureBoundary != null && !now.isAfter(_resumeCaptureBoundary!);
    final nativeDistance = !_isPaused && !beforeResume
        ? sample.nativeDistanceMeters
        : null;
    _lastReceivedTime = sample.receivedTimestamp ?? _now();

    // Core Motion is cumulative from session start, unlike Android's boot count.
    // https://developer.apple.com/documentation/coremotion/cmpedometer/startupdates(from:withhandler:)
    if (!_hasBaseline &&
        sample.source == StepSensorSource.iosCoreMotion &&
        rawSteps > 0 &&
        capture != null &&
        start != null &&
        !capture.isAfter(_lastReceivedTime!)) {
      _hasBaseline = true;
      _baselineSteps = 0;
      _lastRawSteps = 0;
      _lastEventTime = start;
      if (!_isPaused && !beforeResume && nativeDistance != null) {
        _lastRawDistanceMeters = 0;
        _lastRawDistanceAt = start;
      }
    }

    // 1. Initial baseline capture
    if (!_hasBaseline) {
      _hasBaseline = true;
      _baselineSteps = rawSteps;
      _lastRawSteps = rawSteps;
      _lastRawDistanceMeters = _validDistanceOrNull(nativeDistance);
      _lastRawDistanceAt = _lastRawDistanceMeters == null
          ? null
          : sample.capturedAt;
      _lastEventTime = now;
      _activeTrackingStartTime = now;
      _lastResumeTime = _resumeCaptureBoundary ?? now;
      final cadence = _isPaused || beforeResume
          ? null
          : _cadenceCalculator.computeInstantCadenceOrNull(
              activeSteps: 0,
              timestamp: now,
              nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,
            );
      _hasInstantCadence = cadence != null;
      _currentCadenceSpm = cadence ?? 0;
      debugPrint(
        '[Steps] baseline=$_baselineSteps at $now (source=${sample.source})',
      );
      _emit(0, now);
      _emitUpdate(
        delta: 0,
        timestamp: now,
        source: sample.source,
        isCadenceAvailable: _hasInstantCadence && isCadenceAvailable,
        capturedAt: sample.capturedAt,
        motionIntervals: sample.motionIntervals,
      );
      return;
    }

    if (!_isPaused && _lastResumeTime == null) {
      _lastResumeTime = now;
    }

    // 2. Out-of-order packet rejection
    if (_lastEventTime != null && now.isBefore(_lastEventTime!)) {
      debugPrint(
        '[Steps] Out-of-order packet rejected: sample time $now is before last event time $_lastEventTime',
      );
      return;
    }

    final rawDelta = rawSteps - _lastRawSteps;

    // 3. Duplicate packet rejection
    final validIncomingDistance = _validDistanceOrNull(nativeDistance);
    final hasFreshNativeDistance =
        validIncomingDistance != null &&
        validIncomingDistance != _lastRawDistanceMeters;
    if (rawDelta == 0 &&
        sample.motionIntervals.isEmpty &&
        !hasFreshNativeDistance &&
        _lastEventTime != null &&
        now.isAtSameMomentAs(_lastEventTime!)) {
      debugPrint(
        '[Steps] Duplicate packet ignored: rawSteps=$rawSteps at $now',
      );
      return;
    }

    // 4. Hardware reboot or counter reset detection
    // Valid reboot when rawSteps drops (rawDelta < 0) and event is not out-of-order
    if (rawDelta < 0) {
      debugPrint(
        '[Steps] Counter reset or reboot detected (rawDelta=$rawDelta). '
        'Adjusting baseline to preserve existing session steps.',
      );
      // New baseline ensures _totalSessionSteps remains consistent
      _baselineSteps = rawSteps - _totalSessionSteps;
      _lastRawSteps = rawSteps;
      _lastRawDistanceMeters = _validDistanceOrNull(nativeDistance);
      _lastRawDistanceAt = _lastRawDistanceMeters == null
          ? null
          : sample.capturedAt;
      _lastEventTime = now;
      return;
    }

    if (rawDelta == 0) {
      final distanceInterval = _consumeNativeDistanceDelta(
        nativeDistance,
        sample.capturedAt,
      );
      final distanceDeltaMeters = distanceInterval?.meters;
      _lastEventTime = now;
      // No new steps; compute cadence decay if time has passed
      if (!_isPaused && !beforeResume) {
        final instantCadence = _cadenceCalculator.computeInstantCadenceOrNull(
          activeSteps: _activeWorkoutSteps,
          timestamp: now,
          nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,
        );
        _hasInstantCadence = instantCadence != null;
        _currentCadenceSpm = instantCadence ?? 0;
        _updateAverageCadence(now);
      }
      // Publish cadence reports, native distance increments, and raw IMU
      // heartbeats without adding steps.
      final hasNativeDistanceDelta =
          !_isPaused && distanceDeltaMeters != null && distanceDeltaMeters >= 0;
      if (_activeResearchAdapter != null ||
          isNative ||
          hasNativeDistanceDelta ||
          (!_isPaused && sample.nativeCadenceStepsPerSec != null)) {
        _emitUpdate(
          delta: 0,
          timestamp: now,
          source: sample.source,
          nativeDistanceDeltaMeters: hasNativeDistanceDelta
              ? distanceDeltaMeters
              : null,
          nativeDistanceStartedAt: hasNativeDistanceDelta
              ? distanceInterval?.start
              : null,
          capturedAt: sample.capturedAt,
          motionIntervals: sample.motionIntervals,
        );
      }
      return;
    }

    // Android timestamps the last step in an event. Core Motion timestamps the
    // end of its cumulative reporting interval. Admit ordered count increases
    // from both without deriving a gait rate from packet spacing.
    final usesLegacyBurstGuard = switch (sample.source) {
      StepSensorSource.pedometerPlugin ||
      StepSensorSource.mock ||
      StepSensorSource.unknown => true,
      _ => false,
    };
    if (usesLegacyBurstGuard && _lastEventTime != null) {
      final elapsedSec =
          now.difference(_lastEventTime!).inMilliseconds / 1000.0;
      if (rawDelta > 5 && elapsedSec > 0) {
        final stepsPerSec = rawDelta / elapsedSec;
        if (stepsPerSec > _kMaxStepsPerSec) {
          debugPrint(
            '[Steps] SPIKE REJECTED: rawDelta=$rawDelta in '
            '${elapsedSec.toStringAsFixed(2)}s = ${stepsPerSec.toStringAsFixed(1)} st/s > $_kMaxStepsPerSec',
          );
          return;
        }
      }
    }

    final distanceInterval = _consumeNativeDistanceDelta(
      nativeDistance,
      sample.capturedAt,
    );
    _lastRawSteps = rawSteps;
    _lastEventTime = now;
    _totalSessionSteps = math.max(0, rawSteps - _baselineSteps);

    if (_isPaused || beforeResume) {
      // Accumulate paused steps offset
      _pausedStepsOffset += rawDelta;
      _currentCadenceSpm = 0;
      _hasInstantCadence = false;
      _emitUpdate(
        delta: 0,
        timestamp: now,
        source: sample.source,
        capturedAt: sample.capturedAt,
      );
      return;
    }

    // Active session update
    _activeWorkoutSteps = math.max(0, _totalSessionSteps - _pausedStepsOffset);

    // 6. Cadence calculations
    final instantCadence = _cadenceCalculator.computeInstantCadenceOrNull(
      activeSteps: _activeWorkoutSteps,
      timestamp: now,
      nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,
    );
    _hasInstantCadence = instantCadence != null;
    _currentCadenceSpm = instantCadence ?? 0;

    _updateAverageCadence(now);

    debugPrint(
      '[Steps] active=$_activeWorkoutSteps (total=$_totalSessionSteps, '
      'pausedOffset=$_pausedStepsOffset) delta=$rawDelta '
      'cadence=$_currentCadenceSpm spm (avg=$_avgCadenceSpm spm)',
    );

    _emit(_activeWorkoutSteps, now);
    _emitUpdate(
      delta: rawDelta,
      timestamp: now,
      source: sample.source,
      nativeDistanceDeltaMeters: distanceInterval?.meters,
      nativeDistanceStartedAt: distanceInterval?.start,
      capturedAt: sample.capturedAt,
      motionIntervals: sample.motionIntervals,
    );
  }

  static double? _validDistanceOrNull(double? distance) {
    if (distance == null || !distance.isFinite || distance < 0) return null;
    return distance;
  }

  ({double meters, DateTime start})? _consumeNativeDistanceDelta(
    double? rawDistance,
    DateTime? capturedAt,
  ) {
    final valid = _validDistanceOrNull(rawDistance);
    if (valid == null || capturedAt == null) {
      // Missing support breaks the interval. Its next valid cumulative value
      // reanchors instead of backfilling distance across an interruption.
      _lastRawDistanceMeters = null;
      _lastRawDistanceAt = null;
      return null;
    }
    final previous = _lastRawDistanceMeters;
    final previousAt = _lastRawDistanceAt;
    if (previous == null || previousAt == null) {
      _lastRawDistanceMeters = valid;
      _lastRawDistanceAt = capturedAt;
      return null;
    }
    if (valid < previous || !capturedAt.isAfter(previousAt)) {
      // Reject distance regression just like malformed/regressing counts.
      return null;
    }
    _lastRawDistanceMeters = valid;
    _lastRawDistanceAt = capturedAt;
    return _isPaused ? null : (meters: valid - previous, start: previousAt);
  }

  void _updateAverageCadence(DateTime now) {
    var totalActiveMs = _accumulatedActiveDurationMs;
    if (!_isPaused && _lastResumeTime != null) {
      final diff = now.difference(_lastResumeTime!).inMilliseconds;
      if (diff > 0) {
        totalActiveMs += diff;
      }
    }
    _avgCadenceSpm = CadenceCalculatorService.computeIntervalCadence(
      stepDelta: _activeWorkoutSteps,
      intervalDuration: Duration(milliseconds: totalActiveMs),
    );
  }

  void _emit(int activeSteps, DateTime now) {
    if (_lastEmit != null && now.difference(_lastEmit!) < _kEmitThrottle) {
      return;
    }
    _lastEmit = now;

    if (!_stepController.isClosed) {
      _stepController.add(activeSteps);
    }
  }

  void _emitUpdate({
    required int delta,
    required DateTime timestamp,
    required StepSensorSource source,
    bool? isCadenceAvailable,
    double? nativeDistanceDeltaMeters,
    DateTime? nativeDistanceStartedAt,
    List<StepMotionInterval> motionIntervals = const [],
    DateTime? capturedAt,
    int observedXuSteps = 0,
    OakActivityEpoch? oakActivity,
  }) {
    if (!_updateController.isClosed) {
      _updateController.add(
        WorkoutStepUpdate(
          totalSessionSteps: _totalSessionSteps,
          activeSessionSteps: _activeWorkoutSteps,
          deltaSteps: delta,
          currentCadenceSpm: _currentCadenceSpm,
          avgCadenceSpm: _avgCadenceSpm,
          timestamp: timestamp,
          isPaused: _isPaused,
          source: source,
          motionIntervals: motionIntervals,
          capturedAt: capturedAt,
          observedXuSteps: observedXuSteps,
          oakActivity: oakActivity,
          isCadenceAvailable: isCadenceAvailable ?? this.isCadenceAvailable,
          nativeDistanceDeltaMeters: nativeDistanceDeltaMeters,
          nativeDistanceStartedAt: nativeDistanceStartedAt,
        ),
      );
    }
  }

  void dispose() {
    stopTracking();
    _stepController.close();
    _updateController.close();
    _researchAdapter.dispose();
    _runningResearchAdapter.dispose();
    _osAdapter.dispose();
  }
}
