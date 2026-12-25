import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_epoch.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_preflight.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_tracking_modes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';

typedef _StepAdmission = ({
  int rawDelta,
  DateTime? capturedAt,
  DateTime receipt,
});
typedef _StepEvidence = ({
  int movingTime,
  MotionValidationResult validation,
  bool nativeDistancePlausible,
  DateTime? countIntervalStart,
});

/// Live step admission, canonical distance projection, and motion evidence.
/// Session publication remains solely with the injected owner.
final class RecordMotionFeature {
  RecordMotionFeature({
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required DateTime Function() now,
    required int Function() elapsedActiveUs,
    required int Function() elapsedSeconds,
    required AdaptiveDistanceLedger? Function() ledger,
    required double? Function() pedestrianStepMeters,
    required GuidedRunTimeline? Function() guidedRun,
    required double? Function() walkingStepMeters,
    required double? Function() personalRunningStepMeters,
    required void Function(int) onIodStepDelta,
    required void Function() reconcileDistanceSource,
    required void Function() disableOfflineReconstruction,
    required bool Function(DateTime) hasFreshStationaryDistanceEvidence,
    required ({int value, bool available}) Function({
      double? distanceMeters,
      int? durationSec,
      WorkoutSessionState? snapshot,
    })
    computeCalories,
    required List<WorkoutLapSplit> Function(double) captureLapSplits,
    required RecordStepPreflightPort stepPreflight,
    required RecordStepObservationPolicy stepObservationPolicy,
    required RecordMotionTimeline motionTimeline,
    required RecordStepEpoch stepEpoch,
    required RecordOakActivityTimeline oakTimeline,
    required RecordGpsTimeline gpsTimeline,
    required NativeStepDistanceAuthority nativeDistanceAuthority,
    required WorkoutMotionAccounting motionAccounting,
    required RecordMotionEvidencePort motionEvidenceValidator,
    required StepMotionGate stepMotionGate,
    required RecordDistanceStateReducer distanceStateReducer,
    required WorkoutTrackingEngine trackingEngine,
    required WorkoutEnvironmentController environmentController,
    required WorkoutRecordingCoordinator recordingCoordinator,
    required Map<String, double> motionDistanceSources,
  }) : _readState = readState,
       _publish = publish,
       _now = now,
       _elapsedActiveUs = elapsedActiveUs,
       _elapsedSeconds = elapsedSeconds,
       _ledger = ledger,
       _pedestrianStepMeters = pedestrianStepMeters,
       _guidedRun = guidedRun,
       _walkingStepMeters = walkingStepMeters,
       _personalRunningStepMeters = personalRunningStepMeters,
       _onIodStepDelta = onIodStepDelta,
       _reconcileDistanceSource = reconcileDistanceSource,
       _disableOfflineReconstruction = disableOfflineReconstruction,
       _hasFreshStationaryDistanceEvidence = hasFreshStationaryDistanceEvidence,
       _computeCalories = computeCalories,
       _captureLapSplits = captureLapSplits,
       _stepPreflight = stepPreflight,
       _stepObservationPolicy = stepObservationPolicy,
       _motionTimeline = motionTimeline,
       _stepEpoch = stepEpoch,
       _oakTimeline = oakTimeline,
       _gpsTimeline = gpsTimeline,
       _nativeDistanceAuthority = nativeDistanceAuthority,
       _motionAccounting = motionAccounting,
       _motionEvidenceValidator = motionEvidenceValidator,
       _stepMotionGate = stepMotionGate,
       _distanceStateReducer = distanceStateReducer,
       _trackingEngine = trackingEngine,
       _environmentController = environmentController,
       _recordingCoordinator = recordingCoordinator,
       _motionDistanceSources = motionDistanceSources;

  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final DateTime Function() _now;
  final int Function() _elapsedActiveUs;
  final int Function() _elapsedSeconds;
  final AdaptiveDistanceLedger? Function() _ledger;
  final double? Function() _pedestrianStepMeters;
  final GuidedRunTimeline? Function() _guidedRun;
  final double? Function() _walkingStepMeters;
  final double? Function() _personalRunningStepMeters;
  final void Function(int) _onIodStepDelta;
  final void Function() _reconcileDistanceSource;
  final void Function() _disableOfflineReconstruction;
  final bool Function(DateTime) _hasFreshStationaryDistanceEvidence;
  final ({int value, bool available}) Function({
    double? distanceMeters,
    int? durationSec,
    WorkoutSessionState? snapshot,
  })
  _computeCalories;
  final List<WorkoutLapSplit> Function(double) _captureLapSplits;
  final RecordStepPreflightPort _stepPreflight;
  final RecordStepObservationPolicy _stepObservationPolicy;
  final RecordMotionTimeline _motionTimeline;
  final RecordStepEpoch _stepEpoch;
  final RecordOakActivityTimeline _oakTimeline;
  final RecordGpsTimeline _gpsTimeline;
  final NativeStepDistanceAuthority _nativeDistanceAuthority;
  final WorkoutMotionAccounting _motionAccounting;
  final RecordMotionEvidencePort _motionEvidenceValidator;
  final StepMotionGate _stepMotionGate;
  final RecordDistanceStateReducer _distanceStateReducer;
  final WorkoutTrackingEngine _trackingEngine;
  final WorkoutEnvironmentController _environmentController;
  final WorkoutRecordingCoordinator _recordingCoordinator;
  final Map<String, double> _motionDistanceSources;

