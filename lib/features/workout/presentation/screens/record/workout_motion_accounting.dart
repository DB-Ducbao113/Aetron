import 'dart:collection';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';

class _ActiveLaneEpoch {
  _ActiveLaneEpoch(this.lane, this.wallStart, this.activeStartUs);

  final String lane;
  final DateTime wallStart;
  final int activeStartUs;
  final positiveGpsTicks = <MicrosecondInterval>[];
  final gpsEdges = <MicrosecondInterval>[];
  final energyEdges =
      <({MicrosecondInterval interval, double meters, int ledgerGeneration})>[];
  final timerEvents =
      <({int activeUs, int generation, int ordinal, bool positive})>[];
  final gpsDistanceEdges =
      <
        ({
          MicrosecondInterval interval,
          double distanceMeters,
          bool activeClock,
        })
      >[];
  bool energyEventsInvalid = false;
  StepSensorSource stepSource = StepSensorSource.unknown;
  DateTime? wallEnd;
  int? activeEndUs;
}

typedef _GpsAnchor = ({
  DateTime capture,
  int activeUs,
  _ActiveLaneEpoch epoch,
  bool activeClock,
});

/// Immutable support and accepted-distance evidence on one active timeline.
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
    this.ownedGpsDistanceMeters,
    this.partialGpsEnergySupport,
    this.captureGpsEnergySupport,
  }) : movingIntervalsUs = List.unmodifiable(movingIntervalsUs),
       stationaryIntervalsUs = List.unmodifiable(stationaryIntervalsUs),
       movingIntervalsBySource = UnmodifiableMapView({
         for (final entry in movingIntervalsBySource.entries)
           entry.key: List<MicrosecondInterval>.unmodifiable(entry.value),
       });

  final int elapsedActiveUs;
  final int manualPausedUs;
  final List<MicrosecondInterval> movingIntervalsUs;
  final List<MicrosecondInterval> stationaryIntervalsUs;
  final Map<MovingSupportSource, List<MicrosecondInterval>>
  movingIntervalsBySource;
  final bool wallClockReversalObserved;
  final bool hasUnsupportedAggregateSteps;

  /// All recorded positive GPS contributions, only when their complete time
  /// support is also present, with no conflicting source or clock evidence.
  final double? ownedGpsDistanceMeters;

  /// Positive, exclusively owned GPS edges whose entire duration is backed by
  /// recorded moving ticks. No distance is apportioned across unsupported time.
  final ({double distanceMeters, int movingMs})? partialGpsEnergySupport;

  final ({
    double distanceMeters,
    int movingMs,
    int captureDurationUs,
    int selectedEdgeCount,
  })?
  captureGpsEnergySupport;

  QuantizedCoveragePartition partition() =>
      MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
        elapsedActiveUs: elapsedActiveUs,
        manualPausedUs: manualPausedUs,
        movingIntervalsUs: movingIntervalsUs,
        stationaryIntervalsUs: stationaryIntervalsUs,
      );

  bool matchesGpsDistanceKm(double distanceKm) {
    final meters = ownedGpsDistanceMeters;
    if (meters == null ||
        !meters.isFinite ||
        !distanceKm.isFinite ||
        meters < 0 ||
        distanceKm < 0) {
      return false;
    }
    final savedMeters = distanceKm * 1000.0;
    // Independent metres/kilometres addition paths have binary roundoff.
    // This tolerance (at most a trillionth of distance, or 1 nm) cannot
    // conceal a physically meaningful mismatch.
    final tolerance = math.max(1e-9, math.max(meters, savedMeters) * 1e-12);
    return (meters - savedMeters).abs() <= tolerance;
  }
}

typedef StepDistanceEstimate = ({double meters, String sourceKey});
typedef StepDistanceEstimator = StepDistanceEstimate? Function(
  DateTime start, DateTime end, int steps,
);

/// Resolves whole native/model capture intervals for exclusive ledger checks.
/// Active source advice preserves sensor continuity; pause, producer reset and
/// a new session still require an anchor. Resolution alone grants no distance.
class NativeStepDistanceAuthority {
  NativeStepDistanceAuthority({this.retainActiveCaptureForLedger = false});

