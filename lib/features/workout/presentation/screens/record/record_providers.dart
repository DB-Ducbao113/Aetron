import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_measurement_geometry.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_startup_gps_policy.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_progress.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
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

// One production factory; replay tests may select an existing comparator.
final gpsSmoothingFactoryProvider =
    Provider<GpsSmoothingService Function(String)>(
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
  final Ref _ref;
  final WorkoutRecordingCoordinator _recordingCoordinator;
  final WorkoutTrackingEngine _trackingEngine = const WorkoutTrackingEngine();
  GpsSmoothingService _gpsSmoothingService = GpsSmoothingService();
  final WorkoutSessionFinalizer _sessionFinalizer =
      const WorkoutSessionFinalizer();
  final WorkoutSessionLifecycle _sessionLifecycle =
      const WorkoutSessionLifecycle();
  final WorkoutSensorBootstrapper _sensorBootstrapper =
      const WorkoutSensorBootstrapper();
  final WorkoutSensorController _sensorController =
      const WorkoutSensorController();
  final WorkoutEnvironmentController _environmentController =
      WorkoutEnvironmentController();
  final WorkoutSessionStarter _sessionStarter = const WorkoutSessionStarter();

  // Subscriptions
  StreamSubscription<Position>? _locationSub;
  int _gpsAcquisitionGeneration = 0;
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

  Map<String, Object?> get _motionValidationSnapshot =>
      _stepMotionGate.validationSnapshot;

  void _refreshDefaultMotion() {
    if (_stepMotionGate.experimentalPolicy != null ||
        state.status != RecordingState.active) {
      return;
    }
    final previousAccepted = _stepMotionGate.acceptedSteps;
    _stepMotionGate.reconcileGpsSupport(_hasGpsMotionSupport);
    final resolved = _stepMotionGate.acceptedSteps - previousAccepted;
    if (resolved <= 0) return;
    state = state.copyWith(stepCount: state.stepCount + resolved);
    _lastStepTime = _clock.now();
    _environmentController.addStepDelta(resolved, now: _clock.now());
    _ref.read(iodControllerProvider.notifier).onStepDelta(resolved);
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
      state = state.copyWith(stepCount: accepted);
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
        sourceKey: credit.sourceKey,
      );
    }
  }

  // Timers
  Timer? _uiTicker;
  int _gpsTimerGeneration = 0;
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
  FieldTrialSetup? _nextFieldTrial;
  FieldTrialJournal? _fieldTrial;

  void prepareFieldTrial(FieldTrialSetup setup) {
    if (kFieldBenchmarkMode) _nextFieldTrial = setup;
  }

  bool markFieldEnvironment(GroundTruthEnvironment environment) {
    final trial = _fieldTrial;
    if (trial == null ||
        state.status != RecordingState.active ||
        trial.workoutId != state.sessionId ||
        _recordingOwnerId != _ref.read(currentUserIdProvider)) {
      return false;
    }
    final at = _clock.now();
    trial.markGroundTruth(environment.code, at);
    final iod = _ref.read(iodControllerProvider);
    if (iod.isRecording && iod.sessionId == trial.workoutId) {
      unawaited(
        _ref
            .read(iodControllerProvider.notifier)
            .markGroundTruth(environment, markedAt: at),
      );
    }
    return true;
  }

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
  final _nativeDistanceAuthority = NativeStepDistanceAuthority(
    retainActiveCaptureForLedger: true,
  );
  final _motionDistanceSources = <String, double>{};
  AdaptiveDistanceLedger? _distanceLedger;
  AdaptiveSourceArbiter _sourceArbiter = AdaptiveSourceArbiter(
    activityType: 'running',
  );
  bool _hasNativeDistanceSupport = false;
  GuidedRunProgress? _guidedRun;

  GuidedRunSnapshot? get guidedRunSnapshot {
    _guidedRun?.advance(_stopwatch.elapsedMicroseconds);
    return _guidedRun?.snapshot;
  }

  void skipGuidedRunStep() {
    if (state.status != RecordingState.active &&
        state.status != RecordingState.paused) {
      return;
    }
    _guidedRun?.skip(_stopwatch.elapsedMicroseconds);
    state = state.copyWith(elapsedActiveMs: _stopwatch.elapsedMilliseconds);
  }

  double? get _walkingStepMeters {
    final height = _heightCm;
    return height == null
        ? null
        : ResearchWalkingStepLength.pratamaMeters(
            heightMeters: height / 100,
            gender: _gender,
          );
  }

  String get _stepEstimateSourceKey {
    final platform = _stepSource == StepSensorSource.iosCoreMotion
        ? 'ios'
        : 'android';
    return state.activityType.toLowerCase() == 'walking'
        ? '${platform}_pratama_population_estimate'
        : _personalRunningStepMeters != null
        ? '${platform}_personally_calibrated_running_estimate'
        : '${platform}_rbds_height_cadence_running_development_estimate';
  }

  StepDistanceEstimate? _estimateGuidedStepDistance(
    DateTime start,
    DateTime end,
    int steps,
  ) {
    final progress = _guidedRun;
    if (progress == null || steps < 0) return null;
    final elapsed = _stopwatch.elapsedMicroseconds;
    progress.advance(elapsed);
    final interval = _motionAccounting.activeCaptureInterval(
      start,
      end,
      _clock.now(),
      elapsedActiveUs: elapsed,
    );
    if (interval == null) return null;
    final walking = progress.walkingDuring(interval.startUs, interval.endUs);
    if (walking == null) return null;
    final stride = walking ? _walkingStepMeters : _pedestrianStepMeters;
    if (stride == null || !stride.isFinite || stride <= 0) return null;
    final platform = _stepSource == StepSensorSource.iosCoreMotion
        ? 'ios'
        : 'android';
    return (
      meters: steps * stride,
      sourceKey: walking
          ? '${platform}_guided_walk_pratama_population_estimate'
          : _stepEstimateSourceKey,
    );
  }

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
      (_hasNativeDistanceSupport || _pedestrianStepMeters != null ||
          (_guidedRun != null && _walkingStepMeters != null));
  MotionCoverageSnapshot? _frozenCoverageSnapshot;
  ({double kg, WeightProvenance provenance})? _frozenWeight;
  int _lastSessionSteps = 0;
  int _lastObservedActiveSensorSteps = 0;
  int _pausedStepsOffset = 0;
  // Raw GPS anchor used for distance accumulation only.
  LatLng? _distanceAnchorPoint;
  int _lastSplitElapsedSec = 0;
  double _lastSplitDistanceMeters = 0;
  int _nextLapIndex = 1;
  bool _hasUnallocatableLapJump = false;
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
  DateTime? _lastRouteSnapshotTime;
  static const Duration _kRouteStateSnapshotInterval = Duration(seconds: 5);
  static const int _kMaxGpsDebugEntries = 80;

  WorkoutSessionNotifier(this._ref)
    : _clock = _ref.read(workoutRecordingClockProvider),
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
      final trial = _fieldTrial;
      if (trial != null && trial.workoutId == next.sessionId) {
        trial.observe(
          at: _clock.now(),
          status: next.status.name,
          environment: next.environmentHint,
          source: next.status == RecordingState.active
              ? next.recordingSource
              : 'inactive',
        );
      }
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
        if (_stepMotionGate.experimentalPolicy == null) {
          _stepMotionGate.clearObservationWindow();
          _lastMotionCapture = null;
        }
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
    state = state.copyWith(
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
      state = state.copyWith(strideLengthMeters: stride);
    }
  }

  // Public API

  bool hasUnfinishedRecordingForOtherUser(String? userId) =>
      _recordingOwnerId != null &&
      _recordingOwnerId != (userId ?? 'local_user') &&
      state.status != RecordingState.finished &&
      state.status != RecordingState.idle;

  void startWorkout(String activityType, {
    Position? startupGpsLock,
    StructuredRunningProgram? guidedProgram,
  }) {
    if (state.status == RecordingState.active ||
        state.status == RecordingState.paused ||
        state.status == RecordingState.stopping ||
        state.status == RecordingState.error ||
        state.status == RecordingState.initializing) {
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
    _resetRuntimeTrackingState();
    if (activityType.toLowerCase() == 'running' && guidedProgram != null) {
      _guidedRun = GuidedRunProgress(guidedProgram);
    }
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
    if (kFieldBenchmarkMode) {
      _fieldTrial = FieldTrialJournal(
        workoutId: sessionId,
        ownerId: _recordingOwnerId!,
        activity: activityType,
        startedAt: startPlan.startedAt,
        setup: _nextFieldTrial ?? const FieldTrialSetup(),
      );
      _nextFieldTrial = null;
    }
    LocalDB.registerRecording(sessionId);
    if (kEnableTrajectoryPreprocessing ||
        kEnableTrajectoryPreprocessingShadowMode) {
      _streamingPreprocessor =
          TrajectoryPreprocessor.forActivity(
            activityType,
            debugLocationMode: kDebugLocationMode,
          ).createStreamingSession(
            enableQualityGate: kEnableGpsQualityGate,
            enableShadowMode: kEnableGpsQualityGateShadowMode,
          );
    }
    startupGpsLock = const RecordStartupGpsPolicy().admit(
      candidate: startupGpsLock,
      startedAt: startPlan.startedAt,
      activityType: activityType,
      trackingEngine: _trackingEngine,
    );
    final startupLockPoint = startupGpsLock == null
        ? null
        : LatLng(startupGpsLock.latitude, startupGpsLock.longitude);

    state = _sessionLifecycle.createInitializingState(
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
      _distanceAnchorPoint = startupLockPoint;
      _lastAcceptedPositionTime = startupGpsLock?.timestamp;
      state = state.copyWith(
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
    // 1. Immediately start stopwatch, UI ticker, calorie and checkpoint timers synchronously
    // so the duration and HUD live metrics are guaranteed to run right away from second 0.
    _stopwatch.reset();
    _stopwatch.start();
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _startTicker();
    _startCalorieTimer();
    _startCheckpointTimer();

    state = _sessionLifecycle
        .activate(current: state, recordingSource: startPlan.recordingSource)
        .copyWith(
          elapsedActiveMs: 0,
          liveCaloriesAvailable:
              UserProfile.compendiumDistanceMet(activityType: activityType) ==
              null,
        );
    if (startupGpsLock != null && startupLockPoint != null) {
      _rawSignalContinuity.observe(startupGpsLock.timestamp);
      _rawSignalContinuity.acknowledgeRouteAnchor();
      _gpsPipeline.seedRoute(startupLockPoint);
      _recordingCoordinator.bufferRawGpsPoint(
        startupGpsLock,
        workoutId: startPlan.sessionId,
        deviceSource: 'startup_gps_lock',
        receivedAt: startupGpsReceipt(startupGpsLock) ?? startPlan.startedAt,
      );
      _rawGpsPositions.add(startupGpsLock);
      _motionAccounting.recordGpsAnchor(
        startupGpsLock.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        energyClockRunning:
            state.status == RecordingState.active && _stopwatch.isRunning,
      );
      _observeGpsMeasurement(startupGpsLock, valid: true);
    }
    _syncLiveActivityState();

    debugPrint(
      '[Workout] startWorkout $activityType — stride=${stride.toStringAsFixed(2)}m startupLock=${startupLockPoint != null}',
    );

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
          if (state.status == RecordingState.active &&
              !sample.timestamp.isBefore(_resumedAt ?? state.startedAt!)) {
            _stepMotionGate.observe(sample);
          }
        },
      );
      _ref
          .read(iodControllerProvider.notifier)
          .startSession(startPlan.sessionId, ruleBasedWorkout: true);
    }
  }

  void onUserDraggedMap() {
    if (!state.followUser) return;
    state = state.copyWith(followUser: false);
  }

  bool requestRecenter() {
    if (state.currentLatLng == null && state.initialPosition == null) {
      return false;
    }
    state = state.copyWith(
      followUser: true,
      recenterRequestId: state.recenterRequestId + 1,
    );
    return true;
  }

  Future<void> _initServicesInBackground(
    WorkoutSessionStartPlan startPlan,
  ) async {
    final sessionId = state.sessionId;
    final generation = ++_gpsAcquisitionGeneration;
    bool owns() => mounted && state.sessionId == sessionId &&
        state.status == RecordingState.active && generation == _gpsAcquisitionGeneration;
    if (!owns()) return;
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
        if (!owns()) return;
        if (mounted) {
          state = _sessionStarter.applyGpsBootstrap(state);
        }
        unawaited(_startGpsBackground(startPlan.activityType, acquisitionGeneration: generation));
      } else if (mounted) {
        try {
          await _environmentController.stop();
        } catch (_) {}
        final locationService = _ref.read(locationTrackingServiceProvider);
        final lastKnown = await _sensorController.getLastKnownPosition(
          locationService,
        );
        final seededState = lastKnown == null || !locationService.isFreshStartupLock(
          lastKnown, activityType: startPlan.activityType, now: _clock.now(),
        )
            ? state
            : _sensorBootstrapper.applyLastKnownPosition(
                current: state,
                latitude: lastKnown.latitude,
                longitude: lastKnown.longitude,
              );
        state = _sessionStarter.applyIndoorBootstrap(seededState);
        _refreshIndoorWatchdog();
      }
      if (!owns()) return;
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

  Future<void> _startGpsBackground(String activityType, {int? acquisitionGeneration}) async {
    final sessionId = state.sessionId;
    final generation = acquisitionGeneration ?? ++_gpsAcquisitionGeneration;
    bool owns() => mounted && state.sessionId == sessionId &&
        state.status == RecordingState.active && generation == _gpsAcquisitionGeneration;
    if (!owns()) return;
    debugPrint('[Workout] GPS startup begin at ${_clock.now()}');
    final locationService = _ref.read(locationTrackingServiceProvider);

    try {
      final lastKnown = await _sensorController.getLastKnownPosition(
        locationService,
      );
      if (!owns()) return;
      if (lastKnown != null && locationService.isFreshStartupLock(
            lastKnown, activityType: activityType, now: _clock.now(),
          ) &&
          mounted &&
          state.initialPosition == null &&
          state.routePoints.isEmpty) {
        state = _sensorBootstrapper.applyLastKnownPosition(
          current: state,
          latitude: lastKnown.latitude,
          longitude: lastKnown.longitude,
        );
      }
      await _locationSub?.cancel();
      if (!owns()) return;
      final subscription = await _sensorController.startGpsTracking(
        locationService: locationService,
        activityType: activityType,
        onPosition: (position) { if (owns()) _onPosition(position); },
        onError: (error, stackTrace) {
          if (!owns()) return;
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
          if (!owns()) return;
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
      if (!owns()) {
        await subscription.cancel();
        // A newer acquisition owns its native source independently.
        return;
      }
      _locationSub = subscription;
      _lastGpsEventTime = _clock.now();
      _startGpsHealthWatchdog(activityType);
      debugPrint(
        '[Workout] GPS position subscription started (Algorithm: ${_gpsSmoothingService.algorithmName})',
      );
    } catch (e) {
      if (!owns()) return;
      debugPrint('[Workout] GPS error: $e');
      if (mounted) {
        state = _sensorBootstrapper.applyGpsStartupFailure(
          state,
          e.toString().replaceAll('Exception: ', ''),
        );
        if (!LocationTrackingService.isAccessFailure(e)) {
          _lastGpsEventTime = _clock.now();
          _startGpsHealthWatchdog(activityType);
        }
        _reconcileDistanceSource();
        _refreshIndoorWatchdog();
        _startCalorieTimer();
      }
    }
  }

  void _startGpsHealthWatchdog(String activityType) {
    _gpsHealthTimer?.cancel();
    _gpsHealthTimer = Timer.periodic(_kGpsHealthCheckTick, (_) {
      if (!mounted || state.status != RecordingState.active) return;
      if (!_requiresGpsTracking(state.activityType)) return;

      final lastGpsEventTime = _lastGpsEventTime;
      if (lastGpsEventTime == null) return;
      final silence = _clock.now().difference(lastGpsEventTime);
      if (silence < _kGpsStreamStaleThreshold) return;

      if (!state.isGpsSignalWeak) {
        final fallbackGapMarker =
            state.currentLatLng ??
            (state.routePoints.isNotEmpty ? state.routePoints.last : null);
        state = state.copyWith(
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
          _clock.now().difference(lastAttempt) < _kRecoveryCooldown) {
        debugPrint(
          '[Workout] GPS recovery on cooldown (${silence.inSeconds}s stalled, '
          'cooldown ${_kRecoveryCooldown.inSeconds}s)',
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
    if (state.status != RecordingState.active) return;

    final now = _clock.now();
    final lastAttempt = _lastRecoveryAttemptTime;
    if (lastAttempt != null &&
        now.difference(lastAttempt) < _kRecoveryCooldown) {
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
      Position? rescuePosition;
      try {
        rescuePosition = await locationService.getCurrentPositionWithTimeout(
          timeout: const Duration(seconds: 4),
        );
      } on TimeoutException {
        // The one-shot read is optional. Continue with stream replacement.
      }
      if (!mounted || state.status != RecordingState.active || _isStopping) {
        return;
      }
      if (rescuePosition != null) {
        final fixTime = rescuePosition.timestamp;
        final age = _clock.now().difference(fixTime);
        final isRecent =
            !age.isNegative && age <= AdaptiveSourceArbiter.gpsFreshness;
        final isAfterWorkoutStart =
            state.startedAt == null || !fixTime.isBefore(state.startedAt!);
        final isChronological =
            _rawSignalContinuity.lastRawFixTimestamp == null ||
            fixTime.isAfter(_rawSignalContinuity.lastRawFixTimestamp!);

        if (isRecent && isAfterWorkoutStart && isChronological) {
          _onPosition(rescuePosition);
        } else {
          debugPrint(
            '[Workout] ignored stale rescue position: timestamp=$fixTime, age=${age.inSeconds}s',
          );
        }
      }

      await _locationSub?.cancel();
      _locationSub = null;
      if (!mounted || state.status != RecordingState.active || _isStopping) {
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
      if (LocationTrackingService.isAccessFailure(e)) {
        _gpsHealthTimer?.cancel();
      }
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
    if (state.activityType.toLowerCase() == 'cycling') return;
    final sessionId = state.sessionId;
    bool ownsRecording() =>
        mounted &&
        state.sessionId == sessionId &&
        (state.status == RecordingState.active ||
            state.status == RecordingState.paused);
    debugPrint('[Workout] pedometer startup begin at ${_clock.now()}');
    try {
      final stepService = _ref.read(stepTrackingServiceProvider);
      await _stepSub?.cancel();
      if (!ownsRecording()) return;
      final subscription = await _sensorController.startWorkoutStepTracking(
        stepService: stepService,
        activityType: state.activityType,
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
        state = _sensorBootstrapper.applyStepStartupFailure(
          state,
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  // Session control

  Future<void> pauseWorkout() async {
    if (state.status != RecordingState.active || _isStopping) return;
    final pendingSteps = _ref
        .read(stepTrackingServiceProvider)
        .flushPendingWalkingSteps();
    if (pendingSteps != null) {
      await pendingSteps;
      if (!mounted || state.status != RecordingState.active || _isStopping) {
        return;
      }
    }
    _refreshDefaultMotion();
    _refreshExperimentalMotion(finish: true);
    _allowOfflineReconstruction = false;
    _flushRouteBufferToState(force: true);
    _stopwatch.stop();
    _guidedRun?.advance(_stopwatch.elapsedMicroseconds);
    _pauseStopwatch.start();
    _nativeDistanceAuthority.changeLane(null, _clock.now());
    _stepMotionGate.clearObservationWindow();
    _lastMotionCapture = null;
    _sourceArbiter.reset();
    _motionAccounting.clearStationaryAnchor();
    _uiTicker?.cancel();
    _indoorDistanceTimer?.cancel();
    _calorieTimer?.cancel();
    _gpsHealthTimer?.cancel();
    _checkpointTimer?.cancel();
    _checkpointTimer = null;
    state = _sessionLifecycle
        .pause(
          current: state.copyWith(
            elapsedActiveMs: _stopwatch.elapsedMilliseconds,
            durationSeconds: math.max(
              state.durationSeconds,
              _stopwatch.elapsed.inSeconds,
            ),
          ),
          pauseAutoStopRemainingSeconds: _kPauseAutoStopDelay.inSeconds,
        )
        .copyWith(currentCadenceSpm: 0);
    _gpsAcquisitionGeneration++;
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
      if (mounted && state.status == RecordingState.paused) {
        _syncLiveActivityState();
        _startPauseAutoStopCountdown();
      }
    }
  }

  Future<void> resumeWorkout() async {
    if (state.status != RecordingState.paused || _isStopping) return;
    await _pauseOperation;
    if (!mounted || state.status != RecordingState.paused || _isStopping) {
      return;
    }
    _cancelPauseAutoStopCountdown();
    _nativeDistanceAuthority.resume(_clock.now());
    _stepMotionGate.clearObservationWindow();
    _lastMotionCapture = null;
    final stepService = _ref.read(stepTrackingServiceProvider);
    _sensorController.resumeStepTracking(stepService);
    _speedSamples.clear();
    _stationaryDistanceFixAt = null;
    _motionAccounting.clearStationaryAnchor();
    _shouldResetGpsAnchorOnResume = true;
    _streamingPreprocessor?.reset();
    _gpsSmoothingService.reset();
    _lastGpsEventTime = _clock.now();
    _startTicker();
    _startCalorieTimer();
    _startCheckpointTimer();
    _resumedAt = _clock.now();
    _lastOakActivityAt = _oakQuietSince = null;
    state = _sessionLifecycle.resume(state);
    // The ledger must open the active epoch before its duration clock runs.
    _pauseStopwatch.stop();
    _stopwatch.start();
    if (_requiresGpsTracking(state.activityType)) {
      unawaited(_startGpsBackground(state.activityType));
    }
    _refreshIndoorWatchdog();
    _syncLiveActivityState();
  }

  Future<void> stopWorkout() async {
    if (_isStopping) {
      debugPrint('[Workout] stopWorkout ignored — stop already in progress');
      return;
    }
    if (state.status != RecordingState.active &&
        state.status != RecordingState.paused &&
        state.status != RecordingState.error) {
      return;
    }
    _isStopping = true;
    // Keep a terminal attempt (and failed retry data) alive even if the route
    // rebuilds. Active tracking itself must not be pinned across sign-out.
    _recordingKeepAlive ??= _ref.keepAlive();

    try {
      if (_frozenStopState == null && state.status == RecordingState.active) {
        final pendingSteps = _ref
            .read(stepTrackingServiceProvider)
            .flushPendingWalkingSteps();
        if (pendingSteps != null) await pendingSteps;
      }
      if (_frozenStopState == null) {
        _refreshDefaultMotion();
        _refreshExperimentalMotion(finish: true);
      }
      _persistence.seal();
      if (_frozenStopState == null) {
        _stopwatch.stop();
        _guidedRun?.advance(_stopwatch.elapsedMicroseconds);
        _pauseStopwatch.stop();
        _motionAccounting.clearStationaryAnchor();
        _checkpointTimer?.cancel();
        _uiTicker?.cancel();
        _flushRouteBufferToState(force: true);
        _cancelPauseAutoStopCountdown();
        final finalDurationSec = math.max(
          state.durationSeconds,
          _stopwatch.elapsed.inSeconds,
        );
        final finalSplits = _finalizeLapSplits(
          totalDistanceMeters: state.distanceMeters,
          finalDurationSec: finalDurationSec,
        );
        _frozenWeight = (kg: _weightKg, provenance: _weightProvenance);
        state = _sessionLifecycle.stopping(
          state.copyWith(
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
        _frozenStopState = state;
        // Pause shutdown may still be running; do not race sensor operations.
        await _pauseOperation;
        try {
          await _shutdownTrackingInfrastructure();
        } catch (error, stack) {
          debugPrint('[Workout] Error shutting down tracking: $error\n$stack');
        }
        try {
          final iod = _ref.read(iodControllerProvider.notifier);
          final iodState = _ref.read(iodControllerProvider);
          iod.stopSession();
          if (_fieldTrial != null && iodState.sessionId == state.sessionId) {
            await iod.drained;
            _fieldTrial?.recordIodOutcome(
              samples: iodState.totalSamplesCount,
              writeFailed: iod.writeFailed,
            );
          }
        } catch (error, stack) {
          debugPrint('[Workout] Error stopping IOD: $error\n$stack');
        }
      } else {
        state = _sessionLifecycle.stopping(_frozenStopState!);
      }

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
          rawGpsPositions: List<Position>.unmodifiable(_rawGpsPositions),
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

      // 1. Wait for every accepted checkpoint to settle before writing the
      // immutable final session. A write failure must not mean "finished".
      final repo = _ref.read(workoutRepositoryProvider);
      await _recordingCoordinator.drainLocalWrites();
      await _persistence.saveFinal(
        (pending) => repo.cacheSessionLocal(pending.session, isSynced: false),
      );
      await _fieldTrial?.finish(at: _stopRequestedAt!);
      LocalDB.unregisterRecording(finalization.sessionId);

      try {
        _ref
            .read(workoutListProvider.notifier)
            .insertLocalSession(finalization.session);
      } catch (error, stack) {
        // History presentation is not the durability acknowledgement.
        debugPrint('[Workout] History refresh failed: $error\n$stack');
      }

      // 2. IMMEDIATELY transition state to finished so UI navigates to Summary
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
              distanceMeters: finalization.session.distanceKm * 1000,
              elapsedActiveMs: frozen.elapsedActiveMs,
              durationSeconds: finalization.session.durationSec,
              movingTimeSeconds: finalization.session.movingTimeSec,
              liveCaloriesAvailable: finalization.caloriesAvailable,
              stepCount: finalization.session.steps,
              lapSplits: finalization.session.lapSplits,
              finalRouteMatchMetricsJson:
                  finalization.session.routeMatchMetricsJson,
            );
        state = endedState;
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

      // 3. Asynchronously synchronize remotely in the background without blocking UI
      unawaited(
        _syncSessionRemoteInBackground(
          finalization: finalization,
          resolvedUserId: finalization.session.userId,
          repo: repo,
        ).catchError((Object error, StackTrace stack) {
          debugPrint('[Workout] Background sync failed: $error\n$stack');
        }),
      );
      _recordingKeepAlive?.close();
      _recordingKeepAlive = null;
    } catch (e, stack) {
      debugPrint('[Workout] Error stopping workout: $e\n$stack');
      // The frozen finalization stays in memory for an idempotent retry. It
      // is not a durable save and must never trigger summary navigation.
      if (mounted && state.status != RecordingState.finished) {
        state = state.copyWith(
          status: RecordingState.error,
          errorMessage: 'recording_save_failed',
        );
      }
    } finally {
      _isStopping = false;
    }
  }

  Future<void> _syncSessionRemoteInBackground({
    required WorkoutSessionFinalization finalization,
    required String resolvedUserId,
    required WorkoutRepository repo,
  }) async {
    // On mobile, the immutable final workout and its raw observations are
    // already committed to Isar. Hand off to the repository's durable sync
    // pass; it does not depend on this auto-disposed Record provider or its
    // transient buffers surviving navigation to Summary.
    if (!kIsWeb) {
      if (resolvedUserId != 'local_user') {
        await _retryRemoteSync(repo);
      }
      return;
    }

    // Web has no Isar outbox. Preserve the existing web finalization path.
    bool savedRemotely = false;
    if (resolvedUserId != 'local_user') {
      try {
        await repo
            .saveSessionRemote(finalization.session)
            .timeout(const Duration(seconds: 10));
        savedRemotely = true;
        debugPrint('[Workout] Remote session save succeeded in background');
      } catch (e) {
        // Common real causes worth grepping for in the log:
        //  - 'invalid input syntax for type uuid'  -> bad session id
        //  - 'row-level security policy'           -> user_id != auth.uid()
        //  - TimeoutException                      -> slow network (retried by
        //                                             syncPendingData later)
        debugPrint(
          '[Workout] Remote session save failed or timed out for '
          '${finalization.sessionId}: $e',
        );
      }
    } else {
      // No authenticated user (or a session id that the server would reject):
      // the row stays in the local cache and will be pushed by syncPendingData()
      // once a real user signs in. Without a real auth uid Postgres RLS would
      // reject the insert anyway (auth.uid() must equal user_id).
      debugPrint(
        '[Workout] Session kept local only — no authenticated user '
        '(userId=$resolvedUserId, session=${finalization.sessionId}). '
        'It is NOT in Supabase yet and will sync on next sign-in.',
      );
    }

    if (savedRemotely) {
      try {
        _recordingCoordinator.markRemoteWorkoutShellReady();
        final drained = await _recordingCoordinator
            .flushForFinalization(finalization.sessionId)
            .timeout(const Duration(seconds: 15));
        if (!drained) {
          throw StateError('Raw workout upload still pending');
        }
        // saveSession already persisted the final filtered route and client
        // artifact. Don't send a live snapshot after finalization.
        await _recordingCoordinator.enqueueProcessingForSession(
          finalization.session,
        );
        await _recordingCoordinator.enqueueRouteCorrectionForSession(
          finalization.session,
        );
        await repo.cacheSessionLocal(finalization.session, isSynced: true);
        if (mounted) _ref.invalidate(workoutListProvider);
        return;
      } catch (e) {
        debugPrint('[Workout] Finalization upload/queue pending: $e');
      }
    }

    // Leave local session unsynced until raw upload and job enqueue succeed.
    // The normal sync pass retries the same UUID and idempotent raw records.
    if (resolvedUserId != 'local_user') unawaited(_retryRemoteSync(repo));
  }

  /// Best-effort retry of every session still waiting in the local cache.
  /// [WorkoutRepositoryImpl.syncPendingData] skips unauthorised users, so this
  /// is a no-op when nobody is signed in.
  Future<void> _retryRemoteSync(WorkoutRepository repo) async {
    try {
      await repo.syncPendingData();
      debugPrint('[Workout] Pending-session sync pass ended');
      if (mounted) _ref.invalidate(workoutListProvider);
    } catch (e) {
      debugPrint('[Workout] Pending-session retry sync failed: $e');
    }
  }

  Future<void> _shutdownTrackingInfrastructure() async {
    final locationService = _ref.read(locationTrackingServiceProvider);
    final stepService = _ref.read(stepTrackingServiceProvider);

    _stopwatch.stop();
    _pauseStopwatch.stop();
    _uiTicker?.cancel();
    _indoorDistanceTimer?.cancel();
    _calorieTimer?.cancel();
    _gpsHealthTimer?.cancel();
    _checkpointTimer?.cancel();
    _uiTicker = null;
    _indoorDistanceTimer = null;
    _calorieTimer = null;
    _gpsHealthTimer = null;
    _checkpointTimer = null;

    await _sensorController.stopGpsTracking(
      locationService: locationService,
      subscription: _locationSub,
    );
    _locationSub = null;

    await _sensorController.stopStepTracking(
      stepService: stepService,
      subscription: _stepSub,
    );
    _stepSub = null;

    await _environmentController.stop();
  }

  void _resetRuntimeTrackingState() {
    _guidedRun = null;
    _fieldTrial = null;
    _persistence = RecordingPersistence<WorkoutSessionFinalization>();
    _stopRequestedAt = null;
    _frozenStopState = null;
    _recordingOwnerId = null;
    _pauseCheckpointSaved = false;
    _pauseOperation = null;
    _allowOfflineReconstruction = true;
    _gpsPipeline.reset();
    _lastRouteSnapshotTime = null;
    _speedSamples.clear();
    _lastAcceptedPositionTime = null;
    _stationaryDistanceFixAt = null;
    _motionAccounting.clearStationaryAnchor();
    _rawSignalContinuity.reset();
    _lastStepTime = null;
    _lastOakActivityAt = _oakQuietSince = null;
    _resumedAt = null;
    _stepSource = StepSensorSource.unknown;
    _motionAccounting.reset();
    _stepMotionGate.reset();
    _lastMotionCapture = null;
    _nativeDistanceAuthority.reset();
    _motionDistanceSources.clear();
    _distanceLedger = null;
    _hasNativeDistanceSupport = false;
    _motionDistanceSources.clear();
    _frozenCoverageSnapshot = null;
    _frozenWeight = null;
    _pauseStopwatch.stop();
    _pauseStopwatch.reset();
    _lastSessionSteps = 0;
    _lastObservedActiveSensorSteps = 0;
    _pausedStepsOffset = 0;
    _lastGpsEventTime = null;
    _distanceAnchorPoint = null;
    _recordingCoordinator.reset();
    _rawGpsPositions.clear();
    _lastSplitElapsedSec = 0;
    _lastSplitDistanceMeters = 0;
    _nextLapIndex = 1;
    _hasUnallocatableLapJump = false;
    _shouldResetGpsAnchorOnResume = false;
    _isStopping = false;
    _isRecoveringGpsStream = false;
    _isAwaitingRecoveryEvidence = false;
    _pendingRecoveryReason = null;
    _lastRecoveryAttemptTime = null;
    _gpsSmoothingService.reset();
    _streamingPreprocessor?.reset();
    _streamingPreprocessor = null;
    _rawPositionSequence = 0;
  }

  // Calories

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
    final activeDistanceMeters = distanceMeters ?? state.distanceMeters;
    final coverage = _motionAccounting.buildSnapshot(
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
    );
    final partition = coverage.partition();
    final ownedMovingMs =
        coverage.matchesGpsDistanceKm(activeDistanceMeters / 1000.0) &&
            partition.conflictingOverlapUs == 0 &&
            partition.supportedMovingMs > 0
        ? partition.supportedMovingMs
        : null;
    final capture =
        _distanceLedger == null ||
            _weightProvenance != WeightProvenance.userProfile
        ? null
        : coverage.captureGpsEnergySupport;
    final partialSupport =
        coverage.partialGpsEnergySupport ??
        (capture == null
            ? null
            : (
                distanceMeters: capture.distanceMeters,
                movingMs: capture.movingMs,
              ));
    final partialGpsCalories =
        ownedMovingMs == null &&
        partialSupport != null &&
        state.stepDistanceMeters == 0 &&
        state.gpsDistanceMeters > 0 &&
        partition.conflictingOverlapUs == 0 &&
        coverage.movingIntervalsBySource.length == 1 &&
        coverage.movingIntervalsBySource.containsKey(
          MovingSupportSource.gpsAcceptedEdgeTicks,
        ) &&
        partialSupport.movingMs <= partition.supportedMovingMs;
    final calculation = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
      profile: profile,
      activityType: state.activityType,
      distanceMeters: partialGpsCalories
          ? partialSupport.distanceMeters
          : activeDistanceMeters,
      durationSec: durationSec ?? state.durationSeconds,
      movingDurationSec: state.movingTimeSeconds,
      elapsedActiveMs: partition.elapsedActiveMs,
      supportedMovingMs: partialGpsCalories
          ? partialSupport.movingMs
          : ownedMovingMs,
    );
    final available =
        UserProfile.compendiumDistanceMet(activityType: state.activityType) ==
            null ||
        ownedMovingMs != null ||
        (partialGpsCalories &&
            calculation.metCode != null &&
            calculation.metValue != null) ||
        (activeDistanceMeters == 0 &&
            partition.movingAvailability == MovingAvailability.confirmedZero);
    return (
      value: _requiresGpsTracking(state.activityType)
          ? calculation.kcal
          : math.max(state.caloriesBurned, calculation.kcal),
      available: available,
    );
  }

  void _startCalorieTimer() {
    _calorieTimer?.cancel();
    _calorieTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      if (state.status != RecordingState.active) return;
      final kcal = _computeCalories();
      state = state.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
      debugPrint(
        '[Calories] ${kcal.value}kcal — dist=${(state.distanceMeters / 1000).toStringAsFixed(2)}km weight=${_weightKg}kg',
      );
    });
  }

  void _syncLiveActivityState() {
    final liveActivity = _ref.read(iosLiveActivityServiceProvider);
    if (!liveActivity.isSupportedPlatform) return;
    final useMetricUnits =
        _ref.read(metricUnitsPreferenceProvider).value ?? true;
    final lang = _ref.read(appLanguageProvider);
    final effectiveStatus = state.isAutoPaused ? 'paused' : state.status.name;
    unawaited(
      liveActivity.syncWorkout(
        activityType: state.activityType,
        trackingMode: state.trackingMode,
        status: effectiveStatus,
        durationSeconds: state.durationSeconds,
        distanceMeters: state.distanceMeters,
        avgSpeedKmh: state.avgSpeedKmh,
        caloriesBurned: state.caloriesBurned,
        useMetricUnits: useMetricUnits,
        languageCode: lang.name,
      ),
    );
  }

  Future<void> _endLiveActivity(WorkoutSessionState finalState) {
    final liveActivity = _ref.read(iosLiveActivityServiceProvider);
    if (!liveActivity.isSupportedPlatform) return Future<void>.value();
    final useMetricUnits =
        _ref.read(metricUnitsPreferenceProvider).value ?? true;
    final lang = _ref.read(appLanguageProvider);
    return liveActivity.endWorkout(
      activityType: finalState.activityType,
      trackingMode: finalState.trackingMode,
      durationSeconds: finalState.durationSeconds,
      distanceMeters: finalState.distanceMeters,
      avgSpeedKmh: finalState.avgSpeedKmh,
      caloriesBurned: finalState.caloriesBurned,
      useMetricUnits: useMetricUnits,
      languageCode: lang.name,
    );
  }

  void _startPauseAutoStopCountdown() {
    _cancelPauseAutoStopCountdown();
    final deadline = _clock.now().add(_kPauseAutoStopDelay);
    _pauseAutoStopTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (state.status != RecordingState.paused) {
        timer.cancel();
        return;
      }

      final remaining = deadline.difference(_clock.now()).inSeconds;
      if (remaining <= 0) {
        timer.cancel();
        state = state.copyWith(pausedAutoStopRemainingSeconds: 0);
        debugPrint('[Workout] pause timeout reached, auto-finishing workout');
        unawaited(stopWorkout());
        return;
      }

      if (remaining % _kPauseCountdownUiThrottleSec == 0 || remaining <= 10) {
        state = state.copyWith(pausedAutoStopRemainingSeconds: remaining);
      }
    });
  }

  void _cancelPauseAutoStopCountdown() {
    _pauseAutoStopTimer?.cancel();
    _pauseAutoStopTimer = null;
  }

  // Mode changes

  void _ingestIodEnvironmentSample(IodState iod) {
    if (!mounted ||
        state.status != RecordingState.active ||
        !_requiresGpsTracking(state.activityType) ||
        state.activityType.toLowerCase() == 'cycling' ||
        state.sessionId == null ||
        !iod.isRecording ||
        iod.sessionId != state.sessionId) {
      return;
    }
    final snapshot = iod.latestSnapshot;
    final startedAt = state.startedAt;
    if (snapshot == null ||
        startedAt == null ||
        snapshot.timestamp.isBefore(startedAt)) {
      return;
    }
    final now = _clock.now();
    final age = now.difference(snapshot.timestamp);
    if (age.isNegative || age > WorkoutEnvironmentController.iodMaxAge) {
      return;
    }
    _environmentController.addSensorSnapshot(snapshot, now: now);
  }

  void _onEnvironmentChanged(ClassifierEvent event) {
    if (!mounted ||
        state.status != RecordingState.active ||
        state.activityType.toLowerCase() == 'cycling') {
      return;
    }
    state = state.copyWith(
      environmentHint: switch (event.environment) {
        TrackingEnvironment.outdoor => 'outdoor',
        TrackingEnvironment.indoor => 'indoor',
        TrackingEnvironment.detecting => 'detecting',
      },
    );
    _reconcileDistanceSource();
  }

  void _reconcileDistanceSource() {
    if (!_requiresGpsTracking(state.activityType) ||
        state.status != RecordingState.active) {
      return;
    }
    final source = _sourceArbiter.resolve(
      now: _clock.now(),
      environment: switch (state.sensorEnvironmentHint) {
        'indoor' => MeasurementEnvironment.indoor,
        'outdoor' => MeasurementEnvironment.outdoor,
        _ => MeasurementEnvironment.uncertain,
      },
      motionAvailable: _hasMotionDistance,
      active: true,
    );
    final lane = switch (source) {
      DistanceSource.gps => 'gps',
      DistanceSource.motion => 'step_fallback',
      DistanceSource.unavailable => 'unavailable',
    };
    final confirmed = _sourceArbiter.confirmsOutdoorTravel(_clock.now());
    if (lane == state.recordingSource) {
      if (confirmed != state.gpsTravelConfirmed) {
        state = state.copyWith(gpsTravelConfirmed: confirmed);
      }
      return;
    }
    // New source epochs cannot inherit a coordinate chord or native batch.
    _shouldResetGpsAnchorOnResume = true;
    _gpsSmoothingService.reset();
    _speedSamples.clear();
    state = state.copyWith(
      recordingSource: lane,
      gpsTravelConfirmed: confirmed,
      gpsFallbackActive: source == DistanceSource.motion,
      trackingMode: source == DistanceSource.motion
          ? kIndoorMode
          : kOutdoorMode,
      modeDecisionLocked: true,
      speedKmh: 0,
    );
    _refreshIndoorWatchdog();
  }

  @visibleForTesting
  void replayEnvironmentEvent(ClassifierEvent event) {
    _onEnvironmentChanged(event);
  }

  // GPS updates

  void _confirmGpsRecovery() {
    if (_isAwaitingRecoveryEvidence) {
      _isAwaitingRecoveryEvidence = false;
      debugPrint('[Workout] GPS recovery succeeded with verified fix');
      _logGpsHealthEvent(
        eventType: kGpsRecoverySucceededEvent,
        message: kGpsRecoverySucceededMessage,
        reason: _pendingRecoveryReason ?? 'stream_restored',
      );
      _pendingRecoveryReason = null;
    }
  }

  void _onPosition(Position position) {
    final isGpsPrimary = _requiresGpsTracking(state.activityType);
    final receivedAt = startupGpsReceipt(position) ?? _clock.now();
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90.0 ||
        position.longitude.abs() > 180.0) {
      if (state.status == RecordingState.active) {
        _recordingCoordinator.bufferRawGpsPoint(
          position,
          workoutId: state.sessionId,
          deviceSource: 'geolocator_invalid_coordinates',
          receivedAt: receivedAt,
        );
        _rawGpsPositions.add(position);
        _shouldResetGpsAnchorOnResume = true;
        _gpsSmoothingService.reset();
        final origin = state.startedAt;
        if (origin != null && !position.timestamp.isAfter(receivedAt)) {
          _distanceLedger?.rejectThrough(
            position.timestamp.difference(origin).inMicroseconds,
            offered: DistanceSource.gps,
          );
        }
      }
      return;
    }
    final livePoint = LatLng(position.latitude, position.longitude);
    final isFutureCapture = position.timestamp.isAfter(receivedAt);
    final captureSource = state.isGpsSignalWeak || _shouldResetGpsAnchorOnResume
        ? 'geolocator_position_stream_recovery'
        : 'geolocator_position_stream';
    final rawGpsDeviceSource = isFutureCapture
        ? '${captureSource}_future_at_receipt'
        : captureSource;

    // Multi-source IOD acquisition; neural advice is handled separately.
    _ref.read(iodControllerProvider.notifier).onPositionUpdate(position);

    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS] lat=${position.latitude}, lng=${position.longitude}, '
        'acc=${position.accuracy}, speed=${position.speed} '
        '| mode=${state.trackingMode} env=${state.environmentHint} '
        'source=${state.recordingSource} fallback=${state.gpsFallbackActive}',
      );
    }

    if (state.status == RecordingState.paused) {
      if (isFutureCapture) return;
      _rawSignalContinuity.reset();
      _rawSignalContinuity.observe(position.timestamp);
      _distanceAnchorPoint = livePoint;
      _lastAcceptedPositionTime = position.timestamp;
      state = state.copyWith(
        currentLatLng: livePoint,
        speedKmh: 0,
        isAutoPaused: false,
      );
      if (kDebugMode) {
        debugPrint('[GPS] paused live update only');
      }
      return;
    }

    if (state.status != RecordingState.active) {
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignore reason=status_${state.status.name}');
      }
      return;
    }

    _recordingCoordinator.bufferRawGpsPoint(
      position,
      workoutId: state.sessionId,
      deviceSource: rawGpsDeviceSource,
      receivedAt: receivedAt,
    );
    _rawGpsPositions.add(position);
    // Archive every observation, but only fresh captures can keep GPS alive.
    final startedAt = state.startedAt;
    if (isFutureCapture ||
        (startedAt != null && position.timestamp.isBefore(startedAt)) ||
        receivedAt.difference(position.timestamp) >
            AdaptiveSourceArbiter.gpsFreshness) {
      return;
    }

    // Compare consecutive raw timestamps; rejected stationary fixes still
    // prove the GPS stream is healthy. Ignore stale samples for route updates.
    if (!_rawSignalContinuity.observe(position.timestamp)) {
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignored out-of-order/duplicate raw fix');
      }
      return;
    }
    _lastGpsEventTime = receivedAt;
    _environmentController.addPosition(position);
    if (!isGpsPrimary && state.trackingMode == kIndoorMode) {
      state = state.copyWith(
        currentLatLng: livePoint,
        speedKmh: _computeSmoothedSpeed(),
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] indoor-only activity marker update');
      }
      return;
    }

    if (state.trackingMode == kAutoTrackingMode && !state.modeDecisionLocked) {
      state = state.copyWith(
        currentLatLng: livePoint,
        speedKmh: _computeSmoothedSpeed(),
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignore reason=auto_detecting_without_lock');
      }
      return;
    }

    // Expire existing support before this capture can refresh it. Recovery
    // must not depend on whether the periodic clock tick has already run.
    _reconcileDistanceSource();

    final rawSample = TrajectoryRawSample(
      index: _rawPositionSequence++,
      timestamp: position.timestamp,
      point: livePoint,
      altitudeMeters: position.altitude,
      sensorSpeedMs: position.speed,
      accuracyMeters: position.accuracy,
      sensorHeadingDeg: position.heading,
      deviceSource: rawGpsDeviceSource,
    );

    final legacyDecision = _trackingEngine.evaluateGpsUpdate(
      position: position,
      activityType: state.activityType,
      // A gap has no measured bearing. Only compare edges in this segment.
      routePoints: _measurementPoints(),
      currentLatLng: state.currentLatLng,
      distanceAnchorPoint: _distanceAnchorPoint,
      lastAcceptedPositionTime: _lastAcceptedPositionTime,
      rawGpsGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
      shouldResetAnchorOnResume: _shouldResetGpsAnchorOnResume,
      wasGpsSignalWeak: state.isGpsSignalWeak,
      debugLocationMode: kDebugLocationMode,
    );

    ProcessedTrajectoryPoint? processedSample;
    // Do not let a sensor-invalid starter poison the stateful preprocessor,
    // even though the final route decision would already reject that fix.
    final hardSensorRejection =
        legacyDecision.outcome == GpsPointOutcome.hardRejected &&
        (legacyDecision.reason == GpsRejectReason.gpsSpeedHardSpike ||
            legacyDecision.reason == GpsRejectReason.lowAccuracy);
    if (_streamingPreprocessor != null && !hardSensorRejection) {
      processedSample = _streamingPreprocessor!.processSample(rawSample);
    }

    if (kEnableTrajectoryPreprocessingShadowMode && processedSample != null) {
      _logTrajectoryPreprocessingShadow(
        index: rawSample.index,
        legacyDecision: legacyDecision,
        processed: processedSample,
      );
    }

    final TrackingGpsDecision decision;
    if (kEnableTrajectoryPreprocessing && processedSample != null) {
      decision = _trackingEngine.resolveTrajectoryPreprocessingDecision(
        legacyDecision: legacyDecision,
        processedSample: processedSample,
        livePoint: livePoint,
        pendingGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
      );
    } else {
      decision = legacyDecision;
    }

    state = state.copyWith(currentLatLng: decision.previewPoint);
    _recordGpsDecision(
      position: position,
      decision: decision,
      detail: decision.skipReason ?? 'accepted',
    );

    // Moving fixes must also pass P02 before authorizing GPS ownership.
    if (decision.type != TrackingGpsDecisionType.acceptRoute) {
      _observeGpsMeasurement(
        position,
        valid:
            decision.type != TrackingGpsDecisionType.skip ||
            decision.reason == GpsRejectReason.tinySegment,
      );
    }
    if (decision.type != TrackingGpsDecisionType.acceptRoute &&
        state.recordingSource != 'gps') {
      if (decision.type != TrackingGpsDecisionType.skip &&
          _sourceArbiter.canRenderGps(_clock.now())) {
        _appendSupplementaryGpsRoute(position, decision.livePoint,
            decision.livePoint, breakRoute: true, appendSmoothed: true);
      }
      return;
    }

    if (decision.type == TrackingGpsDecisionType.seedRoute ||
        decision.type == TrackingGpsDecisionType.resetAnchor ||
        decision.reason == GpsRejectReason.tinySegment) {
      _confirmGpsRecovery();
    }
    if (decision.type == TrackingGpsDecisionType.skip) {
      if (decision.reason != GpsRejectReason.tinySegment) {
        final origin = state.startedAt;
        if (origin != null) {
          _distanceLedger?.rejectThrough(
            position.timestamp.difference(origin).inMicroseconds,
            offered: DistanceSource.gps,
          );
        }
        _shouldResetGpsAnchorOnResume = true;
        _gpsSmoothingService.reset();
      }
      if (decision.reason == GpsRejectReason.lowAccuracy) {
        _motionAccounting.clearStationaryAnchor();
        state = state.copyWith(
          isGpsSignalWeak: true,
          isStationaryByGps: false,
          gpsGapMarker:
              state.currentLatLng ??
              (state.routePoints.isNotEmpty ? state.routePoints.last : null),
        );
      } else if (decision.reason == GpsRejectReason.tinySegment) {
        final freezeMetrics = _recordStationaryDistanceEvidence(
          position,
          isStationaryByGps: true,
        );
        state = state.copyWith(
          isGpsSignalWeak: false,
          isStationaryByGps: true,
          speedKmh: freezeMetrics ? 0 : state.speedKmh,
        );
      }
      if (kDebugMode) {
        debugPrint('[GPS-SKIP] ${decision.skipReason}');
      }
      return;
    }

    if (decision.type == TrackingGpsDecisionType.seedRoute) {
      _shouldResetGpsAnchorOnResume = false;
      _stationaryDistanceFixAt = null;
      _rawSignalContinuity.acknowledgeRouteAnchor();
      _lastAcceptedPositionTime = position.timestamp;
      _gpsSmoothingService.anchorRunningSpeed(position.speed);
      _distanceAnchorPoint = decision.livePoint;
      _measurementGeometry.accept(point: decision.livePoint, displayed: decision.livePoint,
          breakRoute: true, appendSmoothed: true, capturedAt: position.timestamp);
      if (_gpsPipeline.routePoints.isEmpty) {
        _gpsPipeline.seedRoute(decision.livePoint);
      } else {
        _gpsPipeline.appendAcceptedSegment(routeCandidate: decision.livePoint,
            displayRoutePoint: decision.livePoint, shouldBreakRouteForDisplay: true,
            gpsGapDurationSec: 0, shouldAppendSmoothedPoint: true);
      }
      _flushRouteBufferToState(force: true);
      state = state.copyWith(
        initialPosition: state.initialPosition ?? decision.livePoint,
        currentLatLng: decision.livePoint,
        smoothedCurrentLatLng: decision.livePoint,
        trackingMode: kOutdoorMode,
        recordingSource: 'gps',
        gpsFallbackActive: false,
        isIndoorSyntheticRoute: false,
        gpsConfidence: GpsConfidence.high,
        isGpsSignalWeak: false,
        isStationaryByGps: false,
        isAutoPaused: false,
        speedKmh: 0,
      );
      _motionAccounting.recordGpsAnchor(
        position.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        energyClockRunning:
            state.status == RecordingState.active && _stopwatch.isRunning,
      );
      _motionAccounting.observeStationaryGps(
        position.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        eligible:
            position.accuracy.isFinite &&
            position.accuracy > 0 &&
            position.speed.isFinite &&
            position.speed == 0 &&
            position.speedAccuracy.isFinite &&
            position.speedAccuracy > 0,
      );
      if (kDebugMode) {
        debugPrint(
          '[Workout][GPS-ACCEPT] first route point seeded; gps pipeline active',
        );
      }
      _recordingCoordinator.queueLiveRouteSnapshot(
        workoutId: state.sessionId,
        routeSegments: _gpsPipeline.routeSegments,
        lastGpsGapDurationSec: state.lastGpsGapDurationSec,
        isGpsSignalWeak: state.isGpsSignalWeak,
      );
      return;
    }

    if (decision.type == TrackingGpsDecisionType.resetAnchor) {
      _speedSamples.clear();
      _stationaryDistanceFixAt = null;
      _motionAccounting.clearStationaryAnchor();
      _rawSignalContinuity.acknowledgeRouteAnchor();
      _shouldResetGpsAnchorOnResume = false;
      _distanceAnchorPoint = decision.livePoint;
      _lastAcceptedPositionTime = position.timestamp;
      _measurementGeometry.accept(point: decision.livePoint, displayed: decision.livePoint,
          breakRoute: true, appendSmoothed: true, capturedAt: position.timestamp);
      _gpsSmoothingService.reset();
      _gpsSmoothingService.anchorRunningSpeed(position.speed);
      _motionAccounting.recordGpsAnchor(
        position.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        energyClockRunning:
            state.status == RecordingState.active && _stopwatch.isRunning,
      );
      if (_gpsPipeline.routePoints.isNotEmpty) {
        _gpsPipeline.appendAcceptedSegment(
          routeCandidate: decision.livePoint,
          displayRoutePoint: decision.livePoint,
          shouldBreakRouteForDisplay: true,
          gpsGapDurationSec: 0,
          shouldAppendSmoothedPoint: true,
        );
        _flushRouteBufferToState(force: true);
      }
      state = state.copyWith(
        currentLatLng: decision.livePoint,
        smoothedCurrentLatLng: decision.livePoint,
        speedKmh: 0,
        isGpsSignalWeak: false,
        isAutoPaused: false,
      );
      if (kDebugMode) {
        debugPrint('[GPS] resume anchor reset');
      }
      _recordingCoordinator.queueLiveRouteSnapshot(
        workoutId: state.sessionId,
        routeSegments: state.routeSegments,
        lastGpsGapDurationSec: state.lastGpsGapDurationSec,
        isGpsSignalWeak: state.isGpsSignalWeak,
      );
      return;
    }

    _applyAcceptedGpsSegment(
      position: position,
      livePoint: decision.livePoint,
      segmentMeters: decision.segmentMeters,
      rawSegmentMeters: decision.rawSegmentMeters,
      routeSegmentMeters: decision.routeSegmentMeters,
      candidateSpeedKmh: decision.candidateSpeedKmh,
      routeCandidate: decision.livePoint,
      shouldAddDistance: decision.shouldAddDistance,
      shouldBreakRouteForDisplay: decision.shouldBreakRouteForDisplay,
      gpsGapDurationSec: decision.gpsGapDurationSec,
      covarianceScale: decision.covarianceScale,
    );
  }

  // Step updates
  void _onStepUpdate(WorkoutStepUpdate update) {
    if (state.activityType.toLowerCase() == 'cycling') return;
    if (update.oakActivity case final activity?) {
      _nativeDistanceAuthority.reset();
      if (update.source == StepSensorSource.forestOak && !update.isPaused) {
        _observeOakActivity(activity, capturedAt: update.capturedAt);
      }
      return;
    }
    if (update.observedXuSteps > 0) {
      final capture = update.capturedAt ?? update.timestamp;
      final resumed = _resumedAt;
      if (state.status == RecordingState.active &&
          !update.isPaused &&
          !capture.isAfter(_clock.now()) &&
          (resumed == null || !capture.isBefore(resumed))) {
        _recordXuObservation(update.observedXuSteps, update.timestamp);
      }
      return;
    }
    // StepTrackingService rebases raw counter resets within the same workout.
    // A lower active-session total is an older or unsupported publication.
    if (update.activeSessionSteps < _lastObservedActiveSensorSteps) return;
    if (state.status == RecordingState.paused) {
      _nativeDistanceAuthority.changeLane(null, _clock.now());
      _lastObservedActiveSensorSteps = update.activeSessionSteps;
      state = state.copyWith(currentCadenceSpm: 0);
      return;
    }

    if (state.status != RecordingState.active) return;
    final resumedAt = _resumedAt;
    final capturedAt = update.capturedAt;
    if (resumedAt != null &&
        capturedAt != null &&
        capturedAt.isBefore(resumedAt)) {
      // A delayed cumulative observation closed before resume. Consume its
      // baseline so the same steps cannot be reintroduced on a later update.
      _lastObservedActiveSensorSteps = math.max(
        _lastObservedActiveSensorSteps,
        update.activeSessionSteps,
      );
      return;
    }
    final receipt = _clock.now();
    final elapsedActiveUs = _stopwatch.elapsedMicroseconds;
    _motionAccounting.observeWallClock(
      receipt,
      elapsedActiveUs: elapsedActiveUs,
    );
    if (update.source != StepSensorSource.unknown) {
      if (_stepSource != StepSensorSource.unknown &&
          update.source != _stepSource) {
        _lastOakActivityAt = _oakQuietSince = null;
        _lastMotionCapture = null;
        _stepMotionGate.clearObservationWindow();
      }
      _stepSource = update.source;
      _motionAccounting.observeStepSource(_stepSource);
    }
    _hasNativeDistanceSupport =
        update.source == StepSensorSource.iosCoreMotion &&
        update.nativeDistanceDeltaMeters != null &&
        update.nativeDistanceDeltaMeters!.isFinite &&
        update.nativeDistanceDeltaMeters! >= 0 &&
        update.nativeDistanceStartedAt != null &&
        capturedAt != null &&
        capturedAt.isAfter(update.nativeDistanceStartedAt!) &&
        !capturedAt.isAfter(receipt);
    if (update.source != StepSensorSource.iosCoreMotion &&
        update.source != StepSensorSource.androidStepCounter) {
      // A non-native producer cannot complete a native distance interval.
      _nativeDistanceAuthority.reset();
    }
    final rawDelta = update.activeSessionSteps - _lastObservedActiveSensorSteps;
    _lastObservedActiveSensorSteps = update.activeSessionSteps;
    _lastSessionSteps = update.totalSessionSteps;

    if (update.source == StepSensorSource.xuRunning) {
      // Phone shake still produces Xu detections. Keep their evidence while
      // excluding this source from workout steps, cadence and GPS fallback.
      _recordXuObservation(rawDelta, update.timestamp);
      state = state.copyWith(currentCadenceSpm: 0, avgCadenceSpm: 0);
      return;
    }

    // Oak reports one rounded, indivisible count per batch. Reconcile
    // only its own capture support, never the last GPS fix at receipt alone.
    if (state.activityType.toLowerCase() == 'walking' &&
        update.source == StepSensorSource.forestOak &&
        rawDelta == update.deltaSteps &&
        capturedAt != null &&
        _motionAccounting.coversStationaryGpsBatch(
          update.motionIntervals,
          capturedAt: capturedAt,
          receivedAt: receipt,
          elapsedActiveUs: elapsedActiveUs,
        )) {
      if (rawDelta > 0) {
        _recordingCoordinator.bufferRawStepInterval(
          rawDelta,
          startedAt: state.startedAt,
          workoutId: state.sessionId,
          observationTime: update.timestamp,
          deviceSource: forestOakStationaryObservationSource,
        );
      }
      state = state.copyWith(currentCadenceSpm: 0, avgCadenceSpm: 0);
      return;
    }

    final stationaryLock =
        _requiresGpsTracking(state.activityType) &&
        _hasFreshStationaryDistanceEvidence(capturedAt ?? update.timestamp);
    if (rawDelta > 0) {
      _recordingCoordinator.bufferRawStepInterval(
        rawDelta,
        startedAt: state.startedAt,
        workoutId: state.sessionId,
        observationTime: update.timestamp,
        deviceSource: '${update.source.name}_observational',
      );
    }
    final motionStart = _lastMotionCapture ??
        (update.source == StepSensorSource.forestOak && _resumedAt != null
            ? null
            : _resumedAt ?? state.startedAt);
    if (capturedAt != null &&
        !capturedAt.isAfter(receipt) &&
        (motionStart == null || capturedAt.isAfter(motionStart))) {
      _lastMotionCapture = capturedAt;
    }
    final limits = KinematicLimits.forActivity(state.activityType);
    final intervalStart = update.nativeDistanceStartedAt ?? motionStart;
    final intervalEnd = capturedAt;
    final meters =
        update.nativeDistanceDeltaMeters ??
        (rawDelta * (_pedestrianStepMeters ?? 0));
    final intervalSeconds = intervalStart != null && intervalEnd != null
        ? intervalEnd.difference(intervalStart).inMicroseconds / 1000000
        : 0.0;
    final excessiveDistance =
        intervalSeconds > 0 &&
        (!meters.isFinite ||
            meters < 0 ||
            meters / intervalSeconds > limits.maxSpeedMs);
    final motionResult = _stepMotionGate.validateInterval(
      steps: math.max(0, rawDelta),
      implausibleInterval: excessiveDistance,
      start: capturedAt == null ? null : motionStart,
      end: capturedAt ?? update.timestamp,
      receivedAt: receipt,
      // The scene is distinct from source ownership. Indoor/treadmill motion
      // cannot be vetoed by a stationary location fix.
      stationaryGps: stationaryLock &&
          (state.sensorEnvironmentHint == 'outdoor' ||
              (update.source == StepSensorSource.forestOak &&
                  state.sensorEnvironmentHint != 'indoor')),
      gpsMovement: motionStart != null &&
          capturedAt != null &&
          _hasGpsMotionSupport(motionStart, capturedAt),
    );
    var movingTime = state.movingTimeSeconds;
    if (update.source == StepSensorSource.forestOak &&
        motionResult.decision != MotionDecision.rejected &&
        !stationaryLock &&
        update.motionIntervals.isNotEmpty) {
      final elapsedUs = _stopwatch.elapsedMicroseconds;
      var rejectedAnyInterval = false;
      for (final interval in update.motionIntervals) {
        if (!interval.end.isAfter(capturedAt ?? update.timestamp) &&
            !interval.end.isAfter(receipt)) {
          _motionAccounting.addOakInterval(
            interval,
            receipt,
            elapsedActiveUs: elapsedUs,
          );
        } else {
          rejectedAnyInterval = true;
        }
      }
      if (rawDelta > 0 && rejectedAnyInterval) {
        _motionAccounting.markUnsupportedAggregateSteps();
      }
      movingTime = math.min(
        _motionAccounting.movingSeconds,
        _stopwatch.elapsed.inSeconds,
      );
    } else if ((_stepMotionGate.experimentalPolicy != null ||
            motionResult.decision == MotionDecision.accepted) &&
        update.source == StepSensorSource.forestOak &&
        !stationaryLock &&
        rawDelta > 0 &&
        update.motionIntervals.isEmpty) {
      _motionAccounting.markUnsupportedAggregateSteps();
    }
    if (_stepMotionGate.experimentalPolicy != null) {
      _onExperimentalNativeUpdate(update, motionResult);
      return;
    }
    if (motionResult.decision == MotionDecision.rejected || excessiveDistance) {
      _nativeDistanceAuthority.reset();
      if (excessiveDistance && intervalEnd != null && state.startedAt != null) {
        _distanceLedger?.rejectThrough(
          intervalEnd.difference(state.startedAt!).inMicroseconds,
          offered: DistanceSource.motion,
        );
      }
      state = state.copyWith(currentCadenceSpm: 0, avgCadenceSpm: 0);
      return;
    }
    if (motionResult.decision == MotionDecision.uncertain) {
      _nativeDistanceAuthority.reset();
      state = state.copyWith(currentCadenceSpm: 0, avgCadenceSpm: 0);
      return;
    }
    final changedMovingTime = movingTime != state.movingTimeSeconds;

    final requiresGps = _requiresGpsTracking(state.activityType);
    final acceptedSteps = state.stepCount + rawDelta;
    final stepDecision = _trackingEngine.evaluateStepUpdate(
      sessionSteps: acceptedSteps,
      currentStepCount: state.stepCount,
      activityType: state.activityType,
      requiresGpsTracking: requiresGps,
      gpsFallbackActive: state.gpsFallbackActive,
      recordingSource: state.recordingSource,
      lastAcceptedPositionTime: _lastAcceptedPositionTime,
      now: update.timestamp,
    );

    final delta = stepDecision.delta;

    state = state.copyWith(
      stepCount: acceptedSteps,
      movingTimeSeconds: movingTime,
      durationSeconds: changedMovingTime
          ? math.max(state.durationSeconds, _stopwatch.elapsed.inSeconds)
          : state.durationSeconds,
      researchDetectedSteps:
          state.researchDetectedSteps +
          (update.source == StepSensorSource.oxfordWpd
              ? math.max(0, delta)
              : 0),
      forestOakDetectedSteps:
          state.forestOakDetectedSteps +
          (update.source == StepSensorSource.forestOak
              ? math.max(0, delta)
              : 0),
      currentCadenceSpm: update.isCadenceAvailable
          ? update.currentCadenceSpm
          : 0,
      avgCadenceSpm: 0,
    );

    if (changedMovingTime) {
      final kcal = _computeCalories();
      state = state.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
    }
    if (delta > 0) {
      _environmentController.addStepDelta(delta, now: _clock.now());
      _ref.read(iodControllerProvider.notifier).onStepDelta(delta);
    }

    if (requiresGps &&
        state.sensorEnvironmentHint == 'outdoor' &&
        _hasFreshStationaryDistanceEvidence(update.timestamp)) {
      _nativeDistanceAuthority.reset();
      return;
    }

    _reconcileDistanceSource();

    // State listeners above may advance the ledger's source-control clock.
    // Admit distance after those controls, preserving their causal ordering.
    final distanceReceipt = _clock.now();
    final gapLedger = _distanceLedger;
    final gapOrigin = state.startedAt;
    final gapCapture = update.capturedAt;
    // Resolve the native device/model span first; only the ledger can decide
    // whether the complete capture window is still unmeasured.
    final nativeGap = requiresGps && delta > 0 && gapLedger != null &&
        gapOrigin != null && gapCapture != null;
    if (!requiresGps || state.gpsFallbackActive || nativeGap) {
      if (delta > 0) _lastStepTime = receipt;
      final nativeDistanceMeters = _nativeDistanceAuthority.accept(
        update,
        lane: nativeGap ? 'step_fallback' : state.recordingSource,
        activityType: state.activityType,
        active: true,
        receivedAt: distanceReceipt,
        metersPerStep: _pedestrianStepMeters,
        stepSourceKey: _stepEstimateSourceKey,
        estimateStepDistance:
            _guidedRun == null ? null : _estimateGuidedStepDistance,
      );
      if (nativeDistanceMeters != null) {
        final ledger = _distanceLedger;
        final start = _nativeDistanceAuthority.acceptedStart;
        final origin = state.startedAt;
        if (ledger == null ||
            (start != null &&
                origin != null &&
                (nativeGap && nativeDistanceMeters > 0 ? ledger.creditMotionGap(
                  startUs: start.difference(origin).inMicroseconds,
                  endUs: update.capturedAt!.difference(origin).inMicroseconds,
                  meters: nativeDistanceMeters,
                  supported: motionResult.decision == MotionDecision.accepted,
                  receivedAtUs: distanceReceipt.difference(origin).inMicroseconds,
                ) : ledger.credit(
                  DistanceSource.motion,
                  startUs: start.difference(origin).inMicroseconds,
                  endUs: update.capturedAt!.difference(origin).inMicroseconds,
                  meters: nativeDistanceMeters,
                  supported: motionResult.decision == MotionDecision.accepted,
                  receivedAtUs: distanceReceipt
                      .difference(origin)
                      .inMicroseconds,
                )))) {
          if (nativeDistanceMeters > 0) _lastStepTime = receipt;
          _applyIndoorNativeDistance(nativeDistanceMeters);
          if (nativeGap && state.recordingSource == 'gps' &&
              !ledger!.hasGpsMeasurementAfter(update.capturedAt!.difference(origin!).inMicroseconds)) {
            _shouldResetGpsAnchorOnResume = true;
          }
        }
      }
      if (nativeGap) {
        _nativeDistanceAuthority.changeLane(state.recordingSource, distanceReceipt);
      }
    } else {
      _nativeDistanceAuthority.accept(
        update,
        lane: state.recordingSource,
        activityType: state.activityType,
        active: true,
        receivedAt: distanceReceipt,
      );
    }
  }

  void _onExperimentalNativeUpdate(
    WorkoutStepUpdate update,
    MotionValidationResult result,
  ) {
    if (result.decision == MotionDecision.rejected) {
      _refreshExperimentalMotion(finish: true);
      _nativeDistanceAuthority.reset();
      state = state.copyWith(currentCadenceSpm: 0, avgCadenceSpm: 0);
      return;
    }
    // Native cadence can parameterize the existing Running estimate; it is
    // never independent locomotion proof and uncertain metres are held below.
    state = state.copyWith(
      currentCadenceSpm: update.isCadenceAvailable
          ? update.currentCadenceSpm
          : 0,
    );
    _refreshExperimentalMotion();
    _reconcileDistanceSource();
    final distance = _nativeDistanceAuthority.accept(
      update,
      lane: state.recordingSource,
      activityType: state.activityType,
      active: true,
      receivedAt: _clock.now(),
      metersPerStep: _pedestrianStepMeters,
      stepSourceKey: _stepEstimateSourceKey,
      estimateStepDistance:
          _guidedRun == null ? null : _estimateGuidedStepDistance,
    );
    final start = _nativeDistanceAuthority.acceptedStart;
    final ledger = _distanceLedger;
    if (distance != null &&
        start != null &&
        ledger != null &&
        update.capturedAt != null) {
      _nativeDistanceAuthority.deferDistance(
        capture: update.capturedAt!,
        start: start,
        end: update.capturedAt!,
        meters: distance,
        generation: ledger.generation,
      );
    }
    _refreshExperimentalMotion();
  }

  bool get _usesOakTiming =>
      state.activityType.toLowerCase() == 'walking' &&
      (_stepSource == StepSensorSource.forestOak ||
          _stepSource == StepSensorSource.unknown);

  void _observeOakActivity(OakActivityEpoch activity, {DateTime? capturedAt}) {
    final end = activity.end;
    final start = end.subtract(const Duration(seconds: 1));
    final activeSince = _resumedAt ?? state.startedAt;
    final previousEnd = _lastOakActivityAt;
    if (!_usesOakTiming ||
        state.status != RecordingState.active ||
        capturedAt == null ||
        end.isAfter(capturedAt) ||
        capturedAt.isAfter(_clock.now()) ||
        (activeSince != null && start.isBefore(activeSince)) ||
        (previousEnd != null && start.isBefore(previousEnd))) {
      return;
    }
    // Any gap leaves the intervening motion unknown. A failed activity screen
    // contributes only its observed second to the live pause indication.
    if (activity.isQuiet) {
      _oakQuietSince =
          previousEnd != null && start.isAtSameMomentAs(previousEnd)
          ? _oakQuietSince ?? start
          : start;
    } else {
      _oakQuietSince = null;
    }
    _lastOakActivityAt = end;
  }

  bool _resolveOakAutoPause(DateTime now) {
    final end = _lastOakActivityAt;
    if (end == null) return false;
    // Silence after an observed stop is unknown. Resume only after a fresh
    // activity window, or when Record hands off to a different source.
    if (now.isBefore(end) || now.difference(end) >= _kStepAutoPause) {
      return state.isAutoPaused;
    }
    final since = _oakQuietSince;
    return since != null &&
        (state.isAutoPaused || end.difference(since) >= _kStepAutoPause);
  }

  void _recordXuObservation(int steps, DateTime timestamp) {
    if (steps <= 0) return;
    _recordingCoordinator.bufferRawStepInterval(
      steps,
      startedAt: state.startedAt,
      workoutId: state.sessionId,
      observationTime: timestamp,
      deviceSource: xuRunningObservationSource,
    );
    state = state.copyWith(xuDetectedSteps: state.xuDetectedSteps + steps);
  }

  @visibleForTesting
  void onStep(int sessionSteps) {
    if (state.status == RecordingState.paused) {
      // Collect steps occurred during pause into offset
      if (_lastSessionSteps > 0 && sessionSteps > _lastSessionSteps) {
        _pausedStepsOffset += (sessionSteps - _lastSessionSteps);
      }
      _lastSessionSteps = sessionSteps;
      state = state.copyWith(currentCadenceSpm: 0);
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

  void _applyIndoorNativeDistance(
    double nativeDistanceMeters, {
    bool? usedNativeDistance,
    String? sourceKey,
  }) {
    _allowOfflineReconstruction = false;
    if (nativeDistanceMeters > 0) {
      final source = sourceKey ?? _nativeDistanceAuthority.distanceSourceKey ??
          ((usedNativeDistance ?? _nativeDistanceAuthority.usedNativeDistance)
              ? 'ios_core_motion_device_estimate' : _stepEstimateSourceKey);
      _motionDistanceSources.update(
        source,
        (m) => m + nativeDistanceMeters,
        ifAbsent: () => nativeDistanceMeters,
      );
    }
    // CMPedometer measures cumulative metres, including distance-only events.
    // Packet cadence does not determine instantaneous speed or a route.
    final newDistanceM =
        _distanceLedger?.distanceMeters ??
        (state.distanceMeters + nativeDistanceMeters);
    final autoPaused = nativeDistanceMeters == 0
        ? state.isAutoPaused
        : _usesOakTiming && state.isAutoPaused;
    final newCalories = _computeCalories(
      distanceMeters: newDistanceM,
      durationSec: state.durationSeconds,
    );

    state = state.copyWith(
      distanceMeters: newDistanceM,
      stepDistanceMeters: state.stepDistanceMeters + nativeDistanceMeters,
      speedKmh: 0,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesBurned: newCalories.value,
      liveCaloriesAvailable: newCalories.available,
      isAutoPaused: autoPaused,
    );
    // A step length has no measured geographic direction. Keep the last
    // genuine GNSS route and do not invent a geographic indoor path.
  }

  bool _hasFreshStationaryDistanceEvidence(DateTime now) {
    return _trackingEngine.hasFreshStationaryDistanceEvidence(
      stationaryFixAt: _stationaryDistanceFixAt,
      now: now,
    );
  }

  bool _recordStationaryDistanceEvidence(
    Position position, {
    required bool isStationaryByGps,
  }) {
    if (!_trackingEngine.hasStationaryDistanceEvidence(
      position: position,
      isStationaryByGps: isStationaryByGps,
    )) {
      _stationaryDistanceFixAt = null;
      _motionAccounting.clearStationaryAnchor();
      return false;
    }
    _motionAccounting.observeStationaryGps(
      position.timestamp,
      _clock.now(),
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      eligible: true,
      maxSpanUs: 5 * Duration.microsecondsPerSecond,
    );
    _stationaryDistanceFixAt = position.timestamp;
    _speedSamples.clear();
    return true;
  }

  final _measurementGeometry = RecordGpsMeasurementGeometry();
  List<LatLng> _measurementPoints() => _measurementGeometry.forSession(
    session: state.sessionId,
    existingPoints: _gpsPipeline.routeSegments.lastOrNull ?? const [],
    displayed: state.smoothedCurrentLatLng,
    lastSmoothed: _gpsPipeline.smoothedRoutePoints.lastOrNull,
    capturedAt: _lastAcceptedPositionTime);

  void _observeGpsMeasurement(Position position, {required bool valid}) {
    final acceptedMotionAt = _stepMotionGate.lastAcceptedStepTime;
    final indoorStationaryGait =
        state.sensorEnvironmentHint != 'outdoor' &&
        _trackingEngine.hasStationaryDistanceEvidence(
          position: position, isStationaryByGps: true) &&
        acceptedMotionAt != null &&
        !position.timestamp.isBefore(acceptedMotionAt) &&
        position.timestamp.difference(acceptedMotionAt) <=
            AdaptiveSourceArbiter.gpsFreshness;
    // A stationary geographic fix cannot measure indoor treadmill distance.
    // Feed availability into the existing arbiter, preserving its exclusive
    // handover and recovery rules.
    final usable =
        valid &&
        !indoorStationaryGait &&
        (state.activityType.toLowerCase() != 'running' || position.speed >= 0);
    _sourceArbiter.observeGps(
      capturedAt: position.timestamp,
      receivedAt: _clock.now(),
      valid: usable,
      point: LatLng(position.latitude, position.longitude),
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
      speedAccuracyMs: position.speedAccuracy,
      strong:
          usable &&
          position.accuracy <=
              _trackingEngine.getInitialFixAccuracy(state.activityType),
    );
    _reconcileDistanceSource();
  }

  // Geometry is admitted independently; this path never owns metres or energy.
  void _appendSupplementaryGpsRoute(Position position, LatLng point,
      LatLng displayed, {required bool breakRoute, required bool appendSmoothed}) {
    if (_gpsPipeline.routePoints.isEmpty) {
      _gpsPipeline.seedRoute(displayed);
    } else {
      _gpsPipeline.appendAcceptedSegment(routeCandidate: point,
          displayRoutePoint: displayed, shouldBreakRouteForDisplay: breakRoute,
          gpsGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
          shouldAppendSmoothedPoint: appendSmoothed);
    }
    state = state.copyWith(
      initialPosition: state.initialPosition ?? displayed,
      currentLatLng: point, smoothedCurrentLatLng: displayed);
    _flushRouteBufferToState(force: true);
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: state.sessionId, routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: state.lastGpsGapDurationSec,
      isGpsSignalWeak: state.isGpsSignalWeak);
  }

  void _applyAcceptedGpsSegment({
    required Position position,
    required LatLng livePoint,
    required double segmentMeters,
    required double rawSegmentMeters,
    required double routeSegmentMeters,
    required double candidateSpeedKmh,
    required LatLng routeCandidate,
    required bool shouldAddDistance,
    required bool shouldBreakRouteForDisplay,
    required double gpsGapDurationSec,
    double covarianceScale = 1.0,
  }) {
    final wasGpsLane = _motionAccounting.lane == 'gps';
    // The first recovered GPS edge spans a different owner even when native
    // distance was unavailable; never bridge that unmeasured fallback gap.
    final recoveringFromSteps = state.gpsFallbackActive;
    final supplementaryBreak = shouldBreakRouteForDisplay;
    if (recoveringFromSteps) {
      shouldAddDistance = false;
      shouldBreakRouteForDisplay = true;
    }
    final lastRoutePoint = _measurementPoints().lastOrNull;
    final lastSmoothedRoutePoint = _measurementGeometry.lastSmoothedPoint;
    final timeDeltaSec = gpsGapDurationSec > 0
        ? gpsGapDurationSec
        : (_lastAcceptedPositionTime == null
              ? 0.0
              : position.timestamp
                        .difference(_lastAcceptedPositionTime!)
                        .inMilliseconds /
                    1000.0);
    final effectiveAccuracy = covarianceScale > 1.0
        ? position.accuracy * math.sqrt(covarianceScale)
        : position.accuracy;
    final smoothingUpdate = _gpsSmoothingService.smoothAcceptedPoint(
      activityType: state.activityType,
      acceptedPoint: routeCandidate,
      previousAcceptedPoint: lastRoutePoint,
      previousSmoothedPoint: _measurementGeometry.displayedPoint,
      lastSmoothedRoutePoint: lastSmoothedRoutePoint,
      accuracyMeters:
          _gpsSmoothingService.usesSelectedDistance &&
              !_gpsSmoothingService.usesP02BearingLedger
          ? position.accuracy
          : effectiveAccuracy,
      speedMs: position.speed,
      speedAccuracyMs: position.speedAccuracy,
      timeDeltaSec: timeDeltaSec,
      gpsGapDurationSec: gpsGapDurationSec,
      sensorHeadingDeg:
          position.headingAccuracy.isFinite &&
              position.headingAccuracy > 0 &&
              position.headingAccuracy <= 45
          ? position.heading
          : null,
      resetAnchor: shouldBreakRouteForDisplay,
    );
    _observeGpsMeasurement(
      position,
      valid: smoothingUpdate.isMeasurementApplied,
    );
    if (!smoothingUpdate.isMeasurementApplied) {
      // Keep the rejected observation only in raw storage. The source change
      // resets the filter; the next suitable capture must establish an anchor.
      _shouldResetGpsAnchorOnResume = true;
      _gpsSmoothingService.reset();
      _motionAccounting.clearStationaryAnchor();
      _stationaryDistanceFixAt = null;
      _speedSamples.clear();
      state = state.copyWith(
        speedKmh: 0,
        isGpsSignalWeak: true,
        isStationaryByGps: false,
      );
      return;
    }
    if (state.recordingSource != 'gps') {
      if (_sourceArbiter.canRenderGps(_clock.now()) && !smoothingUpdate.isStationary &&
          !_trackingEngine.shouldSuppressUnresolvedGpsEdge(
            position: position, rawSegmentMeters: rawSegmentMeters,
            captureDeltaSec: timeDeltaSec, isStationaryByGps: false)) {
        _appendSupplementaryGpsRoute(position, routeCandidate,
            smoothingUpdate.smoothedPoint,
            breakRoute: supplementaryBreak,
            appendSmoothed: smoothingUpdate.shouldAppendRoutePoint);
      }
      return;
    }
    _confirmGpsRecovery();
    candidateSpeedKmh = smoothingUpdate.filteredSpeedMs == null
        ? candidateSpeedKmh
        : smoothingUpdate.filteredSpeedMs! * 3.6;
    final precedingStationaryFix = _stationaryDistanceFixAt;
    final freezeMetrics = _recordStationaryDistanceEvidence(
      position,
      isStationaryByGps: smoothingUpdate.isStationary,
    );
    shouldAddDistance =
        shouldAddDistance &&
        !freezeMetrics &&
        !_trackingEngine.shouldSuppressUnresolvedGpsEdge(
          position: position,
          rawSegmentMeters: rawSegmentMeters,
          captureDeltaSec: timeDeltaSec,
          isStationaryByGps: smoothingUpdate.isStationary,
        );
    final displayRoutePoint = shouldBreakRouteForDisplay
        ? routeCandidate
        : _gpsSmoothingService.usesSelectedDistance && !shouldAddDistance
        ? _measurementGeometry.displayedPoint ?? smoothingUpdate.smoothedPoint
        : smoothingUpdate.smoothedPoint;

    // The selected causal filter supplies one geometry for both Haversine
    // accounting and display. Legacy research comparators keep their baseline.
    final filteredAnchor = _measurementGeometry.displayedPoint;
    var distanceDelta = shouldAddDistance
        ? _gpsSmoothingService.usesSelectedDistance && filteredAnchor != null
              ? Geolocator.distanceBetween(
                  filteredAnchor.latitude,
                  filteredAnchor.longitude,
                  displayRoutePoint.latitude,
                  displayRoutePoint.longitude,
                )
              : segmentMeters
        : 0.0;
    if (_gpsSmoothingService.algorithm == GpsFilterAlgorithm.adaptiveIirSpeed) {
      distanceDelta = shouldAddDistance
          ? smoothingUpdate.speedDistanceMeters ?? 0
          : 0;
    }
    final captureReceipt = _clock.now();
    final limits = KinematicLimits.forActivity(state.activityType);
    // A held filtered endpoint retains its capture clock until it moves.
    final unresolvedHeldEndpoint =
        _gpsSmoothingService.algorithm == GpsFilterAlgorithm.ekf4State &&
        _gpsSmoothingService.usesSelectedDistance && distanceDelta == 0 &&
        displayRoutePoint == _measurementGeometry.displayedPoint &&
        state.activityType.toLowerCase() != 'cycling' &&
        !shouldBreakRouteForDisplay && smoothingUpdate.isStationary &&
        position.speed > 0 && position.speedAccuracy.isFinite &&
        position.speedAccuracy > 0 && position.speed <= position.speedAccuracy;
    final holdDistanceCapture = unresolvedHeldEndpoint &&
        _sourceArbiter.confirmsOutdoorTravel(captureReceipt) &&
        rawSegmentMeters >= limits.minSegmentMeters && timeDeltaSec > 0 &&
        rawSegmentMeters / timeDeltaSec > .3 &&
        rawSegmentMeters / timeDeltaSec <= limits.maxSpeedMs;
    final previousDistanceCapture = _measurementGeometry.distanceCapture ?? _lastAcceptedPositionTime;
    if (unresolvedHeldEndpoint) distanceDelta = 0;
    final ledger = _distanceLedger;
    final origin = state.startedAt;
    DateTime? admittedEnergyStart;
    int? admittedEnergyGeneration;
    var admittedEnergySupported = false;
    var admittedEnergyContinuous = false;
    if (!unresolvedHeldEndpoint && ledger != null && origin != null) {
      final previousCapture = previousDistanceCapture;
      // A recovery fix only anchors the next GPS-owned interval.
      if (recoveringFromSteps) {
        ledger.updateSources(
          atUs: captureReceipt.difference(origin).inMicroseconds,
          gpsAvailable: true,
          motionAvailable: false,
        );
      }
      final energySupported =
          distanceDelta == 0 ||
          precedingStationaryFix == null ||
          !precedingStationaryFix.isAfter(
            previousCapture ?? position.timestamp,
          );
      final energyContinuous = _rawSignalContinuity.pendingGapDurationSec == 0;
      final credited =
          !shouldBreakRouteForDisplay &&
          gpsGapDurationSec == 0 &&
          (_gpsSmoothingService.algorithm !=
                  GpsFilterAlgorithm.adaptiveIirSpeed ||
              smoothingUpdate.speedDistanceMeters != null) &&
          previousCapture != null &&
          ledger.credit(
            DistanceSource.gps,
            startUs: previousCapture.difference(origin).inMicroseconds,
            endUs: position.timestamp.difference(origin).inMicroseconds,
            meters: distanceDelta,
            accuracyMeters: position.accuracy,
            continuousCapture: energyContinuous,
            // A frozen accepted anchor may predate intervening zero-speed
            // fixes. Preserve the measured displacement, but never use that
            // entire interval as continuous positive locomotion evidence.
            supported: energySupported,
            measuredSpeedMs:
                position.speedAccuracy.isFinite &&
                    position.speedAccuracy > 0 &&
                    position.speedAccuracy <=
                        KinematicLimits.forActivity(
                          state.activityType,
                        ).maxSpeedMs &&
                    position.speed.isFinite &&
                    position.speed >= 0
                ? position.speed
                : null,
            receivedAtUs: captureReceipt.difference(origin).inMicroseconds,
          );
      if (credited) {
        admittedEnergyStart = previousCapture;
        admittedEnergyGeneration = ledger.generation;
        admittedEnergySupported = energySupported;
        admittedEnergyContinuous = energyContinuous;
        _refreshDefaultMotion();
      }
      if (!credited) {
        distanceDelta = 0;
        // A rejected capture span must also break the stored display geometry.
        // It cannot create a chord which the canonical ledger did not own.
        if (_gpsSmoothingService.usesSelectedDistance) {
          shouldBreakRouteForDisplay = true;
        }
      }
    }
    final creditedSeconds = previousDistanceCapture == null ? 0.0 :
        position.timestamp.difference(previousDistanceCapture).inMicroseconds / 1000000;
    if (shouldAddDistance && distanceDelta > 0 && creditedSeconds > 0) {
      _addSpeedSample(distanceDelta / creditedSeconds * 3.6);
    }
    _measurementGeometry.accept(point: routeCandidate, displayed: displayRoutePoint,
        breakRoute: shouldBreakRouteForDisplay,
        appendSmoothed: smoothingUpdate.shouldAppendRoutePoint,
        capturedAt: position.timestamp, holdDistanceCapture: holdDistanceCapture);
    // Append to mutable GpsPipeline buffer O(1)
    _gpsPipeline.appendAcceptedSegment(
      routeCandidate: routeCandidate,
      displayRoutePoint: displayRoutePoint,
      shouldBreakRouteForDisplay: shouldBreakRouteForDisplay,
      gpsGapDurationSec: gpsGapDurationSec,
      shouldAppendSmoothedPoint: smoothingUpdate.shouldAppendRoutePoint,
    );

    final activeUs = _stopwatch.elapsedMicroseconds;
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      captureReceipt,
      elapsedActiveUs: activeUs,
      energyClockRunning:
          state.status == RecordingState.active && _stopwatch.isRunning,
      distanceMeters: distanceDelta,
      canSupportMotion:
          !shouldBreakRouteForDisplay &&
          gpsGapDurationSec == 0 &&
          _isMoving(candidateSpeedKmh, state.activityType),
    );
    if (admittedEnergyStart != null && admittedEnergyGeneration != null) {
      _motionAccounting.recordAdmittedGpsEnergyEdge(
        start: admittedEnergyStart,
        end: position.timestamp,
        receivedAt: captureReceipt,
        elapsedActiveUs: activeUs,
        meters: distanceDelta,
        ledgerGeneration: admittedEnergyGeneration,
        supported: admittedEnergySupported,
        continuousCapture: admittedEnergyContinuous,
        active: state.status == RecordingState.active && _stopwatch.isRunning,
      );
    }
    final newDistanceM =
        ledger?.distanceMeters ?? (state.distanceMeters + distanceDelta);
    final newCalories = _computeCalories(
      distanceMeters: newDistanceM,
      durationSec: state.durationSeconds,
    );
    _lastAcceptedPositionTime = position.timestamp;
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _distanceAnchorPoint = livePoint;

    // Update lightweight metrics state (1Hz)
    state = state.copyWith(
      trackingMode: kOutdoorMode,
      recordingSource: 'gps',
      gpsFallbackActive: false,
      currentLatLng: livePoint,
      smoothedCurrentLatLng: displayRoutePoint,
      gpsGapMarker: shouldBreakRouteForDisplay
          ? routeCandidate
          : state.gpsGapMarker,
      isIndoorSyntheticRoute: false,
      gpsConfidence: smoothingUpdate.confidence,
      isStationaryByGps: smoothingUpdate.isStationary,
      distanceMeters: newDistanceM,
      gpsDistanceMeters: state.gpsDistanceMeters + distanceDelta,
      speedKmh: shouldAddDistance ? _computeSmoothedSpeed() : 0,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesBurned: newCalories.value,
      liveCaloriesAvailable: newCalories.available,
      isAutoPaused: false,
      isGpsSignalWeak: false,
      lastGpsGapDurationSec: gpsGapDurationSec,
    );

    if (!wasGpsLane && _motionAccounting.lane == 'gps') {
      _motionAccounting.recordGpsAnchor(
        position.timestamp,
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        energyClockRunning:
            state.status == RecordingState.active && _stopwatch.isRunning,
      );
    }

    // Periodic snapshot to state every 5s or on route break
    final now = _clock.now();
    final lastSnap = _lastRouteSnapshotTime;
    final shouldSnapshot =
        shouldBreakRouteForDisplay ||
        lastSnap == null ||
        now.difference(lastSnap) >= _kRouteStateSnapshotInterval;
    if (shouldSnapshot) {
      _flushRouteBufferToState(force: true);
    }

    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS-ACCEPT] segment=${segmentMeters.toStringAsFixed(2)}m '
        'raw=${rawSegmentMeters.toStringAsFixed(2)}m '
        'route=${routeSegmentMeters.toStringAsFixed(2)}m '
        'total=${newDistanceM.toStringAsFixed(2)}m routePoints=${_gpsPipeline.totalRoutePointsCount} '
        'source=gps addDistance=$shouldAddDistance breakDisplay=$shouldBreakRouteForDisplay '
        'gap=${gpsGapDurationSec.toStringAsFixed(1)}s',
      );
    }
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: state.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: gpsGapDurationSec,
      isGpsSignalWeak: state.isGpsSignalWeak,
    );
  }

  void _recordGpsDecision({
    required Position position,
    required TrackingGpsDecision decision,
    required String detail,
  }) {
    final previousAcceptedTime = _lastAcceptedPositionTime;
    final timeDeltaSec = previousAcceptedTime == null
        ? 0.0
        : position.timestamp.difference(previousAcceptedTime).inMilliseconds /
              1000.0;
    final debugEntry = GpsValidationDebugEntry.fromPosition(
      position: position,
      outcome: decision.outcome,
      reason: decision.reason,
      segmentMeters: decision.segmentMeters,
      routeSegmentMeters: decision.routeSegmentMeters,
      timeDeltaSec: timeDeltaSec,
      detail: detail,
    );
    _gpsPipeline.addDebugEntry(debugEntry, maxEntries: _kMaxGpsDebugEntries);

    if (kDebugMode) {
      debugPrint(
        '[GPS-VALIDATION] outcome=${decision.outcome.name} reason=${decision.reason.name} '
        'lat=${position.latitude.toStringAsFixed(6)} lng=${position.longitude.toStringAsFixed(6)} '
        'acc=${position.accuracy.toStringAsFixed(1)} speed=${position.speed.toStringAsFixed(2)} '
        'segment=${decision.segmentMeters.toStringAsFixed(2)} route=${decision.routeSegmentMeters.toStringAsFixed(2)} '
        'detail=$detail',
      );
    }
  }

  void _logTrajectoryPreprocessingShadow({
    required int index,
    required TrackingGpsDecision legacyDecision,
    required ProcessedTrajectoryPoint processed,
  }) {
    final legacyAccepted =
        legacyDecision.type == TrackingGpsDecisionType.acceptRoute ||
        legacyDecision.type == TrackingGpsDecisionType.seedRoute ||
        legacyDecision.type == TrackingGpsDecisionType.resetAnchor;
    final preprocessorAccepted = processed.isAccepted;

    if (legacyAccepted != preprocessorAccepted) {
      debugPrint(
        '[GPS-SHADOW-DIVERGENCE] #$index '
        'legacy=${legacyDecision.type.name}(${legacyDecision.reason.name}) vs '
        'preprocessor=${preprocessorAccepted ? "accept" : "reject"}(${processed.qualityFlags})',
      );
    }
  }

  void _refreshIndoorWatchdog() {
    _indoorDistanceTimer?.cancel();
    _indoorDistanceTimer = null;

    final isIndoorFallbackActive = !_requiresGpsTracking(state.activityType)
        ? state.trackingMode == kIndoorMode
        : state.gpsFallbackActive;
    if (state.status != RecordingState.active || !isIndoorFallbackActive) {
      return;
    }

    _indoorDistanceTimer = Timer.periodic(_kIndoorWatchdogTick, (_) {
      if (!mounted) return;
      final stillIndoorFallbackActive =
          !_requiresGpsTracking(state.activityType)
          ? state.trackingMode == kIndoorMode
          : state.gpsFallbackActive;
      if (state.status != RecordingState.active || !stillIndoorFallbackActive) {
        _indoorDistanceTimer?.cancel();
        _indoorDistanceTimer = null;
        return;
      }

      final now = _clock.now();
      final secondsSinceStep = _lastStepTime == null
          ? 999
          : now.difference(_lastStepTime!).inSeconds;
      if (!_usesOakTiming &&
          secondsSinceStep >= _kIndoorStallAutoPause.inSeconds) {
        state = state.copyWith(speedKmh: 0, isAutoPaused: true);
        debugPrint(
          '[Workout][FALLBACK] indoor watchdog stall '
          '(steps=${secondsSinceStep}s)',
        );
      }
    });
  }

  // UI ticker

  void _startTicker() {
    _uiTicker?.cancel();
    final timerGeneration = ++_gpsTimerGeneration;
    if (state.status == RecordingState.active && _stopwatch.isRunning) {
      _motionAccounting.observeGpsTimerEvent(
        _clock.now(),
        elapsedActiveUs: _stopwatch.elapsedMicroseconds,
        generation: timerGeneration,
        ordinal: 0,
        positive: false,
        running: true,
      );
    }
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || timerGeneration != _gpsTimerGeneration) return;
      _refreshExperimentalMotion();
      final elapsedSec = _stopwatch.elapsed.inSeconds;
      var liveSpeedKmh = state.speedKmh;
      var isAutoPaused = state.isAutoPaused;

      final tickNow = _clock.now();
      if (state.status == RecordingState.active) {
        _environmentController.heartbeat(tickNow);
        _reconcileDistanceSource();
      }
      if (state.recordingSource == 'step_fallback') {
        if (_usesOakTiming) {
          isAutoPaused = _resolveOakAutoPause(tickNow);
        } else if (_lastStepTime != null &&
            tickNow.difference(_lastStepTime!) >= _kStepAutoPause) {
          isAutoPaused = true;
        }
        if (isAutoPaused) liveSpeedKmh = 0;
      }

      if (state.recordingSource == 'gps') {
        final lastRawTime = _rawSignalContinuity.lastRawFixTimestamp;
        final hasRawGpsOutage =
            lastRawTime != null &&
            _clock.now().difference(lastRawTime).inSeconds >= 5;

        if (hasRawGpsOutage) {
          state = _sessionLifecycle.markGpsSignalWeak(current: state);
          // Grace period: for the first 5 seconds of signal loss, hold motion.
          // Beyond 5 seconds without sensor evidence, do not assume continuous
          // movement indefinitely until GPS or steps recover.
          final outageSec = _clock.now().difference(lastRawTime).inSeconds;
          if (outageSec > 5) {
            liveSpeedKmh = 0;
          } else {
            liveSpeedKmh = state.speedKmh;
          }
          isAutoPaused = false;
        } else if (_lastAcceptedPositionTime != null &&
            _clock.now().difference(_lastAcceptedPositionTime!).inSeconds >=
                5) {
          // Raw stream is healthy, but fixes are filtered (stationary).
          // Do NOT mark GPS signal weak; user is stationary.
          liveSpeedKmh = 0;
          isAutoPaused = false;
        }
      }

      final elapsedUs = _stopwatch.elapsedMicroseconds;
      _motionAccounting.observeWallClock(tickNow, elapsedActiveUs: elapsedUs);
      _motionAccounting.observeGpsTimerEvent(
        tickNow,
        elapsedActiveUs: elapsedUs,
        generation: timerGeneration,
        ordinal: timer.tick,
        positive: _isMoving(liveSpeedKmh, state.activityType),
        running: state.status == RecordingState.active && _stopwatch.isRunning,
      );
      if (_isMoving(liveSpeedKmh, state.activityType)) {
        if (state.recordingSource == 'gps') {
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
            distanceKm: state.distanceMeters / 1000.0,
            durationMs: elapsedUs ~/ Duration.microsecondsPerMillisecond,
          );

      state = state.copyWith(
        durationSeconds: elapsedSec,
        elapsedActiveMs: elapsedUs ~/ Duration.microsecondsPerMillisecond,
        movingTimeSeconds: movingTimeSec,
        speedKmh: liveSpeedKmh,
        avgSpeedKmh: avg,
        caloriesBurned: calories.value,
        liveCaloriesAvailable: calories.available,
        currentCadenceSpm: cadenceAvailable ? state.currentCadenceSpm : 0,
        isAutoPaused: isAutoPaused,
      );
      _syncLiveActivityState();
    });
  }

  double _computeSmoothedSpeed() {
    if (_speedSamples.isEmpty) return 0;
    final samples = _speedSamples.toList();
    double weightedSum = 0;
    double weightSum = 0;
    for (var i = 0; i < samples.length; i++) {
      final weight = (i + 1).toDouble();
      weightedSum += samples[i] * weight;
      weightSum += weight;
    }
    return weightSum > 0 ? weightedSum / weightSum : 0;
  }

  void _addSpeedSample(double speedKmh) {
    _speedSamples.addLast(speedKmh.clamp(0.0, 60.0));
    if (_speedSamples.length > _speedWindowSize) {
      _speedSamples.removeFirst();
    }
  }

  void _logGpsHealthEvent({
    required String eventType,
    required String message,
    required String reason,
    String logLevel = 'info',
    Object? error,
    Duration? silence,
    Map<String, dynamic>? payloadOverrides,
  }) {
    final workoutId = state.sessionId;
    if (workoutId == null || workoutId.isEmpty) return;

    final lastGpsAgeSeconds = _lastGpsEventTime == null
        ? null
        : _clock.now().difference(_lastGpsEventTime!).inSeconds;

    final payload = <String, dynamic>{
      'reason': reason,
      'activity_type': state.activityType,
      'tracking_mode': state.trackingMode,
      'recording_source': state.recordingSource,
      'gps_fallback_active': state.gpsFallbackActive,
      'mode_decision_locked': state.modeDecisionLocked,
      'recording_status': state.status.name,
      'duration_seconds': state.durationSeconds,
      'distance_meters': state.distanceMeters,
      'avg_speed_kmh': state.avgSpeedKmh,
      'route_point_count': state.routePoints.length,
      'last_gps_event_age_sec': lastGpsAgeSeconds,
      if (silence != null) 'stream_silence_sec': silence.inSeconds,
      if (error != null) 'error': error.toString(),
      ...?payloadOverrides,
    };

    unawaited(
      _recordingCoordinator.logProcessingEvent(
        workoutId: workoutId,
        eventType: eventType,
        message: message,
        payload: payload,
        logLevel: logLevel,
      ),
    );
  }

  bool _isMoving(double speedKmh, String activityType) {
    return _trackingEngine.isMoving(speedKmh, activityType);
  }

  List<WorkoutLapSplit> _captureLapSplits(double totalDistanceMeters) {
    var splits = state.lapSplits;
    if (_hasUnallocatableLapJump) return splits;
    final nextBoundaryM = _nextLapIndex * 1000.0;
    if (totalDistanceMeters < nextBoundaryM) return splits;

    final elapsedSec = _stopwatch.elapsed.inSeconds;
    final availableSec = elapsedSec - _lastSplitElapsedSec;
    final boundariesCrossed =
        ((totalDistanceMeters - _lastSplitDistanceMeters) / 1000.0).floor();

    // Multi-km jump in a single accepted event or zero elapsed duration:
    // never fabricate 1-second minimums or invent unmeasured boundary times.
    if (boundariesCrossed >= 2 || availableSec <= 0) {
      _hasUnallocatableLapJump = true;
      return splits;
    }

    final lapDistanceMeters = nextBoundaryM - _lastSplitDistanceMeters;
    final lapDistanceKm = lapDistanceMeters / 1000.0;
    final lapPace = lapDistanceKm > 0
        ? availableSec / 60.0 / lapDistanceKm
        : 0.0;

    splits = [
      ...splits,
      WorkoutLapSplit(
        index: _nextLapIndex,
        distanceKm: lapDistanceKm,
        durationSeconds: availableSec,
        paceMinPerKm: lapPace,
      ),
    ];
    _lastSplitElapsedSec = elapsedSec;
    _lastSplitDistanceMeters = nextBoundaryM;
    _nextLapIndex += 1;
    return splits;
  }

  List<WorkoutLapSplit> _finalizeLapSplits({
    required double totalDistanceMeters,
    required int finalDurationSec,
  }) {
    var splits = _captureLapSplits(totalDistanceMeters);
    if (_hasUnallocatableLapJump) return splits;

    final remainderMeters = totalDistanceMeters - _lastSplitDistanceMeters;
    final remainderSec = finalDurationSec - _lastSplitElapsedSec;
    // Exact km boundary (or zero distance): never emit a zero-length duplicate lap.
    if (remainderMeters <= 1e-6) return splits;
    // Never fabricate a 1s minimum or emit >1km partial split; keep unallocated explicitly.
    if (remainderSec <= 0 || remainderMeters > 1000.0 + 1e-6) return splits;

    final remainderKm = remainderMeters / 1000.0;
    splits = [
      ...splits,
      WorkoutLapSplit(
        index: _nextLapIndex,
        distanceKm: remainderKm,
        durationSeconds: remainderSec,
        paceMinPerKm: remainderSec / 60.0 / remainderKm,
      ),
    ];
    _lastSplitElapsedSec = finalDurationSec;
    _lastSplitDistanceMeters = totalDistanceMeters;
    _nextLapIndex += 1;
    return splits;
  }

  // Crash-recovery checkpointing (H4)
  // Summary writes do not make raw GPS/step records atomic or flush the
  // coordinator's outstanding async writes. A process kill or disk error
  // can lose the most recent summary and any raw samples not yet durable.
  void _startCheckpointTimer() {
    _checkpointTimer?.cancel();
    _checkpointTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(_persistCheckpoint());
    });
  }

  Future<void> _persistCheckpoint({bool force = false}) async {
    if (!mounted ||
        _persistence.isSealed ||
        (!force && _persistence.hasPendingCheckpoint) ||
        (!force &&
            state.status == RecordingState.paused &&
            _pauseCheckpointSaved) ||
        (state.status != RecordingState.active &&
            state.status != RecordingState.paused)) {
      return;
    }
    // Save early, not only after a long run; an empty session is not a workout.
    if (state.durationSeconds <= 0 &&
        state.distanceMeters <= 0 &&
        state.stepCount <= 0) {
      return;
    }

    _refreshExperimentalMotion();
    try {
      final isPauseSnapshot = state.status == RecordingState.paused;
      final userId = _recordingOwnerId ??=
          _ref.read(currentUserIdProvider) ?? 'local_user';
      _flushRouteBufferToState(force: true);
      final currentProfile = UserProfile(
        id: 'active-session',
        userId: userId,
        weightKg: _weightKg,
        heightCm: (_heightCm ?? 170).clamp(50.0, 250.0),
        legacyAge: 0,
        gender: _gender ?? 'male',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
      final finalization = _sessionFinalizer.finalize(
        state: state,
        userId: userId,
        finishedAt: _clock.now(),
        caloriesBurned: state.caloriesBurned,
        fallbackStrideLengthMeters: state.strideLengthMeters,
        trackingEngine: _trackingEngine,
        rawGpsPositions: List<Position>.unmodifiable(_rawGpsPositions),
        filteredRouteSegments: List<List<LatLng>>.unmodifiable(
          (state.smoothedRouteSegments.isNotEmpty
                  ? state.smoothedRouteSegments
                  : state.routeSegments)
              .where((segment) => segment.isNotEmpty)
              .map((segment) => List<LatLng>.unmodifiable(segment)),
        ),
        gpsAlgorithm: _gpsSmoothingService.algorithmName,
        enableTrajectoryReconstruction: false,
        userProfile: currentProfile,
        weightProvenance: _weightProvenance,
        motionCoverage: _motionAccounting.buildSnapshot(
          elapsedActiveUs: _stopwatch.elapsedMicroseconds,
          manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
        ),
        distanceLedger: _distanceLedger,
        motionValidation: _motionValidationSnapshot,
        motionDistanceSources: Map.unmodifiable(_motionDistanceSources),
        runningCalibrationReference: _ref
            .read(androidRunningCalibrationProvider)
            ?.profile
            .evidenceRevision,
        hasUnallocatableLapJump: _hasUnallocatableLapJump,
      );

      final repo = _ref.read(workoutRepositoryProvider);
      // A checkpoint is a recoverable partial summary, not a final artifact.
      // Repository sync must preserve this distinction.
      final checkpointMetrics =
          jsonDecode(finalization.session.routeMatchMetricsJson)
              as Map<String, dynamic>;
      final checkpointSession = finalization.session.copyWith(
        routeMatchMetricsJson: jsonEncode({
          ...checkpointMetrics,
          'recording_checkpoint': true,
        }),
      );
      await _persistence.checkpoint(
        () async {
          await repo.cacheSessionLocal(checkpointSession, isSynced: false);
          if (isPauseSnapshot) _pauseCheckpointSaved = true;
        },
        force: force,
        onError: (error, stack) {
          debugPrint(
            '[Workout] Checkpoint write failed; next tick/pause retries: $error\n$stack',
          );
        },
      );
    } catch (e) {
      debugPrint('[Workout] Checkpoint persist error: $e');
    }
  }

  // Cleanup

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
