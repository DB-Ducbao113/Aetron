import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_measurement_geometry.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_tracking_modes.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_distance_proposal.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// GPS stream processing and state projection. Pure evaluation and the
/// distance ledger are separate ports; this processor cannot save a workout.
final class RecordGpsFeature {
  RecordGpsFeature({
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required DateTime Function() now,
    required int Function() elapsedActiveUs,
    required bool Function() energyClockRunning,
    required void Function() refreshDefaultMotion,
    required AdaptiveDistanceLedger? Function() ledger,
    required AdaptiveSourceArbiter Function() sourceArbiter,
    required RecordGpsFilterPort Function() gpsFilter,
    required DateTime? Function() lastRouteSnapshotTime,
    required void Function(Position) onIodPosition,
    required void Function() reconcileDistanceSource,
    required void Function({bool force}) flushRouteBuffer,
    required ({int value, bool available}) Function({
      double? distanceMeters,
      int? durationSec,
      WorkoutSessionState? snapshot,
    })
    computeCalories,
    required List<WorkoutLapSplit> Function(double) captureLapSplits,
    required RecordGpsTimeline gpsTimeline,
    required RecordGpsEvidence gpsEvidence,
    required RecordGpsObservationPolicy gpsObservationPolicy,
    required RecordGpsEvaluationPort gpsEvaluator,
    required RecordGpsCreditPort gpsCredit,
    required RecordGpsDistanceProposal gpsDistanceProposal,
    required RecordGpsDiagnostics gpsDiagnostics,
    required GpsPipeline gpsPipeline,
    required GpsRawSignalContinuity rawSignalContinuity,
    required RecordSpeedWindow speedWindow,
    required WorkoutMotionAccounting motionAccounting,
    required StepMotionGate stepMotionGate,
    required WorkoutTrackingEngine trackingEngine,
    required WorkoutEnvironmentController environmentController,
    required WorkoutRecordingCoordinator recordingCoordinator,
    required RecordDistanceStateReducer distanceStateReducer,
  }) : _readState = readState,
       _publish = publish,
       _now = now,
       _elapsedActiveUs = elapsedActiveUs,
       _energyClockRunning = energyClockRunning,
       _refreshDefaultMotion = refreshDefaultMotion,
       _ledger = ledger,
       _sourceArbiter = sourceArbiter,
       _gpsFilter = gpsFilter,
       _lastRouteSnapshotTime = lastRouteSnapshotTime,
       _onIodPosition = onIodPosition,
       _reconcileDistanceSource = reconcileDistanceSource,
       _flushRouteBufferToState = flushRouteBuffer,
       _computeCalories = computeCalories,
       _captureLapSplits = captureLapSplits,
       _gpsTimeline = gpsTimeline,
       _gpsEvidence = gpsEvidence,
       _gpsObservationPolicy = gpsObservationPolicy,
       _gpsEvaluator = gpsEvaluator,
       _gpsCredit = gpsCredit,
       _gpsDistanceProposal = gpsDistanceProposal,
       _gpsDiagnostics = gpsDiagnostics,
       _gpsPipeline = gpsPipeline,
       _rawSignalContinuity = rawSignalContinuity,
       _speedWindow = speedWindow,
       _motionAccounting = motionAccounting,
       _stepMotionGate = stepMotionGate,
       _trackingEngine = trackingEngine,
       _environmentController = environmentController,
       _recordingCoordinator = recordingCoordinator,
       _distanceStateReducer = distanceStateReducer;

  static const routeStateSnapshotInterval = Duration(seconds: 5);
  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final DateTime Function() _now;
  final int Function() _elapsedActiveUs;
  final bool Function() _energyClockRunning;
  final void Function() _refreshDefaultMotion;
  final AdaptiveDistanceLedger? Function() _ledger;
  final AdaptiveSourceArbiter Function() _sourceArbiter;
  final RecordGpsFilterPort Function() _gpsFilter;
  final DateTime? Function() _lastRouteSnapshotTime;
  final void Function(Position) _onIodPosition;
  final void Function() _reconcileDistanceSource;
  final void Function({bool force}) _flushRouteBufferToState;
  final ({int value, bool available}) Function({
    double? distanceMeters,
    int? durationSec,
    WorkoutSessionState? snapshot,
  })
  _computeCalories;
  final List<WorkoutLapSplit> Function(double) _captureLapSplits;
  final RecordGpsTimeline _gpsTimeline;
  final RecordGpsEvidence _gpsEvidence;
  final RecordGpsObservationPolicy _gpsObservationPolicy;
  final RecordGpsEvaluationPort _gpsEvaluator;
  final RecordGpsCreditPort _gpsCredit;
  final RecordGpsDistanceProposal _gpsDistanceProposal;
  final RecordGpsDiagnostics _gpsDiagnostics;
  final GpsPipeline _gpsPipeline;
  final GpsRawSignalContinuity _rawSignalContinuity;
  final RecordSpeedWindow _speedWindow;
  final WorkoutMotionAccounting _motionAccounting;
  final StepMotionGate _stepMotionGate;
  final WorkoutTrackingEngine _trackingEngine;
  final WorkoutEnvironmentController _environmentController;
  final WorkoutRecordingCoordinator _recordingCoordinator;
  final RecordDistanceStateReducer _distanceStateReducer;

