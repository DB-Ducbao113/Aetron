import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_field_trial_feature.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'dart:async';
import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_epoch.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_distance_proposal.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_lap_tracker.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_preflight.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_environment_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_recovery_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_runtime_resources.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_acquisition_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_athlete_profile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_runtime.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_acquisition_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_lifecycle_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_tracking_modes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_dependency_providers.dart';
export 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_dependency_providers.dart';
export 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_tracking_modes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_finalization_composer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timing_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_remote_session_sync.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_live_activity_publisher.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';

// Constants

bool _requiresGpsTracking(String activityType) =>
    requiresGpsTracking(activityType);

// Stride

/// Startup Walking estimate. Running needs observed native cadence, so its
/// default is resolved later by the shared fallback path. Zero is unavailable.
double computeStrideLength({
  required String activityType,
  double? heightCm,
  String? gender,
}) => RecordAthleteProfile.startupStrideLength(
  activityType: activityType,
  heightCm: heightCm,
  gender: gender,
);

// Recording session provider

final workoutSessionProvider =
    StateNotifierProvider.autoDispose<
      WorkoutSessionNotifier,
      WorkoutSessionState
    >((ref) {
      final notifier = WorkoutSessionNotifier(ref);
      ref.listen<String?>(currentUserIdProvider, (previous, next) {
        if (previous == next || notifier._preservesFinalization) return;
        notifier.terminateForAuthChange();
        ref.invalidate(workoutRecordingCoordinatorProvider);
        ref.invalidateSelf();
      });
      ref.listen<IodState>(iodControllerProvider, (previous, next) {
        notifier._observeIodSession(next);
        if (previous?.latestSnapshot != next.latestSnapshot) {
          notifier._ingestIodEnvironmentSample(next);
        }
      });
      return notifier;
    });

// Notifier

class WorkoutSessionNotifier extends StateNotifier<WorkoutSessionState> {
  WorkoutSessionState get _processingState => state;

  // All session publications pass through the notifier; feature processors
  // cannot notify listeners or mutate StateNotifier.state independently.
  void _commitSessionState(WorkoutSessionState next) {
    final lessThanOne =
        next.liveCaloriesAvailable == true &&
        _liveCaloriesLessThanOne &&
        next.status != RecordingState.idle &&
        next.status != RecordingState.initializing &&
        next.status != RecordingState.error;
    state = next.liveCaloriesLessThanOne == lessThanOne
        ? next
        : next.copyWith(
            liveCaloriesLessThanOne: lessThanOne,
            errorMessage: next.errorMessage,
          );
  }

  set _processingState(WorkoutSessionState next) => _commitSessionState(next);

  final Ref _ref;
  IodController? _iodController;
  String? _observedIodSessionId;
  final WorkoutRecordingCoordinator _recordingCoordinator;
  final WorkoutTrackingEngine _trackingEngine = const WorkoutTrackingEngine();
  RecordGpsFilterPort _gpsSmoothingService = GpsSmoothingService();
  final WorkoutSessionFinalizer _sessionFinalizer;
  late final RecordSessionFinalizationComposer _finalizationComposer =
      RecordSessionFinalizationComposer(_sessionFinalizer);
  final WorkoutSessionLifecyclePort _sessionLifecycle;
  final WorkoutSensorBootstrapper _sensorBootstrapper =
      const WorkoutSensorBootstrapper();
  final WorkoutSensorPort _sensorController;
  late final RecordSensorAcquisitionFeature _sensorAcquisition =
      RecordSensorAcquisitionFeature(
        readState: () => _processingState,
        publish: _commitSessionState,
        isMounted: () => mounted,
        now: _clock.now,
        locationService: () => _ref.read(locationTrackingServiceProvider),
        stepService: () => _ref.read(stepTrackingServiceProvider),
        sensorController: _sensorController,
        subscriptions: _subscriptions,
        environmentController: _environmentController,
        sensorBootstrapper: _sensorBootstrapper,
        sessionStarter: _sessionStarter,
        gpsTimeline: _gpsTimeline,
        timers: _timers,
        diagnostics: _gpsDiagnostics,
        gpsFilter: () => _gpsSmoothingService,
        onPosition: _onPosition,
        onStepUpdate: _onStepUpdate,
        onEnvironmentChanged: _onEnvironmentChanged,
        recoverGps: (activityType, reason) =>
            _gpsRecovery.recover(activityType, reason: reason),
        reconcileDistanceSource: _reconcileDistanceSource,
        refreshIndoorWatchdog: _refreshIndoorWatchdog,
        startCalorieTimer: _startCalorieTimer,
      );