  DateTime? _pausedNativeSession;
  DateTime? _pausedNativeCapture;
  DateTime? _pendingNativeSession;
  final _pendingNativeMotion =
      <DateTime, ({DateTime start, StepSensorSource source})>{};

  WorkoutSessionState get _processingState => _readState();
  set _processingState(WorkoutSessionState next) => _publish(next);

  bool hasGpsMotionSupport(DateTime start, DateTime end) {
    final origin = _processingState.startedAt;
    return origin != null &&
        (_ledger()?.supportsGpsMovement(
              start.difference(origin).inMicroseconds,
              end.difference(origin).inMicroseconds,
            ) ??
            false);
  }

  Map<String, Object?> get motionValidationSnapshot =>
      _stepMotionGate.validationSnapshot;

  void clearDefaultObservations() {
    if (_stepMotionGate.experimentalPolicy != null) return;
    _stepMotionGate.clearObservationWindow();
    _motionTimeline.clearMotionCapture();
    _pendingNativeMotion.clear();
  }

  void refreshDefaultMotion() {
    if (_stepMotionGate.experimentalPolicy != null ||
        _processingState.status != RecordingState.active) {
      return;
    }
    final previous = _stepMotionGate.acceptedSteps;
    final ledger = _ledger();
    _stepMotionGate.reconcileGpsSupport(
      hasGpsMotionSupport,
      now: _now(),
      gpsRevision: (
        ledger,
        ledger?.generation,
        _gpsTimeline.lastAcceptedCapture,
        ledger?.supportedMilliseconds,
      ),
    );
    _drainNativeMotion();
    _drainNativeDistances();
    final delta = _stepMotionGate.acceptedSteps - previous;
    if (delta <= 0) return;
    _processingState = _processingState.copyWith(
      stepCount: _processingState.stepCount + delta,
      movingTimeSeconds: math.min(
        _motionAccounting.movingSeconds,
        _elapsedSeconds(),
      ),
    );
    final kcal = _computeCalories();
    _processingState = _processingState.copyWith(
      caloriesBurned: kcal.value,
      liveCaloriesAvailable: kcal.available,
      avgCadenceSpm: _stepMotionGate.supportedCadenceSpm?.round() ?? 0,
    );
    final now = _now();
    _motionTimeline.recordSupportedStep(
      _stepMotionGate.lastAcceptedStepTime ?? now,
    );
    _motionTimeline.recordNativeDisplayCapture(
      _stepMotionGate.lastAcceptedStepTime,
      receivedAt: now,
    );
    _environmentController.addStepDelta(delta, now: now);
    _onIodStepDelta(delta);
  }

