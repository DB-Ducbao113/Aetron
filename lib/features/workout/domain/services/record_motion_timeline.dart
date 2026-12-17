import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';

/// One recording's native motion source and evidence chronology.
/// These timestamps describe evidence, not inferred distance.
final class RecordMotionTimeline {
  DateTime? _lastSupportedStepAt;
  DateTime? _nativeDisplayCapture;
  DateTime? _lastMotionCapture;
  DateTime? _lastPositiveCountCapture;
  DateTime? _resumedAt;
  StepSensorSource _source = StepSensorSource.unknown;
  bool _nativeDistanceAvailable = false;

  DateTime? get lastSupportedStepAt => _lastSupportedStepAt;
  DateTime? get lastMotionCapture => _lastMotionCapture;
  DateTime? get lastPositiveCountCapture => _lastPositiveCountCapture;
  DateTime? get resumedAt => _resumedAt;
  StepSensorSource get source => _source;
  bool get nativeDistanceAvailable => _nativeDistanceAvailable;

  bool get hasNativeSource =>
      _source == StepSensorSource.iosCoreMotion ||
      _source == StepSensorSource.androidStepCounter;

  void recordNativeDisplayCapture(
    DateTime? at, {
    required DateTime receivedAt,
  }) {
    if (!hasNativeSource || at == null || at.isAfter(receivedAt)) return;
    if (_resumedAt != null && at.isBefore(_resumedAt!)) return;
    if (_nativeDisplayCapture != null && !at.isAfter(_nativeDisplayCapture!)) {
      return;
    }
    _nativeDisplayCapture = at;
  }

  bool nativeDisplayIsFresh(DateTime now) {
    final capture = _nativeDisplayCapture;
    if (capture == null) return false;
    final age = now.difference(capture);
    return !age.isNegative && age <= AdaptiveSourceArbiter.gpsFreshness;
  }

  void recordSupportedStep(DateTime now) => _lastSupportedStepAt = now;
  void recordMotionCapture(DateTime at, {bool positiveCount = true}) {
    if (_lastMotionCapture != null && !at.isAfter(_lastMotionCapture!)) return;
    _lastMotionCapture = at;
    if (positiveCount) _lastPositiveCountCapture = at;
  }

  void clearMotionCapture() {
    _nativeDisplayCapture = null;
    _lastMotionCapture = null;
    _lastPositiveCountCapture = null;
  }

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
    _nativeDisplayCapture = null;
    _lastMotionCapture = null;
    _lastPositiveCountCapture = null;
    _resumedAt = null;
    _source = StepSensorSource.unknown;
    _nativeDistanceAvailable = false;
  }
}