  final RecordRuntimeResources _runtimeResources =
      const RecordRuntimeResources();
  final RecordSessionRuntime _lifecycleRuntime = RecordSessionRuntime();
  late final RecordFieldTrialFeature _fieldTrial = RecordFieldTrialFeature(
    ref: _ref,
    readState: () => _processingState,
    ownerId: () => _lifecycleRuntime.recordingOwnerId,
    now: _clock.now,
  );
  void prepareFieldTrial(FieldTrialSetup setup) => _fieldTrial.prepare(setup);
  bool markFieldEnvironment(GroundTruthEnvironment environment) =>
      _fieldTrial.mark(environment);
  late final RecordSessionLifecycleFeature _sessionFeature =
      RecordSessionLifecycleFeature(
        acquisition: RiverpodRecordAcquisition(
          ref: _ref,
          subscriptions: _subscriptions,
          sensor: _sensorController,
          initialize: _initServicesInBackground,
          startGpsBackground: _startGpsBackground,
          shutdown: _shutdownTrackingInfrastructure,
        ),
        sessionStore: RiverpodRecordSessionStore(_ref, _recordingCoordinator),
        runtime: _lifecycleRuntime,
        fieldTrial: _fieldTrial,
        readState: () => _processingState,
        publish: _commitSessionState,
        isMounted: () => mounted,
        now: _clock.now,
        stopwatch: _stopwatch,
        pauseStopwatch: _pauseStopwatch,
        timeline: _sessionTimeline,
        weightKg: () => _athlete.weightKg,
        heightCm: () => _athlete.heightCm,
        gender: () => _athlete.gender,
        weightProvenance: () => _athlete.weightProvenance,
        strideLength: computeStrideLength,
        ledger: () => _distanceLedger,
        setLedger: (ledger) => _distanceLedger = ledger,
        sourceArbiter: () => _sourceArbiter,
        setSourceArbiter: (arbiter) => _sourceArbiter = arbiter,
        gpsFilter: () => _gpsSmoothingService,
        setGpsFilter: (filter) => _gpsSmoothingService = filter,
        gpsFilterFactory: _ref.read(gpsSmoothingFactoryProvider),
        runningCalibrationReference: () => _ref
            .read(androidRunningCalibrationProvider)
            ?.profile
            .evidenceRevision,
        motionValidationSnapshot: () => _motionValidationSnapshot,
        hasUnallocatableLapJump: () => _hasUnallocatableLapJump,
        computeCalories: _computeCalories,
        finalizeLapSplits: _finalizeLapSplits,
        resetRuntimeTrackingState: _resetRuntimeTrackingState,
        flushRouteBufferToState: _flushRouteBufferToState,
        observeGpsMeasurement: _observeGpsMeasurement,
        startTicker: _startTicker,
        startCalorieTimer: _startCalorieTimer,
        startCheckpointTimer: _startCheckpointTimer,
        syncLiveActivityState: _syncLiveActivityState,
        endLiveActivity: _endLiveActivity,
        refreshExperimentalMotion: _refreshExperimentalMotion,
        refreshDefaultMotion: _motionFeature.refreshDefaultMotion,
        cancelPauseAutoStopCountdown: _cancelPauseAutoStopCountdown,
        persistCheckpoint: _persistCheckpoint,
        startPauseAutoStopCountdown: _startPauseAutoStopCountdown,
        refreshIndoorWatchdog: _refreshIndoorWatchdog,
        rawSignalContinuity: _rawSignalContinuity,
        gpsTimeline: _gpsTimeline,
        gpsEvidence: _gpsEvidence,
        gpsPipeline: _gpsPipeline,
        motionAccounting: _motionAccounting,
        nativeDistanceAuthority: _nativeDistanceAuthority,
        stepMotionGate: _stepMotionGate,
        motionTimeline: _motionTimeline,
        oakTimeline: _oakTimeline,
        speedWindow: _speedWindow,
        timers: _timers,
        recordingCoordinator: _recordingCoordinator,
        finalizationComposer: _finalizationComposer,
        remoteSessionSync: _remoteSessionSync,
        trackingEngine: _trackingEngine,
        sessionStarter: _sessionStarter,
        sessionLifecycle: _sessionLifecycle,
        motionDistanceSources: _motionDistanceSources,
      );

  late final RecordSensorSubscriptions _subscriptions =
      RecordSensorSubscriptions(_sensorController);
  final RecordCheckpointStore _checkpointStore;
  late final RecordCheckpointFeature _checkpointFeature =
      RecordCheckpointFeature(
        timers: _timers,
        store: _checkpointStore,
        readSession: () => _processingState,
        isMounted: () => mounted,
        queue: () => _lifecycleRuntime.persistence,
        pauseSaved: () => _lifecycleRuntime.pauseCheckpointSaved,
        prepareSnapshot: _prepareCheckpointSnapshot,
        captureEvidence: _recordingCoordinator.captureCheckpointEvidence,
        repository: () => _ref.read(workoutRepositoryProvider),
        markPauseSaved: () => _lifecycleRuntime.pauseCheckpointSaved = true,
      );
  final RecordRemoteSessionSync _remoteSessionSync;
  final RecordDistanceStateReducer _distanceStateReducer;
  final WorkoutEnvironmentController _environmentController;
  late final RecordEnvironmentFeature _environmentFeature =
      RecordEnvironmentFeature(
        readState: () => _processingState,
        publish: _commitSessionState,
        now: _clock.now,
        isMounted: () => mounted,
        motionAvailable: () => _hasMotionDistance,
        arbiter: () => _sourceArbiter,
        gpsFilter: () => _gpsSmoothingService,
        controller: _environmentController,
        requestGpsAnchorReset: _gpsTimeline.requestAnchorReset,
        speedWindow: _speedWindow,
        refreshIndoorWatchdog: _refreshIndoorWatchdog,
        clearMotionObservations: _motionFeature.clearDefaultObservations,
      );
  final WorkoutSessionStarter _sessionStarter = const WorkoutSessionStarter();
  final RecordLapProcessor _lapTracker;
  final RecordCalorieCalculator _calorieCalculator;
  final RecordGpsObservationPolicy _gpsObservationPolicy;
  final RecordGpsEvaluationPort _gpsEvaluator;
  final RecordGpsCreditPort _gpsCredit;
  late final RecordGpsFeature _gpsFeature = RecordGpsFeature(
    readState: () => _processingState,
    publish: _commitSessionState,
    now: _clock.now,
    elapsedActiveUs: () => _stopwatch.elapsedMicroseconds,
    energyClockRunning: () =>
        state.status == RecordingState.active && _stopwatch.isRunning,
    refreshDefaultMotion: _motionFeature.refreshDefaultMotion,
    ledger: () => _distanceLedger,
    sourceArbiter: () => _sourceArbiter,
    gpsFilter: () => _gpsSmoothingService,
    lastRouteSnapshotTime: () => _lastRouteSnapshotTime,
    onIodPosition: (position) =>
        _ref.read(iodControllerProvider.notifier).onPositionUpdate(position),
    reconcileDistanceSource: _reconcileDistanceSource,
    flushRouteBuffer: _flushRouteBufferToState,
    computeCalories: _computeCalories,
    captureLapSplits: _captureLapSplits,
    gpsTimeline: _gpsTimeline,
    gpsEvidence: _gpsEvidence,
    gpsObservationPolicy: _gpsObservationPolicy,
    gpsEvaluator: _gpsEvaluator,
    gpsCredit: _gpsCredit,
    gpsDistanceProposal: _gpsDistanceProposal,
    gpsDiagnostics: _gpsDiagnostics,
    gpsPipeline: _gpsPipeline,
    rawSignalContinuity: _rawSignalContinuity,
    speedWindow: _speedWindow,
    motionAccounting: _motionAccounting,
    stepMotionGate: _stepMotionGate,
    trackingEngine: _trackingEngine,
    environmentController: _environmentController,
    recordingCoordinator: _recordingCoordinator,
    distanceStateReducer: _distanceStateReducer,
  );

