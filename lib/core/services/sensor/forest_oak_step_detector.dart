import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fftea/fftea.dart';

import 'forest_oak_plans.dart';

/// Streaming adapter for the Forest Oak smartphone algorithm, using the
/// ten-second recording bouts in Straczkiewicz et al. (10.2196/47646).
/// See forest_oak_license.dart for upstream notices.
class ForestOakStepDetector {
  static const _sampleIntervalUs = 100000;
  static const _samplesPerSecond = 10;
  static const _boutSamples = 100;
  static const _standardGravity = 9.80665;
  static const _minimumSeconds = 3;
  static const _frequencyBinsPerHz = 20; // Forest's 0.05 Hz bin spacing.
  static const _firstFrequencyUnits = 10; // The grid starts at 0.5 Hz.

  final _magnitude = <double>[];
  (int, double, double, double)? _previous;
  int? _nextSampleUs;
  int? _boutStartUs;
  final _movingIntervals = <({int startUs, int endUs})>[];
  ({int endUs, bool isQuiet})? _pendingActivityEpoch;
  ({int endUs, bool isQuiet})? _activityEpoch;

  List<({int startUs, int endUs})> get movingIntervals =>
      List.unmodifiable(_movingIntervals);
  ({int endUs, bool isQuiet})? get activityEpoch => _activityEpoch;
  int _totalStepUnits = 0;
  double? cadence;

  int get _roundedSteps =>
      (_totalStepUnits + _frequencyBinsPerHz ~/ 2) ~/ _frequencyBinsPerHz;

  int addSample(int timestampUs, double x, double y, double z) {
    _movingIntervals.clear();
    _activityEpoch = null;
    final previous = _previous;
    if (previous != null && timestampUs <= previous.$1) return 0;
    _previous = (timestampUs, x, y, z);
    if (previous == null) {
      _nextSampleUs = timestampUs;
      return 0;
    }
    // The reference interpolates XYZ before computing acceleration magnitude.
    var steps = 0;
    var next = _nextSampleUs!;
    while (next < timestampUs) {
      final t = (next - previous.$1) / (timestampUs - previous.$1);
      final ax = previous.$2 + (x - previous.$2) * t;
      final ay = previous.$3 + (y - previous.$3) * t;
      final az = previous.$4 + (z - previous.$4) * t;
      if (_magnitude.isEmpty) _boutStartUs = next;
      _magnitude.add(
        math.sqrt(ax * ax + ay * ay + az * az) / _standardGravity - 1,
      );
      if (_magnitude.length % _samplesPerSecond == 0) {
        _pendingActivityEpoch = (
          endUs: next + _sampleIntervalUs,
          isQuiet: !_passesActivityScreen(
            _magnitude.getRange(
              _magnitude.length - _samplesPerSecond,
              _magnitude.length,
            ),
          ),
        );
      }
      if (_magnitude.length == _boutSamples) {
        steps += _consumeBout(timestampUs);
      }
      next += _sampleIntervalUs;
    }
    _nextSampleUs = next;
    // Ten resampled values can exist before the end of their one-second window.
    // The advisory observation is available only after capture reaches that end.
    if (_pendingActivityEpoch case final epoch?
        when epoch.endUs <= timestampUs) {
      _activityEpoch = epoch;
      _pendingActivityEpoch = null;
    }
    return steps;
  }

  int finishBout() {
    _movingIntervals.clear();
    _pendingActivityEpoch = _activityEpoch = null;
    final remainder = _magnitude.length % _samplesPerSecond;
    if (remainder >= 7) {
      _magnitude.addAll(
        List.filled(_samplesPerSecond - remainder, _magnitude.last),
      );
    } else if (remainder > 0) {
      _magnitude.length -= remainder;
    }
    return _consumeBout(_previous?.$1);
  }

  /// Discards buffered input while retaining the fractional count from
  /// completed bouts in this workout.
  void resetSegment() {
    _previous = null;
    _nextSampleUs = null;
    _magnitude.clear();
    _boutStartUs = null;
    _movingIntervals.clear();
    _pendingActivityEpoch = _activityEpoch = null;
    cadence = null;
  }

  void reset() {
    resetSegment();
    _totalStepUnits = 0;
  }

