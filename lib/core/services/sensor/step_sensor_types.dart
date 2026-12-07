import 'package:flutter/foundation.dart';

/// Raw telemetry label for Xu captures that carry no workout metric authority.
const xuRunningObservationSource = 'xuRunning_observational';

/// Raw Forest Oak count corroborated as stationary by Record's GPS evidence.
const forestOakStationaryObservationSource =
    'forestOak_stationary_observational';

/// Raw Forest Oak count whose capture timestamp was ahead of receipt.
const forestOakFutureCaptureObservationSource =
    'forestOak_future_capture_observational';

/// Provenance of the step data.
enum StepSensorSource {
  /// Android Hardware Step Counter (Sensor.TYPE_STEP_COUNTER).
  androidStepCounter,

  /// Apple Core Motion CMPedometer.
  iosCoreMotion,

  /// Fallback to pedometer pub package.
  pedometerPlugin,

  /// Steps detected from raw phone acceleration using Oxford WPD adaptation.
  oxfordWpd,

  /// Forest Oak cadence integration from the phone accelerometer.
  forestOak,

  /// Raw acceleration steps from the Xu 2022 Running adaptation.
  xuRunning,

  /// Deterministic mock or test harness.
  mock,

  /// Unknown or unsupported source.
  unknown,
}

/// Capture support for an existing detector output. Absent intervals are
/// unknown and do not imply motion or a deliberate stop.
typedef StepMotionInterval = ({DateTime start, DateTime end});

/// A closed one-second capture window from Oak's existing activity screen.
/// Quiet indicates low acceleration variation. It carries no step or time credit.
typedef OakActivityEpoch = ({DateTime end, bool isQuiet});
typedef OakActivityObservation = ({
  OakActivityEpoch epoch,
  DateTime capturedAt,
});

/// A raw sample emitted by a hardware or synthetic step sensor.
@immutable
class StepSensorSample {
  /// Cumulative step count reported by the sensor (often since device boot).
  final int rawSteps;

  /// Hardware timestamp of the event if supported, or system receipt time.
  final DateTime timestamp;

  /// Source capture clock when exposed. Legacy timestamp may be projected or receipt time.
  final DateTime? capturedAt;

  /// Wall-clock timestamp when the sample was received by the application / plugin.
  /// Used in conjunction with hardware [timestamp] to evaluate batch delivery latency.
  final DateTime? receivedTimestamp;

  /// Instantaneous native cadence in steps per second if reported by hardware (e.g. CoreMotion).
  final double? nativeCadenceStepsPerSec;

  /// Cumulative session-rebased native distance in meters if reported by hardware (e.g. CMPedometerData.distance).
  final double? nativeDistanceMeters;

  /// Provenance of this sample.
  final StepSensorSource source;
  final List<StepMotionInterval> motionIntervals;
  final int observedXuSteps;

  const StepSensorSample({
    required this.rawSteps,
    required this.timestamp,
    this.capturedAt,
    this.receivedTimestamp,
    this.nativeCadenceStepsPerSec,
    this.nativeDistanceMeters,
    this.source = StepSensorSource.unknown,
    this.motionIntervals = const [],
    this.observedXuSteps = 0,
  });

  @override
  String toString() =>
      'StepSensorSample(rawSteps: $rawSteps, time: ${timestamp.toIso8601String()}, '
      'nativeCadence: ${nativeCadenceStepsPerSec?.toStringAsFixed(2)} sps, source: $source)';
}

/// Hardware capabilities and authorization state for step tracking.
@immutable
class StepSensorStatus {
  final bool isAvailable;
  final bool hasPermission;
  final bool isCadenceAvailable;
  final bool isDistanceAvailable;
  final bool isHistoricalQueryAvailable;
  final String? message;

  const StepSensorStatus({
    required this.isAvailable,
    required this.hasPermission,
    this.isCadenceAvailable = false,
    this.isDistanceAvailable = false,
    this.isHistoricalQueryAvailable = false,
    this.message,
  });

  @override
  String toString() =>
      'StepSensorStatus(available: $isAvailable, perm: $hasPermission, '
      'cadence: $isCadenceAvailable, distance: $isDistanceAvailable, '
      'history: $isHistoricalQueryAvailable, msg: $message)';
}

/// A historical step interval returned by queries such as CMPedometer.queryPedometerData.
@immutable
class HistoricalStepInterval {
  final DateTime start;
  final DateTime end;
  final int steps;

  const HistoricalStepInterval({
    required this.start,
    required this.end,
    required this.steps,
  });

  Duration get duration => end.difference(start);

  double get cadenceSpm {
    final sec = duration.inMilliseconds / 1000.0;
    if (sec <= 0) return 0.0;
    return (steps * 60.0) / sec;
  }
}

/// High-level workout step update consumed by workout state controllers.
@immutable
class WorkoutStepUpdate {
  /// Total raw steps elapsed since workout start (including paused intervals).
  final int totalSessionSteps;

  /// Steps accumulated exclusively during active (non-paused) workout intervals.
  final int activeSessionSteps;

  /// Delta steps since previous sample during active tracking.
  final int deltaSteps;

  /// Real-time instantaneous cadence in steps per minute (SPM).
  final int currentCadenceSpm;

  /// Average cadence over active moving time in steps per minute (SPM).
  final int avgCadenceSpm;

  /// Timestamp corresponding to this sample.
  final DateTime timestamp;
  final DateTime? capturedAt;

  /// Whether this update occurred while the workout session was paused.
  final bool isPaused;

  /// Sensor source that generated this update.
  final StepSensorSource source;
  final List<StepMotionInterval> motionIntervals;
  final int observedXuSteps;
  final OakActivityEpoch? oakActivity;

  /// Whether real-time cadence is currently available (sensor active and not stale).
  final bool isCadenceAvailable;

  /// Per-batch native distance delta in meters when reported and valid (e.g. CMPedometerData.distance).
  final double? nativeDistanceDeltaMeters;

  /// Actual capture baseline of the cumulative native metre delta.
  /// Missing support has no interval and cannot authorize distance.
  final DateTime? nativeDistanceStartedAt;

  const WorkoutStepUpdate({
    required this.totalSessionSteps,
    required this.activeSessionSteps,
    required this.deltaSteps,
    required this.currentCadenceSpm,
    required this.avgCadenceSpm,
    required this.timestamp,
    this.capturedAt,
    required this.isPaused,
    required this.source,
    this.isCadenceAvailable = true,
    this.nativeDistanceDeltaMeters,
    this.nativeDistanceStartedAt,
    this.motionIntervals = const [],
    this.observedXuSteps = 0,
    this.oakActivity,
  });

  @override
  String toString() =>
      'WorkoutStepUpdate(active: $activeSessionSteps, delta: $deltaSteps, '
      'currentCadence: $currentCadenceSpm spm, avgCadence: $avgCadenceSpm spm, '
      'paused: $isPaused, source: $source)';
}

/// Captured IMU observation from the shared acquisition subscriptions.
/// Acceleration excludes gravity (m/s²), rotation is rad/s, field is µT.
enum MotionSensorKind { acceleration, rotation, magneticField }

typedef MotionSensorObservation = ({
  MotionSensorKind kind,
  DateTime timestamp,
  double magnitude,
});