  final RecordStepObservationPolicy _stepObservationPolicy;
  final RecordStepPreflightPort _stepPreflight;
  late final RecordMotionFeature _motionFeature = RecordMotionFeature(
    readState: () => _processingState,
    publish: _commitSessionState,
    now: _clock.now,
    elapsedActiveUs: () => _stopwatch.elapsedMicroseconds,
    elapsedSeconds: () => _stopwatch.elapsed.inSeconds,
    ledger: () => _distanceLedger,
    pedestrianStepMeters: () => _pedestrianStepMeters,
    guidedRun: () => _lifecycleRuntime.guidedRun,
    walkingStepMeters: () => _walkingStepMeters,
    personalRunningStepMeters: () => _personalRunningStepMeters,
    onIodStepDelta: (delta) =>
        _ref.read(iodControllerProvider.notifier).onStepDelta(delta),
    reconcileDistanceSource: _reconcileDistanceSource,
    disableOfflineReconstruction: () =>
        _lifecycleRuntime.allowOfflineReconstruction = false,
    hasFreshStationaryDistanceEvidence: _hasFreshStationaryDistanceEvidence,
    computeCalories: _computeCalories,
    captureLapSplits: _captureLapSplits,
    stepPreflight: _stepPreflight,
    stepObservationPolicy: _stepObservationPolicy,
    motionTimeline: _motionTimeline,
    stepEpoch: _stepEpoch,
    oakTimeline: _oakTimeline,
    gpsTimeline: _gpsTimeline,
    nativeDistanceAuthority: _nativeDistanceAuthority,
    motionAccounting: _motionAccounting,
    motionEvidenceValidator: _motionEvidenceValidator,
    stepMotionGate: _stepMotionGate,
    distanceStateReducer: _distanceStateReducer,
    trackingEngine: _trackingEngine,
    environmentController: _environmentController,
    recordingCoordinator: _recordingCoordinator,
    motionDistanceSources: _motionDistanceSources,
  );

  late final RecordGpsRecoveryController _gpsRecovery =
      RecordGpsRecoveryController(
        timeline: _gpsTimeline,
        now: _clock.now,
        canRun: () =>
            mounted &&
            !_lifecycleRuntime.isStopping &&
            _processingState.status == RecordingState.active,
        isMounted: () => mounted,
        startedAt: () => _processingState.startedAt,
        lastRawCapture: () => _rawSignalContinuity.lastRawFixTimestamp,
        readRescueFix: () => _ref
            .read(locationTrackingServiceProvider)
            .getCurrentPositionWithTimeout(timeout: const Duration(seconds: 4)),
        onRescueFix: _onPosition,
        cancelStream: _subscriptions.cancelGpsStream,
        subscribe: _sensorAcquisition.subscribeRecoveredGpsStream,
        onStart: (reason) => _gpsDiagnostics.logHealthEvent(
          eventType: kGpsRecoveryStartedEvent,
          message: kGpsRecoveryStartedMessage,
          reason: reason,
        ),
        onFailure: (reason, error) {
          if (LocationTrackingService.isAccessFailure(error)) {
            _timers.cancel(RecordTimerKind.gpsHealth);
            _sensorAcquisition.waitForGpsAccess();
          }
          _gpsDiagnostics.logHealthEvent(
            eventType: kGpsRecoveryFailedEvent,
            message: kGpsRecoveryFailedMessage,
            reason: reason,
            logLevel: 'error',
            error: error,
          );
        },
      );

  late final _stepMotionGate = StepMotionGate(
    experimentalPolicy: _ref.read(experimentalMotionPolicyProvider),
  );
  late final RecordMotionEvidencePort _motionEvidenceValidator =
      RecordMotionEvidenceValidator(
        accounting: _motionAccounting,
        coordinator: _recordingCoordinator,
        timeline: _motionTimeline,
        gate: _stepMotionGate,
        gpsSupportsMotion: _hasGpsMotionSupport,
      );

  bool _hasGpsMotionSupport(DateTime start, DateTime end) =>
      _motionFeature.hasGpsMotionSupport(start, end);

  Map<String, Object?> get _motionValidationSnapshot =>
      _motionFeature.motionValidationSnapshot;

