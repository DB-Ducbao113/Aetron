import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

/// Tracks distinct owned capture intervals. Missing support remains unknown.
class WorkoutMotionAccounting {
  final _fallbackRanges = <StepMotionInterval>[];
  final _moving = <StepMotionInterval>[];
  DateTime? _laneStartedAt;
  String? _lane;
  String? get lane => _lane;
  int _movingMicroseconds = 0;

  int get movingSeconds =>
      _movingMicroseconds ~/ Duration.microsecondsPerSecond;

  void reset() {
    _fallbackRanges.clear();
    _moving.clear();
    _movingMicroseconds = 0;
    _laneStartedAt = null;
    _lane = null;
  }

  void changeLane(String? next, DateTime now) {
    if (next == lane) return;
    final start = _laneStartedAt;
    if (lane == 'step_fallback' && start != null && now.isAfter(start)) {
      _fallbackRanges.add((start: start, end: now));
    }
    _lane = next;
    _laneStartedAt = next == null ? null : now;
  }

  void addOakInterval(StepMotionInterval observation, DateTime receivedAt) {
    if (!observation.end.isAfter(observation.start) ||
        observation.end.isAfter(receivedAt)) {
      return;
    }
    for (final range in _fallbackRanges.reversed) {
      if (!range.end.isAfter(observation.start)) continue;
      _addIntersection(observation, range);
    }
    final start = _laneStartedAt;
    if (lane == 'step_fallback' && start != null) {
      _addIntersection(observation, (start: start, end: receivedAt));
    }
  }

  /// Preserve the one-second legacy timing policy on unsupported lanes, but
  /// never credit time before the current lane owned the workout.
  void addMovingTick(DateTime end) {
    final start = _laneStartedAt;
    if (start == null) return;
    _addIntersection(
      (start: end.subtract(const Duration(seconds: 1)), end: end),
      (start: start, end: end),
    );
  }

  void _addIntersection(StepMotionInterval a, StepMotionInterval b) {
    var start = a.start.isAfter(b.start) ? a.start : b.start;
    var end = a.end.isBefore(b.end) ? a.end : b.end;
    if (!end.isAfter(start)) return;

    // Sorted disjoint ranges keep retries and source-handoff overlaps idempotent.
    var index = _moving.length;
    while (index > 0 && !_moving[index - 1].end.isBefore(start)) {
      index--;
    }
    while (index < _moving.length && !_moving[index].start.isAfter(end)) {
      final overlap = _moving.removeAt(index);
      _movingMicroseconds -= overlap.end
          .difference(overlap.start)
          .inMicroseconds;
      if (overlap.start.isBefore(start)) start = overlap.start;
      if (overlap.end.isAfter(end)) end = overlap.end;
    }
    _moving.insert(index, (start: start, end: end));
    _movingMicroseconds += end.difference(start).inMicroseconds;
  }
}
