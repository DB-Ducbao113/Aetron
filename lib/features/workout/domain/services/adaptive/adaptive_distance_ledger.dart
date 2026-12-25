import '../trajectory_preprocessing/kinematic_limits.dart';

enum MeasurementEnvironment { indoor, outdoor, uncertain }

enum DistanceSource { gps, motion, unavailable }

class _SourceEpoch {
  _SourceEpoch(this.source, this.startUs, this.paused);
  final DistanceSource source;
  int startUs;
  final bool paused;
  int? endUs;
}

class _MeasuredInterval {
  _MeasuredInterval(
    this.source,
    this.epoch,
    this.startUs,
    this.endUs,
    this.meters,
    this.receivedAtUs,
  );
  final DistanceSource source;
  final int epoch;
  final int startUs;
  int endUs;
  double meters;
  int receivedAtUs;
}

/// Exclusive source ownership on captured intervals, independent of I/O labels.
/// Only this ledger sums distance. Motion may cover uncredited capture gaps.
class AdaptiveDistanceLedger {
  AdaptiveDistanceLedger({required String activityType})
    : activityType = activityType.toLowerCase() {
    if (!['walking', 'running', 'cycling'].contains(this.activityType)) {
      throw ArgumentError('Unsupported adaptive tracking activity');
    }
  }
  final String activityType;
  final _epochs = <_SourceEpoch>[
    _SourceEpoch(DistanceSource.unavailable, 0, false),
  ];
  final _intervals = <_MeasuredInterval>[];
  final _motionGaps = <_MeasuredInterval>[];
  ({int endUs, int midpointUs, double speed})? _lastMotionSpeed;
  MeasurementEnvironment environment = MeasurementEnvironment.uncertain;
  bool _paused = false;
  int _lastControlUs = 0;
  int _lastReceiptUs = 0;
  final _rejectedUntilUs = <DistanceSource, int>{};
  final _gpsMovementSupport = <({int startUs, int endUs})>[];
  // Eligibility-only archive: retain the positive capture edges before
  // coalescing the measurement ledger. No change to distance ownership.
  static const _maxEligibilityEdges = 100000;
  final _eligibilityGpsEdges = <Map<String, Object>>[];
  bool _eligibilityEdgesComplete = true;

  /// Positive accepted GPS edges must cover the complete capture interval.
  /// Zero-distance stationary spans, source gaps and rejected edges do not.
  bool supportsGpsMovement(int startUs, int endUs) =>
      endUs > startUs &&
      _gpsMovementSupport.any((i) => i.startUs <= startUs && i.endUs >= endUs);
  int rejectedIntervals = 0;
  int unsupportedIntervals = 0;
  int supportedMilliseconds = 0;
  double? maxValidatedSpeedMs;
  ({int endUs, int midpointUs, double speed, int generation})? _lastSpeed;

  /// Rejection consumes capture support; a later interval cannot bridge it.
  void rejectThrough(int endUs, {DistanceSource? offered}) {
    final rejectedSource = offered ?? source;
    if (rejectedSource != source ||
        endUs < (_rejectedUntilUs[rejectedSource] ?? 0)) {
      return;
    }
    _rejectedUntilUs[rejectedSource] = endUs;
    rejectedIntervals++;
    _lastSpeed = null;
  }

  /// Consistency only, never proof of physical activity. The existing trajectory admission
  /// outage duration allows initial anchor acquisition, not distance backfill.
  String verificationFor(int elapsedActiveMs) => supportedMilliseconds == 0
      ? 'unverified'
      : rejectedIntervals > 0 ||
            unsupportedIntervals > 0 ||
            elapsedActiveMs - measuredMilliseconds >
                KinematicLimits.forActivity(
                      activityType,
                    ).outageGapThresholdSeconds *
                    1000
      ? 'partial'
      : 'validated';

  DistanceSource get source => _epochs.last.source;
  int get generation => _epochs.length - 1;
  bool get isPaused => _paused;
  double get distanceMeters =>
      _measuredIntervals.fold(0.0, (sum, interval) => sum + interval.meters);
  int get measuredMilliseconds =>
      _measuredIntervals.fold(
        0,
        (sum, interval) => sum + interval.endUs - interval.startUs,
      ) ~/
      1000;