  void _refreshExperimentalMotion({bool finish = false}) =>
      _motionFeature.refreshExperimentalMotion(finish: finish);

  // Timers
  final RecordTimerRegistry _timers = RecordTimerRegistry();
  late final RecordTimingFeature _timing = RecordTimingFeature(
    timers: _timers,
    readState: () => _processingState,
    publish: _commitSessionState,
    isMounted: () => mounted,
    now: _clock.now,
    stopwatch: _stopwatch,
    motionTimeline: _motionTimeline,
    oakTimeline: _oakTimeline,
    rawSignalContinuity: _rawSignalContinuity,
    gpsTimeline: _gpsTimeline,
    motionAccounting: _motionAccounting,
    trackingEngine: _trackingEngine,
    sessionLifecycle: _sessionLifecycle,
    environmentController: _environmentController,
    reconcileDistanceSource: _reconcileDistanceSource,
    refreshExperimentalMotion: () => _refreshExperimentalMotion(),
    computeCalories: _computeCalories,
    weightKg: () => _athlete.weightKg,
    cadenceAvailable: () =>
        _ref.read(stepTrackingServiceProvider).isCadenceAvailable,
    syncLiveActivityState: _syncLiveActivityState,
    stopWorkout: stopWorkout,
  );

  final ({DateTime Function() now, Stopwatch Function() stopwatch}) _clock;
  late final RecordSessionTimeline _sessionTimeline = RecordSessionTimeline(
    _clock.stopwatch(),
    _clock.now,
  );
  late final Stopwatch _stopwatch = _sessionTimeline.active;
  late final Stopwatch _pauseStopwatch = _sessionTimeline.paused;

  final RecordSpeedWindow _speedWindow = RecordSpeedWindow();
  final RecordOakActivityTimeline _oakTimeline = RecordOakActivityTimeline();
  final RecordStepEpoch _stepEpoch = RecordStepEpoch();
  final RecordGpsTimeline _gpsTimeline = RecordGpsTimeline();
  final RecordGpsEvidence _gpsEvidence = RecordGpsEvidence();
  final RecordGpsDistanceProposal _gpsDistanceProposal =
      const RecordGpsDistanceProposal();
  final RecordMotionTimeline _motionTimeline = RecordMotionTimeline();
  final RecordAthleteProfile _athlete = RecordAthleteProfile();

  final GpsRawSignalContinuity _rawSignalContinuity = GpsRawSignalContinuity(
    gapThresholdSec: WorkoutTrackingEngine.kStaleSignalGapThresholdSec,
  );
  final _motionAccounting = WorkoutMotionAccounting();
  final _nativeDistanceAuthority = NativeStepDistanceAuthority();
  final _motionDistanceSources = <String, double>{};
  AdaptiveDistanceLedger? _distanceLedger;
  AdaptiveSourceArbiter _sourceArbiter = AdaptiveSourceArbiter(
    activityType: 'running',
  );
  double? get _walkingStepMeters =>
      _athlete.pedestrianStepMetres(activityType: 'walking', cadenceSpm: 0);

  double? get _pedestrianStepMeters {
    final activity = state.activityType;
    return _athlete.pedestrianStepMetres(
      activityType: activity,
      // Held observations clear live cadence, not prior validated capability.
      cadenceSpm: state.currentCadenceSpm > 0
          ? state.currentCadenceSpm
          : (_stepMotionGate.supportedCadenceSpm?.round() ?? 0),
      calibratedRunningMetres: activity.toLowerCase() == 'running'
          ? _personalRunningStepMeters
          : null,
    );
  }

  double? get _personalRunningStepMeters {
    if (_motionTimeline.source != StepSensorSource.androidStepCounter) {
      return null;
    }
    final configured = _ref.read(androidRunningCalibrationProvider);
    if (configured == null ||
        !configured.profile.appliesTo(
          gait: AndroidStepGait.running,
          deviceKey: configured.deviceKey,
          participantKey: configured.participantKey,
          placementKey: configured.placementKey,
        )) {
      return null;
    }
    return configured.profile.metersPerStep;
  }

  bool get _hasMotionDistance =>
      (_motionTimeline.source == StepSensorSource.iosCoreMotion ||
          _motionTimeline.source == StepSensorSource.androidStepCounter) &&
      (_motionTimeline.nativeDistanceAvailable ||
          _pedestrianStepMeters != null ||
          (_lifecycleRuntime.guidedRun != null && _walkingStepMeters != null));
  // Raw GPS anchor used for distance accumulation only.
  bool get _hasUnallocatableLapJump => _lapTracker.hasUnallocatableLapJump;
  final GpsPipeline _gpsPipeline = GpsPipeline();
  late final RecordGpsDiagnostics _gpsDiagnostics = RecordGpsDiagnostics(
    coordinator: _recordingCoordinator,
    pipeline: _gpsPipeline,
    session: () => _processingState,
    lastGpsReceived: () => _gpsTimeline.lastReceivedAt,
    now: _clock.now,
  );
  late final RecordLiveActivityPublisher _liveActivityPublisher =
      RecordLiveActivityPublisher(_ref);
  DateTime? _lastRouteSnapshotTime;

