import 'dart:collection';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';

class _ActiveLaneEpoch {
  const _ActiveLaneEpoch({
    required this.lane,
    required this.wallStart,
    required this.wallEnd,
    required this.activeStartUs,
    required this.activeEndUs,
  });

  final String lane;
  final DateTime wallStart;
  final DateTime wallEnd;
  final int activeStartUs;
  final int activeEndUs;
}

/// Immutable snapshot of active-timeline microsecond intervals and provenance
/// handed to [WorkoutSessionFinalizer] for single-pass millisecond quantization.
class MotionCoverageSnapshot {
  MotionCoverageSnapshot({
    required this.elapsedActiveUs,
    required this.manualPausedUs,
    required List<MicrosecondInterval> movingIntervalsUs,
    required List<MicrosecondInterval> stationaryIntervalsUs,
    required Map<MovingSupportSource, List<MicrosecondInterval>>
    movingIntervalsBySource,
    required this.wallClockReversalObserved,
    required this.hasUnsupportedAggregateSteps,
  }) : movingIntervalsUs = UnmodifiableListView<MicrosecondInterval>(
         List<MicrosecondInterval>.from(movingIntervalsUs),
       ),
       stationaryIntervalsUs = UnmodifiableListView<MicrosecondInterval>(
         List<MicrosecondInterval>.from(stationaryIntervalsUs),
       ),
       movingIntervalsBySource =
           UnmodifiableMapView<MovingSupportSource, List<MicrosecondInterval>>({
             for (final entry in movingIntervalsBySource.entries)
               entry.key: UnmodifiableListView<MicrosecondInterval>(
                 List<MicrosecondInterval>.from(entry.value),
               ),
           });

  final int elapsedActiveUs;
  final int manualPausedUs;
  final List<MicrosecondInterval> movingIntervalsUs;
  final List<MicrosecondInterval> stationaryIntervalsUs;
  final Map<MovingSupportSource, List<MicrosecondInterval>>
  movingIntervalsBySource;
  final bool wallClockReversalObserved;
  final bool hasUnsupportedAggregateSteps;
}

/// Tracks distinct owned capture intervals on the monotonic active timeline.
/// Missing support remains unknown; corroborated stationary evidence is tracked
/// strictly separately from moving intervals and outages.
class WorkoutMotionAccounting {
  final _epochs = <_ActiveLaneEpoch>[];
  final _movingActive = <MicrosecondInterval>[];
  final _stationaryActive = <MicrosecondInterval>[];
  final _movingBySource = <MovingSupportSource, List<MicrosecondInterval>>{};
  DateTime? _laneWallStart;
  int _laneActiveStartUs = 0;
  int _cumulativeActiveUs = 0;
  String? _lane;
  String? get lane => _lane;
  int _movingMicroseconds = 0;
  DateTime? _maxObservedWallTime;
  bool _wallClockReversalObserved = false;
  bool _hasUnsupportedAggregateSteps = false;

  int get movingMicroseconds => _movingMicroseconds;

  int get movingSeconds =>
      _movingMicroseconds ~/ Duration.microsecondsPerSecond;

  bool get wallClockReversalObserved => _wallClockReversalObserved;

  bool get hasUnsupportedAggregateSteps => _hasUnsupportedAggregateSteps;

  void reset() {
    _epochs.clear();
    _movingActive.clear();
    _stationaryActive.clear();
    _movingBySource.clear();
    _movingMicroseconds = 0;
    _laneWallStart = null;
    _laneActiveStartUs = 0;
    _cumulativeActiveUs = 0;
    _lane = null;
    _maxObservedWallTime = null;
    _wallClockReversalObserved = false;
    _hasUnsupportedAggregateSteps = false;
  }

  void observeWallClock(DateTime now) {
    final maxSeen = _maxObservedWallTime;
    if (maxSeen != null && now.isBefore(maxSeen)) {
      _wallClockReversalObserved = true;
    } else {
      _maxObservedWallTime = now;
    }
  }

  void markUnsupportedAggregateSteps() {
    _hasUnsupportedAggregateSteps = true;
  }

  void changeLane(String? next, DateTime now, {int? elapsedActiveUs}) {
    observeWallClock(now);
    if (next == _lane) return;
    final wallStart = _laneWallStart;
    if (_lane != null && wallStart != null) {
      final wallDeltaUs = math.max(0, now.difference(wallStart).inMicroseconds);
      final closeActiveUs =
          elapsedActiveUs ?? (_laneActiveStartUs + wallDeltaUs);
      if (closeActiveUs > _laneActiveStartUs && now.isAfter(wallStart)) {
        _epochs.add(
          _ActiveLaneEpoch(
            lane: _lane!,
            wallStart: wallStart,
            wallEnd: now,
            activeStartUs: _laneActiveStartUs,
            activeEndUs: closeActiveUs,
          ),
        );
      }
      _cumulativeActiveUs = math.max(_cumulativeActiveUs, closeActiveUs);
    }
    _lane = next;
    if (next == null) {
      _laneWallStart = null;
    } else {
      _laneWallStart = now;
      _laneActiveStartUs = elapsedActiveUs ?? _cumulativeActiveUs;
      _cumulativeActiveUs = math.max(_cumulativeActiveUs, _laneActiveStartUs);
    }
  }