  void _drainNativeMotion() {
    final receipt = _now();
    final elapsedUs = _elapsedActiveUs();
    _pendingNativeMotion.removeWhere((end, interval) {
      final decision = _stepMotionGate.decisionAt(end);
      if (decision?.decision == MotionDecision.accepted &&
          decision?.reason == 'acceleration_rhythm') {
        _motionAccounting.recordAcceptedNativeMotionInterval(
          start: interval.start,
          end: end,
          receivedAt: receipt,
          elapsedActiveUs: elapsedUs,
          source: interval.source,
        );
      }
      return decision == null ||
          decision.terminal ||
          receipt.difference(end) > StepMotionGate.observationHistory;
    });
  }

  void _drainNativeDistances() {
    final ledger = _ledger();
    final origin = _processingState.startedAt;
    if (ledger == null || origin == null) return;
    for (final credit in _nativeDistanceAuthority.drainValidated(
      gate: _stepMotionGate,
      ledger: ledger,
      origin: origin,
      receivedAt: _now(),
    )) {
      _motionTimeline.recordSupportedStep(credit.capture);
      _motionTimeline.recordNativeDisplayCapture(
        credit.capture,
        receivedAt: _now(),
      );
      _motionAccounting.recordAdmittedNativeDistance(
        start: credit.start,
        end: credit.capture,
        receivedAt: _now(),
        elapsedActiveUs: _elapsedActiveUs(),
        meters: credit.meters,
      );
      applyIndoorNativeDistance(
        credit.meters,
        usedNativeDistance: credit.nativeDistance,
        estimateSource: credit.estimateSource,
      );
    }
  }

  void refreshExperimentalMotion({bool finish = false}) {
    if (_stepMotionGate.experimentalPolicy == null) {
      refreshDefaultMotion();
      return;
    }
    if (_processingState.status != RecordingState.active) {
      return;
    }
    _stepMotionGate.resolvePending(_now(), gpsSupports: hasGpsMotionSupport);
    if (finish) _stepMotionGate.finishPending();
    final accepted = _stepMotionGate.acceptedSteps;
    final delta = accepted - _processingState.stepCount;
    if (delta > 0) {
      _processingState = _processingState.copyWith(stepCount: accepted);
      _motionTimeline.recordSupportedStep(_now());
      _motionTimeline.recordNativeDisplayCapture(
        _stepMotionGate.lastAcceptedStepTime,
        receivedAt: _now(),
      );
      _environmentController.addStepDelta(delta, now: _now());
      _onIodStepDelta(delta);
    }
    final ledger = _ledger();
    final origin = _processingState.startedAt;
    if (ledger == null || origin == null) return;
    final credits = _nativeDistanceAuthority.drainValidated(
      gate: _stepMotionGate,
      ledger: ledger,
      origin: origin,
      receivedAt: _now(),
    );
    for (final credit in credits) {
      if (credit.meters > 0) {
        _motionTimeline.recordSupportedStep(_now());
        _motionTimeline.recordNativeDisplayCapture(
          credit.capture,
          receivedAt: _now(),
        );
      }
      applyIndoorNativeDistance(
        credit.meters,
        usedNativeDistance: credit.nativeDistance,
        estimateSource: credit.estimateSource,
      );
    }
  }

  void onStepUpdate(WorkoutStepUpdate update) {
    final admission = _admitStepObservation(update);
    if (admission == null) return;
    final evidence = _validateStepEvidence(update, admission);
    if (evidence == null) return;
    _applyValidatedStep(update, admission, evidence);
  }