  WorkoutSessionNotifier(this._ref)
    : _clock = _ref.read(workoutRecordingClockProvider),
      _lapTracker = _ref.read(recordLapProcessorFactoryProvider)(),
      _calorieCalculator = _ref.read(recordCalorieCalculatorProvider),
      _gpsObservationPolicy = _ref.read(recordGpsObservationPolicyProvider),
      _gpsEvaluator = _ref.read(recordGpsEvaluatorProvider),
      _gpsCredit = _ref.read(recordGpsCreditProvider),
      _stepObservationPolicy = _ref.read(recordStepObservationPolicyProvider),
      _stepPreflight = _ref.read(recordStepPreflightProvider),
      _sessionFinalizer = _ref.read(recordSessionFinalizerProvider),
      _sessionLifecycle = _ref.read(recordSessionLifecycleProvider),
      _sensorController = _ref.read(recordSensorControllerProvider),
      _checkpointStore = _ref.read(recordCheckpointStoreProvider),
      _remoteSessionSync = _ref.read(recordRemoteSessionSyncProvider),
      _distanceStateReducer = _ref.read(recordDistanceStateReducerProvider),
      _environmentController = _ref.read(
        recordEnvironmentControllerFactoryProvider,
      )(),
      _recordingCoordinator = _ref.read(workoutRecordingCoordinatorProvider),
      super(
        WorkoutSessionState(
          status: RecordingState.idle,
          activityType: 'Running',
          trackingMode: kAutoTrackingMode,
          environmentHint: 'detecting',
          recordingSource: 'gps',
        ),
      ) {
    _observeIodSession(_ref.read(iodControllerProvider));
    addListener((next) {
      _fieldTrial.observe(next);
      final lane = next.status == RecordingState.active
          ? next.recordingSource
          : null;
      final ledger = _distanceLedger;
      final startedAt = next.startedAt;
      if (ledger != null && startedAt != null) {
        final atUs =
            _sessionTimeline.controlBoundaryUs ??
            (_sessionTimeline.origin == null
                ? _clock.now().difference(startedAt).inMicroseconds
                : _sessionTimeline.totalUs);
        if (next.status == RecordingState.paused && !ledger.isPaused) {
          ledger.pause(atUs);
        } else if (next.status == RecordingState.active && ledger.isPaused) {
          ledger.resume(atUs);
        }
        ledger.updateSources(
          atUs: atUs,
          gpsAvailable: lane == 'gps',
          motionAvailable: lane == 'step_fallback' && _hasMotionDistance,
          environment: switch (next.environmentHint) {
            'indoor' => MeasurementEnvironment.indoor,
            'outdoor' => MeasurementEnvironment.outdoor,
            _ => MeasurementEnvironment.uncertain,
          },
        );
      }
      if (lane != _motionAccounting.lane) {
        _environmentFeature.beforeLaneChange();
        final now = _clock.now();
        _motionAccounting.changeLane(
          lane,
          now,
          elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        );
        _nativeDistanceAuthority.changeLane(lane, now);
        if (lane == 'step_fallback') {
          _motionAccounting.observeStepSource(_motionTimeline.source);
        }
      }
    }, fireImmediately: false);
  }

  // State Flush
  void _flushRouteBufferToState({bool force = false}) {
    if (!_gpsPipeline.hasPendingChanges && !force) return;
    final snapshot = _gpsPipeline.createSnapshot();
    _lastRouteSnapshotTime = _clock.now();
    _processingState = _processingState.copyWith(
      filteredRoutePoints: snapshot.filteredRoutePoints,
      smoothedRoutePoints: snapshot.smoothedRoutePoints,
      routePoints: snapshot.routePoints,
      routeSegments: snapshot.routeSegments,
      smoothedRouteSegments: snapshot.smoothedRouteSegments,
      gpsGapSegments: snapshot.gpsGapSegments,
      gpsDebugEntries: snapshot.gpsDebugEntries,
    );
  }

  // Profile

  void setUserProfile({double? weightKg, double? heightCm, String? gender}) {
    _athlete.update(weightKg: weightKg, heightCm: heightCm, gender: gender);
    if ((_athlete.heightCm ?? 0) > 0) {
      final stride = computeStrideLength(
        activityType: state.activityType,
        heightCm: _athlete.heightCm,
        gender: _athlete.gender,
      );
      _processingState = _processingState.copyWith(strideLengthMeters: stride);
    }
  }

  // Public API

  bool hasUnfinishedRecordingForOtherUser(String? userId) =>
      _lifecycleRuntime.recordingOwnerId != null &&
      _lifecycleRuntime.recordingOwnerId != (userId ?? 'local_user') &&
      state.status != RecordingState.finished &&
      state.status != RecordingState.idle;

  String? _terminatedSessionId;
  bool _authTerminated = false;

  // Stop owns acquisition shutdown and its frozen retry across account changes.
  bool get _preservesFinalization =>
      _lifecycleRuntime.isStopping ||
      state.status == RecordingState.stopping ||
      _lifecycleRuntime.frozenStopState != null;