  final bool retainActiveCaptureForLedger;
  String? _lane;
  DateTime? _laneStartedAt;
  DateTime? _previousCapture;
  DateTime? acceptedStart;
  int? _previousSteps;
  StepSensorSource? _previousSource;
  bool usedNativeDistance = false;
  String? distanceSourceKey;
  final _pendingDistances =
      Queue<
        ({
          DateTime capture,
          DateTime start,
          DateTime end,
          double meters,
          int generation,
          bool nativeDistance,
          String? sourceKey,
        })
      >();
  int get pendingDistanceCount => _pendingDistances.length;
  double get pendingDistanceMeters =>
      _pendingDistances.fold(0.0, (sum, increment) => sum + increment.meters);

  /// Store the already-consumed native/model delta, never a cumulative total.
  /// Receipt and ownership must be checked again when a decision becomes final.
  void deferDistance({
    required DateTime capture,
    required DateTime start,
    required DateTime end,
    required double meters,
    required int generation,
  }) {
    if (!meters.isFinite ||
        meters < 0 ||
        !end.isAfter(start) ||
        capture != end ||
        (_pendingDistances.isNotEmpty &&
            !end.isAfter(_pendingDistances.last.end))) {
      return;
    }
    _pendingDistances.add((
      capture: capture,
      start: start,
      end: end,
      meters: meters,
      generation: generation,
      nativeDistance: usedNativeDistance,
      sourceKey: distanceSourceKey,
    ));
    while (_pendingDistances.length > StepMotionGate.maxPendingIntervals) {
      _pendingDistances.removeFirst();
    }
  }

  List<({DateTime capture, double meters, bool nativeDistance, String? sourceKey})>
  drainValidated({
    required StepMotionGate gate,
    required AdaptiveDistanceLedger ledger,
    required DateTime origin,
    required DateTime receivedAt,
  }) {
    final credited =
        <({DateTime capture, double meters, bool nativeDistance, String? sourceKey})>[];
    while (_pendingDistances.isNotEmpty) {
      final first = _pendingDistances.first;
      final status = gate.decisionAt(first.capture);
      if (first.generation == ledger.generation &&
          status != null &&
          !status.terminal) {
        break;
      }
      _pendingDistances.removeFirst();
      if (first.generation != ledger.generation ||
          status?.decision != MotionDecision.accepted) {
        continue;
      }
      if (ledger.credit(
        DistanceSource.motion,
        startUs: first.start.difference(origin).inMicroseconds,
        endUs: first.end.difference(origin).inMicroseconds,
        meters: first.meters,
        receivedAtUs: receivedAt.difference(origin).inMicroseconds,
      )) {
        credited.add((
          capture: first.capture,
          meters: first.meters,
          nativeDistance: first.nativeDistance,
          sourceKey: first.sourceKey,
        ));
      }
    }
    return credited;
  }

  void reset() {
    _lane = null;
    _laneStartedAt = null;
    _previousCapture = null;
    _previousSteps = null;
    _pendingDistances.clear();
  }

  void changeLane(String? lane, DateTime at) {
    if (lane == _lane) return;
    final continuous = retainActiveCaptureForLedger &&
        const {'gps', 'step_fallback', 'unavailable'}.contains(_lane) &&
        const {'gps', 'step_fallback', 'unavailable'}.contains(lane);
    _lane = lane;
    _pendingDistances.clear();
    if (continuous) return;
    _laneStartedAt = at;
    _previousCapture = null;
    _previousSteps = null;
  }

  void resume(DateTime at) {
    _pendingDistances.clear();
    _laneStartedAt = at;
    _previousCapture = null;
    _previousSteps = null;
  }