  String availabilityFor(int elapsedActiveMs) => measuredMilliseconds == 0
      ? 'unavailable'
      : measuredMilliseconds == elapsedActiveMs
      ? 'available'
      : 'partial_estimate';

  bool _change(DistanceSource next, int atUs, {bool force = false}) {
    if (atUs < _lastControlUs || atUs < _lastReceiptUs) return false;
    // An unchanged source is a presentation heartbeat, not a control boundary.
    // Its monotonic stamp must not invalidate the next UTC capture receipt.
    if (next == source && !force) return false;
    _lastControlUs = atUs;
    _epochs.last.endUs = atUs;
    _epochs.add(_SourceEpoch(next, atUs, _paused));
    return true;
  }

  bool updateSources({
    required int atUs,
    required bool gpsAvailable,
    required bool motionAvailable,
    MeasurementEnvironment? environment,
  }) {
    if (atUs < _lastControlUs || atUs < _lastReceiptUs) return false;
    if (environment != null) this.environment = environment;
    final next = _paused
        ? DistanceSource.unavailable
        : gpsAvailable
        ? DistanceSource.gps
        : motionAvailable && activityType != 'cycling'
        ? DistanceSource.motion
        : DistanceSource.unavailable;
    return _change(next, atUs);
  }

  bool pause(int atUs) {
    if (_paused || atUs < _lastControlUs || atUs < _lastReceiptUs) return false;
    _paused = true;
    _lastMotionSpeed = null;
    return _change(DistanceSource.unavailable, atUs, force: true);
  }

  bool resume(int atUs) {
    if (!_paused || atUs < _lastControlUs || atUs < _lastReceiptUs) {
      return false;
    }
    _paused = false;
    _lastMotionSpeed = null;
    return _change(DistanceSource.unavailable, atUs, force: true);
  }

  bool _crossesPausedEpoch(int startUs, int endUs) => _epochs.any(
    (epoch) =>
        epoch.paused &&
        startUs < (epoch.endUs ?? endUs) &&
        endUs > epoch.startUs,
  );

  // Accepted capture can own an uncredited source gap. Move ownership
  // boundaries, never capture times or metres. Empty control generations stay
  // stable during capture and are omitted/remapped in the canonical snapshot.
  void _anchorCurrentEpoch(int startUs) {
    if (startUs >= _epochs.last.startUs) return;
    _epochs.last.startUs = startUs;
    for (var index = _epochs.length - 2; index >= 0; index--) {
      final epoch = _epochs[index];
      if (epoch.endUs! <= startUs) break;
      epoch.endUs = startUs;
      if (epoch.startUs <= startUs) break;
      epoch.startUs = startUs;
    }
  }

  Iterable<_MeasuredInterval> get _measuredIntervals sync* {
    yield* _intervals;
    yield* _motionGaps;
  }

  double _motionAcceleration(int startUs, int endUs, double speed) {
    final prior = _lastMotionSpeed;
    final midpoint = startUs + (endUs - startUs) ~/ 2;
    return prior != null &&
            prior.endUs == startUs &&
            midpoint > prior.midpointUs
        ? (speed - prior.speed).abs() * 1000000 / (midpoint - prior.midpointUs)
        : 0;
  }

  bool hasGpsMeasurementAfter(int atUs) => _intervals.any(
    (i) => i.source == DistanceSource.gps && i.meters > 0 && i.endUs > atUs,
  );

