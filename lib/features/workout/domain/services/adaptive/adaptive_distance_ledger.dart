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
/// Only this ledger sums distance; no source can backfill an earlier epoch.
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

  bool credit(
    DistanceSource offered, {
    required int startUs,
    required int endUs,
    required double meters,
    required int receivedAtUs,
  }) {
    if (_paused ||
        source == DistanceSource.unavailable ||
        offered != source ||
        (offered == DistanceSource.motion && activityType == 'cycling') ||
        !meters.isFinite ||
        meters < 0 ||
        !(distanceMeters + meters).isFinite ||
        startUs < _epochs.last.startUs ||
        endUs <= startUs ||
        endUs > receivedAtUs ||
        receivedAtUs < _lastControlUs ||
        receivedAtUs < _lastReceiptUs ||
        (_intervals.isNotEmpty && startUs < _intervals.last.endUs)) {
      return false;
    }
    _lastReceiptUs = receivedAtUs;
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
