import '../trajectory_preprocessing/kinematic_limits.dart';

enum MeasurementEnvironment { indoor, outdoor, uncertain }

enum DistanceSource { gps, motion, unavailable }

class _SourceEpoch {
  _SourceEpoch(this.source, this.startUs, this.paused);
  final DistanceSource source;
  final int startUs;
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

  /// Consistency only, never proof of physical activity. The existing P01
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
      _intervals.fold(0.0, (sum, interval) => sum + interval.meters);
  int get measuredMilliseconds =>
      _intervals.fold(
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
    _lastControlUs = atUs;
    if (next == source && !force) return false;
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
    return _change(DistanceSource.unavailable, atUs, force: true);
  }

  bool resume(int atUs) {
    if (!_paused || atUs < _lastControlUs || atUs < _lastReceiptUs) {
      return false;
    }
    _paused = false;
    return _change(DistanceSource.unavailable, atUs, force: true);
  }

  bool _crossesPausedEpoch(int startUs, int endUs) => _epochs.any(
    (epoch) =>
        epoch.paused &&
        startUs < (epoch.endUs ?? endUs) &&
        endUs > epoch.startUs,
  );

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
        (offered == DistanceSource.motion
            ? endUs < _epochs.last.startUs ||
                  _crossesPausedEpoch(startUs, endUs)
            : startUs < _epochs.last.startUs) ||
        startUs < (_rejectedUntilUs[offered] ?? 0) ||
        endUs <= startUs ||
        endUs > receivedAtUs ||
        receivedAtUs < _lastControlUs ||
        receivedAtUs < _lastReceiptUs ||
        (_intervals.isNotEmpty && startUs < _intervals.last.endUs)) {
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
    _lastReceiptUs = receivedAtUs;
    _lastSpeed = (
      endUs: endUs,
      midpointUs: midpointUs,
      speed: speed,
      generation: generation,
    );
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
    if (sessionId.isEmpty ||
        elapsedActiveMs < measuredMs ||
        elapsedActiveMs < 0 ||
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
          _eligibilityGpsEdges.map(Map<String, Object>.unmodifiable),
        ),
      }),
      'epochs': List.unmodifiable([
        for (final epoch in _epochs)
          Map<String, Object>.unmodifiable({
            'source': epoch.source.name,
            'start_us': epoch.startUs,
            'end_us': epoch.endUs ?? endUs,
            'paused': epoch.paused,
          }),
      ]),
      'intervals': List.unmodifiable([
        for (final interval in _intervals)
          Map<String, Object>.unmodifiable({
            'source': interval.source.name,
            'epoch': interval.epoch,
            'start_us': interval.startUs,
            'end_us': interval.endUs,
            'meters': interval.meters,
            'received_at_us': interval.receivedAtUs,
          }),
      ]),
    });
  }
}