  List<({DistanceSource source, int startUs, int endUs, bool paused})>
  _snapshotEpochs(int endUs) {
    final result =
        <({DistanceSource source, int startUs, int endUs, bool paused})>[];
    for (var index = 0; index < _epochs.length; index++) {
      final epoch = _epochs[index];
      final end = epoch.endUs ?? endUs;
      if (end == epoch.startUs) {
        if (index == 0 || index == _epochs.length - 1) {
          result.add((
            source: epoch.source,
            startUs: epoch.startUs,
            endUs: end,
            paused: epoch.paused,
          ));
        }
        continue;
      }
      final cuts = <int>{epoch.startUs, end};
      for (final gap in _motionGaps) {
        if (gap.startUs > epoch.startUs && gap.startUs < end) {
          cuts.add(gap.startUs);
        }
        if (gap.endUs > epoch.startUs && gap.endUs < end) {
          cuts.add(gap.endUs);
        }
      }
      final ordered = cuts.toList()..sort();
      for (var i = 1; i < ordered.length; i++) {
        final a = ordered[i - 1], b = ordered[i];
        final source =
            _motionGaps.any((gap) => gap.startUs <= a && gap.endUs >= b)
            ? DistanceSource.motion
            : epoch.source;
        if (_motionGaps.isNotEmpty &&
            source == DistanceSource.motion &&
            result.isNotEmpty &&
            result.last.source == source &&
            result.last.paused == epoch.paused &&
            result.last.endUs == a &&
            result.last.startUs < a) {
          final prior = result.removeLast();
          result.add((
            source: source,
            startUs: prior.startUs,
            endUs: b,
            paused: epoch.paused,
          ));
        } else {
          result.add((
            source: source,
            startUs: a,
            endUs: b,
            paused: epoch.paused,
          ));
        }
      }
    }
    return result;
  }

  bool canCreditMotionGap({
    required int startUs,
    required int endUs,
    required int receivedAtUs,
  }) =>
      (source == DistanceSource.gps || source == DistanceSource.motion) &&
      !_paused &&
      activityType != 'cycling' &&
      startUs >= 0 &&
      endUs > startUs &&
      endUs <= receivedAtUs &&
      receivedAtUs >= _lastControlUs &&
      receivedAtUs >= _lastReceiptUs &&
      !_crossesPausedEpoch(startUs, receivedAtUs) &&
      startUs >= (_rejectedUntilUs[DistanceSource.motion] ?? 0) &&
      !_measuredIntervals.any((i) => i.startUs < endUs && i.endUs > startUs);

  bool creditMotionGap({
    required int startUs,
    required int endUs,
    required double meters,
    required int receivedAtUs,
    bool supported = true,
  }) {
    if (!canCreditMotionGap(
          startUs: startUs,
          endUs: endUs,
          receivedAtUs: receivedAtUs,
        ) ||
        !meters.isFinite ||
        meters <= 0 ||
        !(distanceMeters + meters).isFinite) {
      return false;
    }
    final seconds = (endUs - startUs) / 1000000;
    final speed = meters / seconds;
    final limits = KinematicLimits.forActivity(activityType);
    if (!speed.isFinite ||
        speed > limits.maxSpeedMs ||
        _motionAcceleration(startUs, endUs, speed) >
            limits.maxAccelerationMs2) {
      _rejectedUntilUs[DistanceSource.motion] = endUs;
      rejectedIntervals++;
      return false;
    }
    _motionGaps.add(
      _MeasuredInterval(
        DistanceSource.motion,
        -1,
        startUs,
        endUs,
        meters,
        receivedAtUs,
      ),
    );
    _lastReceiptUs = receivedAtUs;
    _lastMotionSpeed = (
      endUs: endUs,
      midpointUs: startUs + (endUs - startUs) ~/ 2,
      speed: speed,
    );
    if (supported) {
      supportedMilliseconds += (endUs - startUs) ~/ 1000;
      if (maxValidatedSpeedMs == null || speed > maxValidatedSpeedMs!) {
        maxValidatedSpeedMs = speed;
      }
    } else {
      unsupportedIntervals++;
    }
    return true;
  }

