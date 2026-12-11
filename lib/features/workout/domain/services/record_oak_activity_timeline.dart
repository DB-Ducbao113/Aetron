import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

/// Owns the observed one-second Oak activity windows. No step or distance
/// credit can be created from these windows.
final class RecordOakActivityTimeline {
  DateTime? _lastActivityEnd;
  DateTime? _quietSince;

  void clear() {
    _lastActivityEnd = null;
    _quietSince = null;
  }

  void observe({
    required OakActivityEpoch activity,
    required DateTime? capturedAt,
    required DateTime now,
    required DateTime? activeSince,
    required bool enabled,
  }) {
    final end = activity.end;
    final start = end.subtract(const Duration(seconds: 1));
    final previousEnd = _lastActivityEnd;
    if (!enabled ||
        capturedAt == null ||
        end.isAfter(capturedAt) ||
        capturedAt.isAfter(now) ||
        (activeSince != null && start.isBefore(activeSince)) ||
        (previousEnd != null && start.isBefore(previousEnd))) {
      return;
    }
    if (activity.isQuiet) {
      _quietSince = previousEnd != null && start.isAtSameMomentAs(previousEnd)
          ? _quietSince ?? start
          : start;
    } else {
      _quietSince = null;
    }
    _lastActivityEnd = end;
  }

  bool isAutoPaused({
    required DateTime now,
    required bool previousAutoPaused,
    required Duration threshold,
  }) {
    final end = _lastActivityEnd;
    if (end == null) return false;
    if (now.isBefore(end) || now.difference(end) >= threshold) {
      return previousAutoPaused;
    }
    final since = _quietSince;
    return since != null &&
        (previousAutoPaused || end.difference(since) >= threshold);
  }
}
