import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';

final class RecordMotionEvidenceInput {
  const RecordMotionEvidenceInput({
    required this.update,
    required this.rawDelta,
    required this.capturedAt,
    required this.receivedAt,
    required this.activityType,
    required this.startedAt,
    required this.sessionId,
    required this.currentMovingTimeSeconds,
    required this.stationaryGpsLock,
    required this.isOutdoor,
    required this.pedestrianStepMeters,
  });

  final WorkoutStepUpdate update;
  final int rawDelta;
  final DateTime? capturedAt;
  final DateTime receivedAt;
  final String activityType;
  final DateTime? startedAt;
  final String? sessionId;
  final int currentMovingTimeSeconds;
  final bool stationaryGpsLock;
  final bool isOutdoor;
  final double? pedestrianStepMeters;
}

typedef RecordMotionEvidenceResult = ({
  int movingTime,
  MotionValidationResult validation,
  bool excessiveDistance,
  bool nativeDistancePlausible,
  DateTime? countIntervalStart,
});

abstract interface class RecordMotionEvidencePort {
  RecordMotionEvidenceResult validate({
    required RecordMotionEvidenceInput input,
    required int Function() elapsedActiveUs,
    required int Function() elapsedSeconds,
  });
}

/// Records motion evidence without changing workout UI state, source choice,
/// or canonical distance. The notifier handles rejected/experimental outcomes.
final class RecordMotionEvidenceValidator implements RecordMotionEvidencePort {
  RecordMotionEvidenceValidator({
    required WorkoutMotionAccounting accounting,
    required WorkoutRecordingCoordinator coordinator,
    required RecordMotionTimeline timeline,
    required StepMotionGate gate,
    required bool Function(DateTime start, DateTime end) gpsSupportsMotion,
  }) : _accounting = accounting,
       _coordinator = coordinator,
       _timeline = timeline,
       _gate = gate,
       _gpsSupportsMotion = gpsSupportsMotion;

  final WorkoutMotionAccounting _accounting;
  final WorkoutRecordingCoordinator _coordinator;
  final RecordMotionTimeline _timeline;
  final StepMotionGate _gate;
  final bool Function(DateTime start, DateTime end) _gpsSupportsMotion;

  @override
  RecordMotionEvidenceResult validate({
    required RecordMotionEvidenceInput input,
    required int Function() elapsedActiveUs,
    required int Function() elapsedSeconds,
  }) {
    final update = input.update;
    final capture = input.capturedAt;
    final receipt = input.receivedAt;
    final rawDelta = input.rawDelta;
    var movingTime = input.currentMovingTimeSeconds;
    if (rawDelta > 0) {
      _coordinator.bufferRawStepInterval(
        rawDelta,
        startedAt: input.startedAt,
        workoutId: input.sessionId,
        observationTime: update.timestamp,
        deviceSource: '${update.source.name}_observational',
      );
    }
    var motionStart = _timeline.lastPositiveCountCapture;
    final resumedAt = _timeline.resumedAt;
    // A paused observation cannot anchor steps after Resume.
    if (resumedAt != null &&
        motionStart != null &&
        motionStart.isBefore(resumedAt)) {
      motionStart = null;
    }
    if (motionStart == null && capture != null && !capture.isAfter(receipt)) {
      final segmentStart = _timeline.resumedAt ?? input.startedAt;
      final nativeStart = update.nativeDistanceStartedAt;
      final hasResumeSupport =
          _timeline.resumedAt == null ||
          (_timeline.lastMotionCapture != null &&
              !_timeline.lastMotionCapture!.isBefore(segmentStart!) &&
              !_timeline.lastMotionCapture!.isAfter(capture)) ||
          (nativeStart != null &&
              !nativeStart.isBefore(segmentStart!) &&
              nativeStart.isBefore(capture));
      if (segmentStart != null &&
          segmentStart.isBefore(capture) &&
          hasResumeSupport) {
        // Distance heartbeats may carry a much shorter native metre span.
        motionStart =
            resumedAt != null &&
                _timeline.lastMotionCapture == null &&
                nativeStart != null &&
                !nativeStart.isBefore(segmentStart) &&
                nativeStart.isBefore(capture)
            ? nativeStart
            : segmentStart;
      }
    }
    if (capture == null) motionStart = null;
    if (capture != null &&
        !capture.isAfter(receipt) &&
        (resumedAt == null || !capture.isBefore(resumedAt)) &&
        (motionStart == null || capture.isAfter(motionStart))) {
      _timeline.recordMotionCapture(capture, positiveCount: rawDelta > 0);
    }
    final limits = KinematicLimits.forActivity(input.activityType);
    final intervalStart = update.nativeDistanceStartedAt ?? motionStart;
    final intervalSeconds = intervalStart != null && capture != null
        ? capture.difference(intervalStart).inMicroseconds / 1000000
        : 0.0;
    final metres = update.nativeDistanceDeltaMeters;
    final excessiveDistance =
        metres != null &&
        (!metres.isFinite ||
            metres < 0 ||
            intervalSeconds <= 0 ||
            metres / intervalSeconds > limits.maxSpeedMs);
    final result = _gate.validateInterval(
      steps: math.max(0, rawDelta),
      start: motionStart,
      end: capture ?? update.timestamp,
      receivedAt: receipt,
      stationaryGps: input.isOutdoor && input.stationaryGpsLock,
      gpsMovement:
          motionStart != null &&
          capture != null &&
          _gpsSupportsMotion(motionStart, capture),
    );
    if (_gate.experimentalPolicy != null ||
        result.decision == MotionDecision.accepted) {
      if (rawDelta > 0 &&
          motionStart != null &&
          capture != null &&
          result.decision == MotionDecision.accepted &&
          result.reason == 'acceleration_rhythm') {
        _accounting.recordAcceptedNativeMotionInterval(
          start: motionStart,
          end: capture,
          receivedAt: receipt,
          elapsedActiveUs: elapsedActiveUs(),
          source: update.source,
        );
        movingTime = math.min(_accounting.movingSeconds, elapsedSeconds());
      }
      if (update.source == StepSensorSource.forestOak &&
          !input.stationaryGpsLock &&
          update.motionIntervals.isNotEmpty) {
        final elapsedUs = elapsedActiveUs();
        var rejectedInterval = false;
        for (final interval in update.motionIntervals) {
          if (!interval.end.isAfter(capture ?? update.timestamp) &&
              !interval.end.isAfter(receipt)) {
            _accounting.addOakInterval(
              interval,
              receipt,
              elapsedActiveUs: elapsedUs,
            );
          } else {
            rejectedInterval = true;
          }
        }
        if (rawDelta > 0 && rejectedInterval) {
          _accounting.markUnsupportedAggregateSteps();
        }
        movingTime = math.min(_accounting.movingSeconds, elapsedSeconds());
      } else if (update.source == StepSensorSource.forestOak &&
          !input.stationaryGpsLock &&
          rawDelta > 0 &&
          update.motionIntervals.isEmpty) {
        _accounting.markUnsupportedAggregateSteps();
      }
    }
    return (
      movingTime: movingTime,
      validation: result,
      excessiveDistance: excessiveDistance,
      nativeDistancePlausible: !excessiveDistance,
      countIntervalStart: motionStart,
    );
  }
}