  bool credit(
    DistanceSource offered, {
    required int startUs,
    required int endUs,
    required double meters,
    required int receivedAtUs,
    double? measuredSpeedMs,
    double? accuracyMeters,
    bool supported = true,
    bool continuousCapture = false,
  }) {
    if (_paused ||
        source == DistanceSource.unavailable ||
        offered != source ||
        (offered == DistanceSource.motion && activityType == 'cycling') ||
        !meters.isFinite ||
        meters < 0 ||
        !(distanceMeters + meters).isFinite ||
        startUs < 0 ||
        endUs < _epochs.last.startUs ||
        _crossesPausedEpoch(startUs, endUs) ||
        startUs < (_rejectedUntilUs[offered] ?? 0) ||
        endUs <= startUs ||
        endUs > receivedAtUs ||
        receivedAtUs < _lastControlUs ||
        receivedAtUs < _lastReceiptUs ||
        (_intervals.isNotEmpty && startUs < _intervals.last.endUs) ||
        _motionGaps.any((i) => i.startUs < endUs && i.endUs > startUs)) {
      return false;
    }
    final seconds = (endUs - startUs) / 1000000.0;
    final limits = KinematicLimits.forActivity(activityType);
    final speed = meters / seconds;
    final midpointUs = startUs + (endUs - startUs) ~/ 2;
    final prior = _lastSpeed;
    final acceleration =
        prior != null &&
            prior.endUs == startUs &&
            prior.generation == generation &&
            midpointUs > prior.midpointUs
        ? (speed - prior.speed).abs() *
              1000000 /
              (midpointUs - prior.midpointUs)
        : 0.0;
    if (!speed.isFinite ||
        speed > limits.maxSpeedMs ||
        acceleration > limits.maxAccelerationMs2 ||
        (offered == DistanceSource.motion &&
            _motionAcceleration(startUs, endUs, speed) >
                limits.maxAccelerationMs2) ||
        (measuredSpeedMs != null &&
            (!measuredSpeedMs.isFinite ||
                measuredSpeedMs < 0 ||
                measuredSpeedMs > limits.maxSpeedMs)) ||
        (accuracyMeters != null &&
            (!accuracyMeters.isFinite ||
                accuracyMeters <= 0 ||
                accuracyMeters > limits.maxAccuracyMeters)) ||
        (offered == DistanceSource.gps &&
            !continuousCapture &&
            seconds > limits.outageGapThresholdSeconds)) {
      rejectThrough(endUs, offered: offered);
      return false;
    }
    if (offered == DistanceSource.gps && meters > 0) {
      if (_eligibilityGpsEdges.length < _maxEligibilityEdges &&
          _eligibilityEdgesComplete) {
        _eligibilityGpsEdges.add({
          'start_us': startUs,
          'end_us': endUs,
          'epoch': generation,
          'meters': meters,
          'supported': supported,
        });
      } else {
        // A bounded archive may withhold credit but cannot truncate the
        // authoritative measurement ledger or prevent saving a workout.
        _eligibilityEdgesComplete = false;
        _eligibilityGpsEdges.clear();
      }
      if (supported) {
        if (_gpsMovementSupport.isNotEmpty &&
            _gpsMovementSupport.last.endUs == startUs) {
          final start = _gpsMovementSupport.removeLast().startUs;
          _gpsMovementSupport.add((startUs: start, endUs: endUs));
        } else {
          _gpsMovementSupport.add((startUs: startUs, endUs: endUs));
        }
      }
    }
    // Admission and kinematics above must succeed before changing ownership.
    _anchorCurrentEpoch(startUs);
    _lastReceiptUs = receivedAtUs;
    _lastSpeed = (
      endUs: endUs,
      midpointUs: midpointUs,
      speed: speed,
      generation: generation,
    );
    if (offered == DistanceSource.motion) {
      _lastMotionSpeed = (endUs: endUs, midpointUs: midpointUs, speed: speed);
    }
    if (supported) {
      supportedMilliseconds += (endUs - startUs) ~/ 1000;
      if (meters > 0 &&
          (maxValidatedSpeedMs == null || speed > maxValidatedSpeedMs!)) {
        maxValidatedSpeedMs = speed;
      }
    } else {
      unsupportedIntervals++;
    }
    final previous = _intervals.isEmpty ? null : _intervals.last;
    if (previous != null &&
        previous.epoch == generation &&
        previous.endUs == startUs) {
      previous.endUs = endUs;
      previous.meters += meters;
      previous.receivedAtUs = receivedAtUs;
    } else {
      _intervals.add(
        _MeasuredInterval(
          offered,
          generation,
          startUs,
          endUs,
          meters,
          receivedAtUs,
        ),
      );
    }
    return true;
  }