  // Seal intake synchronously; existing local writes retain their original owner.
  void terminateForAuthChange() {
    if (!mounted || _authTerminated || _preservesFinalization) return;
    final snapshot = state;
    _authTerminated = true;
    _terminatedSessionId ??= snapshot.sessionId;
    if (snapshot.status == RecordingState.active ||
        snapshot.status == RecordingState.paused) {
      try {
        final checkpoint = _prepareCheckpointSnapshot();
        final repository = _ref.read(workoutRepositoryProvider);
        final coordinator = _recordingCoordinator;
        final ownerUserId = _lifecycleRuntime.recordingOwnerId;
        // Reserve the local write before sealing; evidence capture may await raw writes.
        unawaited(
          _lifecycleRuntime.persistence.checkpoint(
            () async {
              final evidence = await coordinator.captureCheckpointEvidence();
              final session = checkpoint.session.copyWith(
                userId: ownerUserId ?? checkpoint.session.userId,
                routeMatchMetricsJson: jsonEncode({
                  ...ScientificResultMetadata.decode(
                    checkpoint.session.routeMatchMetricsJson,
                  ),
                  'recording_checkpoint': true,
                  'raw_evidence_cutoff': checkpoint.session.endedAt
                      .toUtc()
                      .toIso8601String(),
                  'checkpoint_evidence': evidence,
                }),
              );
              if (repository is RecordingCheckpointLocalStore &&
                  ownerUserId != null &&
                  ownerUserId.isNotEmpty) {
                await (repository as RecordingCheckpointLocalStore)
                    .cacheRecordingCheckpointLocal(
                      session,
                      ownerUserId: ownerUserId,
                    );
              } else {
                await repository.cacheSessionLocal(session, isSynced: false);
              }
            },
            force: true,
            onError: (error, _) {
              debugPrint('[Workout] Auth checkpoint: ${error.runtimeType}');
            },
          ),
        );
      } catch (error) {
        debugPrint(
          '[Workout] Auth checkpoint unavailable: ${error.runtimeType}',
        );
      }
    }
    _lifecycleRuntime.persistence.seal();
    _stopwatch.stop();
    _pauseStopwatch.stop();
    _timers.cancelAll();
    _subscriptions.dispose();
    if (snapshot.sessionId != null) {
      _stopOwnedMotionSession(snapshot.sessionId!);
      unawaited(
        _endLiveActivity(snapshot).catchError((Object error) {
          debugPrint('[Workout] Auth live activity: ${error.runtimeType}');
        }),
      );
    }
    _processingState = WorkoutSessionState(
      status: RecordingState.idle,
      activityType: snapshot.activityType,
      trackingMode: snapshot.trackingMode,
    );
    _lifecycleRuntime.recordingKeepAlive?.close();
    _lifecycleRuntime.recordingKeepAlive = null;
  }

  bool canAcknowledgeFinished(String sessionId) {
    final owner = _lifecycleRuntime.recordingOwnerId;
    return owner != null &&
        owner == (_ref.read(currentUserIdProvider) ?? 'local_user') &&
        state.status == RecordingState.finished &&
        state.sessionId == sessionId;
  }

  void startWorkout(
    String activityType, {
    Position? startupGpsLock,
    StructuredRunningProgram? guidedProgram,
  }) {
    // Preflight/countdown callbacks can outlive their original notifier.
    if (!mounted || _authTerminated) return;
    _sessionFeature.startWorkout(
      activityType,
      startupGpsLock: startupGpsLock,
      guidedProgram: guidedProgram,
    );
  }

  GuidedRunProgress? get guidedProgress =>
      _lifecycleRuntime.guidedRun?.progressAt(_sessionTimeline.activeUs);

  StructuredRunningProgram? programForScreen(
    StructuredRunningProgram? requested,
  ) {
    // Reopening the recorder must keep the current plan, including a free run.
    if (_sessionTimeline.origin != null &&
        (state.status == RecordingState.active ||
            state.status == RecordingState.paused)) {
      return _lifecycleRuntime.guidedRun?.program;
    }
    return requested;
  }

  bool skipGuidedStep(int index) {
    if (!mounted ||
        _authTerminated ||
        (state.status != RecordingState.active &&
            state.status != RecordingState.paused)) {
      return false;
    }
    return _lifecycleRuntime.guidedRun?.skip(
          index,
          _sessionTimeline.activeUs,
        ) ??
        false;
  }

  void onUserDraggedMap() {
    if (!state.followUser) return;
    _processingState = _processingState.copyWith(followUser: false);
  }

  bool requestRecenter() {
    if (state.currentLatLng == null && state.initialPosition == null) {
      return false;
    }
    _processingState = _processingState.copyWith(
      followUser: true,
      recenterRequestId: state.recenterRequestId + 1,
    );
    return true;
  }

  Future<void> pauseWorkout() => _sessionFeature.pauseWorkout();

  Future<void> resumeWorkout() => _sessionFeature.resumeWorkout();

  Future<void> stopWorkout() => _sessionFeature.stopWorkout();

  Future<void> discardWorkout() async {
    final sessionId = state.sessionId;
    if (sessionId == null) return;
    if (_lifecycleRuntime.isStopping) {
      throw StateError('Recording is already stopping');
    }
    final owner =
        _lifecycleRuntime.recordingOwnerId ??
        _ref.read(currentUserIdProvider) ??
        'local_user';
    if ((_ref.read(currentUserIdProvider) ?? 'local_user') != owner) {
      throw StateError('Recording owner changed before discard');
    }
    _lifecycleRuntime.isStopping = true;
    _lifecycleRuntime.persistence.seal();
    _subscriptions.invalidateAcquisition();
    _processingState = state.copyWith(status: RecordingState.stopping);
    try {
      await _lifecycleRuntime.pauseOperation;
      await _shutdownTrackingInfrastructure();
      _stopOwnedMotionSession(sessionId);
      await _endLiveActivity(state);
      await _lifecycleRuntime.persistence.drained;
      await _recordingCoordinator.drainLocalWrites();
      _recordingCoordinator.dispose();
      if ((_ref.read(currentUserIdProvider) ?? 'local_user') != owner) {
        throw StateError('Recording owner changed during discard');
      }
      await _ref.read(workoutRepositoryProvider).deleteSession(sessionId);
      LocalDB.unregisterRecording(sessionId);
      RiverpodRecordSessionStore(
        _ref,
        _recordingCoordinator,
      ).invalidateHistory();
      if (mounted) {
        _processingState = WorkoutSessionState(
          status: RecordingState.idle,
          activityType: state.activityType,
          trackingMode: state.trackingMode,
        );
      }
      _lifecycleRuntime.recordingKeepAlive?.close();
      _lifecycleRuntime.recordingKeepAlive = null;
    } catch (_) {
      if (mounted) {
        _processingState = state.copyWith(status: RecordingState.error);
      }
      rethrow;
    } finally {
      _lifecycleRuntime.isStopping = false;
    }
  }

