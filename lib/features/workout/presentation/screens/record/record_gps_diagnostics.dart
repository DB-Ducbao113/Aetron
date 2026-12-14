import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

// GPS diagnostics; no distance credit.
class RecordGpsDiagnostics {
  const RecordGpsDiagnostics({
    required WorkoutRecordingCoordinator coordinator,
    required GpsPipeline pipeline,
    required WorkoutSessionState Function() session,
    required DateTime? Function() lastGpsReceived,
    required DateTime Function() now,
  }) : _coordinator = coordinator,
       _pipeline = pipeline,
       _session = session,
       _lastGpsReceived = lastGpsReceived,
       _now = now;

  static const int _maxGpsDebugEntries = 80;

  final WorkoutRecordingCoordinator _coordinator;
  final GpsPipeline _pipeline;
  final WorkoutSessionState Function() _session;
  final DateTime? Function() _lastGpsReceived;
  final DateTime Function() _now;

  void logHealthEvent({
    required String eventType,
    required String message,
    required String reason,
    String logLevel = 'info',
    Object? error,
    Duration? silence,
    Map<String, dynamic>? payloadOverrides,
  }) => logGpsHealthEvent(
    state: _session(),
    lastGpsEventTime: _lastGpsReceived(),
    now: _now,
    eventType: eventType,
    message: message,
    reason: reason,
    logLevel: logLevel,
    error: error,
    silence: silence,
    payloadOverrides: payloadOverrides,
  );

  void recordGpsDecision({
    required Position position,
    required TrackingGpsDecision decision,
    required String detail,
    required DateTime? previousAcceptedPositionTime,
  }) {
    final timeDeltaSec = previousAcceptedPositionTime == null
        ? 0.0
        : position.timestamp
                  .difference(previousAcceptedPositionTime)
                  .inMilliseconds /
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
    _pipeline.addDebugEntry(debugEntry, maxEntries: _maxGpsDebugEntries);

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

  void logTrajectoryPreprocessingShadow({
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

  void logGpsHealthEvent({
    required WorkoutSessionState state,
    required DateTime? lastGpsEventTime,
    required DateTime Function() now,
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

    final lastGpsAgeSeconds = lastGpsEventTime == null
        ? null
        : now().difference(lastGpsEventTime).inSeconds;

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
      _coordinator.logProcessingEvent(
        workoutId: workoutId,
        eventType: eventType,
        message: message,
        payload: payload,
        logLevel: logLevel,
      ),
    );
  }
}