  _StepAdmission? _admitStepObservation(WorkoutStepUpdate update) {
    final preflight = _stepPreflight.classify(
      update: update,
      activityType: _processingState.activityType,
      isActive: _processingState.status == RecordingState.active,
      isPaused: _processingState.status == RecordingState.paused,
      resumedAt: _motionTimeline.resumedAt,
      lastObservedActiveSteps: _stepEpoch.lastObservedActiveSteps,
      now: _now,
      policy: _stepObservationPolicy,
    );
    switch (preflight.kind) {
      case RecordStepAdmissionKind.excludedActivity:
      case RecordStepAdmissionKind.ignore:
      case RecordStepAdmissionKind.staleTotal:
      case RecordStepAdmissionKind.inactive:
        return null;
      case RecordStepAdmissionKind.oakWindow:
        _nativeDistanceAuthority.reset();
        if (update.source == StepSensorSource.forestOak && !update.isPaused) {
          _observeOakActivity(
            update.oakActivity!,
            capturedAt: update.capturedAt,
          );
        }
        return null;
      case RecordStepAdmissionKind.xuEvidence:
        _recordXuObservation(update.observedXuSteps, update.timestamp);
        return null;
      case RecordStepAdmissionKind.paused:
        if (update.capturedAt != null &&
            (update.source == StepSensorSource.iosCoreMotion ||
                update.source == StepSensorSource.androidStepCounter)) {
          _pausedNativeSession = _processingState.startedAt;
          _pausedNativeCapture = update.capturedAt;
        }
        _nativeDistanceAuthority.changeLane(null, _now());
        _stepEpoch.observeNativeWhilePaused(update.activeSessionSteps);
        _processingState = _processingState.copyWith(currentCadenceSpm: 0);
        return null;
      case RecordStepAdmissionKind.preResume:
        if (update.capturedAt != null &&
            (update.source == StepSensorSource.iosCoreMotion ||
                update.source == StepSensorSource.androidStepCounter)) {
          _pausedNativeSession = _processingState.startedAt;
          _pausedNativeCapture = update.capturedAt;
        }
        _stepEpoch.consumeHistoricalNative(update.activeSessionSteps);
        return null;
      case RecordStepAdmissionKind.active:
        break;
    }
    if (_pausedNativeSession != null &&
        _pausedNativeSession == _processingState.startedAt &&
        _motionTimeline.resumedAt != null &&
        _pausedNativeCapture != null &&
        !_pausedNativeCapture!.isBefore(_motionTimeline.resumedAt!) &&
        !_pausedNativeCapture!.isAfter(preflight.receivedAt!)) {
      _motionTimeline.recordMotionCapture(_pausedNativeCapture!);
    }
    _pausedNativeSession = null;
    _pausedNativeCapture = null;
    final capturedAt = update.capturedAt;
    final receipt = preflight.receivedAt!;
    final elapsedActiveUs = _elapsedActiveUs();
    _motionAccounting.observeWallClock(
      receipt,
      elapsedActiveUs: elapsedActiveUs,
    );
    if (update.source != StepSensorSource.unknown) {
      if (_motionTimeline.observeSource(update.source)) {
        _oakTimeline.clear();
        _motionTimeline.clearMotionCapture();
        _stepMotionGate.clearObservationWindow();
      }
      _motionAccounting.observeStepSource(_motionTimeline.source);
    }
    _motionTimeline.setNativeDistanceAvailable(
      update.source == StepSensorSource.iosCoreMotion &&
          update.nativeDistanceDeltaMeters != null &&
          update.nativeDistanceDeltaMeters!.isFinite &&
          update.nativeDistanceDeltaMeters! >= 0 &&
          update.nativeDistanceStartedAt != null &&
          capturedAt != null &&
          capturedAt.isAfter(update.nativeDistanceStartedAt!) &&
          !capturedAt.isAfter(receipt),
    );
    if (update.source != StepSensorSource.iosCoreMotion &&
        update.source != StepSensorSource.androidStepCounter) {
      // A non-native producer cannot complete a native distance interval.
      _nativeDistanceAuthority.reset();
    }
    final rawDelta = _stepEpoch.acceptNative(
      totalSessionSteps: update.totalSessionSteps,
      activeSessionSteps: update.activeSessionSteps,
    );

    if (update.source == StepSensorSource.xuRunning) {
      // Phone shake still produces Xu detections. Keep their evidence while
      // excluding this source from workout steps, cadence and GPS fallback.
      _recordXuObservation(rawDelta, update.timestamp);
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }

    // Oak reports one rounded, indivisible count per batch. Reconcile
    // only its own capture support, never the last GPS fix at receipt alone.
    if (_processingState.activityType.toLowerCase() == 'walking' &&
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
          startedAt: _processingState.startedAt,
          workoutId: _processingState.sessionId,
          observationTime: update.timestamp,
          deviceSource: forestOakStationaryObservationSource,
        );
      }
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }

    return (rawDelta: rawDelta, capturedAt: capturedAt, receipt: receipt);
  }

  _StepEvidence? _validateStepEvidence(
    WorkoutStepUpdate update,
    _StepAdmission admission,
  ) {
    final capturedAt = admission.capturedAt;
    final stationaryLock =
        requiresGpsTracking(_processingState.activityType) &&
        _hasFreshStationaryDistanceEvidence(capturedAt ?? update.timestamp);
    final result = _motionEvidenceValidator.validate(
      input: RecordMotionEvidenceInput(
        update: update,
        rawDelta: admission.rawDelta,
        capturedAt: capturedAt,
        receivedAt: admission.receipt,
        activityType: _processingState.activityType,
        startedAt: _processingState.startedAt,
        sessionId: _processingState.sessionId,
        currentMovingTimeSeconds: _processingState.movingTimeSeconds,
        stationaryGpsLock: stationaryLock,
        isOutdoor: _processingState.sensorEnvironmentHint == 'outdoor',
        pedestrianStepMeters: _pedestrianStepMeters(),
      ),
      elapsedActiveUs: () => _elapsedActiveUs(),
      elapsedSeconds: () => _elapsedSeconds(),
    );
    if (_stepMotionGate.experimentalPolicy != null) {
      _onExperimentalNativeUpdate(update, result.validation);
      return null;
    }
    if (_pendingNativeSession != _processingState.startedAt) {
      _pendingNativeSession = _processingState.startedAt;
      _pendingNativeMotion.clear();
    }
    _pendingNativeMotion.removeWhere(
      (end, _) =>
          admission.receipt.difference(end) > StepMotionGate.observationHistory,
    );
    if (result.validation.decision != MotionDecision.accepted) {
      final recoverable =
          result.validation.decision == MotionDecision.uncertain &&
          result.validation.reason == 'insufficient_aligned_motion';
      if (recoverable &&
          admission.rawDelta > 0 &&
          result.countIntervalStart != null &&
          capturedAt != null &&
          (update.source == StepSensorSource.iosCoreMotion ||
              update.source == StepSensorSource.androidStepCounter)) {
        _pendingNativeMotion[capturedAt] = (
          start: result.countIntervalStart!,
          source: update.source,
        );
        while (_pendingNativeMotion.length >
            StepMotionGate.maxPendingIntervals) {
          _pendingNativeMotion.remove(_pendingNativeMotion.keys.first);
        }
      }
      if (recoverable || (admission.rawDelta == 0 && capturedAt != null)) {
        // Establish ownership while evidence waits; no metric is credited yet.
        _reconcileDistanceSource();
        _deferNativeDistance(
          update,
          nativeDistancePlausible: result.nativeDistancePlausible,
          acceptedSteps: admission.rawDelta,
          countIntervalStart: result.countIntervalStart,
        );
      } else {
        // Consume the rejected count baseline without resurrecting its metres.
        _nativeDistanceAuthority.accept(
          update,
          lane: _processingState.recordingSource,
          activityType: _processingState.activityType,
          active: true,
          receivedAt: admission.receipt,
          acceptedSteps: 0,
          nativeDistancePlausible: false,
        );
      }
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return null;
    }
    return (
      movingTime: result.movingTime,
      validation: result.validation,
      nativeDistancePlausible: result.nativeDistancePlausible,
      countIntervalStart: result.countIntervalStart,
    );
  }

  void _deferNativeDistance(
    WorkoutStepUpdate update, {
    bool nativeDistancePlausible = true,
    int? acceptedSteps,
    DateTime? countIntervalStart,
  }) {
    final distance = _nativeDistanceAuthority.accept(
      update,
      lane: _processingState.recordingSource,
      activityType: _processingState.activityType,
      active: _processingState.status == RecordingState.active,
      receivedAt: _now(),
      metersPerStep: _pedestrianStepMeters(),
      resolveStepLength: _guidedRun() == null ? null : _resolveGuidedLength,
      nativeDistancePlausible: nativeDistancePlausible,
      acceptedSteps: acceptedSteps,
      countIntervalStart: countIntervalStart,
    );
    final start = _nativeDistanceAuthority.acceptedStart;
    final ledger = _ledger();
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
        estimateSource:
            _nativeDistanceAuthority.estimateSource ?? _estimateSource(),
      );
    }
  }

  void _applyValidatedStep(
    WorkoutStepUpdate update,
    _StepAdmission admission,
    _StepEvidence evidence,
  ) {
    final rawDelta = admission.rawDelta;
    final receipt = admission.receipt;
    final movingTime = evidence.movingTime;
    final motionResult = evidence.validation;
    final changedMovingTime = movingTime != _processingState.movingTimeSeconds;

    final requiresGps = requiresGpsTracking(_processingState.activityType);
    final acceptedSteps = _processingState.stepCount + rawDelta;
    final stepDecision = _trackingEngine.evaluateStepUpdate(
      sessionSteps: acceptedSteps,
      currentStepCount: _processingState.stepCount,
      activityType: _processingState.activityType,
      requiresGpsTracking: requiresGps,
      gpsFallbackActive: _processingState.gpsFallbackActive,
      recordingSource: _processingState.recordingSource,
      lastAcceptedPositionTime: _gpsTimeline.lastAcceptedCapture,
      now: update.timestamp,
    );

    final delta = stepDecision.delta;

    _processingState = _processingState.copyWith(
      stepCount: acceptedSteps,
      movingTimeSeconds: movingTime,
      durationSeconds: changedMovingTime
          ? math.max(_processingState.durationSeconds, _elapsedSeconds())
          : _processingState.durationSeconds,
      researchDetectedSteps:
          _processingState.researchDetectedSteps +
          (update.source == StepSensorSource.oxfordWpd
              ? math.max(0, delta)
              : 0),
      forestOakDetectedSteps:
          _processingState.forestOakDetectedSteps +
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
      _processingState = _processingState.copyWith(
        caloriesBurned: kcal.value,
        liveCaloriesAvailable: kcal.available,
      );
    }
    if (delta > 0) {
      _environmentController.addStepDelta(delta, now: _now());
      _onIodStepDelta(delta);
    }

    if (requiresGps &&
        _processingState.sensorEnvironmentHint == 'outdoor' &&
        _hasFreshStationaryDistanceEvidence(update.timestamp)) {
      _nativeDistanceAuthority.reset();
      return;
    }

    if (delta > 0) {
      _motionTimeline.recordNativeDisplayCapture(
        admission.capturedAt,
        receivedAt: receipt,
      );
    }
    _reconcileDistanceSource();

    // State listeners above may advance the ledger's source-control clock.
    // Admit distance after those controls, preserving their causal ordering.
    final distanceReceipt = _now();
    final gapLedger = _ledger();
    final gapCapture = update.capturedAt;
    final gapOrigin = _processingState.startedAt;
    // Resolve the native device/model span first; only the ledger can decide
    // whether the complete capture window is still unmeasured. Never steal
    // an active GPS span while a fresh GPS fix is within the 5 s budget.
    final lastGps = _gpsTimeline.lastAcceptedCapture;
    final awaitingFreshGpsEdge =
        _processingState.recordingSource == 'gps' &&
        !_processingState.gpsFallbackActive &&
        !_gpsTimeline.needsAnchorReset &&
        lastGps != null &&
        gapCapture != null &&
        !gapCapture.isBefore(lastGps) &&
        gapCapture.difference(lastGps) <= AdaptiveSourceArbiter.gpsFreshness;
    final nativeGap =
        requiresGps &&
        delta > 0 &&
        gapLedger != null &&
        gapOrigin != null &&
        gapCapture != null &&
        !awaitingFreshGpsEdge;
    if (!requiresGps || _processingState.gpsFallbackActive || nativeGap) {
      if (delta > 0) _motionTimeline.recordSupportedStep(receipt);
      final nativeDistanceMeters = _nativeDistanceAuthority.accept(
        update,
        lane: nativeGap ? 'step_fallback' : _processingState.recordingSource,
        activityType: _processingState.activityType,
        active: true,
        receivedAt: distanceReceipt,
        metersPerStep: _pedestrianStepMeters(),
        resolveStepLength: _guidedRun() == null ? null : _resolveGuidedLength,
        nativeDistancePlausible: evidence.nativeDistancePlausible,
        acceptedSteps: rawDelta,
        countIntervalStart: evidence.countIntervalStart,
      );
      if (nativeDistanceMeters != null) {
        final ledger = _ledger();
        final start = _nativeDistanceAuthority.acceptedStart;
        final origin = _processingState.startedAt;
        if (ledger == null ||
            (start != null &&
                origin != null &&
                (nativeGap && nativeDistanceMeters > 0
                    ? ledger.creditMotionGap(
                        startUs: start.difference(origin).inMicroseconds,
                        endUs: update.capturedAt!
                            .difference(origin)
                            .inMicroseconds,
                        meters: nativeDistanceMeters,
                        supported:
                            motionResult.decision == MotionDecision.accepted,
                        receivedAtUs: distanceReceipt
                            .difference(origin)
                            .inMicroseconds,
                      )
                    : ledger.credit(
                        DistanceSource.motion,
                        startUs: start.difference(origin).inMicroseconds,
                        endUs: update.capturedAt!
                            .difference(origin)
                            .inMicroseconds,
                        meters: nativeDistanceMeters,
                        supported:
                            motionResult.decision == MotionDecision.accepted,
                        receivedAtUs: distanceReceipt
                            .difference(origin)
                            .inMicroseconds,
                      )))) {
          if (nativeDistanceMeters > 0) {
            _motionTimeline.recordSupportedStep(receipt);
          }
          if (start != null && ledger != null) {
            _motionAccounting.recordAdmittedNativeDistance(
              start: start,
              end: update.capturedAt!,
              receivedAt: distanceReceipt,
              elapsedActiveUs: _elapsedActiveUs(),
              meters: nativeDistanceMeters,
            );
          }
          applyIndoorNativeDistance(
            nativeDistanceMeters,
            estimateSource: _nativeDistanceAuthority.estimateSource,
          );
          if (nativeGap &&
              _processingState.recordingSource == 'gps' &&
              !ledger!.hasGpsMeasurementAfter(
                update.capturedAt!.difference(origin!).inMicroseconds,
              )) {
            _gpsTimeline.requestAnchorReset();
          }
        }
      }
      if (nativeGap) {
        _nativeDistanceAuthority.changeLane(
          _processingState.recordingSource,
          distanceReceipt,
        );
      }
    } else {
      _nativeDistanceAuthority.accept(
        update,
        lane: _processingState.recordingSource,
        activityType: _processingState.activityType,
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
      refreshExperimentalMotion(finish: true);
      _nativeDistanceAuthority.reset();
      _processingState = _processingState.copyWith(
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
      );
      return;
    }
    // Native cadence can parameterize the existing Running estimate; it is
    // never independent locomotion proof and uncertain metres are held below.
    _processingState = _processingState.copyWith(
      currentCadenceSpm: update.isCadenceAvailable
          ? update.currentCadenceSpm
          : 0,
    );
    refreshExperimentalMotion();
    _reconcileDistanceSource();
    final distance = _nativeDistanceAuthority.accept(
      update,
      lane: _processingState.recordingSource,
      activityType: _processingState.activityType,
      active: true,
      receivedAt: _now(),
      metersPerStep: _pedestrianStepMeters(),
      resolveStepLength: _guidedRun() == null ? null : _resolveGuidedLength,
    );
    final start = _nativeDistanceAuthority.acceptedStart;
    final ledger = _ledger();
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
        estimateSource:
            _nativeDistanceAuthority.estimateSource ?? _estimateSource(),
      );
    }
    refreshExperimentalMotion();
  }

  bool get _usesOakTiming =>
      _processingState.activityType.toLowerCase() == 'walking' &&
      (_motionTimeline.source == StepSensorSource.forestOak ||
          _motionTimeline.source == StepSensorSource.unknown);

  void _observeOakActivity(OakActivityEpoch activity, {DateTime? capturedAt}) {
    _oakTimeline.observe(
      activity: activity,
      capturedAt: capturedAt,
      now: _now(),
      activeSince: _motionTimeline.resumedAt ?? _processingState.startedAt,
      enabled:
          _usesOakTiming && _processingState.status == RecordingState.active,
    );
  }

  void _recordXuObservation(int steps, DateTime timestamp) {
    if (steps <= 0) return;
    _recordingCoordinator.bufferRawStepInterval(
      steps,
      startedAt: _processingState.startedAt,
      workoutId: _processingState.sessionId,
      observationTime: timestamp,
      deviceSource: xuRunningObservationSource,
    );
    _processingState = _processingState.copyWith(
      xuDetectedSteps: _processingState.xuDetectedSteps + steps,
    );
  }

  StepLengthEstimate? _resolveGuidedLength(DateTime start, DateTime end) {
    final plan = _guidedRun();
    final resumedAt = _motionTimeline.resumedAt;
    if (plan == null || (resumedAt != null && start.isBefore(resumedAt))) {
      return null;
    }
    final span = _motionAccounting.activeStepInterval(
      start,
      end,
      receivedAt: _now(),
      elapsedActiveUs: _elapsedActiveUs(),
    );
    if (span == null) return null;
    final gait = plan.gaitFor(span.startUs, span.endUs);
    if (gait == GuidedGait.mixed) return null;
    final walking = gait == GuidedGait.walk;
    final metres = walking ? _walkingStepMeters() : _pedestrianStepMeters();
    if (metres == null) return null;
    return (metres: metres, source: _estimateSource(guidedWalk: walking));
  }

  String _estimateSource({bool guidedWalk = false}) {
    final platform = _motionTimeline.source == StepSensorSource.iosCoreMotion
        ? 'ios'
        : 'android';
    if (guidedWalk) {
      return '${platform}_guided_walk_pratama_population_estimate';
    }
    if (_processingState.activityType.toLowerCase() == 'walking') {
      return '${platform}_pratama_population_estimate';
    }
    return _personalRunningStepMeters() != null
        ? '${platform}_personally_calibrated_running_estimate'
        : '${platform}_rbds_height_cadence_running_development_estimate';
  }

  void applyIndoorNativeDistance(
    double nativeDistanceMeters, {
    bool? usedNativeDistance,
    String? estimateSource,
  }) {
    _disableOfflineReconstruction();
    if (nativeDistanceMeters > 0) {
      final source =
          (usedNativeDistance ?? _nativeDistanceAuthority.usedNativeDistance)
          ? 'ios_core_motion_device_estimate'
          : estimateSource ?? _estimateSource();
      _motionDistanceSources.update(
        source,
        (m) => m + nativeDistanceMeters,
        ifAbsent: () => nativeDistanceMeters,
      );
    }
    // CMPedometer measures cumulative metres, including distance-only events.
    // Packet cadence does not determine instantaneous speed or a route.
    final newDistanceM =
        _ledger()?.distanceMeters ??
        (_processingState.distanceMeters + nativeDistanceMeters);
    final candidate = _distanceStateReducer.acceptMotion(
      current: _processingState,
      canonicalDistanceMeters: newDistanceM,
      creditedMotionMeters: nativeDistanceMeters,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesKcal: _processingState.caloriesBurned,
      caloriesAvailable: _processingState.liveCaloriesAvailable ?? false,
    );
    final calories = _computeCalories(snapshot: candidate);
    _processingState = candidate.copyWith(
      caloriesBurned: calories.value,
      liveCaloriesAvailable: calories.available,
    );
    // A step length has no measured geographic direction. Keep the last
    // genuine GNSS route and do not invent a geographic indoor path.
  }
}
