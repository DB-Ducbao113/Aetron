import 'dart:async';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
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
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_environment_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_recovery_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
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
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';

part 'record_runtime_reset_part.dart';
part 'record_sensor_lifecycle_part.dart';
part 'record_session_lifecycle_part.dart';
part 'record_motion_processing_part.dart';
part 'record_gps_processing_part.dart';

// Constants

const String kOutdoorMode = 'outdoor';
const String kIndoorMode = 'indoor';
const String kAutoTrackingMode = 'auto'; // temporary mode before lock

bool _requiresGpsTracking(String activityType) {
  switch (activityType.toLowerCase()) {
    case 'running':
    case 'walking':
    case 'cycling':
      return true;
    default:
      return false;
  }
}

String _defaultRecordingSource(String activityType) {
  return _requiresGpsTracking(activityType) ? 'unavailable' : 'step_fallback';
}

// Stride

String? _normalizeGender(String? value) =>
    switch (value?.trim().toLowerCase()) {
      'male' => 'male',
      'female' => 'female',
      _ => null,
    };

/// Startup Walking estimate. Running needs observed native cadence, so its
/// default is resolved later by the shared fallback path. Zero is unavailable.
double computeStrideLength({
  required String activityType,
  double? heightCm,
  String? gender,
}) => activityType.toLowerCase() == 'walking' && heightCm != null
    ? ResearchWalkingStepLength.pratamaMeters(
            heightMeters: heightCm / 100,
            gender: gender,
          ) ??
          0
    : 0;

// Providers

final androidRunningCalibrationProvider =
    Provider<
      ({
        AndroidStepLengthCalibration profile,
        String deviceKey,
        String participantKey,
        String placementKey,
      })?
    >((ref) => null);

final workoutRecordingClockProvider =
    Provider<({DateTime Function() now, Stopwatch Function() stopwatch})>(
      (ref) => (now: DateTime.now, stopwatch: Stopwatch.new),
    );

final recordLapProcessorFactoryProvider =
    Provider<RecordLapProcessor Function()>((ref) => RecordLapTracker.new);

final recordCalorieCalculatorProvider = Provider<RecordCalorieCalculator>(
  (ref) => const StandardRecordCalorieCalculator(),
);

final recordGpsObservationPolicyProvider = Provider<RecordGpsObservationPolicy>(
  (ref) => const DefaultRecordGpsObservationPolicy(),
);

final recordGpsEvaluatorProvider = Provider<RecordGpsEvaluationPort>(
  (ref) => const DefaultRecordGpsEvaluator(),
);
final recordGpsCreditProvider = Provider<RecordGpsCreditPort>(
  (ref) => const DefaultRecordGpsCredit(),
);

final recordStepObservationPolicyProvider =
    Provider<RecordStepObservationPolicy>(
      (ref) => const DefaultRecordStepObservationPolicy(),
    );

final recordStepPreflightProvider = Provider<RecordStepPreflightPort>(
  (ref) => const DefaultRecordStepPreflight(),
);

final recordSessionLifecycleProvider = Provider<WorkoutSessionLifecyclePort>(
  (ref) => const WorkoutSessionLifecycle(),
);
final recordSessionFinalizerProvider = Provider<WorkoutSessionFinalizer>(
  (ref) => const WorkoutSessionFinalizer(),
);
final recordSensorControllerProvider = Provider<WorkoutSensorPort>(
  (ref) => const WorkoutSensorController(),
);
final recordRemoteSessionSyncProvider = Provider<RecordRemoteSessionSync>(
  (ref) => const DefaultRecordRemoteSessionSync(),
);

final recordCheckpointStoreProvider = Provider<RecordCheckpointStore>(
  (ref) => const LocalRecordCheckpointStore(),
);
final recordDistanceStateReducerProvider = Provider<RecordDistanceStateReducer>(
  (ref) => const StandardRecordDistanceStateReducer(),
);
final recordEnvironmentControllerFactoryProvider =
    Provider<WorkoutEnvironmentController Function()>(
      (ref) => WorkoutEnvironmentController.new,
    );

// One production factory; replay tests may select an existing comparator.
final gpsSmoothingFactoryProvider =
    Provider<RecordGpsFilterPort Function(String)>(
      (ref) => GpsSmoothingService.forActivity,
    );