  double? accept(
    WorkoutStepUpdate update, {
    required String? lane,
    required String activityType,
    required bool active,
    required DateTime receivedAt,
    double? metersPerStep,
    StepDistanceEstimator? estimateStepDistance,
    String? stepSourceKey,
  }) {
    acceptedStart = null;
    usedNativeDistance = false;
    distanceSourceKey = null;
    if (lane != _lane) changeLane(lane, receivedAt);
    final capture = update.capturedAt;
    final validActivity =
        activityType.toLowerCase() == 'walking' ||
        activityType.toLowerCase() == 'running';
    if (!active ||
        update.isPaused ||
        (lane != 'step_fallback' &&
            !(retainActiveCaptureForLedger && lane == 'gps')) ||
        !validActivity ||
        (update.source != StepSensorSource.iosCoreMotion &&
            update.source != StepSensorSource.androidStepCounter) ||
        capture == null ||
        capture.isAfter(receivedAt) ||
        (_laneStartedAt != null && capture.isBefore(_laneStartedAt!))) {
      _previousCapture = null;
      _previousSteps = null;
      return null;
    }

    if (_previousSource != update.source) {
      _pendingDistances.clear();
      _previousCapture = null;
      _previousSteps = null;
      _previousSource = update.source;
    }
    final previous = _previousCapture;
    if (previous != null && !capture.isAfter(previous)) {
      // An older/equal native event never changes the accepted baseline.
      return null;
    }
    final previousSteps = _previousSteps;
    _previousCapture = capture;
    _previousSteps = update.activeSessionSteps;
    if (lane != 'step_fallback') return null;
    if (previous == null ||
        previousSteps == null ||
        update.activeSessionSteps < previousSteps) {
      return null;
    }
    final delta = update.nativeDistanceDeltaMeters;
    final start = update.nativeDistanceStartedAt;
    if (update.source == StepSensorSource.iosCoreMotion &&
        start != null &&
        !start.isBefore(previous) &&
        capture.isAfter(start) &&
        delta != null &&
        delta.isFinite &&
        delta >= 0) {
      acceptedStart = start;
      usedNativeDistance = true;
      distanceSourceKey = 'ios_core_motion_device_estimate';
      return delta;
    }
    if (estimateStepDistance != null) {
      final estimate = estimateStepDistance(
        previous, capture, update.activeSessionSteps - previousSteps,
      );
      if (estimate == null || !estimate.meters.isFinite || estimate.meters < 0) {
        return null;
      }
      acceptedStart = previous;
      distanceSourceKey = estimate.sourceKey;
      return estimate.meters;
    }
    if (metersPerStep != null &&
        metersPerStep.isFinite &&
        metersPerStep > 0 &&
        update.activeSessionSteps >= previousSteps) {
      acceptedStart = previous;
      distanceSourceKey = stepSourceKey;
      return (update.activeSessionSteps - previousSteps) * metersPerStep;
    }
    return null;
  }
}

/// Records accepted observations and maps support into active monotonic time.
/// A lane epoch identifies both an owner and one contiguous wall clock mapping.
class WorkoutMotionAccounting {
  final _epochs = <_ActiveLaneEpoch>[];
  final _gpsMoving = <MicrosecondInterval>[];
  final _oakReports = <StepMotionInterval, int>{};
  final _oakMoving = <MicrosecondInterval>[];
  final _stationary = <MicrosecondInterval>[];
  _ActiveLaneEpoch? _epoch;
  _GpsAnchor? _gpsAnchor;
  _GpsAnchor? _stationaryAnchor;
  DateTime? _lastWall;
  int _lastActiveUs = 0;
  bool _wallClockReversalObserved = false;
  bool _hasUnsupportedAggregateSteps = false;
  bool _hasUnmappedGpsDistance = false;
  double _gpsDistance = 0;
  int _gpsEdgeDurationUs = 0;

  String? get lane => _epoch?.lane;

  void reset() {
    _epochs.clear();
    _gpsMoving.clear();
    _oakReports.clear();
    _oakMoving.clear();
    _stationary.clear();
    _epoch = null;
    _gpsAnchor = null;
    _stationaryAnchor = null;
    _lastWall = null;
    _lastActiveUs = 0;
    _wallClockReversalObserved = false;
    _hasUnsupportedAggregateSteps = false;
    _hasUnmappedGpsDistance = false;
    _gpsDistance = 0;
    _gpsEdgeDurationUs = 0;
  }

  void observeWallClock(DateTime now, {required int elapsedActiveUs}) {
    final previous = _lastWall;
    if (previous != null && now.isBefore(previous)) {
      _wallClockReversalObserved = true;
      final before = _epoch;
      _closeEpoch(previous, _lastActiveUs);
      if (before != null) {
        _openEpoch(before.lane, now, elapsedActiveUs);
        _epoch!.stepSource = before.stepSource;
      }
    }
    _lastWall = now;
    _lastActiveUs = elapsedActiveUs;
  }