  /// Immutable additive archive. The existing stopwatch supplies active time.
  Map<String, Object?> snapshot({
    required String sessionId,
    required int endUs,
    required int elapsedActiveMs,
    required int steps,
    required int caloriesKcal,
    bool caloriesAvailable = true,
    int movingTimeSec = 0,
    int manualPausedMs = 0,
  }) {
    final measuredMs = measuredMilliseconds;
    final meters = distanceMeters;
    final pausedUs = _epochs
        .where((e) => e.paused)
        .fold(0, (sum, e) => sum + (e.endUs ?? endUs) - e.startUs);
    if (sessionId.isEmpty ||
        elapsedActiveMs < measuredMs ||
        elapsedActiveMs < 0 ||
        elapsedActiveMs > (endUs - pausedUs) ~/ 1000 ||
        elapsedActiveMs + manualPausedMs > endUs ~/ 1000 ||
        manualPausedMs < 0 ||
        movingTimeSec < 0 ||
        movingTimeSec > elapsedActiveMs ~/ 1000 ||
        steps < 0 ||
        caloriesKcal < 0 ||
        endUs < _lastControlUs ||
        endUs < _lastReceiptUs ||
        (elapsedActiveMs == 0 && meters > 0)) {
      throw ArgumentError(
        'Canonical snapshot clocks and scalars are inconsistent',
      );
    }
    // A late capture may consume an uncredited control generation completely.
    // Export no empty interior epochs; remap both measurement and GPS custody.
    final exportEpochs = _snapshotEpochs(endUs);
    int epochFor(DistanceSource source, int start, int end) =>
        exportEpochs.indexWhere(
          (e) => e.source == source && e.startUs <= start && e.endUs >= end,
        );
    final measured = _measuredIntervals.toList()
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    return Map.unmodifiable({
      'version': 1,
      'session_id': sessionId,
      'activity_type': activityType,
      'elapsed_active_ms': elapsedActiveMs,
      'moving_time_sec': movingTimeSec,
      'manual_paused_ms': manualPausedMs,
      'end_us': endUs,
      'measured_ms': measuredMs,
      'distance_m': meters,
      'distance_km': meters / 1000,
      'distance_availability': availabilityFor(elapsedActiveMs),
      'validation_version': 1,
      'measurement_verification': verificationFor(elapsedActiveMs),
      'rejected_intervals': rejectedIntervals,
      'unsupported_intervals': unsupportedIntervals,
      'supported_ms': supportedMilliseconds,
      'max_validated_speed_ms': maxValidatedSpeedMs,
      'avg_speed_kmh': measuredMs > 0 && elapsedActiveMs > 0
          ? meters * 3600 / elapsedActiveMs
          : null,
      'avg_pace_min_per_km': meters > 0
          ? elapsedActiveMs / (60 * meters)
          : null,
      'steps': activityType == 'cycling' ? 0 : steps,
      'calories_kcal': caloriesAvailable ? caloriesKcal : 0,
      'calories_available': caloriesAvailable,
      'environment': environment.name,
      'eligibility_gps_edges': Map<String, Object>.unmodifiable({
        'version': 1,
        'complete': _eligibilityEdgesComplete,
        'edges': List.unmodifiable(
          _eligibilityGpsEdges.map(
            (edge) => Map<String, Object>.unmodifiable({
              ...edge,
              'epoch': epochFor(
                DistanceSource.gps,
                edge['start_us'] as int,
                edge['end_us'] as int,
              ),
            }),
          ),
        ),
      }),
      'epochs': List.unmodifiable([
        for (final epoch in exportEpochs)
          Map<String, Object>.unmodifiable({
            'source': epoch.source.name,
            'start_us': epoch.startUs,
            'end_us': epoch.endUs,
            'paused': epoch.paused,
          }),
      ]),
      'intervals': List.unmodifiable([
        for (final interval in measured)
          Map<String, Object>.unmodifiable({
            'source': interval.source.name,
            'epoch': epochFor(
              interval.source,
              interval.startUs,
              interval.endUs,
            ),
            'start_us': interval.startUs,
            'end_us': interval.endUs,
            'meters': interval.meters,
            'received_at_us': interval.receivedAtUs,
          }),
      ]),
    });
  }
}