  final _measurementGeometry = RecordGpsMeasurementGeometry();
  List<LatLng> _measurementPoints() => _measurementGeometry.forSession(
    session: _processingState.sessionId,
    existingPoints: _gpsPipeline.routeSegments.lastOrNull ?? const [],
    displayed: _processingState.smoothedCurrentLatLng,
    lastSmoothed: _gpsPipeline.smoothedRoutePoints.lastOrNull,
    capturedAt: _gpsTimeline.lastAcceptedCapture,
  );

  WorkoutSessionState get _processingState => _readState();
  set _processingState(WorkoutSessionState next) => _publish(next);
  static bool _requiresGpsTracking(String activityType) =>
      requiresGpsTracking(activityType);

  void _confirmGpsRecovery() {
    final recoveryReason = _gpsTimeline.acknowledgeRecoveryEvidence(
      isFutureCapture: false,
    );
    if (recoveryReason != null) {
      debugPrint('[Workout] GPS recovery succeeded with verified fix');
      _gpsDiagnostics.logHealthEvent(
        eventType: kGpsRecoverySucceededEvent,
        message: kGpsRecoverySucceededMessage,
        reason: recoveryReason,
      );
    }
  }

  void onPosition(Position position) {
    final receivedAt = startupGpsReceipt(position) ?? _now();
    final rawSource = _prepareGpsPosition(position, receivedAt);
    if (rawSource == null) return;
    final livePoint = LatLng(position.latitude, position.longitude);
    final decision = _evaluateGpsPosition(position, livePoint, rawSource);
    _handleGpsDecision(position, decision);
  }

  String? _prepareGpsPosition(Position position, DateTime receivedAt) {
    final isGpsPrimary = _requiresGpsTracking(_processingState.activityType);
    if (!_gpsObservationPolicy.hasUsableCoordinates(position)) {
      if (_processingState.status == RecordingState.active) {
        _recordingCoordinator.bufferRawGpsPoint(
          position,
          workoutId: _processingState.sessionId,
          deviceSource: 'geolocator_invalid_coordinates',
          receivedAt: receivedAt,
        );
        _gpsEvidence.append(position);
        _gpsTimeline.requestAnchorReset();
        _gpsFilter().reset();
        final origin = _processingState.startedAt;
        if (origin != null && !position.timestamp.isAfter(receivedAt)) {
          _ledger()?.rejectThrough(
            position.timestamp.difference(origin).inMicroseconds,
            offered: DistanceSource.gps,
          );
        }
      }
      return null;
    }
    final livePoint = LatLng(position.latitude, position.longitude);
    final isFutureCapture = _gpsObservationPolicy.isFutureCapture(
      position,
      receivedAt,
    );
    final rawGpsDeviceSource = _gpsObservationPolicy.archiveSource(
      isSignalWeak: _processingState.isGpsSignalWeak,
      requiresAnchorReset: _gpsTimeline.needsAnchorReset,
      isFutureCapture: isFutureCapture,
    );

    // Multi-source IOD acquisition; neural advice is handled separately.
    _onIodPosition(position);

    if (kDebugMode) {
      debugPrint(
        '[Workout][GPS] lat=${position.latitude}, lng=${position.longitude}, '
        'acc=${position.accuracy}, speed=${position.speed} '
        '| mode=${_processingState.trackingMode} env=${_processingState.environmentHint} '
        'source=${_processingState.recordingSource} fallback=${_processingState.gpsFallbackActive}',
      );
    }

    if (_processingState.status == RecordingState.paused) {
      if (isFutureCapture) return null;
      _rawSignalContinuity.reset();
      _rawSignalContinuity.observe(position.timestamp);
      _gpsTimeline.setDistanceAnchor(livePoint);
      _gpsTimeline.accepted(position.timestamp);
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: 0,
      );
      if (kDebugMode) {
        debugPrint('[GPS] paused live update only');
      }
      return null;
    }