  void changeLane(String? next, DateTime now, {required int elapsedActiveUs}) {
    observeWallClock(now, elapsedActiveUs: elapsedActiveUs);
    if (next == lane) return;
    _closeEpoch(now, elapsedActiveUs);
    if (next != null) _openEpoch(next, now, elapsedActiveUs);
  }

  void _openEpoch(String lane, DateTime now, int activeUs) {
    final epoch = _ActiveLaneEpoch(lane, now, activeUs);
    _epoch = epoch;
    _epochs.add(epoch);
  }

  void _closeEpoch(DateTime end, int activeEndUs) {
    _epoch
      ?..wallEnd = end
      ..activeEndUs = activeEndUs;
    _epoch = null;
    _gpsAnchor = null;
    _stationaryAnchor = null;
  }

  void markUnsupportedAggregateSteps() {
    _hasUnsupportedAggregateSteps = true;
  }

  void observeStepSource(StepSensorSource source) {
    final epoch = _epoch;
    if (epoch == null ||
        epoch.lane != 'step_fallback' ||
        source == StepSensorSource.unknown ||
        source == epoch.stepSource) {
      return;
    }
    final receipt = _lastWall;
    if (epoch.stepSource != StepSensorSource.unknown && receipt != null) {
      _closeEpoch(receipt, _lastActiveUs);
      _openEpoch('step_fallback', receipt, _lastActiveUs);
    }
    _epoch!.stepSource = source;
  }

  _GpsAnchor? _mapGpsLikeCapture(
    DateTime capture,
    DateTime receivedAt,
    int elapsedActiveUs, {
    bool activeClock = false,
  }) {
    final epoch = _epoch;
    if (epoch == null ||
        capture.isBefore(epoch.wallStart) ||
        capture.isAfter(receivedAt)) {
      return null;
    }
    final activeUs =
        elapsedActiveUs - receivedAt.difference(capture).inMicroseconds;
    if (activeUs < epoch.activeStartUs ||
        (_wallClockReversalObserved &&
            _epochs.any(
              (other) =>
                  other != epoch &&
                  other.wallEnd != null &&
                  !capture.isBefore(other.wallStart) &&
                  capture.isBefore(other.wallEnd!),
            ))) {
      return null;
    }
    return (
      capture: capture,
      activeUs: activeUs,
      epoch: epoch,
      activeClock: activeClock,
    );
  }

  /// Query only: custody and credit remain with the authority and ledger.
  MicrosecondInterval? activeCaptureInterval(
    DateTime start,
    DateTime end,
    DateTime receivedAt, {
    required int elapsedActiveUs,
  }) {
    if (!end.isAfter(start) ||
        _epochs.any(
          (epoch) =>
              epoch != _epoch &&
              epoch.wallEnd != null &&
              epoch.wallStart.isBefore(end) &&
              epoch.wallEnd!.isAfter(start),
        )) {
      return null;
    }
    final a = _mapGpsLikeCapture(start, receivedAt, elapsedActiveUs);
    final b = _mapGpsLikeCapture(end, receivedAt, elapsedActiveUs);
    if (a == null ||
        b == null ||
        a.epoch != b.epoch ||
        b.activeUs <= a.activeUs ||
        b.activeUs - a.activeUs != end.difference(start).inMicroseconds) {
      return null;
    }
    return MicrosecondInterval(startUs: a.activeUs, endUs: b.activeUs);
  }