  int _consumeBout(int? observedUntilUs) {
    if (_magnitude.isEmpty) return 0;
    final before = _roundedSteps;
    final epochUnits = _detect(_magnitude);
    for (var i = 0; i < epochUnits.length; i++) {
      final units = epochUnits[i];
      // Over one second, a bin's frequency in Hz also gives its step count.
      _totalStepUnits += units;
      if (units == 0 || observedUntilUs == null) continue;
      final startUs = _boutStartUs! + i * 1000000;
      final endUs = math.min(startUs + 1000000, observedUntilUs);
      if (endUs > startUs) {
        _movingIntervals.add((startUs: startUs, endUs: endUs));
      }
    }
    cadence = epochUnits.last / _frequencyBinsPerHz;
    _magnitude.clear();
    return _roundedSteps - before;
  }

  static List<int> _detect(List<double> magnitude) {
    final seconds = magnitude.length ~/ _samplesPerSecond;
    final kept = <int>[];
    final active = <double>[];
    for (var second = 0; second < seconds; second++) {
      final start = second * _samplesPerSecond;
      final samples = magnitude.getRange(start, start + _samplesPerSecond);
      if (_passesActivityScreen(samples)) {
        kept.add(second);
        active.addAll(samples);
      }
    }
    if (kept.length < _minimumSeconds) return List.filled(seconds, 0);

    final peaks = List<int>.filled(seconds + 1, -1);
    final spectra = _spectra(active, kept.length);
    for (var i = 0; i < kept.length; i++) {
      peaks[kept[i]] = _dominantPeak(spectra[i]);
    }
    return _continuousCadence(peaks, seconds);
  }

  static bool _passesActivityScreen(Iterable<double> samples) {
    final (minimum, maximum) = samples.fold(
      (double.infinity, double.negativeInfinity),
      (range, sample) =>
          (math.min(range.$1, sample), math.max(range.$2, sample)),
    );
    return maximum - minimum >= 0.3;
  }

  /// Forest uses a synchrosqueezed Morse CWT from ssqueezepy 0.6.6.
  static List<Float64List> _spectra(List<double> active, int activeSeconds) {
    final signalLength = 99 + active.length;
    // ssqueezepy pads to 2 ** (1 + round(log2(N))).
    final fftSize = 1 << (1 + (math.log(signalLength) / math.ln2).round());
    final (scales, frequencies, weights) = oakPlans[fftSize]!;
    final fft = FFT(fftSize);
    final leftPad = (fftSize - signalLength + 1) ~/ 2;
    final padded = Float64List(fftSize);
    for (var i = 0; i < fftSize; i++) {
      var reflected = i - leftPad;
      final period = 2 * (signalLength - 1);
      reflected %= period;
      if (reflected >= signalLength) reflected = period - reflected;
      final index = reflected - 50;
      // On a bout of up to 100 samples, Tukey alpha .02 only zeros the endpoints.
      if (index > 0 && index < active.length - 1) padded[i] = active[index];
    }
    final spectrum = fft.realFft(padded);
    final wavelet = Float64x2List(fftSize);
    final derivative = Float64x2List(fftSize);
    final real = Float64List(frequencies.length * active.length);
    final imaginary = Float64List(real.length);
    final binEdges = [
      for (var i = 1; i < frequencies.length; i++)
        math.sqrt(frequencies[i - 1] * frequencies[i]),
    ];
    const twoPi = 2 * math.pi;
    const amplitudeFloor = 10 * 1.1920928955078125e-7;
    final center = math.pow(30, 1 / 3).toDouble();
    for (var scaleIndex = 0; scaleIndex < scales.length; scaleIndex++) {
      // The analytic Morse wavelet has zero negative-frequency response.
      wavelet[0] = Float64x2.zero();
      derivative[0] = Float64x2.zero();
      for (var k = 1; k <= fftSize ~/ 2; k++) {
        final angular = k * twoPi / fftSize;
        final w = angular * scales[scaleIndex];
        var response = 2 * math.exp(90 * math.log(w / center) + 30 - w * w * w);
        if (k == fftSize ~/ 2) response /= 2;
        final component = spectrum[k];
        final re = component.x * response;
        final im = component.y * response;
        wavelet[k] = Float64x2(re, im);
        derivative[k] = Float64x2(-im * angular * 10, re * angular * 10);
      }
      for (var k = fftSize ~/ 2 + 1; k < fftSize; k++) {
        wavelet[k] = Float64x2.zero();
        derivative[k] = Float64x2.zero();
      }
      fft.inPlaceInverseFft(wavelet);
      fft.inPlaceInverseFft(derivative);
      final weight = weights[scaleIndex];
      for (var sample = 0; sample < active.length; sample++) {
        final index = leftPad + 50 + sample;
        final wx = wavelet[index];
        final power = wx.x * wx.x + wx.y * wx.y;
        if (power <= amplitudeFloor * amplitudeFloor) continue;
        final dx = derivative[index];
        final hz = ((dx.y * wx.x - dx.x * wx.y) / (power * twoPi)).abs();
        final target = _lowerBound(binEdges, hz) * active.length + sample;
        real[target] += wx.x * weight;
        imaginary[target] += wx.y * weight;
      }
    }

    // Linear frequency interpolation commutes with summing powers per second.
    final powers = List.generate(
      activeSeconds,
      (_) => Float64List(frequencies.length),
    );
    for (var f = 0; f < frequencies.length; f++) {
      for (var t = 0; t < active.length; t++) {
        final index = f * active.length + t;
        powers[t ~/ _samplesPerSecond][f] +=
            real[index] * real[index] + imaginary[index] * imaginary[index];
      }
    }
    final interpolated = List.generate(activeSeconds, (_) => Float64List(80));
    for (var f = 0; f < 80; f++) {
      final hz = 0.5 + 0.05 * f;
      final hi = _lowerBound(frequencies, hz);
      final lo = hi - 1;
      final fraction =
          (hz - frequencies[lo]) / (frequencies[hi] - frequencies[lo]);
      for (var t = 0; t < activeSeconds; t++) {
        interpolated[t][f] =
            powers[t][lo] + (powers[t][hi] - powers[t][lo]) * fraction;
      }
    }
    return interpolated;
  }

