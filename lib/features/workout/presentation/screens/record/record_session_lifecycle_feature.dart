import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_startup_gps_policy.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_remote_session_sync.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_finalization_composer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_runtime.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_finished_state_projector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timing_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_tracking_modes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

/// Start / pause / resume / stop coordinator with explicit, owner-scoped
/// dependencies. No notifier inheritance or Dart part access is required.
final class RecordSessionLifecycleFeature {
  RecordSessionLifecycleFeature({
    required Ref ref,
    required RecordSessionRuntime runtime,
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required bool Function() isMounted,
    required DateTime Function() now,
    required Stopwatch stopwatch,
    required Stopwatch pauseStopwatch,
    required double Function() weightKg,
    required double? Function() heightCm,
    required String? Function() gender,
    required WeightProvenance Function() weightProvenance,
    required double Function({
      required String activityType,
      double? heightCm,
      String? gender,
    })
    strideLength,
    required AdaptiveDistanceLedger? Function() ledger,
    required void Function(AdaptiveDistanceLedger?) setLedger,
    required AdaptiveSourceArbiter Function() sourceArbiter,
    required void Function(AdaptiveSourceArbiter) setSourceArbiter,
    required RecordGpsFilterPort Function() gpsFilter,
    required void Function(RecordGpsFilterPort) setGpsFilter,
    required RecordGpsFilterPort Function(String) gpsFilterFactory,
    required String? Function() runningCalibrationReference,
    required Map<String, Object?> Function() motionValidationSnapshot,
    required bool Function() hasUnallocatableLapJump,
    required ({int value, bool available}) Function({
      double? distanceMeters,
      int? durationSec,
    })
    computeCalories,
    required List<WorkoutLapSplit> Function({
      required double totalDistanceMeters,
      required int finalDurationSec,
    })
    finalizeLapSplits,
    required void Function() resetRuntimeTrackingState,
    required void Function({bool force}) flushRouteBufferToState,
    required void Function(Position, {required bool valid})
    observeGpsMeasurement,
    required void Function() startTicker,
    required void Function() startCalorieTimer,
    required void Function() startCheckpointTimer,
    required Future<void> Function(WorkoutSessionStartPlan)
    initServicesInBackground,
    required Future<void> Function(String) startGpsBackground,
    required void Function() syncLiveActivityState,
    required Future<void> Function(WorkoutSessionState) endLiveActivity,
    required void Function({bool finish}) refreshExperimentalMotion,
    required void Function() cancelPauseAutoStopCountdown,
    required Future<void> Function({bool force}) persistCheckpoint,
    required void Function() startPauseAutoStopCountdown,
    required void Function() refreshIndoorWatchdog,
    required Future<void> Function() shutdownTrackingInfrastructure,
    required GpsRawSignalContinuity rawSignalContinuity,
    required RecordGpsTimeline gpsTimeline,
    required RecordGpsEvidence gpsEvidence,
    required GpsPipeline gpsPipeline,
    required WorkoutMotionAccounting motionAccounting,
    required NativeStepDistanceAuthority nativeDistanceAuthority,
    required StepMotionGate stepMotionGate,
    required RecordMotionTimeline motionTimeline,
    required RecordOakActivityTimeline oakTimeline,
    required RecordSpeedWindow speedWindow,
    required RecordTimerRegistry timers,
    required RecordSensorSubscriptions subscriptions,
    required WorkoutSensorPort sensorController,
    required WorkoutRecordingCoordinator recordingCoordinator,
    required RecordSessionFinalizationComposer finalizationComposer,
    required RecordRemoteSessionSync remoteSessionSync,
    required WorkoutTrackingEngine trackingEngine,
    required WorkoutSessionStarter sessionStarter,
    required WorkoutSessionLifecyclePort sessionLifecycle,
    required Map<String, double> motionDistanceSources,
  }) : _ref = ref,
       _lifecycleRuntime = runtime,
       _readState = readState,
       _publish = publish,
       _isMounted = isMounted,
       _now = now,
       _stopwatch = stopwatch,
       _pauseStopwatch = pauseStopwatch,
       _weightKg = weightKg,
       _heightCm = heightCm,
       _gender = gender,
       _weightProvenance = weightProvenance,
       _strideLength = strideLength,
       _ledger = ledger,
       _setLedger = setLedger,
       _sourceArbiter = sourceArbiter,
       _setSourceArbiter = setSourceArbiter,
       _gpsFilter = gpsFilter,
       _setGpsFilter = setGpsFilter,
       _gpsFilterFactory = gpsFilterFactory,
       _runningCalibrationReference = runningCalibrationReference,
       _motionValidationSnapshot = motionValidationSnapshot,
       _hasUnallocatableLapJump = hasUnallocatableLapJump,
       _computeCalories = computeCalories,
       _finalizeLapSplits = finalizeLapSplits,
       _resetRuntimeTrackingState = resetRuntimeTrackingState,
       _flushRouteBufferToState = flushRouteBufferToState,
       _observeGpsMeasurement = observeGpsMeasurement,
       _startTicker = startTicker,
       _startCalorieTimer = startCalorieTimer,
       _startCheckpointTimer = startCheckpointTimer,
       _initServicesInBackground = initServicesInBackground,
       _startGpsBackground = startGpsBackground,
       _syncLiveActivityState = syncLiveActivityState,
       _endLiveActivity = endLiveActivity,
       _refreshExperimentalMotion = refreshExperimentalMotion,
       _cancelPauseAutoStopCountdown = cancelPauseAutoStopCountdown,
       _persistCheckpoint = persistCheckpoint,
       _startPauseAutoStopCountdown = startPauseAutoStopCountdown,
       _refreshIndoorWatchdog = refreshIndoorWatchdog,
       _shutdownTrackingInfrastructure = shutdownTrackingInfrastructure,
       _rawSignalContinuity = rawSignalContinuity,
       _gpsTimeline = gpsTimeline,
       _gpsEvidence = gpsEvidence,
       _gpsPipeline = gpsPipeline,
       _motionAccounting = motionAccounting,
       _nativeDistanceAuthority = nativeDistanceAuthority,
       _stepMotionGate = stepMotionGate,
       _motionTimeline = motionTimeline,
       _oakTimeline = oakTimeline,
       _speedWindow = speedWindow,
       _timers = timers,
       _subscriptions = subscriptions,
       _sensorController = sensorController,
       _recordingCoordinator = recordingCoordinator,
       _finalizationComposer = finalizationComposer,
       _remoteSessionSync = remoteSessionSync,
       _trackingEngine = trackingEngine,
       _sessionStarter = sessionStarter,
       _sessionLifecycle = sessionLifecycle,
       _motionDistanceSources = motionDistanceSources;