  void recordGpsAnchor(
    DateTime capture,
    DateTime receivedAt, {
    required int elapsedActiveUs,
    double distanceMeters = 0,
    bool canSupportMotion = false,
    bool energyClockRunning = false,
  }) {
    observeWallClock(receivedAt, elapsedActiveUs: elapsedActiveUs);
    final previous = _gpsAnchor;
    final next = lane == 'gps'
        ? _mapGpsLikeCapture(
            capture,
            receivedAt,
            elapsedActiveUs,
            activeClock: energyClockRunning,
          )
        : null;
    _gpsAnchor = next;
    if (distanceMeters <= 0) return;

    _gpsDistance += distanceMeters;
    if (!canSupportMotion ||
        previous == null ||
        next == null ||
        previous.epoch != next.epoch ||
        !capture.isAfter(previous.capture) ||
        previous.activeUs >= next.activeUs) {
      _hasUnmappedGpsDistance = true;
      return;
    }
    final interval = MicrosecondInterval(
      startUs: previous.activeUs,
      endUs: next.activeUs,
    );
    next.epoch.gpsEdges.add(interval);
    next.epoch.gpsDistanceEdges.add((
      interval: interval,
      distanceMeters: distanceMeters,
      activeClock: previous.activeClock && next.activeClock,
    ));
    _gpsEdgeDurationUs += interval.lengthUs;
    _addIntersections(interval, next.epoch.positiveGpsTicks, _gpsMoving);
  }

  /// Records actual timer callbacks without extending the tick-derived partition.
  void observeGpsTimerEvent(
    DateTime now, {
    required int elapsedActiveUs,
    required int generation,
    required int ordinal,
    required bool positive,
    required bool running,
  }) {
    observeWallClock(now, elapsedActiveUs: elapsedActiveUs);
    final epoch = _epoch;
    if (epoch == null || epoch.lane != 'gps') return;
    if (!running || elapsedActiveUs < epoch.activeStartUs) {
      epoch.energyEventsInvalid = true;
      return;
    }
    final events = epoch.timerEvents;
    if (events.isNotEmpty &&
        (elapsedActiveUs <= events.last.activeUs ||
            (generation == events.last.generation &&
                ordinal <= events.last.ordinal))) {
      // Invalid event ordering makes this epoch ambiguous for energy.
      epoch.energyEventsInvalid = true;
      return;
    }
    events.add((
      activeUs: elapsedActiveUs,
      generation: generation,
      ordinal: ordinal,
      positive: positive,
    ));
  }

  /// Record exactly the already accepted ledger offer, never a new credit.
  void recordAdmittedGpsEnergyEdge({
    required DateTime start,
    required DateTime end,
    required DateTime receivedAt,
    required int elapsedActiveUs,
    required double meters,
    required int ledgerGeneration,
    required bool supported,
    required bool continuousCapture,
    required bool active,
  }) {
    final epoch = _epoch;
    if (!active ||
        !supported ||
        !continuousCapture ||
        !meters.isFinite ||
        meters <= 0 ||
        epoch == null ||
        epoch.lane != 'gps' ||
        !end.isAfter(start) ||
        end.isAfter(receivedAt)) {
      return;
    }
    final a = _mapGpsLikeCapture(start, receivedAt, elapsedActiveUs);
    final b = _mapGpsLikeCapture(end, receivedAt, elapsedActiveUs);
    if (a == null ||
        b == null ||
        a.epoch != epoch ||
        b.epoch != epoch ||
        b.activeUs <= a.activeUs ||
        epoch.gpsDistanceEdges.isEmpty) {
      return;
    }
    final existing = epoch.gpsDistanceEdges.last;
    if (existing.interval.startUs != a.activeUs ||
        existing.interval.endUs != b.activeUs ||
        existing.distanceMeters != meters ||
        !existing.activeClock) {
      return;
    }
    if (epoch.energyEdges.isNotEmpty &&
        a.activeUs < epoch.energyEdges.last.interval.endUs) {
      return;
    }
    if (epoch.energyEdges.isNotEmpty &&
        epoch.energyEdges.last.ledgerGeneration != ledgerGeneration) {
      epoch.energyEventsInvalid = true;
      return;
    }
    epoch.energyEdges.add((
      interval: existing.interval,
      meters: meters,
      ledgerGeneration: ledgerGeneration,
    ));
  }

  void addGpsMovementTick(DateTime now, {required int elapsedActiveUs}) {
    observeWallClock(now, elapsedActiveUs: elapsedActiveUs);
    final epoch = _epoch;
    if (epoch == null || epoch.lane != 'gps') return;
    final start = math.max(
      epoch.activeStartUs,
      elapsedActiveUs - Duration.microsecondsPerSecond,
    );
    if (start >= elapsedActiveUs) return;
    final tick = MicrosecondInterval(startUs: start, endUs: elapsedActiveUs);
    epoch.positiveGpsTicks.add(tick);
    _addIntersections(tick, epoch.gpsEdges, _gpsMoving);
  }