    if (_processingState.status != RecordingState.active) {
      if (kDebugMode) {
        debugPrint(
          '[Workout][GPS] ignore reason=status_${_processingState.status.name}',
        );
      }
      return null;
    }

    _recordingCoordinator.bufferRawGpsPoint(
      position,
      workoutId: _processingState.sessionId,
      deviceSource: rawGpsDeviceSource,
      receivedAt: receivedAt,
    );
    _gpsEvidence.append(position);
    // Archive every observation, but only fresh captures can keep GPS alive.
    final startedAt = _processingState.startedAt;
    if (isFutureCapture ||
        (startedAt != null && position.timestamp.isBefore(startedAt)) ||
        receivedAt.difference(position.timestamp) >
            AdaptiveSourceArbiter.gpsFreshness) {
      return null;
    }

    // Compare consecutive raw timestamps; rejected stationary fixes still
    // prove the GPS stream is healthy. Ignore stale samples for route updates.
    if (!_rawSignalContinuity.observe(position.timestamp)) {
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignored out-of-order/duplicate raw fix');
      }
      return null;
    }
    _gpsTimeline.receivedAt(receivedAt);
    _environmentController.addPosition(position);
    if (!isGpsPrimary && _processingState.trackingMode == kIndoorMode) {
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: _speedWindow.speedKmh,
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] indoor-only activity marker update');
      }
      return null;
    }

    if (_processingState.trackingMode == kAutoTrackingMode &&
        !_processingState.modeDecisionLocked) {
      _processingState = _processingState.copyWith(
        currentLatLng: livePoint,
        speedKmh: _speedWindow.speedKmh,
      );
      if (kDebugMode) {
        debugPrint('[Workout][GPS] ignore reason=auto_detecting_without_lock');
      }
      return null;
    }

    // Expire existing support before this capture can refresh it. Recovery
    // must not depend on whether the periodic clock tick has already run.
    _reconcileDistanceSource();

    return rawGpsDeviceSource;
  }

  TrackingGpsDecision _evaluateGpsPosition(
    Position position,
    LatLng livePoint,
    String rawGpsDeviceSource,
  ) {
    final decision = _gpsEvaluator.evaluate(
      input: RecordGpsEvaluationInput(
        position: position,
        livePoint: livePoint,
        rawDeviceSource: rawGpsDeviceSource,
        activityType: _processingState.activityType,
        // A gap has no measured bearing. Only compare edges in this segment.
        routePoints: _measurementPoints(),
        currentPoint: _processingState.currentLatLng,
        distanceAnchor: _gpsTimeline.distanceAnchor,
        lastAcceptedCapture: _gpsTimeline.lastAcceptedCapture,
        pendingGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
        resetAnchor: _gpsTimeline.needsAnchorReset,
        signalWeak: _processingState.isGpsSignalWeak,
        algorithm: _gpsFilter().algorithm,
        debugLocationMode: kDebugLocationMode,
        enablePreprocessing: kEnableTrajectoryPreprocessing,
        shadowPreprocessing: kEnableTrajectoryPreprocessingShadowMode,
      ),
      evidence: _gpsEvidence,
      onShadow: (index, legacy, processed) =>
          _gpsDiagnostics.logTrajectoryPreprocessingShadow(
            index: index,
            legacyDecision: legacy,
            processed: processed,
          ),
    );
    _processingState = _processingState.copyWith(
      currentLatLng: decision.previewPoint,
    );
    _recordGpsDecision(
      position: position,
      decision: decision,
      detail: decision.skipReason ?? 'accepted',
    );
    return decision;
  }

  void _handleGpsDecision(Position position, TrackingGpsDecision decision) {
    // Moving fixes must also pass adaptive GNSS correction before authorizing GPS ownership.
    if (decision.type != TrackingGpsDecisionType.acceptRoute) {
      observeGpsMeasurement(
        position,
        valid:
            decision.type != TrackingGpsDecisionType.skip ||
            decision.reason == GpsRejectReason.tinySegment,
      );
    }
    if (decision.type != TrackingGpsDecisionType.acceptRoute &&
        _processingState.recordingSource != 'gps') {
      if (decision.type != TrackingGpsDecisionType.skip &&
          _sourceArbiter().canRenderGps(_now())) {
        _appendSupplementaryGpsRoute(
          position,
          decision.livePoint,
          decision.livePoint,
          breakRoute: true,
          appendSmoothed: true,
        );
      }
      return;
    }

    if (decision.type == TrackingGpsDecisionType.seedRoute ||
        decision.type == TrackingGpsDecisionType.resetAnchor ||
        decision.reason == GpsRejectReason.tinySegment) {
      _confirmGpsRecovery();
    }
    if (decision.type == TrackingGpsDecisionType.skip) {
      _handleSkippedGpsDecision(position, decision);
      return;
    }

    if (decision.type == TrackingGpsDecisionType.seedRoute) {
      _handleSeedGpsDecision(position, decision);
      return;
    }

    if (decision.type == TrackingGpsDecisionType.resetAnchor) {
      _handleResetGpsAnchor(position, decision);
      return;
    }

    _applyAcceptedGpsSegment(position, decision);
  }

  void _handleSkippedGpsDecision(
    Position position,
    TrackingGpsDecision decision,
  ) {
    if (decision.reason != GpsRejectReason.tinySegment) {
      _rejectGpsEdge(position);
    }
    if (decision.reason == GpsRejectReason.lowAccuracy) {
      _motionAccounting.clearStationaryAnchor();
      _processingState = _processingState.copyWith(
        isGpsSignalWeak: true,
        isStationaryByGps: false,
        gpsGapMarker:
            _processingState.currentLatLng ??
            (_processingState.routePoints.isNotEmpty
                ? _processingState.routePoints.last
                : null),
      );
    } else if (decision.reason == GpsRejectReason.tinySegment) {
      final freezeMetrics = _recordStationaryDistanceEvidence(
        position,
        isStationaryByGps: true,
      );
      _processingState = _processingState.copyWith(
        isGpsSignalWeak: false,
        isStationaryByGps: true,
        speedKmh: freezeMetrics ? 0 : _processingState.speedKmh,
      );
    }
    if (kDebugMode) {
      debugPrint('[GPS-SKIP] ${decision.skipReason}');
    }
    return;
  }

  void _rejectGpsEdge(Position position) {
    final origin = _processingState.startedAt;
    if (origin != null) {
      _ledger()?.rejectThrough(
        position.timestamp.difference(origin).inMicroseconds,
        offered: DistanceSource.gps,
      );
    }
    // Preserve causal filter state during a transient quality failure. The
    // next admitted fix is a route anchor, never a chord across this interval.
    _gpsTimeline.rejectEdge();
  }

  void _handleSeedGpsDecision(Position position, TrackingGpsDecision decision) {
    _gpsTimeline.acknowledgeAnchorReset();
    _gpsTimeline.stationary(null);
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.accepted(position.timestamp);
    _gpsFilter().seedAnchor(
      point: decision.livePoint,
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
    );
    _gpsTimeline.setDistanceAnchor(decision.livePoint);
    _measurementGeometry.accept(
      point: decision.livePoint,
      displayed: decision.livePoint,
      breakRoute: true,
      appendSmoothed: true,
      capturedAt: position.timestamp,
    );
    if (_gpsPipeline.routePoints.isEmpty) {
      _gpsPipeline.seedRoute(decision.livePoint);
    } else {
      _gpsPipeline.appendAcceptedSegment(
        routeCandidate: decision.livePoint,
        displayRoutePoint: decision.livePoint,
        shouldBreakRouteForDisplay: true,
        gpsGapDurationSec: 0,
        shouldAppendSmoothedPoint: true,
      );
    }
    _flushRouteBufferToState(force: true);
    _processingState = _processingState.copyWith(
      initialPosition: _processingState.initialPosition ?? decision.livePoint,
      currentLatLng: decision.livePoint,
      smoothedCurrentLatLng: decision.livePoint,
      trackingMode: kOutdoorMode,
      recordingSource: 'gps',
      gpsFallbackActive: false,
      isIndoorSyntheticRoute: false,
      gpsConfidence: GpsConfidence.high,
      isGpsSignalWeak: false,
      isStationaryByGps: false,
      speedKmh: 0,
    );
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      _now(),
      elapsedActiveUs: _elapsedActiveUs(),
      energyClockRunning: _energyClockRunning(),
    );
    _motionAccounting.observeStationaryGps(
      position.timestamp,
      _now(),
      elapsedActiveUs: _elapsedActiveUs(),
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
      workoutId: _processingState.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: _processingState.lastGpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
    return;
  }

  void _handleResetGpsAnchor(Position position, TrackingGpsDecision decision) {
    _speedWindow.clear();
    _gpsTimeline.stationary(null);
    _motionAccounting.clearStationaryAnchor();
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.acknowledgeAnchorReset();
    _gpsTimeline.setDistanceAnchor(decision.livePoint);
    _gpsTimeline.accepted(position.timestamp);
    _measurementGeometry.accept(
      point: decision.livePoint,
      displayed: decision.livePoint,
      breakRoute: true,
      appendSmoothed: true,
      capturedAt: position.timestamp,
    );
    _gpsFilter().seedAnchor(
      point: decision.livePoint,
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
    );
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      _now(),
      elapsedActiveUs: _elapsedActiveUs(),
      energyClockRunning: _energyClockRunning(),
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
    _processingState = _processingState.copyWith(
      currentLatLng: decision.livePoint,
      smoothedCurrentLatLng: decision.livePoint,
      speedKmh: 0,
      isGpsSignalWeak: false,
    );
    if (kDebugMode) {
      debugPrint('[GPS] resume anchor reset');
    }
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: _processingState.sessionId,
      routeSegments: _processingState.routeSegments,
      lastGpsGapDurationSec: _processingState.lastGpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
    return;
  }

  bool hasFreshStationaryDistanceEvidence(DateTime now) {
    return _trackingEngine.hasFreshStationaryDistanceEvidence(
      stationaryFixAt: _gpsTimeline.stationaryCapture,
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
      _gpsTimeline.stationary(null);
      _motionAccounting.clearStationaryAnchor();
      return false;
    }
    _motionAccounting.observeStationaryGps(
      position.timestamp,
      _now(),
      elapsedActiveUs: _elapsedActiveUs(),
      eligible: true,
      maxSpanUs: 5 * Duration.microsecondsPerSecond,
    );
    _gpsTimeline.stationary(position.timestamp);
    _speedWindow.clear();
    return true;
  }

  void observeGpsMeasurement(Position position, {required bool valid}) {
    final acceptedMotionAt = _stepMotionGate.lastAcceptedStepTime;
    final indoorStationaryGait =
        _processingState.sensorEnvironmentHint != 'outdoor' &&
        _trackingEngine.hasStationaryDistanceEvidence(
          position: position,
          isStationaryByGps: true,
        ) &&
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
        (_processingState.activityType.toLowerCase() != 'running' ||
            position.speed >= 0);
    _sourceArbiter().observeGps(
      capturedAt: position.timestamp,
      receivedAt: _now(),
      valid: usable,
      point: LatLng(position.latitude, position.longitude),
      accuracyMeters: position.accuracy,
      speedMs: position.speed,
      speedAccuracyMs: position.speedAccuracy,
      strong:
          usable &&
          position.accuracy <=
              _trackingEngine.getInitialFixAccuracy(
                _processingState.activityType,
              ),
      stationaryImprecise:
          indoorStationaryGait ||
          (position.accuracy >= 10 &&
              position.speed >= 0 &&
              position.speed <= 0.3 &&
              (position.speed == 0 ||
                  (position.speedAccuracy.isFinite &&
                      position.speedAccuracy > 0 &&
                      position.speed > position.speedAccuracy)) &&
              (_gpsTimeline.distanceAnchor == null ||
                  Geolocator.distanceBetween(
                        _gpsTimeline.distanceAnchor!.latitude,
                        _gpsTimeline.distanceAnchor!.longitude,
                        position.latitude,
                        position.longitude,
                      ) <=
                      2 * position.accuracy)),
    );
    _reconcileDistanceSource();
  }

  void _applyAcceptedGpsSegment(
    Position position,
    TrackingGpsDecision decision,
  ) {
    final livePoint = decision.livePoint;
    final routeCandidate = decision.livePoint;
    final segmentMeters = decision.segmentMeters;
    final rawSegmentMeters = decision.rawSegmentMeters;
    final routeSegmentMeters = decision.routeSegmentMeters;
    var candidateSpeedKmh = decision.candidateSpeedKmh;
    var shouldAddDistance = decision.shouldAddDistance;
    var shouldBreakRouteForDisplay = decision.shouldBreakRouteForDisplay;
    final gpsGapDurationSec = decision.gpsGapDurationSec;
    final covarianceScale = decision.covarianceScale;
    final wasGpsLane = _motionAccounting.lane == 'gps';
    // The first recovered GPS edge spans a different owner even when native
    // distance was unavailable; never bridge that unmeasured fallback gap.
    final recoveringFromSteps = _processingState.gpsFallbackActive;
    final supplementaryBreak = shouldBreakRouteForDisplay;
    if (recoveringFromSteps) {
      shouldAddDistance = false;
      shouldBreakRouteForDisplay = true;
    }
    final lastRoutePoint = _measurementPoints().lastOrNull;
    final lastSmoothedRoutePoint = _measurementGeometry.lastSmoothedPoint;
    final timeDeltaSec = gpsGapDurationSec > 0
        ? gpsGapDurationSec
        : (_gpsTimeline.lastAcceptedCapture == null
              ? 0.0
              : position.timestamp
                        .difference(_gpsTimeline.lastAcceptedCapture!)
                        .inMilliseconds /
                    1000.0);
    final effectiveAccuracy = covarianceScale > 1.0
        ? position.accuracy * math.sqrt(covarianceScale)
        : position.accuracy;
    final resumedAfterStationarySkip =
        !shouldBreakRouteForDisplay &&
        _gpsFilter().algorithm == GpsSmoothingMode.ekf4State &&
        gpsGapDurationSec == 0 &&
        timeDeltaSec > GpsSmoothingService.kGpsGapThresholdSec;
    final smoothingUpdate = _gpsFilter().smoothAcceptedPoint(
      activityType: _processingState.activityType,
      acceptedPoint: routeCandidate,
      previousAcceptedPoint: lastRoutePoint,
      previousSmoothedPoint: _measurementGeometry.displayedPoint,
      lastSmoothedRoutePoint: lastSmoothedRoutePoint,
      accuracyMeters:
          _gpsFilter().usesSelectedDistance && !_gpsFilter().usesBearingLedger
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
      resetAnchor: shouldBreakRouteForDisplay || resumedAfterStationarySkip,
    );
    observeGpsMeasurement(
      position,
      valid: smoothingUpdate.isMeasurementApplied,
    );
    if (!smoothingUpdate.isMeasurementApplied) {
      _rejectGpsEdge(position);
      _motionAccounting.clearStationaryAnchor();
      _gpsTimeline.stationary(null);
      _speedWindow.clear();
      _processingState = _processingState.copyWith(
        speedKmh: 0,
        isGpsSignalWeak: true,
        isStationaryByGps: false,
      );
      return;
    }
    if (_processingState.recordingSource != 'gps') {
      if (_sourceArbiter().canRenderGps(_now()) &&
          !smoothingUpdate.isStationary &&
          !_trackingEngine.shouldSuppressUnresolvedGpsEdge(
            position: position,
            rawSegmentMeters: rawSegmentMeters,
            captureDeltaSec: timeDeltaSec,
            isStationaryByGps: false,
          )) {
        _appendSupplementaryGpsRoute(
          position,
          routeCandidate,
          smoothingUpdate.smoothedPoint,
          breakRoute: supplementaryBreak || _gpsTimeline.hasRejectedEdge,
          appendSmoothed: smoothingUpdate.shouldAppendRoutePoint,
        );
      }
      return;
    }
    _confirmGpsRecovery();
    final reanchoringAfterRejection = _gpsTimeline.hasRejectedEdge;
    if (reanchoringAfterRejection) {
      shouldAddDistance = false;
      shouldBreakRouteForDisplay = true;
    }
    candidateSpeedKmh = smoothingUpdate.filteredSpeedMs == null
        ? candidateSpeedKmh
        : smoothingUpdate.filteredSpeedMs! * 3.6;
    final precedingStationaryFix = _gpsTimeline.stationaryCapture;
    final freezeMetrics = _recordStationaryDistanceEvidence(
      position,
      isStationaryByGps: smoothingUpdate.isStationary,
    );
    shouldAddDistance =
        shouldAddDistance &&
        !freezeMetrics &&
        !(_gpsFilter().usesBearingLedger && smoothingUpdate.isStationary) &&
        !_trackingEngine.shouldSuppressUnresolvedGpsEdge(
          position: position,
          rawSegmentMeters: rawSegmentMeters,
          captureDeltaSec: timeDeltaSec,
          isStationaryByGps: smoothingUpdate.isStationary,
        );
    final displayRoutePoint = reanchoringAfterRejection
        ? smoothingUpdate.smoothedPoint
        : shouldBreakRouteForDisplay
        ? routeCandidate
        : _gpsFilter().usesSelectedDistance && !shouldAddDistance
        ? _measurementGeometry.displayedPoint ?? smoothingUpdate.smoothedPoint
        : smoothingUpdate.smoothedPoint;

    // The selected causal filter supplies one geometry for both Haversine
    // accounting and display. Legacy research comparators keep their baseline.
    var distanceDelta = _gpsDistanceProposal.metres(
      shouldAddDistance: shouldAddDistance,
      usesSelectedDistance: _gpsFilter().usesSelectedDistance,
      algorithm: _gpsFilter().algorithm,
      previousFilteredPoint: _measurementGeometry.displayedPoint,
      displayRoutePoint: displayRoutePoint,
      legacySegmentMeters: segmentMeters,
      speedDistanceMeters: smoothingUpdate.speedDistanceMeters,
    );
    final limits = KinematicLimits.forActivity(_processingState.activityType);
    // A held filtered coordinate still belongs to its earlier capture. Do not
    // close a zero-metre edge and turn the next two-second movement into a spike.
    final unresolvedHeldEndpoint =
        _gpsFilter().algorithm == GpsSmoothingMode.ekf4State &&
        _gpsFilter().usesSelectedDistance &&
        distanceDelta == 0 &&
        displayRoutePoint == _measurementGeometry.displayedPoint &&
        _processingState.activityType.toLowerCase() != 'cycling' &&
        !shouldBreakRouteForDisplay &&
        !_gpsTimeline.hasRejectedEdge &&
        smoothingUpdate.isStationary &&
        position.speed > 0 &&
        position.speedAccuracy.isFinite &&
        position.speedAccuracy > 0 &&
        position.speed <= position.speedAccuracy;
    final holdDistanceCapture =
        unresolvedHeldEndpoint &&
        _sourceArbiter().confirmsOutdoorTravel(_now()) &&
        rawSegmentMeters >= limits.minSegmentMeters &&
        timeDeltaSec > 0 &&
        rawSegmentMeters / timeDeltaSec > .3 &&
        rawSegmentMeters / timeDeltaSec <= limits.maxSpeedMs;
    final previousDistanceCapture =
        _measurementGeometry.distanceCapture ??
        _gpsTimeline.lastAcceptedCapture;
    final credit = unresolvedHeldEndpoint
        ? (
            admittedEnergy: null,
            receivedAt: _now(),
            distanceMeters: 0.0,
            breakRoute: false,
          )
        : _gpsCredit.credit(
            request: RecordGpsCreditRequest(
              position: position,
              proposedMeters: distanceDelta,
              breakRoute: shouldBreakRouteForDisplay,
              gpsGapDurationSec: gpsGapDurationSec,
              speedDistanceMeters: smoothingUpdate.speedDistanceMeters,
              recoveringFromSteps: recoveringFromSteps,
              precedingStationaryFix: precedingStationaryFix,
              lastAcceptedCapture: previousDistanceCapture,
              rawGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
              activityType: _processingState.activityType,
              algorithm: _gpsFilter().algorithm,
              usesSelectedDistance: _gpsFilter().usesSelectedDistance,
              startedAt: _processingState.startedAt,
              receivedAt: _now(),
            ),
            ledger: _ledger(),
          );
    if (credit.admittedEnergy != null) _refreshDefaultMotion();
    distanceDelta = credit.distanceMeters;
    shouldBreakRouteForDisplay = credit.breakRoute;
    final captureReceipt = credit.receivedAt;
    final ledger = _ledger();
    if (shouldBreakRouteForDisplay) _speedWindow.clear();
    final creditedSeconds = previousDistanceCapture == null
        ? 0.0
        : position.timestamp
                  .difference(previousDistanceCapture)
                  .inMicroseconds /
              1000000;
    if (shouldAddDistance && distanceDelta > 0 && creditedSeconds > 0) {
      _speedWindow.add(distanceDelta / creditedSeconds * 3.6);
    }
    _measurementGeometry.accept(
      point: routeCandidate,
      displayed: displayRoutePoint,
      breakRoute: shouldBreakRouteForDisplay,
      appendSmoothed: smoothingUpdate.shouldAppendRoutePoint,
      capturedAt: position.timestamp,
      holdDistanceCapture: holdDistanceCapture,
    );
    // Append to mutable GpsPipeline buffer O(1)
    _gpsPipeline.appendAcceptedSegment(
      routeCandidate: routeCandidate,
      displayRoutePoint: displayRoutePoint,
      shouldBreakRouteForDisplay: shouldBreakRouteForDisplay,
      gpsGapDurationSec: gpsGapDurationSec,
      shouldAppendSmoothedPoint: smoothingUpdate.shouldAppendRoutePoint,
    );

    final activeUs = _elapsedActiveUs();
    _motionAccounting.recordGpsAnchor(
      position.timestamp,
      captureReceipt,
      elapsedActiveUs: activeUs,
      energyClockRunning: _energyClockRunning(),
      distanceMeters: distanceDelta,
      canSupportMotion:
          !shouldBreakRouteForDisplay &&
          gpsGapDurationSec == 0 &&
          _trackingEngine.isMoving(
            candidateSpeedKmh,
            _processingState.activityType,
          ),
    );
    final admitted = credit.admittedEnergy;
    if (admitted != null) {
      _motionAccounting.recordAdmittedGpsEnergyEdge(
        start: admitted.start,
        end: admitted.end,
        receivedAt: admitted.receivedAt,
        elapsedActiveUs: activeUs,
        meters: admitted.meters,
        ledgerGeneration: admitted.ledgerGeneration,
        supported: admitted.supported,
        continuousCapture: admitted.continuousCapture,
        active: _energyClockRunning(),
      );
    }
    final newDistanceM =
        ledger?.distanceMeters ??
        (_processingState.distanceMeters + distanceDelta);
    _gpsTimeline.accepted(position.timestamp);
    _rawSignalContinuity.acknowledgeRouteAnchor();
    _gpsTimeline.setDistanceAnchor(livePoint);

    // Update lightweight metrics _processingState (1Hz)
    final next = _distanceStateReducer.acceptGps(
      current: _processingState,
      canonicalDistanceMeters: newDistanceM,
      creditedGpsMeters: distanceDelta,
      livePoint: livePoint,
      displayedPoint: displayRoutePoint,
      routeCandidate: routeCandidate,
      breakDisplayRoute: shouldBreakRouteForDisplay,
      gpsConfidence: smoothingUpdate.confidence,
      stationary: smoothingUpdate.isStationary,
      speedKmh: distanceDelta > 0 ? _speedWindow.speedKmh : 0,
      lapSplits: _captureLapSplits(newDistanceM),
      caloriesKcal: _processingState.caloriesBurned,
      caloriesAvailable: _processingState.liveCaloriesAvailable ?? false,
      gpsGapDurationSec: gpsGapDurationSec,
    );
    final candidate = next.copyWith(
      movingTimeSeconds: math.min(
        activeUs ~/ Duration.microsecondsPerSecond,
        _motionAccounting.movingSeconds,
      ),
    );
    final newCalories = _computeCalories(snapshot: candidate);
    _processingState = candidate.copyWith(
      caloriesBurned: newCalories.value,
      liveCaloriesAvailable: newCalories.available,
    );

    if (!wasGpsLane && _motionAccounting.lane == 'gps') {
      _motionAccounting.recordGpsAnchor(
        position.timestamp,
        _now(),
        elapsedActiveUs: _elapsedActiveUs(),
        energyClockRunning: _energyClockRunning(),
      );
    }

    // Periodic snapshot to _processingState every 5s or on route break
    final now = _now();
    final lastSnap = _lastRouteSnapshotTime();
    final shouldSnapshot =
        shouldBreakRouteForDisplay ||
        lastSnap == null ||
        now.difference(lastSnap) >= routeStateSnapshotInterval;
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
      workoutId: _processingState.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: gpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
  }

  // Geometry is admitted independently; this path never owns metres or energy.
  void _appendSupplementaryGpsRoute(
    Position position,
    LatLng point,
    LatLng displayed, {
    required bool breakRoute,
    required bool appendSmoothed,
  }) {
    if (_gpsPipeline.routePoints.isEmpty) {
      _gpsPipeline.seedRoute(displayed);
    } else {
      _gpsPipeline.appendAcceptedSegment(
        routeCandidate: point,
        displayRoutePoint: displayed,
        shouldBreakRouteForDisplay: breakRoute,
        gpsGapDurationSec: _rawSignalContinuity.pendingGapDurationSec,
        shouldAppendSmoothedPoint: appendSmoothed,
      );
    }
    _processingState = _processingState.copyWith(
      initialPosition: _processingState.initialPosition ?? displayed,
      currentLatLng: point,
      smoothedCurrentLatLng: displayed,
    );
    _flushRouteBufferToState(force: true);
    _recordingCoordinator.queueLiveRouteSnapshot(
      workoutId: _processingState.sessionId,
      routeSegments: _gpsPipeline.routeSegments,
      lastGpsGapDurationSec: _processingState.lastGpsGapDurationSec,
      isGpsSignalWeak: _processingState.isGpsSignalWeak,
    );
  }

  void _recordGpsDecision({
    required Position position,
    required TrackingGpsDecision decision,
    required String detail,
  }) => _gpsDiagnostics.recordGpsDecision(
    position: position,
    decision: decision,
    detail: detail,
    previousAcceptedPositionTime: _gpsTimeline.lastAcceptedCapture,
  );
}