  final Ref _ref;
  final RecordSessionRuntime _lifecycleRuntime;
  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final bool Function() _isMounted;
  final DateTime Function() _now;
  final Stopwatch _stopwatch;
  final Stopwatch _pauseStopwatch;
  final double Function() _weightKg;
  final double? Function() _heightCm;
  final String? Function() _gender;
  final WeightProvenance Function() _weightProvenance;
  final double Function({
    required String activityType,
    double? heightCm,
    String? gender,
  })
  _strideLength;
  final AdaptiveDistanceLedger? Function() _ledger;
  final void Function(AdaptiveDistanceLedger?) _setLedger;
  final AdaptiveSourceArbiter Function() _sourceArbiter;
  final void Function(AdaptiveSourceArbiter) _setSourceArbiter;
  final RecordGpsFilterPort Function() _gpsFilter;
  final void Function(RecordGpsFilterPort) _setGpsFilter;
  final RecordGpsFilterPort Function(String) _gpsFilterFactory;
  final String? Function() _runningCalibrationReference;
  final Map<String, Object?> Function() _motionValidationSnapshot;
  final bool Function() _hasUnallocatableLapJump;
  final ({int value, bool available}) Function({
    double? distanceMeters,
    int? durationSec,
  })
  _computeCalories;
  final List<WorkoutLapSplit> Function({
    required double totalDistanceMeters,
    required int finalDurationSec,
  })
  _finalizeLapSplits;
  final void Function() _resetRuntimeTrackingState;
  final void Function({bool force}) _flushRouteBufferToState;
  final void Function(Position, {required bool valid}) _observeGpsMeasurement;
  final void Function() _startTicker;
  final void Function() _startCalorieTimer;
  final void Function() _startCheckpointTimer;
  final Future<void> Function(WorkoutSessionStartPlan)
  _initServicesInBackground;
  final Future<void> Function(String) _startGpsBackground;
  final void Function() _syncLiveActivityState;
  final Future<void> Function(WorkoutSessionState) _endLiveActivity;
  final void Function({bool finish}) _refreshExperimentalMotion;
  final void Function() _cancelPauseAutoStopCountdown;
  final Future<void> Function({bool force}) _persistCheckpoint;
  final void Function() _startPauseAutoStopCountdown;
  final void Function() _refreshIndoorWatchdog;
  final Future<void> Function() _shutdownTrackingInfrastructure;
  final GpsRawSignalContinuity _rawSignalContinuity;
  final RecordGpsTimeline _gpsTimeline;
  final RecordGpsEvidence _gpsEvidence;
  final GpsPipeline _gpsPipeline;
  final WorkoutMotionAccounting _motionAccounting;
  final NativeStepDistanceAuthority _nativeDistanceAuthority;
  final StepMotionGate _stepMotionGate;
  final RecordMotionTimeline _motionTimeline;
  final RecordOakActivityTimeline _oakTimeline;
  final RecordSpeedWindow _speedWindow;
  final RecordTimerRegistry _timers;
  final RecordSensorSubscriptions _subscriptions;
  final WorkoutSensorPort _sensorController;
  final WorkoutRecordingCoordinator _recordingCoordinator;
  final RecordSessionFinalizationComposer _finalizationComposer;
  final RecordRemoteSessionSync _remoteSessionSync;
  final WorkoutTrackingEngine _trackingEngine;
  final WorkoutSessionStarter _sessionStarter;
  final WorkoutSessionLifecyclePort _sessionLifecycle;
  final Map<String, double> _motionDistanceSources;

