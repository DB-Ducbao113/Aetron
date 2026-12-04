import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

// Dart port of the Oxford Step Counter Java stages by Jamieson Brynes,
// distributed under MIT. See oxford_reference_license.txt.
// https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41

/// The Salvi et al. (2018) windowed peak detector, as shipped by the authors.
///
/// Inputs are three-axis acceleration including gravity in m/s² and
/// nanoseconds from a monotonic clock. Each call returns newly confirmed steps.
/// As in the Java implementation, the next separated peak confirms a step.
class OxfordReferenceStepDetector {
  static const _interpolationMs = 10;
  static const _filterSize = 13;
  static const _scoringSize = 35;
  static const _separationMs = 200;
  static final _floatSlot = Float32List(1);
  static final _weights = List.generate(_filterSize, (i) {
    final sigma = _float(_float(_float(0.35) * (_filterSize - 1)) / 2);
    final distance = _float((i - _filterSize ~/ 2) / sigma);
    return _float(math.pow(math.e, -0.5 * math.pow(distance, 2)).toDouble());
  });
  static final _weightSum = _weights.reduce((a, b) => _float(a + b));

  final _raw = ListQueue<double>(_filterSize);
  final _smoothed = ListQueue<double>(_scoringSize);
  double? _startNs, _previousMs;
  double _previousMagnitude = 0;
  int _nextMs = 0;
  int _scoreCount = 0;
  double _mean = 0, _std = 0;
  int? _currentPeakMs;
  double _currentPeakScore = 0;

  // Java rounds after each float operation. Preserve that order for parity.
  static double _float(double value) {
    _floatSlot[0] = value;
    return _floatSlot[0];
  }

  void reset() {
    _raw.clear();
    _smoothed.clear();
    _startNs = _previousMs = null;
    _previousMagnitude = _mean = _std = _currentPeakScore = 0;
    _nextMs = _scoreCount = 0;
    _currentPeakMs = null;
  }

  int addSample(int timestampNs, double x, double y, double z) {
    final ax = _float(x), ay = _float(y), az = _float(z);
    final squared = _float(
      _float(_float(ax * ax) + _float(ay * ay)) + _float(az * az),
    );
    final magnitude = _float(math.sqrt(squared));
    final timeNs = _float(timestampNs.toDouble());
    _startNs ??= timeNs;
    final timeMs = _float(_float(timeNs - _startNs!) / 1000000);
    final previousMs = _previousMs;
    var steps = 0;
    if (previousMs != null && timeMs > previousMs) {
      final span = _float(timeMs - previousMs);
      final slots = _float(span / _interpolationMs).ceil();
      final slope = _float(_float(magnitude - _previousMagnitude) / span);
      for (var i = 0; i < slots && _nextMs < timeMs; i++) {
        if (_nextMs < previousMs) break;
        final scaled = _float(slope * _float(_nextMs - previousMs));
        final interpolated = _float(scaled + _previousMagnitude);
        if (_addInterpolated(_nextMs, interpolated)) steps++;
        _nextMs += _interpolationMs;
      }
    }
    _previousMs = timeMs;
    _previousMagnitude = magnitude;
    return steps;
  }

  bool _addInterpolated(int timeMs, double magnitude) {
    _raw.addLast(magnitude);
    if (_raw.length < _filterSize) return false;
    var smoothed = 0.0;
    var i = 0;
    for (final raw in _raw) {
      smoothed = _float(smoothed + _float(raw * _weights[i++]));
    }
    _raw.removeFirst();
    _smoothed.addLast(_float(smoothed / _weightSum));
    if (_smoothed.length < _scoringSize) return false;

    const center = _scoringSize ~/ 2;
    final midpoint = _smoothed.elementAt(center);
    var left = 0.0;
    var right = 0.0;
    i = 0;
    for (final value in _smoothed) {
      final difference = _float(midpoint - value);
      if (i < center) {
        left = _float(left + difference);
      } else if (i > center) {
        right = _float(right + difference);
      }
      i++;
    }
    _smoothed.removeFirst();
    final score = _float(_float(right + left) / (_scoringSize - 1));
    return _detectPeak(
      timeMs - (_filterSize ~/ 2 + center) * _interpolationMs,
      score,
    );
  }

  bool _detectPeak(int timeMs, double score) {
    final oldMean = _mean;
    final n = ++_scoreCount;
    _mean = _float(_float(score + _float((n - 1) * oldMean)) / n);
    final change = math.pow(_float(oldMean - _mean), 2);
    final deviation = math.pow(_float(score - _mean), 2);
    _std = switch (n) {
      1 => 0,
      2 => _float(_float(math.sqrt(deviation + change)) / 2),
      _ => _float(
        math.sqrt(
          (n - 2) * math.pow(_std, 2) / (n - 1) + change + deviation / n,
        ),
      ),
    };
    if (n <= 15 || _float(score - _mean) <= _float(_std * _float(1.2))) {
      return false;
    }

    final current = _currentPeakMs;
    final separated = current != null && timeMs - current > _separationMs;
    if (current == null || separated || score > _currentPeakScore) {
      _currentPeakMs = timeMs;
      _currentPeakScore = score;
    }
    return separated;
  }
}