  static int _lowerBound(List<double> values, double target) {
    var lo = 0;
    var hi = values.length;
    while (lo < hi) {
      final middle = (lo + hi) ~/ 2;
      if (values[middle] < target) {
        lo = middle + 1;
      } else {
        hi = middle;
      }
    }
    return lo;
  }

  static int _dominantPeak(Float64List power) {
    const firstStepBin = 18; // 1.4 Hz.
    const lastStepBin = 36; // 2.3 Hz.
    var largest = -1;
    var inRange = -1;
    for (var i = 1; i < power.length - 1; i++) {
      if (power[i] <= power[i - 1]) continue;
      var end = i;
      while (end + 1 < power.length && power[end + 1] == power[i]) {
        end++;
      }
      if (end == power.length - 1 || power[end + 1] >= power[i]) continue;
      final peak = (i + end) ~/ 2;
      if (largest < 0 || power[peak] > power[largest]) largest = peak;
      if (peak >= firstStepBin &&
          peak <= lastStepBin &&
          (inRange < 0 || power[peak] > power[inRange])) {
        inRange = peak;
      }
      i = end;
    }
    if (inRange < 0) return -1;
    final ratio = power[largest] / power[inRange];
    if (largest < firstStepBin && ratio >= 0.6) return -1;
    if (largest > lastStepBin && ratio >= 2.5) return -1;
    return inRange;
  }

  static List<int> _continuousCadence(List<int> peaks, int seconds) {
    final result = List<int>.filled(seconds, 0);
    for (var start = 0; start <= seconds - _minimumSeconds; start++) {
      var continuous = true;
      // The author's slice is a view, so rejected peaks are also removed
      // from later overlapping slices.
      for (final offset in const [0, 1, 2, 1, 0]) {
        final at = start + offset;
        final peak = peaks[at];
        if (peak < 0) {
          continuous = false;
          break;
        }
        final hasPrevious =
            offset == 0 ||
            (peaks[at - 1] >= 0 && (peak - peaks[at - 1]).abs() <= 20);
        final hasNext =
            offset == 2 ||
            (peaks[at + 1] >= 0 && (peak - peaks[at + 1]).abs() <= 20);
        if (!hasPrevious || !hasNext) {
          peaks[at] = -1;
          continuous = false;
          break;
        }
      }
      if (continuous) {
        for (var i = start; i < start + _minimumSeconds; i++) {
          result[i] = _firstFrequencyUnits + peaks[i];
        }
      }
    }
    return result;
  }
}
