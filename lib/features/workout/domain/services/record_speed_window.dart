import 'dart:collection';

/// Owns the bounded, newest-weighted speed samples for the live GPS display.
/// Accepted distance remains with the canonical ledger, never this window.
final class RecordSpeedWindow {
  RecordSpeedWindow({this.capacity = 12}) : assert(capacity > 0);

  final int capacity;
  final Queue<double> _samples = Queue<double>();

  int get sampleCount => _samples.length;

  void clear() => _samples.clear();

  void add(double speedKmh) {
    _samples.addLast(speedKmh.clamp(0.0, 60.0));
    if (_samples.length > capacity) _samples.removeFirst();
  }

  double get speedKmh {
    if (_samples.isEmpty) return 0;
    var weightedSum = 0.0;
    var weightSum = 0.0;
    var weight = 0.0;
    for (final sample in _samples) {
      weight += 1;
      weightedSum += sample * weight;
      weightSum += weight;
    }
    return weightedSum / weightSum;
  }
}
