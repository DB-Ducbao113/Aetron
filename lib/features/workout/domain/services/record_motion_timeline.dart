import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

/// One recording's native motion source and evidence chronology.
/// These timestamps describe evidence, not inferred distance.
final class RecordMotionTimeline {
  DateTime? _lastSupportedStepAt;
  DateTime? _lastMotionCapture;
  DateTime? _resumedAt;
  StepSensorSource _source = StepSensorSource.unknown;
  bool _nativeDistanceAvailable = false;

  DateTime? get lastSupportedStepAt => _lastSupportedStepAt;
  DateTime? get lastMotionCapture => _lastMotionCapture;
  DateTime? get resumedAt => _resumedAt;
  StepSensorSource get source => _source;
  bool get nativeDistanceAvailable => _nativeDistanceAvailable;

  void recordSupportedStep(DateTime now) => _lastSupportedStepAt = now;
  void recordMotionCapture(DateTime at) => _lastMotionCapture = at;
  void clearMotionCapture() => _lastMotionCapture = null;
  void markResumed(DateTime at) => _resumedAt = at;
  void setNativeDistanceAvailable(bool available) =>
      _nativeDistanceAvailable = available;

  /// True only when a previously known producer was replaced.
  bool observeSource(StepSensorSource incoming) {
    if (incoming == StepSensorSource.unknown) return false;
    final changed = _source != StepSensorSource.unknown && _source != incoming;
    _source = incoming;
    return changed;
  }

  void reset() {
    _lastSupportedStepAt = null;
    _lastMotionCapture = null;
    _resumedAt = null;
    _source = StepSensorSource.unknown;
    _nativeDistanceAvailable = false;
  }
}