  void addOakInterval(
    StepMotionInterval observation,
    DateTime receivedAt, {
    required int elapsedActiveUs,
  }) {
    observeWallClock(receivedAt, elapsedActiveUs: elapsedActiveUs);
    if (observation.end.isAfter(observation.start) &&
        !observation.end.isAfter(receivedAt)) {
      if (_oakReports.containsKey(observation)) return;
      _oakReports[observation] = elapsedActiveUs;
      if (!_wallClockReversalObserved) {
        _addOakSupport(observation, elapsedActiveUs, _oakMoving);
      }
    }
  }

  /// Record only the interval between consecutive qualifying GPS fixes in the
  /// same epoch, retaining the existing maximum stationary evidence span.
  void observeStationaryGps(
    DateTime capture,
    DateTime receivedAt, {
    required int elapsedActiveUs,
    required bool eligible,
    int? maxSpanUs,
  }) {
    observeWallClock(receivedAt, elapsedActiveUs: elapsedActiveUs);
    final previous = _stationaryAnchor;
    final next = eligible && lane == 'gps'
        ? _mapGpsLikeCapture(capture, receivedAt, elapsedActiveUs)
        : null;
    _stationaryAnchor = next;
    if (previous == null || next == null || previous.epoch != next.epoch) {
      return;
    }
    final span = next.activeUs - previous.activeUs;
    if (maxSpanUs != null &&
        span > 0 &&
        span <= maxSpanUs &&
        capture.isAfter(previous.capture)) {
      _appendUnion(
        _stationary,
        MicrosecondInterval(startUs: previous.activeUs, endUs: next.activeUs),
      );
    }
  }

  void clearStationaryAnchor() => _stationaryAnchor = null;

  /// Whether every detector span is already bracketed by qualified stationary
  /// GPS observations in the same active lane, with no competing GPS edge.
  bool coversStationaryGpsBatch(
    List<StepMotionInterval> intervals, {
    required DateTime capturedAt,
    required DateTime receivedAt,
    required int elapsedActiveUs,
  }) {
    if (lane != 'gps' ||
        _wallClockReversalObserved ||
        capturedAt.isAfter(receivedAt) ||
        intervals.isEmpty) {
      return false;
    }
    return intervals.every((interval) {
      if (!interval.end.isAfter(interval.start) ||
          interval.end.isAfter(capturedAt)) {
        return false;
      }
      final start = _mapGpsLikeCapture(
        interval.start,
        receivedAt,
        elapsedActiveUs,
      );
      final end = _mapGpsLikeCapture(interval.end, receivedAt, elapsedActiveUs);
      if (start == null || end == null) return false;
      return _stationary.any(
            (span) =>
                span.startUs <= start.activeUs && span.endUs >= end.activeUs,
          ) &&
          !start.epoch.gpsEdges.any(
            (edge) =>
                edge.endUs > start.activeUs && edge.startUs < end.activeUs,
          );
    });
  }

