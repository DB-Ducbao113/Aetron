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
          DateTime startCapture,
          DateTime endCapture,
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
    this.nativeStepDistanceMeters = 0,
    this.nativeStepEnergySupport,
    List<MicrosecondInterval>? gpsEnergyIntervalsUs,
    List<MicrosecondInterval>? nativeEnergyIntervalsUs,
  }) : movingIntervalsUs = List.unmodifiable(movingIntervalsUs),
       gpsEnergyIntervalsUs = gpsEnergyIntervalsUs == null
           ? null
           : List.unmodifiable(gpsEnergyIntervalsUs),
       nativeEnergyIntervalsUs = nativeEnergyIntervalsUs == null
           ? null
           : List.unmodifiable(nativeEnergyIntervalsUs),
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
  final double nativeStepDistanceMeters;
  final ({double distanceMeters, int movingMs})? nativeStepEnergySupport;
  final List<MicrosecondInterval>? gpsEnergyIntervalsUs;
  final List<MicrosecondInterval>? nativeEnergyIntervalsUs;

  int get nativeStepSupportedMovingMs =>
      MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
        elapsedActiveUs: elapsedActiveUs,
        manualPausedUs: 0,
        movingIntervalsUs:
            movingIntervalsBySource[MovingSupportSource.nativePedometerGait] ??
            const [],
        stationaryIntervalsUs: const [],
      ).supportedMovingMs;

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

typedef StepLengthEstimate = ({double metres, String source});
typedef StepLengthResolver =
    StepLengthEstimate? Function(DateTime start, DateTime end);

