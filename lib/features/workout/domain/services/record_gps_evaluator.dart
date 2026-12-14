import 'package:fitness_exercise_application/features/workout/domain/services/gps_filter_algorithm.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Explicit snapshot; no dependencies on the recording notifier or its state
/// mutators. Raw/processed samples retain the original capture chronology.
final class RecordGpsEvaluationInput {
  const RecordGpsEvaluationInput({
    required this.position,
    required this.livePoint,
    required this.rawDeviceSource,
    required this.activityType,
    required this.routePoints,
    required this.currentPoint,
    required this.distanceAnchor,
    required this.lastAcceptedCapture,
    required this.pendingGapDurationSec,
    required this.resetAnchor,
    required this.signalWeak,
    required this.algorithm,
    required this.debugLocationMode,
    required this.enablePreprocessing,
    required this.shadowPreprocessing,
  });

  final Position position;
  final LatLng livePoint;
  final String rawDeviceSource;
  final String activityType;
  final List<LatLng> routePoints;
  final LatLng? currentPoint;
  final LatLng? distanceAnchor;
  final DateTime? lastAcceptedCapture;
  final double pendingGapDurationSec;
  final bool resetAnchor;
  final bool signalWeak;
  final GpsFilterAlgorithm algorithm;
  final bool debugLocationMode;
  final bool enablePreprocessing;
  final bool shadowPreprocessing;
}

abstract interface class RecordGpsEvaluationPort {
  TrackingGpsDecision evaluate({
    required RecordGpsEvaluationInput input,
    required RecordGpsEvidence evidence,
    void Function(
      int index,
      TrackingGpsDecision legacy,
      ProcessedTrajectoryPoint processed,
    )?
    onShadow,
  });
}

/// Evaluation only. Source arbitration and ledger credit are downstream.
final class DefaultRecordGpsEvaluator implements RecordGpsEvaluationPort {
  const DefaultRecordGpsEvaluator();

  static const WorkoutTrackingEngine _engine = WorkoutTrackingEngine();

  @override
  TrackingGpsDecision evaluate({
    required RecordGpsEvaluationInput input,
    required RecordGpsEvidence evidence,
    void Function(
      int index,
      TrackingGpsDecision legacy,
      ProcessedTrajectoryPoint processed,
    )?
    onShadow,
  }) {
    final position = input.position;
    final sample = TrajectoryRawSample(
      index: evidence.nextSequence(),
      timestamp: position.timestamp,
      point: input.livePoint,
      altitudeMeters: position.altitude,
      sensorSpeedMs: position.speed,
      accuracyMeters: position.accuracy,
      sensorHeadingDeg: position.heading,
      deviceSource: input.rawDeviceSource,
    );
    final legacy = _engine.evaluateGpsUpdate(
      position: position,
      activityType: input.activityType,
      routePoints: input.routePoints,
      currentLatLng: input.currentPoint,
      distanceAnchorPoint: input.distanceAnchor,
      lastAcceptedPositionTime: input.lastAcceptedCapture,
      rawGpsGapDurationSec: input.pendingGapDurationSec,
      shouldResetAnchorOnResume: input.resetAnchor,
      wasGpsSignalWeak: input.signalWeak,
      debugLocationMode: input.debugLocationMode,
      usesSpeedDistance: input.algorithm == GpsFilterAlgorithm.adaptiveIirSpeed,
    );

    // A sensor-rejected first fix must never poison the streaming processor.
    final hardRejection =
        legacy.outcome == GpsPointOutcome.hardRejected &&
        (legacy.reason == GpsRejectReason.gpsSpeedHardSpike ||
            legacy.reason == GpsRejectReason.lowAccuracy);
    final processed = evidence.hasStreamingProcessor && !hardRejection
        ? evidence.process(sample)
        : null;
    if (input.shadowPreprocessing && processed != null) {
      onShadow?.call(sample.index, legacy, processed);
    }
    if (!input.enablePreprocessing || processed == null) return legacy;
    return _engine.resolveTrajectoryPreprocessingDecision(
      legacyDecision: legacy,
      processedSample: processed,
      livePoint: input.livePoint,
      pendingGapDurationSec: input.pendingGapDurationSec,
    );
  }
}