  MotionCoverageSnapshot buildSnapshot({
    required int elapsedActiveUs,
    required int manualPausedUs,
  }) {
    final oak = _wallClockReversalObserved
        ? <MicrosecondInterval>[]
        : _oakMoving;
    if (_wallClockReversalObserved) {
      for (final observation in _oakReports.entries) {
        _addOakSupport(observation.key, observation.value, oak);
      }
    }
    final moving = <MicrosecondInterval>[..._gpsMoving];
    for (final interval in oak) {
      _appendUnion(moving, interval);
    }
    final gpsHasSupport = _gpsMoving.isNotEmpty;
    final sources = <MovingSupportSource, List<MicrosecondInterval>>{
      if (gpsHasSupport) MovingSupportSource.gpsAcceptedEdgeTicks: _gpsMoving,
      if (oak.isNotEmpty)
        MovingSupportSource.oakEstimatedPositiveIntervals: oak,
    };
    final ownedGpsDistance =
        _gpsDistance > 0 &&
            !_hasUnmappedGpsDistance &&
            !_wallClockReversalObserved &&
            oak.isEmpty &&
            _duration(_gpsMoving) == _gpsEdgeDurationUs
        ? _gpsDistance
        : null;
    double supportedDistance = 0;
    int supportedTimeUs = 0;
    if (!_wallClockReversalObserved && oak.isEmpty) {
      for (final epoch in _epochs) {
        for (final edge in epoch.gpsDistanceEdges) {
          final corroborated = <MicrosecondInterval>[];
          _addIntersections(
            edge.interval,
            epoch.positiveGpsTicks,
            corroborated,
          );
          if (_duration(corroborated) == edge.interval.lengthUs) {
            supportedDistance += edge.distanceMeters;
            supportedTimeUs += edge.interval.lengthUs;
          }
        }
      }
    }
    // Use whole supported GPS edges only. An incomplete interval has no
    // defensible proportion of its distance assigned to the supported time.
    final partialEnergySupport =
        supportedDistance > 0 && supportedTimeUs >= 1000
        ? (distanceMeters: supportedDistance, movingMs: supportedTimeUs ~/ 1000)
        : null;
    final budgetMs = MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
      elapsedActiveUs: math.max(0, elapsedActiveUs),
      manualPausedUs: math.max(0, manualPausedUs),
      movingIntervalsUs: moving,
      stationaryIntervalsUs: _stationary,
    ).supportedMovingMs;
    var selectedUs = 0;
    var selectedMeters = 0.0;
    var selectedCount = 0;
    if (!_wallClockReversalObserved && oak.isEmpty) {
      for (final epoch in _epochs) {
        if (epoch.energyEventsInvalid) continue;
        final events = epoch.timerEvents;
        var before = -1;
        var stationaryIndex = 0;
        for (final edge in epoch.energyEdges) {
          final span = edge.interval;
          while (stationaryIndex < _stationary.length &&
              _stationary[stationaryIndex].endUs <= span.startUs) {
            stationaryIndex++;
          }
          if (stationaryIndex < _stationary.length &&
              _stationary[stationaryIndex].startUs < span.endUs) {
            continue;
          }
          while (before + 1 < events.length &&
              events[before + 1].activeUs < span.startUs) {
            before++;
          }
          if (before < 0) continue;
          var after = before + 1;
          var hasPositive = false;
          var valid = true;
          while (after < events.length &&
              events[after].activeUs <= span.endUs) {
            final event = events[after];
            if (event.activeUs == span.startUs ||
                event.activeUs == span.endUs ||
                !event.positive ||
                event.generation != events[after - 1].generation ||
                event.ordinal != events[after - 1].ordinal + 1) {
              valid = false;
            }
            if (event.positive &&
                event.activeUs > span.startUs &&
                event.activeUs < span.endUs) {
              hasPositive = true;
            }
            after++;
          }
          if (after >= events.length ||
              events[after].generation != events[after - 1].generation ||
              events[after].ordinal != events[after - 1].ordinal + 1) {
            valid = false;
          }
          if (!valid ||
              !hasPositive ||
              selectedUs + span.lengthUs > budgetMs * 1000) {
            continue;
          }
          selectedUs += span.lengthUs;
          selectedMeters += edge.meters;
          selectedCount++;
        }
      }
    }
    final captureEnergy = selectedUs >= 1000 && selectedMeters > 0
        ? (
            distanceMeters: selectedMeters,
            movingMs: selectedUs ~/ 1000,
            captureDurationUs: selectedUs,
            selectedEdgeCount: selectedCount,
          )
        : null;
    return MotionCoverageSnapshot(
      elapsedActiveUs: math.max(0, elapsedActiveUs),
      manualPausedUs: math.max(0, manualPausedUs),
      movingIntervalsUs: moving,
      stationaryIntervalsUs: _stationary,
      movingIntervalsBySource: sources,
      wallClockReversalObserved: _wallClockReversalObserved,
      hasUnsupportedAggregateSteps: _hasUnsupportedAggregateSteps,
      ownedGpsDistanceMeters: ownedGpsDistance,
      partialGpsEnergySupport: partialEnergySupport,
      captureGpsEnergySupport: captureEnergy,
    );
  }

  int get movingSeconds {
    if (_lastWall == null) return 0;
    return buildSnapshot(
          elapsedActiveUs: _lastActiveUs,
          manualPausedUs: 0,
        ).partition().supportedMovingMs ~/
        Duration.millisecondsPerSecond;
  }

  // Compare wall windows from every epoch before projecting an Oak report.
  // An overlap after a wall reversal cannot identify either active epoch.
  void _addOakSupport(
    StepMotionInterval observation,
    int receivedActiveUs,
    List<MicrosecondInterval> output,
  ) {
    final candidates = <({_ActiveLaneEpoch epoch, MicrosecondInterval span})>[];
    for (final epoch in _epochs) {
      final endWall = epoch.wallEnd ?? _lastWall;
      final endActive = math.min(
        epoch.activeEndUs ?? _lastActiveUs,
        receivedActiveUs,
      );
      if (endWall == null) continue;
      final elapsed = endActive - epoch.activeStartUs;
      final wallLength = endWall.difference(epoch.wallStart).inMicroseconds;
      final length = math.min(elapsed, wallLength);
      if (length <= 0) continue;
      final wallStartUs = epoch.wallStart.microsecondsSinceEpoch;
      final start = math.max(
        wallStartUs,
        observation.start.microsecondsSinceEpoch,
      );
      final end = math.min(
        wallStartUs + length,
        observation.end.microsecondsSinceEpoch,
      );
      if (end > start) {
        candidates.add((
          epoch: epoch,
          span: MicrosecondInterval(startUs: start, endUs: end),
        ));
      }
    }
    for (final candidate in candidates) {
      final epoch = candidate.epoch;
      // Activity-time evidence remains independent of distance availability.
      // A missing distance scale must not erase captured positive intervals.
      if ((epoch.lane != 'step_fallback' && epoch.lane != 'unavailable') ||
          (epoch.stepSource != StepSensorSource.forestOak &&
              epoch.stepSource != StepSensorSource.unknown)) {
        continue;
      }
      final excluded = <MicrosecondInterval>[];
      for (final other in candidates) {
        if (other.epoch != epoch) _appendUnion(excluded, other.span);
      }
      var from = candidate.span.startUs;
      final to = candidate.span.endUs;
      for (final span in excluded) {
        if (span.endUs <= from || span.startUs >= to) continue;
        if (span.startUs > from) {
          _addMappedOak(epoch, from, span.startUs, output);
        }
        from = math.max(from, span.endUs);
      }
      if (from < to) _addMappedOak(epoch, from, to, output);
    }
  }

  void _addMappedOak(
    _ActiveLaneEpoch epoch,
    int start,
    int end,
    List<MicrosecondInterval> output,
  ) {
    final offset = epoch.activeStartUs - epoch.wallStart.microsecondsSinceEpoch;
    _appendUnion(
      output,
      MicrosecondInterval(startUs: start + offset, endUs: end + offset),
    );
  }
}

int _duration(List<MicrosecondInterval> intervals) =>
    intervals.fold(0, (sum, item) => sum + item.lengthUs);

void _addIntersections(
  MicrosecondInterval a,
  List<MicrosecondInterval> candidates,
  List<MicrosecondInterval> output,
) {
  for (final b in candidates.reversed) {
    if (b.endUs <= a.startUs) break;
    final start = math.max(a.startUs, b.startUs);
    final end = math.min(a.endUs, b.endUs);
    if (end > start) {
      _appendUnion(output, MicrosecondInterval(startUs: start, endUs: end));
    }
  }
}

void _appendUnion(
  List<MicrosecondInterval> intervals,
  MicrosecondInterval interval,
) {
  var start = interval.startUs;
  var end = interval.endUs;
  var index = intervals.length;
  while (index > 0 && intervals[index - 1].endUs >= start) {
    index--;
  }
  while (index < intervals.length && intervals[index].startUs <= end) {
    final overlap = intervals.removeAt(index);
    start = math.min(start, overlap.startUs);
    end = math.max(end, overlap.endUs);
  }
  intervals.insert(index, MicrosecondInterval(startUs: start, endUs: end));
}
