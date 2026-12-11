import 'dart:async';
import 'dart:collection';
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
import 'package:fitness_exercise_application/features/workout/domain/services/record_lap_tracker.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_remote_session_sync.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_live_activity_publisher.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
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

part 'record_gps_log_part.dart';
part 'record_environment_part.dart';
part 'record_runtime_reset_part.dart';
part 'record_sensor_lifecycle_part.dart';
part 'record_session_lifecycle_part.dart';
part 'record_checkpoint_part.dart';
part 'record_timing_part.dart';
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

final recordStepObservationPolicyProvider =
    Provider<RecordStepObservationPolicy>(
      (ref) => const DefaultRecordStepObservationPolicy(),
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
  final WorkoutSessionLifecyclePort _sessionLifecycle;
  final WorkoutSensorBootstrapper _sensorBootstrapper =
      const WorkoutSensorBootstrapper();
  final WorkoutSensorPort _sensorController;
  final RecordCheckpointStore _checkpointStore;
  final RecordRemoteSessionSync _remoteSessionSync;
  final RecordDistanceStateReducer _distanceStateReducer;
  final WorkoutEnvironmentController _environmentController;
  final WorkoutSessionStarter _sessionStarter = const WorkoutSessionStarter();
  final RecordLapProcessor _lapTracker;
  final RecordCalorieCalculator _calorieCalculator;
  final RecordGpsObservationPolicy _gpsObservationPolicy;
  final RecordStepObservationPolicy _stepObservationPolicy;

  // Subscriptions
  StreamSubscription<Position>? _locationSub;
  StreamSubscription<dynamic>? _stepSub;
  StreamSubscription<MotionSensorObservation>? _motionSub;
  late final _stepMotionGate = StepMotionGate(
    experimentalPolicy: _ref.read(experimentalMotionPolicyProvider),
  );
  DateTime? _lastMotionCapture;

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
      _lastStepTime = _clock.now();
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
      if (credit.meters > 0) _lastStepTime = _clock.now();
      _applyIndoorNativeDistance(
        credit.meters,
        usedNativeDistance: credit.nativeDistance,
      );
    }
  }

  // Timers
  Timer? _uiTicker;
  Timer? _indoorDistanceTimer;
  Timer? _calorieTimer;
  Timer? _pauseAutoStopTimer;
  Timer? _gpsHealthTimer;
  Timer? _checkpointTimer;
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

  final _speedSamples = Queue<double>();
  static const int _speedWindowSize = 12;

  double _weightKg = kMeasurementDefaultFallbackWeightKg;
  WeightProvenance _weightProvenance = WeightProvenance.defaultFallback60kg;
  double? _heightCm;
  String? _gender;
  DateTime? _lastAcceptedPositionTime;
  DateTime? _stationaryDistanceFixAt;
  final GpsRawSignalContinuity _rawSignalContinuity = GpsRawSignalContinuity(
    gapThresholdSec: WorkoutTrackingEngine.kStaleSignalGapThresholdSec,
  );
  DateTime? _lastStepTime;
  DateTime? _lastOakActivityAt;
  DateTime? _oakQuietSince;
  DateTime? _resumedAt;
  StepSensorSource _stepSource = StepSensorSource.unknown;
  final _motionAccounting = WorkoutMotionAccounting();
  final _nativeDistanceAuthority = NativeStepDistanceAuthority();
  final _motionDistanceSources = <String, double>{};
  AdaptiveDistanceLedger? _distanceLedger;
  AdaptiveSourceArbiter _sourceArbiter = AdaptiveSourceArbiter(
    activityType: 'running',
  );
  bool _hasNativeDistanceSupport = false;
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
    if (_stepSource != StepSensorSource.androidStepCounter) return null;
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
      (_stepSource == StepSensorSource.iosCoreMotion ||
          _stepSource == StepSensorSource.androidStepCounter) &&
      (_hasNativeDistanceSupport || _pedestrianStepMeters != null);
  MotionCoverageSnapshot? _frozenCoverageSnapshot;
  ({double kg, WeightProvenance provenance})? _frozenWeight;
  int _lastSessionSteps = 0;
  int _lastObservedActiveSensorSteps = 0;
  int _pausedStepsOffset = 0;
  // Raw GPS anchor used for distance accumulation only.
  LatLng? _distanceAnchorPoint;
  bool get _hasUnallocatableLapJump => _lapTracker.hasUnallocatableLapJump;
  bool _shouldResetGpsAnchorOnResume = false;
  bool _allowOfflineReconstruction = true;
  bool _isStopping = false;
  bool _isRecoveringGpsStream = false;
  DateTime? _lastRecoveryAttemptTime;
  static const Duration _kRecoveryCooldown = Duration(seconds: 15);
  bool _isAwaitingRecoveryEvidence = false;
  String? _pendingRecoveryReason;
  DateTime? _lastGpsEventTime;
  final List<Position> _rawGpsPositions = [];
  StreamingTrajectoryPreprocessor? _streamingPreprocessor;
  int _rawPositionSequence = 0;
  static const Duration _kPauseAutoStopDelay = Duration(minutes: 15);
  static const Duration _kIndoorWatchdogTick = Duration(seconds: 2);
  static const Duration _kStepAutoPause = Duration(seconds: 3);
  static const Duration _kIndoorStallAutoPause = Duration(seconds: 8);
  static const Duration _kGpsHealthCheckTick = Duration(seconds: 5);
  static const Duration _kGpsStreamStaleThreshold = Duration(seconds: 5);
  static const int _kPauseCountdownUiThrottleSec = 10;
  final GpsPipeline _gpsPipeline = GpsPipeline();
  late final RecordGpsDiagnostics _gpsDiagnostics = RecordGpsDiagnostics(
    coordinator: _recordingCoordinator,
    pipeline: _gpsPipeline,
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
      _stepObservationPolicy = _ref.read(recordStepObservationPolicyProvider),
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
          _motionAccounting.observeStepSource(_stepSource);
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

  // GPS updates

  // Step updates
  @visibleForTesting
  void onStep(int sessionSteps) {
    if (state.status == RecordingState.paused) {
      // Collect steps occurred during pause into offset
      if (_lastSessionSteps > 0 && sessionSteps > _lastSessionSteps) {
        _pausedStepsOffset += (sessionSteps - _lastSessionSteps);
      }
      _lastSessionSteps = sessionSteps;
      _processingState = _processingState.copyWith(currentCadenceSpm: 0);
      return;
    }

    if (state.status != RecordingState.active) return;

    if (_lastSessionSteps == 0) {
      _lastSessionSteps = sessionSteps;
    }

    final effectiveSteps = math.max(0, sessionSteps - _pausedStepsOffset);
    final delta = effectiveSteps - _lastObservedActiveSensorSteps;

    _onStepUpdate(
      WorkoutStepUpdate(
        totalSessionSteps: sessionSteps,
        activeSessionSteps: effectiveSteps,
        deltaSteps: math.max(0, delta),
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
    _uiTicker?.cancel();
    _indoorDistanceTimer?.cancel();
    _calorieTimer?.cancel();
    _pauseAutoStopTimer?.cancel();
    _gpsHealthTimer?.cancel();
    _checkpointTimer?.cancel();
    _locationSub?.cancel();
    _stepSub?.cancel();
    _motionSub?.cancel();
    unawaited(_environmentController.stop());
    _recordingCoordinator.dispose();
    super.dispose();
  }
}