  WorkoutSessionState get _processingState => _readState();
  set _processingState(WorkoutSessionState next) => _publish(next);

  void startWorkout(String activityType, {Position? startupGpsLock}) {
    if (_processingState.status == RecordingState.active ||
        _processingState.status == RecordingState.paused ||
        _processingState.status == RecordingState.stopping ||
        _processingState.status == RecordingState.error ||
        _processingState.status == RecordingState.initializing) {
      return; // Never replace an unfinished or unsaved recording.
    }
    final sessionId = const Uuid().v4();
    final stride = _strideLength(
      activityType: activityType,
      heightCm: _heightCm(),
      gender: _gender(),
    );
    final startPlan = _sessionStarter.createPlan(
      sessionId: sessionId,
      activityType: activityType,
      requiresGps: requiresGpsTracking(activityType),
      strideLengthMeters: stride,
      startedAt: _now(),
      outdoorMode: kOutdoorMode,
      indoorMode: kIndoorMode,
      recordingSource: requiresGpsTracking(activityType)
          ? 'unavailable'
          : 'step_fallback',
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
    _setSourceArbiter(
      AdaptiveSourceArbiter(activityType: startPlan.activityType),
    );
    if (requiresGpsTracking(startPlan.activityType)) {
      _setLedger(AdaptiveDistanceLedger(activityType: startPlan.activityType));
    }
    _setGpsFilter(_gpsFilterFactory(startPlan.activityType));
    _lifecycleRuntime.recordingOwnerId =
        _ref.read(currentUserIdProvider) ?? 'local_user';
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
  ) => const RecordStartupGpsPolicy().admit(
    candidate: startupGpsLock,
    startedAt: startPlan.startedAt,
    activityType: activityType,
    usesSpeedDistance:
        _gpsFilter().algorithm == GpsFilterAlgorithm.adaptiveIirSpeed,
    trackingEngine: _trackingEngine,
  );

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
      _gpsFilter().seedAnchor(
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
        _now(),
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
      _subscriptions.listenToMotion(
        _ref.read(iodAcquisitionServiceProvider).motionStream,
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

  Future<void> pauseWorkout() async {
    if (_processingState.status != RecordingState.active ||
        _lifecycleRuntime.isStopping) {
      return;
    }
    final pendingSteps = _ref
        .read(stepTrackingServiceProvider)
        .flushPendingWalkingSteps();
    if (pendingSteps != null) {
      await pendingSteps;
      if (!_isMounted() ||
          _processingState.status != RecordingState.active ||
          _lifecycleRuntime.isStopping) {
        return;
      }
    }
    _refreshExperimentalMotion(finish: true);
    _lifecycleRuntime.allowOfflineReconstruction = false;
    _flushRouteBufferToState(force: true);
    _stopwatch.stop();
    _pauseStopwatch.start();
    _nativeDistanceAuthority.changeLane(null, _now());
    _stepMotionGate.clearObservationWindow();
    _motionTimeline.clearMotionCapture();
    _sourceArbiter().reset();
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
              RecordTimingFeature.pauseAutoStopDelay.inSeconds,
        )
        .copyWith(currentCadenceSpm: 0);
    // Capture the pause boundary before any asynchronous sensor shutdown.
    _lifecycleRuntime.pauseCheckpointSaved = false;
    final checkpoint = _persistCheckpoint(force: true);
    _startCheckpointTimer(); // Retry a failed pause checkpoint while paused.
    final pause = () async {
      try {
        final locationService = _ref.read(locationTrackingServiceProvider);
        await _subscriptions.stopGps(locationService);
        final stepService = _ref.read(stepTrackingServiceProvider);
        _sensorController.pauseStepTracking(stepService);
      } catch (error, stack) {
        debugPrint('[Workout] Pause sensor shutdown failed: $error\n$stack');
      }
      await checkpoint;
    }();
    _lifecycleRuntime.pauseOperation = pause;
    try {
      await pause;
    } finally {
      _lifecycleRuntime.pauseOperation = null;
      if (_isMounted() && _processingState.status == RecordingState.paused) {
        _syncLiveActivityState();
        _startPauseAutoStopCountdown();
      }
    }
  }

  Future<void> resumeWorkout() async {
    if (_processingState.status != RecordingState.paused ||
        _lifecycleRuntime.isStopping) {
      return;
    }
    await _lifecycleRuntime.pauseOperation;
    if (!_isMounted() ||
        _processingState.status != RecordingState.paused ||
        _lifecycleRuntime.isStopping) {
      return;
    }
    _cancelPauseAutoStopCountdown();
    _nativeDistanceAuthority.resume(_now());
    _stepMotionGate.clearObservationWindow();
    _motionTimeline.clearMotionCapture();
    final stepService = _ref.read(stepTrackingServiceProvider);
    _sensorController.resumeStepTracking(stepService);
    _speedWindow.clear();
    _gpsTimeline.stationary(null);
    _motionAccounting.clearStationaryAnchor();
    _gpsTimeline.requestAnchorReset();
    _gpsEvidence.resetStreamingProcessor();
    _gpsFilter().reset();
    _gpsTimeline.receivedAt(_now());
    _startTicker();
    _startCalorieTimer();
    _startCheckpointTimer();
    if (requiresGpsTracking(_processingState.activityType)) {
      unawaited(_startGpsBackground(_processingState.activityType));
    }
    _motionTimeline.markResumed(_now());
    _oakTimeline.clear();
    _processingState = _sessionLifecycle.resume(_processingState);
    // The ledger must open the active epoch before its duration clock runs.
    _pauseStopwatch.stop();
    _stopwatch.start();
    _refreshIndoorWatchdog();
    _syncLiveActivityState();
  }

  Future<void> _freezeStopForPersistence() async {
    if (_lifecycleRuntime.frozenStopState == null &&
        _processingState.status == RecordingState.active) {
      final pendingSteps = _ref
          .read(stepTrackingServiceProvider)
          .flushPendingWalkingSteps();
      if (pendingSteps != null) await pendingSteps;
    }
    if (_lifecycleRuntime.frozenStopState == null) {
      _refreshExperimentalMotion(finish: true);
    }
    _lifecycleRuntime.persistence.seal();
    if (_lifecycleRuntime.frozenStopState == null) {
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
      _lifecycleRuntime.frozenWeight = (
        kg: _weightKg(),
        provenance: _weightProvenance(),
      );
      _processingState = _sessionLifecycle.stopping(
        _processingState.copyWith(
          elapsedActiveMs: _stopwatch.elapsedMilliseconds,
          durationSeconds: finalDurationSec,
          lapSplits: finalSplits,
        ),
      );
      _lifecycleRuntime.stopRequestedAt = _now();
      _lifecycleRuntime.frozenCoverageSnapshot = _motionAccounting
          .buildSnapshot(
            elapsedActiveUs: _stopwatch.elapsedMicroseconds,
            manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
          );
      _lifecycleRuntime.frozenStopState = _processingState;
      // Pause shutdown may still be running; do not race sensor operations.
      await _lifecycleRuntime.pauseOperation;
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
      _processingState = _sessionLifecycle.stopping(
        _lifecycleRuntime.frozenStopState!,
      );
    }
  }

  WorkoutSessionFinalization _finalizeFrozenStop() {
    final currentOwnerId = _ref.read(currentUserIdProvider) ?? 'local_user';
    final resolvedUserId = _lifecycleRuntime.recordingOwnerId ??=
        currentOwnerId;
    if (resolvedUserId != currentOwnerId) {
      throw StateError('Recording owner changed before save');
    }

    final weight = _lifecycleRuntime.frozenWeight!;
    final frozen = _lifecycleRuntime.frozenStopState!;
    final finalization = _lifecycleRuntime.persistence.freezeFinalization(
      () => _finalizationComposer.compose(
        state: frozen,
        userId: resolvedUserId,
        finishedAt: _lifecycleRuntime.stopRequestedAt!,
        caloriesBurned: _computeCalories(
          distanceMeters: frozen.distanceMeters,
          durationSec: frozen.durationSeconds,
        ).value,
        weightKg: weight.kg,
        heightCm: _heightCm(),
        gender: _gender(),
        weightProvenance: weight.provenance,
        trackingEngine: _trackingEngine,
        rawGpsPositions: _gpsEvidence.snapshot(),
        gpsAlgorithm: _gpsFilter().algorithmName,
        reconstructTrajectory:
            kEnableTrajectoryReconstruction &&
            _lifecycleRuntime.allowOfflineReconstruction,
        motionCoverage: _lifecycleRuntime.frozenCoverageSnapshot,
        distanceLedger: _ledger(),
        motionValidation: _motionValidationSnapshot(),
        motionDistanceSources: _motionDistanceSources,
        runningCalibrationReference: _runningCalibrationReference(),
        hasUnallocatableLapJump: _hasUnallocatableLapJump(),
      ),
    );

    return finalization;
  }

  void _publishFinishedSession(WorkoutSessionFinalization finalization) {
    final frozen = _lifecycleRuntime.frozenStopState!;
    // 2. IMMEDIATELY transition _processingState to finished so UI navigates to Summary
    // without waiting on slow network or remote database roundtrips.
    if (_isMounted()) {
      final endedState = const RecordFinishedStateProjector().project(
        frozen: frozen,
        finalization: finalization,
        lifecycle: _sessionLifecycle,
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
    await _lifecycleRuntime.persistence.saveFinal(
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

  Future<void> stopWorkout() async {
    if (_lifecycleRuntime.isStopping) {
      debugPrint('[Workout] stopWorkout ignored — stop already in progress');
      return;
    }
    if (_processingState.status != RecordingState.active &&
        _processingState.status != RecordingState.paused &&
        _processingState.status != RecordingState.error) {
      return;
    }
    _lifecycleRuntime.isStopping = true;
    // Keep a terminal attempt (and failed retry data) alive even if the route
    // rebuilds. Active tracking itself must not be pinned across sign-out.
    _lifecycleRuntime.recordingKeepAlive ??= _ref.keepAlive();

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
                if (_isMounted()) _ref.invalidate(workoutListProvider);
              },
            )
            .catchError((Object error, StackTrace stack) {
              debugPrint('[Workout] Background sync failed: $error\n$stack');
            }),
      );
      _lifecycleRuntime.recordingKeepAlive?.close();
      _lifecycleRuntime.recordingKeepAlive = null;
    } catch (e, stack) {
      debugPrint('[Workout] Error stopping workout: $e\n$stack');
      // The frozen finalization stays in memory for an idempotent retry. It
      // is not a durable save and must never trigger summary navigation.
      if (_isMounted() && _processingState.status != RecordingState.finished) {
        _processingState = _processingState.copyWith(
          status: RecordingState.error,
          errorMessage: 'recording_save_failed',
        );
      }
    } finally {
      _lifecycleRuntime.isStopping = false;
    }
  }
}