/// Accepts only whole native pedometer distance intervals owned by the
/// walking/running step lane. Active GPS/step transitions retain captures;
/// pause, producer changes and session reset require a new anchor.
/// The ledger independently rejects any overlap with credited GPS intervals.
class NativeStepDistanceAuthority {
  String? _lane;
  DateTime? _laneStartedAt;
  DateTime? _previousCapture;
  DateTime? acceptedStart;
  int? _previousSteps;
  StepSensorSource? _previousSource;
  bool usedNativeDistance = false;
  String? estimateSource;
  bool _canUseNativeStart = false;
  final _pendingDistances =
      Queue<
        ({
          DateTime capture,
          DateTime start,
          DateTime end,
          double meters,
          int generation,
          bool nativeDistance,
          String? estimateSource,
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
    String? estimateSource,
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
      estimateSource: estimateSource,
    ));
    while (_pendingDistances.length > StepMotionGate.maxPendingIntervals) {
      _pendingDistances.removeFirst();
    }
  }

  List<
    ({
      DateTime start,
      DateTime capture,
      double meters,
      bool nativeDistance,
      String? estimateSource,
    })
  >
  drainValidated({
    required StepMotionGate gate,
    required AdaptiveDistanceLedger ledger,
    required DateTime origin,
    required DateTime receivedAt,
  }) {
    final credited =
        <
          ({
            DateTime start,
            DateTime capture,
            double meters,
            bool nativeDistance,
            String? estimateSource,
          })
        >[];
    if (_lane != 'step_fallback' ||
        ledger.isPaused ||
        ledger.source != DistanceSource.motion) {
      _pendingDistances.clear();
      return credited;
    }
    while (_pendingDistances.isNotEmpty) {
      final first = _pendingDistances.first;
      final status = gate.decisionAt(first.capture);
      if (first.generation == ledger.generation &&
          receivedAt.difference(first.end) <=
              StepMotionGate.observationHistory &&
          status != null &&
          !status.terminal) {
        break;
      }
      _pendingDistances.removeFirst();
      if (first.generation != ledger.generation ||
          receivedAt.difference(first.end) >
              StepMotionGate.observationHistory ||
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
          start: first.start,
          capture: first.capture,
          meters: first.meters,
          nativeDistance: first.nativeDistance,
          estimateSource: first.estimateSource,
        ));
      }
    }
    return credited;
  }

  void reset() {
    _lane = null;
    _canUseNativeStart = false;
    _laneStartedAt = null;
    _previousCapture = null;
    _previousSteps = null;
    _pendingDistances.clear();
  }

  void changeLane(String? lane, DateTime at) {
    if (lane == _lane) return;
    final continuous =
        const {'gps', 'step_fallback', 'unavailable'}.contains(_lane) &&
        const {'gps', 'step_fallback', 'unavailable'}.contains(lane);
    _lane = lane;
    _pendingDistances.clear();
    _canUseNativeStart = continuous && lane == 'step_fallback';
    if (continuous) return;
    _laneStartedAt = at;
    _previousCapture = null;
    _previousSteps = null;
  }

  void resume(DateTime at) {
    _canUseNativeStart = false;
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
    StepLengthResolver? resolveStepLength,
    bool nativeDistancePlausible = true,
    int? acceptedSteps,
    DateTime? countIntervalStart,
  }) {
    acceptedStart = null;
    usedNativeDistance = false;
    estimateSource = null;
    if (lane != _lane) changeLane(lane, receivedAt);
    final capture = update.capturedAt;
    final validActivity =
        activityType.toLowerCase() == 'walking' ||
        activityType.toLowerCase() == 'running';
    if (!active ||
        update.isPaused ||
        (lane != 'step_fallback' && lane != 'gps') ||
        !validActivity ||
        (update.source != StepSensorSource.iosCoreMotion &&
            update.source != StepSensorSource.androidStepCounter) ||
        capture == null ||
        capture.isAfter(receivedAt) ||
        (_laneStartedAt != null && capture.isBefore(_laneStartedAt!))) {
      _canUseNativeStart = false;
      _previousCapture = null;
      _previousSteps = null;
      return null;
    }

    if (_previousSource != update.source) {
      if (_previousSource != null) _canUseNativeStart = false;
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
    final canUseNativeStart = _canUseNativeStart;
    _canUseNativeStart = false;
    _previousCapture = capture;
    _previousSteps = update.activeSessionSteps;
    if (lane != 'step_fallback' ||
        (previousSteps != null && update.activeSessionSteps < previousSteps)) {
      return null;
    }
    final delta = update.nativeDistanceDeltaMeters;
    final start = update.nativeDistanceStartedAt;
    final stepDelta =
        acceptedSteps ??
        (previousSteps == null ? 0 : update.activeSessionSteps - previousSteps);
    if (nativeDistancePlausible &&
        update.source == StepSensorSource.iosCoreMotion &&
        start != null &&
        (previous != null
            ? !start.isBefore(previous)
            : canUseNativeStart &&
                  _laneStartedAt != null &&
                  !start.isBefore(_laneStartedAt!)) &&
        capture.isAfter(start) &&
        delta != null &&
        delta.isFinite &&
        delta > 0) {
      acceptedStart = start;
      usedNativeDistance = true;
      return delta;
    }
    final countStart = countIntervalStart ?? previous;
    if (countStart != null &&
        capture.isAfter(countStart) &&
        (_laneStartedAt == null || !countStart.isBefore(_laneStartedAt!)) &&
        stepDelta > 0 &&
        (previousSteps == null || update.activeSessionSteps >= previousSteps)) {
      // Only consult the plan after native precedence and interval custody.
      final estimate = resolveStepLength?.call(countStart, capture);
      final length = resolveStepLength == null
          ? metersPerStep
          : estimate?.metres;
      if (length == null || !length.isFinite || length <= 0) return null;
      acceptedStart = countStart;
      estimateSource = estimate?.source;
      return stepDelta * length;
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
  final _nativeReports = <StepMotionInterval, int>{};
  final _nativeMoving = <MicrosecondInterval>[];
  final _nativeDistanceEdges =
      <({MicrosecondInterval interval, double meters})>[];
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
    _nativeReports.clear();
    _nativeMoving.clear();
    _nativeDistanceEdges.clear();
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

  /// Preflight rejects pre-resume samples. Project the current active segment
  /// backwards from receipt, never across a pause or a reversed wall clock.
  MicrosecondInterval? activeStepInterval(
    DateTime start,
    DateTime end, {
    required DateTime receivedAt,
    required int elapsedActiveUs,
  }) {
    if (_wallClockReversalObserved ||
        _epoch == null ||
        !start.isBefore(end) ||
        end.isAfter(receivedAt) ||
        (_lastWall != null && receivedAt.isBefore(_lastWall!))) {
      return null;
    }
    final from = elapsedActiveUs - receivedAt.difference(start).inMicroseconds;
    final to = elapsedActiveUs - receivedAt.difference(end).inMicroseconds;
    if (to <= 0 || from >= to) return null;
    // A first batch can start at session creation, before sensor subscription.
    return MicrosecondInterval(startUs: math.max(0, from), endUs: to);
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
      startCapture: previous.capture,
      endCapture: next.capture,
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
    // Capture identity is stable across receipts; its admitted active projection
    // must not be recomputed from a later UTC/monotonic clock pairing.
    if (existing.startCapture != start ||
        existing.endCapture != end ||
        existing.interval.endUs > elapsedActiveUs ||
        existing.distanceMeters != meters ||
        !existing.activeClock) {
      return;
    }
    if (epoch.energyEdges.isNotEmpty &&
        existing.interval.startUs < epoch.energyEdges.last.interval.endUs) {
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
        _addCapturedSupport(observation, elapsedActiveUs, _oakMoving);
      }
    }
  }

  /// Positive native counts corroborated by captured IMU gait, never a heartbeat.
  void recordAcceptedNativeMotionInterval({
    required DateTime start,
    required DateTime end,
    required DateTime receivedAt,
    required int elapsedActiveUs,
    required StepSensorSource source,
  }) {
    if ((source != StepSensorSource.iosCoreMotion &&
            source != StepSensorSource.androidStepCounter) ||
        !end.isAfter(start) ||
        end.isAfter(receivedAt)) {
      return;
    }
    observeWallClock(receivedAt, elapsedActiveUs: elapsedActiveUs);
    final interval = (start: start, end: end);
    if (_nativeReports.containsKey(interval)) return;
    _nativeReports[interval] = elapsedActiveUs;
    if (!_wallClockReversalObserved) {
      _addCapturedSupport(
        interval,
        elapsedActiveUs,
        _nativeMoving,
        native: true,
      );
    }
  }

  /// Mirrors an already admitted exclusive motion ledger contribution.
  void recordAdmittedNativeDistance({
    required DateTime start,
    required DateTime end,
    required DateTime receivedAt,
    required int elapsedActiveUs,
    required double meters,
  }) {
    if (!meters.isFinite ||
        meters <= 0 ||
        (lane != 'step_fallback' && lane != 'gps') ||
        !end.isAfter(start) ||
        end.isAfter(receivedAt)) {
      return;
    }
    observeWallClock(receivedAt, elapsedActiveUs: elapsedActiveUs);
    if (_wallClockReversalObserved) return;
    final mapped = <MicrosecondInterval>[];
    _addCapturedSupport(
      (start: start, end: end),
      elapsedActiveUs,
      mapped,
      native: true,
    );
    // Whole-edge custody: pauses, incompatible sources and unmapped time
    // cannot be filled or apportioned from an admitted distance scalar.
    if (mapped.length != 1 ||
        mapped.single.lengthUs != end.difference(start).inMicroseconds) {
      return;
    }
    final interval = mapped.single;
    if (_nativeDistanceEdges.any(
      (edge) =>
          edge.interval.startUs < interval.endUs &&
          edge.interval.endUs > interval.startUs,
    )) {
      return;
    }
    _nativeDistanceEdges.add((interval: interval, meters: meters));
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
        _addCapturedSupport(observation.key, observation.value, oak);
      }
    }
    final native = _wallClockReversalObserved
        ? <MicrosecondInterval>[]
        : _nativeMoving;
    if (_wallClockReversalObserved) {
      for (final observation in _nativeReports.entries) {
        _addCapturedSupport(
          observation.key,
          observation.value,
          native,
          native: true,
        );
      }
    }
    final moving = <MicrosecondInterval>[..._gpsMoving];
    for (final interval in oak) {
      _appendUnion(moving, interval);
    }
    for (final interval in native) {
      _appendUnion(moving, interval);
    }
    final gpsHasSupport = _gpsMoving.isNotEmpty;
    final sources = <MovingSupportSource, List<MicrosecondInterval>>{
      if (gpsHasSupport) MovingSupportSource.gpsAcceptedEdgeTicks: _gpsMoving,
      if (oak.isNotEmpty)
        MovingSupportSource.oakEstimatedPositiveIntervals: oak,
      if (native.isNotEmpty) MovingSupportSource.nativePedometerGait: native,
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
    final gpsEnergyIntervals = <MicrosecondInterval>[];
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
            _appendUnion(gpsEnergyIntervals, edge.interval);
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
    var nativeMeters = 0.0;
    final nativeDistanceSupport = <MicrosecondInterval>[];
    if (!_wallClockReversalObserved) {
      for (final edge in _nativeDistanceEdges) {
        if (edge.interval.startUs < 0 ||
            edge.interval.endUs > elapsedActiveUs) {
          continue;
        }
        final supported = <MicrosecondInterval>[];
        _addIntersections(edge.interval, native, supported);
        if (_duration(supported) != edge.interval.lengthUs) continue;
        nativeMeters += edge.meters;
        _appendUnion(nativeDistanceSupport, edge.interval);
      }
    }
    final nativeMs = _duration(nativeDistanceSupport) ~/ 1000;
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
      nativeStepDistanceMeters: nativeMeters,
      nativeStepEnergySupport: nativeMeters > 0 && nativeMs > 0
          ? (distanceMeters: nativeMeters, movingMs: nativeMs)
          : null,
      gpsEnergyIntervalsUs: gpsEnergyIntervals,
      nativeEnergyIntervalsUs: nativeDistanceSupport,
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

  // Compare wall windows from every epoch before projecting a captured motion report.
  // An overlap after a wall reversal cannot identify either active epoch.
  void _addCapturedSupport(
    StepMotionInterval observation,
    int receivedActiveUs,
    List<MicrosecondInterval> output, {
    bool native = false,
  }) {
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
      final eligible = native
          ? const {
                  'gps',
                  'step_fallback',
                  'unavailable',
                }.contains(epoch.lane) &&
                const {
                  StepSensorSource.iosCoreMotion,
                  StepSensorSource.androidStepCounter,
                  StepSensorSource.unknown,
                }.contains(epoch.stepSource)
          : (epoch.lane == 'step_fallback' || epoch.lane == 'unavailable') &&
                (epoch.stepSource == StepSensorSource.forestOak ||
                    epoch.stepSource == StepSensorSource.unknown);
      if (!eligible) {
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
          _addMappedSupport(epoch, from, span.startUs, output);
        }
        from = math.max(from, span.endUs);
      }
      if (from < to) _addMappedSupport(epoch, from, to, output);
    }
  }

  void _addMappedSupport(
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