  void _observeIodSession(IodState iod) {
    _iodController = _ref.read(iodControllerProvider.notifier);
    _observedIodSessionId = iod.isRecording ? iod.sessionId : null;
  }

  void _stopOwnedMotionSession(String sessionId) {
    final controller = _iodController;
    if (_observedIodSessionId == sessionId && controller?.mounted == true) {
      controller!.stopSession();
    }
  }

  List<WorkoutLapSplit> _captureLapSplits(double totalDistanceMeters) =>
      _lapTracker.capture(
        totalDistanceMeters: totalDistanceMeters,
        elapsedSec: _stopwatch.elapsed.inSeconds,
        existingSplits: state.lapSplits,
      );

  List<WorkoutLapSplit> _finalizeLapSplits({
    required double totalDistanceMeters,
    required int finalDurationSec,
  }) => _lapTracker.finalize(
    totalDistanceMeters: totalDistanceMeters,
    captureElapsedSec: _stopwatch.elapsed.inSeconds,
    finalDurationSec: finalDurationSec,
    existingSplits: state.lapSplits,
  );

  bool _liveCaloriesPartial = false;
  bool _liveCaloriesLessThanOne = false;

  ({int value, bool available}) _computeCalories({
    double? distanceMeters,
    int? durationSec,
    WorkoutSessionState? snapshot,
  }) {
    final candidate = snapshot ?? state;
    final profile = _athlete.calorieProfile(
      _ref.read(currentUserIdProvider) ?? 'active-session',
    );
    final calculator = _calorieCalculator;
    final coverage = _motionAccounting.buildSnapshot(
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
    );
    if (calculator is StandardRecordCalorieCalculator) {
      final result = calculator.calculateDisclosure(
        profile: profile,
        activityType: candidate.activityType,
        distanceMeters: distanceMeters ?? candidate.distanceMeters,
        durationSec: durationSec ?? candidate.durationSeconds,
        movingDurationSec: candidate.movingTimeSeconds,
        previousCalories: candidate.caloriesBurned,
        coverage: coverage,
        requiresGpsTracking: _requiresGpsTracking(candidate.activityType),
        hasDistanceLedger: _distanceLedger != null,
        weightProvenance: _athlete.weightProvenance,
        stepDistanceMeters: candidate.stepDistanceMeters,
        gpsDistanceMeters: candidate.gpsDistanceMeters,
      );
      _liveCaloriesPartial = result.partial;
      _liveCaloriesLessThanOne = result.lessThanOne;
      return (value: result.value, available: result.available);
    }
    _liveCaloriesPartial = false;
    _liveCaloriesLessThanOne = false;
    if (calculator is RecordCalorieEvidenceCalculator) {
      return calculator.calculate(
        profile: profile,
        activityType: candidate.activityType,
        distanceMeters: distanceMeters ?? candidate.distanceMeters,
        durationSec: durationSec ?? candidate.durationSeconds,
        movingDurationSec: candidate.movingTimeSeconds,
        previousCalories: candidate.caloriesBurned,
        coverage: coverage,
        requiresGpsTracking: _requiresGpsTracking(candidate.activityType),
        hasDistanceLedger: _distanceLedger != null,
        weightProvenance: _athlete.weightProvenance,
        stepDistanceMeters: candidate.stepDistanceMeters,
        gpsDistanceMeters: candidate.gpsDistanceMeters,
      );
    }
    return calculator.calculate(
      profile: profile,
      activityType: candidate.activityType,
      distanceMeters: distanceMeters ?? candidate.distanceMeters,
      durationSec: durationSec ?? candidate.durationSeconds,
      movingDurationSec: candidate.movingTimeSeconds,
      previousCalories: candidate.caloriesBurned,
      coverage: coverage,
      requiresGpsTracking: _requiresGpsTracking(candidate.activityType),
    );
  }

  void _syncLiveActivityState() => _liveActivityPublisher.sync(
    state,
    caloriesPartial: _liveCaloriesPartial,
    caloriesLessThanOne: _liveCaloriesLessThanOne,
  );

  Future<void> _endLiveActivity(WorkoutSessionState finalState) =>
      _liveActivityPublisher.end(finalState);

  // Mode changes

  @visibleForTesting
  void replayEnvironmentEvent(ClassifierEvent event) {
    _onEnvironmentChanged(event);
  }

  void _ingestIodEnvironmentSample(IodState iod) =>
      _environmentFeature.ingestIod(iod);

  void _onEnvironmentChanged(ClassifierEvent event) =>
      _environmentFeature.onClassifierEvent(event);

  void _reconcileDistanceSource() => _environmentFeature.reconcile();

  Future<void> _initServicesInBackground(WorkoutSessionStartPlan plan) =>
      _sensorAcquisition.initServicesInBackground(plan);
  Future<void> _startGpsBackground(String activityType) =>
      _sensorAcquisition.startGpsBackground(activityType);
  void _onStepUpdate(WorkoutStepUpdate update) =>
      _motionFeature.onStepUpdate(update);

  void _onPosition(Position position) => _gpsFeature.onPosition(position);
  void _observeGpsMeasurement(Position position, {required bool valid}) =>
      _gpsFeature.observeGpsMeasurement(position, valid: valid);
  bool _hasFreshStationaryDistanceEvidence(DateTime time) =>
      _gpsFeature.hasFreshStationaryDistanceEvidence(time);