  void addOakInterval(
    StepMotionInterval observation,
    DateTime receivedAt, {
    int? elapsedActiveUs,
  }) {
    observeWallClock(receivedAt);
    if (!observation.end.isAfter(observation.start) ||
        observation.end.isAfter(receivedAt)) {
      return;
    }
    for (final epoch in _epochs.reversed) {
      if (epoch.lane != 'step_fallback') continue;
      if (!epoch.wallEnd.isAfter(observation.start)) continue;
      _addWallIntersectionToActive(
        observation: observation,
        wallStart: epoch.wallStart,
        wallEnd: epoch.wallEnd,
        activeStartUs: epoch.activeStartUs,
        activeEndUs: epoch.activeEndUs,
        source: MovingSupportSource.oakEstimatedPositiveIntervals,
      );
    }
    final wallStart = _laneWallStart;
    if (_lane == 'step_fallback' && wallStart != null) {
      final wallDeltaUs = math.max(
        0,
        receivedAt.difference(wallStart).inMicroseconds,
      );
      final currentActiveUs =
          elapsedActiveUs ?? (_laneActiveStartUs + wallDeltaUs);
      _addWallIntersectionToActive(
        observation: observation,
        wallStart: wallStart,
        wallEnd: receivedAt,
        activeStartUs: _laneActiveStartUs,
        activeEndUs: currentActiveUs,
        source: MovingSupportSource.oakEstimatedPositiveIntervals,
      );
    }
  }

  /// Preserve the one-second legacy timing policy on unsupported lanes, but
  /// never credit time before the current lane owned the workout.
  void addMovingTick(
    DateTime end, {
    MovingSupportSource source = MovingSupportSource.gpsAcceptedEdgeTicks,
    int? elapsedActiveUs,
  }) {
    observeWallClock(end);
    final wallStart = _laneWallStart;
    if (_lane == null || wallStart == null) return;
    final wallDeltaUs = math.max(0, end.difference(wallStart).inMicroseconds);
    final currentActiveUs =
        elapsedActiveUs ?? (_laneActiveStartUs + wallDeltaUs);
    final tickStartUs = math.max(
      _laneActiveStartUs,
      currentActiveUs - Duration.microsecondsPerSecond,
    );
    if (currentActiveUs <= tickStartUs) return;
    _addActiveMovingInterval(tickStartUs, currentActiveUs, source);
  }

  /// Records a corroborated stationary interval backed strictly by the GPS
  /// stationary sensor policy (`hasStationaryDistanceEvidence`).
  void addStationaryInterval(
    int startActiveUs,
    int endActiveUs, {
    DateTime? observedAt,
  }) {
    if (observedAt != null) {
      observeWallClock(observedAt);
    }
    if (startActiveUs < 0 || endActiveUs <= startActiveUs) return;
    _stationaryActive.add(
      MicrosecondInterval(startUs: startActiveUs, endUs: endActiveUs),
    );
  }

  MotionCoverageSnapshot buildSnapshot({
    required int elapsedActiveUs,
    required int manualPausedUs,
  }) {
    return MotionCoverageSnapshot(
      elapsedActiveUs: math.max(0, elapsedActiveUs),
      manualPausedUs: math.max(0, manualPausedUs),
      movingIntervalsUs: _movingActive,
      stationaryIntervalsUs: _stationaryActive,
      movingIntervalsBySource: _movingBySource,
      wallClockReversalObserved: _wallClockReversalObserved,
      hasUnsupportedAggregateSteps: _hasUnsupportedAggregateSteps,
    );
  }

  void _addWallIntersectionToActive({
    required StepMotionInterval observation,
    required DateTime wallStart,
    required DateTime wallEnd,
    required int activeStartUs,
    required int activeEndUs,
    required MovingSupportSource source,
  }) {
    if (!wallEnd.isAfter(wallStart) || activeEndUs <= activeStartUs) return;
    final wStart = observation.start.isAfter(wallStart)
        ? observation.start
        : wallStart;
    final wEnd = observation.end.isBefore(wallEnd) ? observation.end : wallEnd;
    if (!wEnd.isAfter(wStart)) return;

    final relStartUs = wStart.difference(wallStart).inMicroseconds;
    final relEndUs = wEnd.difference(wallStart).inMicroseconds;
    final aStart = math.max(activeStartUs, activeStartUs + relStartUs);
    final aEnd = math.min(activeEndUs, activeStartUs + relEndUs);
    if (aEnd <= aStart) return;
    _addActiveMovingInterval(aStart, aEnd, source);
  }

  void _addActiveMovingInterval(
    int startUs,
    int endUs,
    MovingSupportSource source,
  ) {
    if (startUs < 0 || endUs <= startUs) return;
    _movingBySource
        .putIfAbsent(source, () => <MicrosecondInterval>[])
        .add(MicrosecondInterval(startUs: startUs, endUs: endUs));

    var start = startUs;
    var end = endUs;

    // Sorted disjoint ranges keep retries and source-handoff overlaps idempotent.
    var index = _movingActive.length;
    while (index > 0 && _movingActive[index - 1].endUs >= start) {
      index--;
    }
    while (index < _movingActive.length &&
        _movingActive[index].startUs <= end) {
      final overlap = _movingActive.removeAt(index);
      _movingMicroseconds -= overlap.lengthUs;
      if (overlap.startUs < start) start = overlap.startUs;
      if (overlap.endUs > end) end = overlap.endUs;
    }
    _movingActive.insert(index, MicrosecondInterval(startUs: start, endUs: end));
    _movingMicroseconds += end - start;
  }
}