// Opt-in only: field/replay callers supply an explicit uncalibrated policy.
// Null keeps the 759781f9 production behavior until device validation exists.
final experimentalMotionPolicyProvider = Provider<ExperimentalMotionPolicy?>(
  (ref) => null,
);

final workoutSessionProvider =
    StateNotifierProvider.autoDispose<
      WorkoutSessionNotifier,
      WorkoutSessionState
    >((ref) {
      final notifier = WorkoutSessionNotifier(ref);
      ref.listen<IodState>(iodControllerProvider, (previous, next) {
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
  void _commitSessionState(WorkoutSessionState next) => state = next;
  set _processingState(WorkoutSessionState next) => _commitSessionState(next);

  final Ref _ref;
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
  late final RecordSensorSubscriptions _subscriptions =
      RecordSensorSubscriptions(_sensorController);
  final RecordCheckpointStore _checkpointStore;
  late final RecordCheckpointFeature _checkpointFeature =
      RecordCheckpointFeature(
        timers: _timers,
        store: _checkpointStore,
        readSession: () => _processingState,
        isMounted: () => mounted,
        queue: () => _persistence,
        pauseSaved: () => _pauseCheckpointSaved,
        prepareSnapshot: _prepareCheckpointSnapshot,
        repository: () => _ref.read(workoutRepositoryProvider),
        markPauseSaved: () => _pauseCheckpointSaved = true,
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
      );
  final WorkoutSessionStarter _sessionStarter = const WorkoutSessionStarter();
  final RecordLapProcessor _lapTracker;
  final RecordCalorieCalculator _calorieCalculator;
  final RecordGpsObservationPolicy _gpsObservationPolicy;
  final RecordGpsEvaluationPort _gpsEvaluator;
  final RecordGpsCreditPort _gpsCredit;
  final RecordStepObservationPolicy _stepObservationPolicy;
  final RecordStepPreflightPort _stepPreflight;
  late final RecordGpsRecoveryController _gpsRecovery =
      RecordGpsRecoveryController(
        timeline: _gpsTimeline,
        now: _clock.now,
        canRun: () =>
            mounted &&
            !_isStopping &&
            _processingState.status == RecordingState.active,
        isMounted: () => mounted,
        startedAt: () => _processingState.startedAt,
        lastRawCapture: () => _rawSignalContinuity.lastRawFixTimestamp,
        readRescueFix: () => _ref
            .read(locationTrackingServiceProvider)
            .getCurrentPositionWithTimeout(timeout: const Duration(seconds: 4)),
        onRescueFix: _onPosition,
        cancelStream: _subscriptions.cancelGpsStream,
        subscribe: _subscribeRecoveredGpsStream,
        onStart: (reason) => _gpsDiagnostics.logHealthEvent(
          eventType: kGpsRecoveryStartedEvent,
          message: kGpsRecoveryStartedMessage,
          reason: reason,
        ),
        onFailure: (reason, error) => _gpsDiagnostics.logHealthEvent(
          eventType: kGpsRecoveryFailedEvent,
          message: kGpsRecoveryFailedMessage,
          reason: reason,
          logLevel: 'error',
          error: error,
        ),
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

  bool _hasGpsMotionSupport(DateTime start, DateTime end) {
    final origin = state.startedAt;
    return origin != null &&
        (_distanceLedger?.supportsGpsMovement(
              start.difference(origin).inMicroseconds,
              end.difference(origin).inMicroseconds,
            ) ??
            false);
  }

  Map<String, Object?> get _motionValidationSnapshot {
    if (_stepMotionGate.experimentalPolicy == null) {
      _stepMotionGate.reconcileGpsSupport(_hasGpsMotionSupport);
    }
    return _stepMotionGate.validationSnapshot;
  }

  void _refreshExperimentalMotion({bool finish = false}) {
    if (_stepMotionGate.experimentalPolicy == null ||
        state.status != RecordingState.active) {
      return;
    }
    _stepMotionGate.resolvePending(
      _clock.now(),
      gpsSupports: _hasGpsMotionSupport,
    );
    if (finish) _stepMotionGate.finishPending();
    final accepted = _stepMotionGate.acceptedSteps;
    final delta = accepted - state.stepCount;
    if (delta > 0) {
      _processingState = _processingState.copyWith(stepCount: accepted);
      _motionTimeline.recordSupportedStep(_clock.now());
      _environmentController.addStepDelta(delta, now: _clock.now());
      _ref.read(iodControllerProvider.notifier).onStepDelta(delta);
    }
    final ledger = _distanceLedger;
    final origin = state.startedAt;
    if (ledger == null || origin == null) return;
    final credits = _nativeDistanceAuthority.drainValidated(
      gate: _stepMotionGate,
      ledger: ledger,
      origin: origin,
      receivedAt: _clock.now(),
    );
    for (final credit in credits) {
      if (credit.meters > 0) _motionTimeline.recordSupportedStep(_clock.now());
      _applyIndoorNativeDistance(
        credit.meters,
        usedNativeDistance: credit.nativeDistance,
      );
    }
  }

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
    weightKg: () => _weightKg,
    cadenceAvailable: () =>
        _ref.read(stepTrackingServiceProvider).isCadenceAvailable,
    syncLiveActivityState: _syncLiveActivityState,
    stopWorkout: stopWorkout,
  );

  RecordingPersistence<WorkoutSessionFinalization> _persistence =
      RecordingPersistence<WorkoutSessionFinalization>();
  DateTime? _stopRequestedAt;
  WorkoutSessionState? _frozenStopState;
  String? _recordingOwnerId;
  bool _pauseCheckpointSaved = false;
  Future<void>? _pauseOperation;
  KeepAliveLink? _recordingKeepAlive;

  final ({DateTime Function() now, Stopwatch Function() stopwatch}) _clock;
  late final Stopwatch _stopwatch = _clock.stopwatch();
  late final Stopwatch _pauseStopwatch = _clock.stopwatch();

  final RecordSpeedWindow _speedWindow = RecordSpeedWindow();
  final RecordOakActivityTimeline _oakTimeline = RecordOakActivityTimeline();
  final RecordStepEpoch _stepEpoch = RecordStepEpoch();
  final RecordGpsTimeline _gpsTimeline = RecordGpsTimeline();
  final RecordGpsEvidence _gpsEvidence = RecordGpsEvidence();
  final RecordGpsDistanceProposal _gpsDistanceProposal =
      const RecordGpsDistanceProposal();
  final RecordMotionTimeline _motionTimeline = RecordMotionTimeline();

  double _weightKg = kMeasurementDefaultFallbackWeightKg;
  WeightProvenance _weightProvenance = WeightProvenance.defaultFallback60kg;
  double? _heightCm;
  String? _gender;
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
  double? get _pedestrianStepMeters {
    if (state.activityType.toLowerCase() == 'walking') {
      final height = _heightCm;
      return height == null
          ? null
          : ResearchWalkingStepLength.pratamaMeters(
              heightMeters: height / 100,
              gender: _gender,
            );
    }
    if (state.activityType.toLowerCase() != 'running') return null;
    return _personalRunningStepMeters ??
        ResearchRunningStepLength.estimateMeters(
          activityType: state.activityType,
          heightCm: _heightCm,
          cadenceSpm: state.currentCadenceSpm,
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
          _pedestrianStepMeters != null);
  MotionCoverageSnapshot? _frozenCoverageSnapshot;
  ({double kg, WeightProvenance provenance})? _frozenWeight;
  // Raw GPS anchor used for distance accumulation only.
  bool get _hasUnallocatableLapJump => _lapTracker.hasUnallocatableLapJump;
  bool _allowOfflineReconstruction = true;
  bool _isStopping = false;
  static const Duration _kRecoveryCooldown = Duration(seconds: 15);
  static const Duration _kPauseAutoStopDelay = Duration(minutes: 15);
  static const Duration _kGpsHealthCheckTick = Duration(seconds: 5);
  static const Duration _kGpsStreamStaleThreshold = Duration(seconds: 5);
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
  static const Duration _kRouteStateSnapshotInterval = Duration(seconds: 5);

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
    addListener((next) {
      final lane = next.status == RecordingState.active
          ? next.recordingSource
          : null;
      final ledger = _distanceLedger;
      final startedAt = next.startedAt;
      if (ledger != null && startedAt != null) {
        final atUs = _clock.now().difference(startedAt).inMicroseconds;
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
    if (weightKg != null &&
        weightKg.isFinite &&
        weightKg > 0 &&
        weightKg <= kMeasurementMaxWeightKg) {
      _weightKg = weightKg;
      _weightProvenance = WeightProvenance.userProfile;
    }
    if (heightCm != null && heightCm > 0) _heightCm = heightCm;
    final normalizedGender = _normalizeGender(gender);
    if (normalizedGender != null) _gender = normalizedGender;

    if ((_heightCm ?? 0) > 0) {
      final stride = computeStrideLength(
        activityType: state.activityType,
        heightCm: _heightCm,
        gender: _gender,
      );
      _processingState = _processingState.copyWith(strideLengthMeters: stride);
    }
  }

  // Public API

  bool hasUnfinishedRecordingForOtherUser(String? userId) =>
      _recordingOwnerId != null &&
      _recordingOwnerId != (userId ?? 'local_user') &&
      state.status != RecordingState.finished &&
      state.status != RecordingState.idle;

  void startWorkout(String activityType, {Position? startupGpsLock}) =>
      _startWorkoutInternal(activityType, startupGpsLock: startupGpsLock);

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

  Future<void> pauseWorkout() => _pauseWorkoutInternal();

  Future<void> resumeWorkout() => _resumeWorkoutInternal();

  Future<void> stopWorkout() => _stopWorkoutInternal();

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

  ({int value, bool available}) _computeCalories({
    double? distanceMeters,
    int? durationSec,
  }) {
    final profile = UserProfile(
      id: 'active-session',
      userId: _ref.read(currentUserIdProvider) ?? 'active-session',
      weightKg: _weightKg,
      heightCm: (_heightCm ?? 170).clamp(50.0, 250.0),
      legacyAge: 0,
      gender: _gender ?? 'male',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
    return _calorieCalculator.calculate(
      profile: profile,
      activityType: state.activityType,
      distanceMeters: distanceMeters ?? state.distanceMeters,
      durationSec: durationSec ?? state.durationSeconds,
      movingDurationSec: state.movingTimeSeconds,
      previousCalories: state.caloriesBurned,
      coverage: _motionAccounting.buildSnapshot(
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
      ),
      requiresGpsTracking: _requiresGpsTracking(state.activityType),
    );
  }

  void _syncLiveActivityState() => _liveActivityPublisher.sync(state);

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

  void _startCalorieTimer() => _timing.startCalorieTimer();
  void _startPauseAutoStopCountdown() => _timing.startPauseAutoStopCountdown();
  void _cancelPauseAutoStopCountdown() =>
      _timing.cancelPauseAutoStopCountdown();
  void _refreshIndoorWatchdog() => _timing.refreshIndoorWatchdog();
  void _startTicker() => _timing.startTicker();

  void _startCheckpointTimer() => _checkpointFeature.start();

  Future<void> _persistCheckpoint({bool force = false}) =>
      _checkpointFeature.persist(force: force);

  WorkoutSessionFinalization _prepareCheckpointSnapshot() {
    _refreshExperimentalMotion();
    final userId = _recordingOwnerId ??=
        _ref.read(currentUserIdProvider) ?? 'local_user';
    _flushRouteBufferToState(force: true);
    return _finalizationComposer.compose(
      state: _processingState,
      userId: userId,
      finishedAt: _clock.now(),
      caloriesBurned: _processingState.caloriesBurned,
      weightKg: _weightKg,
      heightCm: _heightCm,
      gender: _gender,
      weightProvenance: _weightProvenance,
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
    _persistence.seal();
    final sessionId = state.sessionId;
    if (sessionId != null) {
      unawaited(
        _persistence.drained.whenComplete(
          () => LocalDB.unregisterRecording(sessionId),
        ),
      );
    }
    _stopwatch.stop();
    _pauseStopwatch.stop();
    _timers.cancelAll();
    _subscriptions.dispose();
    unawaited(_environmentController.stop());
    _recordingCoordinator.dispose();
    super.dispose();
  }
}