  void _startCalorieTimer() => _timing.startCalorieTimer();
  void _startPauseAutoStopCountdown() => _timing.startPauseAutoStopCountdown();
  void _cancelPauseAutoStopCountdown() =>
      _timing.cancelPauseAutoStopCountdown();
  void _refreshIndoorWatchdog() => _timing.refreshIndoorWatchdog();
  void _startTicker() => _timing.startTicker();

  void _startCheckpointTimer() => _checkpointFeature.start();

  Future<void> _persistCheckpoint({bool force = false}) =>
      _checkpointFeature.persist(force: force);

  Future<void> _shutdownTrackingInfrastructure() => _runtimeResources.shutdown(
    elapsed: _stopwatch,
    paused: _pauseStopwatch,
    timers: _timers,
    subscriptions: _subscriptions,
    locationService: _ref.read(locationTrackingServiceProvider),
    stepService: _ref.read(stepTrackingServiceProvider),
    environmentController: _environmentController,
  );

  void _resetRuntimeTrackingState() {
    _sessionTimeline.reset();
    _liveCaloriesPartial = false;
    _liveCaloriesLessThanOne = false;
    _fieldTrial.reset();
    _lifecycleRuntime.resetForStart();
    _lastRouteSnapshotTime = null;
    _distanceLedger = null;
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _runtimeResources.resetEvidence(
      gpsTimeline: _gpsTimeline,
      gpsEvidence: _gpsEvidence,
      gpsPipeline: _gpsPipeline,
      speedWindow: _speedWindow,
      motionAccounting: _motionAccounting,
      rawContinuity: _rawSignalContinuity,
      oakTimeline: _oakTimeline,
      stepMotionGate: _stepMotionGate,
      nativeDistanceAuthority: _nativeDistanceAuthority,
      motionDistanceSources: _motionDistanceSources,
      stepEpoch: _stepEpoch,
      motionTimeline: _motionTimeline,
      coordinator: _recordingCoordinator,
      lapTracker: _lapTracker,
      gpsFilter: _gpsSmoothingService,
    );
  }

  WorkoutSessionFinalization _prepareCheckpointSnapshot() {
    _refreshExperimentalMotion();
    final userId = _lifecycleRuntime.recordingOwnerId ??=
        _ref.read(currentUserIdProvider) ?? 'local_user';
    _flushRouteBufferToState(force: true);
    return _finalizationComposer.compose(
      state: _processingState,
      userId: userId,
      finishedAt:
          _sessionTimeline.origin?.add(
            Duration(microseconds: _sessionTimeline.totalUs),
          ) ??
          _clock.now(),
      caloriesBurned: _processingState.caloriesBurned,
      weightKg: _athlete.weightKg,
      heightCm: _athlete.heightCm,
      gender: _athlete.gender,
      weightProvenance: _athlete.weightProvenance,
      trackingEngine: _trackingEngine,
      rawGpsPositions: _gpsEvidence.snapshot(),
      gpsAlgorithm: _gpsSmoothingService.algorithmName,
      reconstructTrajectory: false,
      motionCoverage: _motionAccounting.buildSnapshot(
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
      ),
      distanceLedger: _distanceLedger,
      motionValidation: _motionValidationSnapshot,
      motionDistanceSources: _motionDistanceSources,
      runningCalibrationReference: _ref
          .read(androidRunningCalibrationProvider)
          ?.profile
          .evidenceRevision,
      hasUnallocatableLapJump: _hasUnallocatableLapJump,
    );
  }

  // GPS updates

  // Step updates
  @visibleForTesting
  void onStep(int sessionSteps) {
    if (state.status == RecordingState.paused) {
      _stepEpoch.observeLegacyPaused(sessionSteps);
      _processingState = _processingState.copyWith(currentCadenceSpm: 0);
      return;
    }

    if (state.status != RecordingState.active) return;
    final sample = _stepEpoch.legacyActiveUpdate(sessionSteps);

    _onStepUpdate(
      WorkoutStepUpdate(
        totalSessionSteps: sessionSteps,
        activeSessionSteps: sample.activeSteps,
        deltaSteps: sample.deltaSteps,
        currentCadenceSpm: state.currentCadenceSpm,
        avgCadenceSpm: state.avgCadenceSpm,
        timestamp: _clock.now(),
        isPaused: false,
        source: StepSensorSource.unknown,
      ),
    );
  }

  // Indoor distance

  @override
  void dispose() {
    _sensorAcquisition.disposeAvailabilityObserver();
    _lifecycleRuntime.persistence.seal();
    final sessionId = _terminatedSessionId ?? state.sessionId;
    if (sessionId != null) {
      unawaited(
        _lifecycleRuntime.persistence.drained.whenComplete(
          () => LocalDB.unregisterRecording(sessionId),
        ),
      );
    }
    _stopwatch.stop();
    _pauseStopwatch.stop();
    _timers.cancelAll();
    _subscriptions.dispose();
    if (sessionId != null) {
      _stopOwnedMotionSession(sessionId);
      unawaited(
        _endLiveActivity(state).catchError((Object error) {
          debugPrint('[Workout] Live Activity disposal: $error');
        }),
      );
    }
    unawaited(_environmentController.stop());
    final coordinator = _recordingCoordinator;
    unawaited(() async {
      try {
        await _lifecycleRuntime.persistence.drained;
        await coordinator.drainLocalWrites();
        coordinator.dispose();
      } catch (error) {
        // Failed raw writes stay retained by the old coordinator for recovery.
        debugPrint('[Workout] Auth drain incomplete: ${error.runtimeType}');
      }
    }());
    super.dispose();
  }
}
