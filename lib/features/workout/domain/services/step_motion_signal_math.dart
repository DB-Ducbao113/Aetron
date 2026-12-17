import 'dart:math' as math;

/// Pure signal statistics used by [StepMotionGate] to evaluate IMU periodicity
/// and variance without creating synthetic step detections.
final class StepMotionSignalMath {
  const StepMotionSignalMath._();

  /// Equal-time samples for lag statistics; callers reject acquisition gaps.
  /// Interpolation stays inside the observed capture span.
  /// https://www.itl.nist.gov/div898/handbook/eda/section3/eda35c.htm
  static List<double> uniformSamples(
    List<({DateTime at, double value})> samples,
  ) {
    final span = samples.last.at.difference(samples.first.at).inMicroseconds;
    var right = 1;
    return List.generate(samples.length, (i) {
      final offset = span * i / (samples.length - 1);
      while (right < samples.length - 1 &&
          samples[right].at.difference(samples.first.at).inMicroseconds <
              offset) {
        right++;
      }
      final left = samples[right - 1];
      final elapsed = left.at.difference(samples.first.at).inMicroseconds;
      final fraction =
          (offset - elapsed) /
          samples[right].at.difference(left.at).inMicroseconds;
      return left.value + fraction * (samples[right].value - left.value);
    });
  }

  /// Full-window support must persist in both halves. Local cycle pairs allow
  /// a room turn to disturb phase without normalizing an entire noisy window.
  /// The 0.5 caller cutoff and 0.65–4.5 Hz band remain app engineering policies.
  static double sustainedRhythm(
    List<double> values, {
    required Duration windowDuration,
  }) {
    if (values.length < 7 || !hasDynamicEnergy(values)) return 0;
    final midpoint = values.length ~/ 2;
    final halves = [values.sublist(0, midpoint + 1), values.sublist(midpoint)];
    final peak = rhythmPeak(values, windowDuration: windowDuration);
    var full = math.min(
      peak.score,
      periodicRhythm(values, windowDuration: windowDuration),
    );
    for (final half in halves) {
      full = math.min(full, lagCorrelation(half, peak.lag));
    }
    final local = _localRhythm(values, windowDuration);
    return math.max(full, local);
  }

  static double _localRhythm(List<double> values, Duration duration) {
    // Differences suppress slow handling drift; median pairs limit phase edges.
    final differences = List.generate(
      values.length - 1,
      (i) => values[i + 1] - values[i],
    );
    final roundoff =
        values.reduce(math.max) * values.length * 2.220446049250313e-16;
    if (differences.reduce(math.max) - differences.reduce(math.min) <=
        roundoff) {
      return 0;
    }
    final rate = (values.length - 1) * 1000000 / duration.inMicroseconds;
    // Each pair covers 1.5 cycles. Require two non-overlapping pair spans.
    final maxLag = math.min((rate / .65).ceil(), differences.length ~/ 3 - 1);
    double localCorrelation(int lag, {int? width}) {
      width ??= math.max(3, (lag / 2).ceil());
      final scores = <double>[];
      for (var from = 0; from + lag + width <= differences.length; from++) {
        scores.add(_pairCorrelation(differences, from, from + lag, width));
      }
      if (scores.isEmpty) return 0;
      scores.sort();
      final mid = scores.length ~/ 2;
      return scores.length.isOdd
          ? scores[mid]
          : (scores[mid - 1] + scores[mid]) / 2;
    }

    final scores = List.generate(
      maxLag + 2,
      (lag) => lag == 0 ? 1.0 : localCorrelation(lag),
    );
    var best = 0.0;
    for (var lag = (rate / 4.5).ceil(); lag <= maxLag; lag++) {
      if (scores[lag] > scores[lag - 1] && scores[lag] >= scores[lag + 1]) {
        // A repeating cycle also needs half-cycle alternation, excluding
        // incidental positive noise peaks without lowering the rhythm cutoff.
        final alternating = -localCorrelation(
          (lag / 2).round(),
          width: math.max(3, (lag / 2).ceil()),
        );
        best = math.max(best, math.min(scores[lag], alternating));
      }
    }
    return best;
  }

  static double _pairCorrelation(
    List<double> values,
    int left,
    int right,
    int width,
  ) {
    var sum = 0.0;
    for (var i = 0; i < width; i++) {
      sum += values[left + i] + values[right + i];
    }
    final mean = sum / (2 * width);
    var cross = 0.0, a2 = 0.0, b2 = 0.0;
    for (var i = 0; i < width; i++) {
      final a = values[left + i] - mean, b = values[right + i] - mean;
      cross += a * b;
      a2 += a * a;
      b2 += b * b;
    }
    return a2 > 0 && b2 > 0 ? cross / math.sqrt(a2 * b2) : 0;
  }

  static double populationVariance(List<double> values) {
    final mean = values.reduce((a, b) => a + b) / values.length;
    return values.fold(0.0, (sum, v) => sum + (v - mean) * (v - mean)) /
        values.length;
  }

  /// Experimental correction: a large short-lag correlation also describes a
  /// trend. Remove the least-squares line (including its mean), then require a
  /// positive local correlation peak with at least two periods in the window.
  /// Detrending rationale: NIST §6.4.4.2 / §6.6.2.2:
  /// https://www.itl.nist.gov/div898/handbook/pmc/section6/pmc622.htm
  /// Peak selection is an Aetron consistency rule, not a new step detector.
  /// Keep the existing gait band, window and caller's correlation threshold.
  static double periodicRhythm(
    List<double> values, {
    required Duration windowDuration,
  }) {
    final n = values.length;
    if (n < 3 || windowDuration.inMicroseconds <= 0) return 0;
    final center = (n - 1) / 2;
    final mean = values.reduce((a, b) => a + b) / n;
    var covariance = 0.0, timeEnergy = 0.0, scale = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i - center;
      covariance += t * (values[i] - mean);
      timeEnergy += t * t;
      scale = math.max(scale, values[i].abs());
    }
    final slope = covariance / timeEnergy;
    final residual = List.generate(
      n,
      (i) => values[i] - mean - slope * (i - center),
    );
    // Floating-point cancellation must not normalize a numerically flat line
    // into perfect rhythm. This is round-off protection, not a sensor budget.
    final roundoff = scale * n * 2.220446049250313e-16;
    if (residual.every((v) => v.abs() <= roundoff)) return 0;

    double correlation(int lag) {
      var cross = 0.0, left = 0.0, right = 0.0;
      for (var i = lag; i < n; i++) {
        final a = residual[i], b = residual[i - lag];
        cross += a * b;
        left += a * a;
        right += b * b;
      }
      return left > 0 && right > 0 ? cross / math.sqrt(left * right) : 0;
    }

    final sampleRate = (n - 1) / (windowDuration.inMilliseconds / 1000);
    // Include the bin straddling the slow-band edge: at 20 Hz, 0.65 Hz
    // has period 30.77 samples and its discrete peak is at lag 31.
    final maxLag = math.min((sampleRate / 0.65).ceil(), n ~/ 2 - 1);
    final correlations = List.generate(maxLag + 2, correlation);
    var best = 0.0;
    for (var lag = (sampleRate / 4.5).ceil(); lag <= maxLag; lag++) {
      final score = correlations[lag];
      if (score > correlations[lag - 1] && score >= correlations[lag + 1]) {
        best = math.max(best, score);
      }
    }
    return best;
  }

  static double rhythm(
    List<double> values, {
    required Duration windowDuration,
  }) => rhythmPeak(values, windowDuration: windowDuration).score;

  static ({int lag, double score}) rhythmPeak(
    List<double> values, {
    required Duration windowDuration,
  }) {
    var best = (lag: 0, score: 0.0);
    if (!hasDynamicEnergy(values)) return best;
    // Normalized autocorrelation, without creating a step event. Existing gait
    // band: 0.65–4.5 Hz. Magnitude can contain the second gait harmonic.
    final sampleRate =
        (values.length - 1) / (windowDuration.inMilliseconds / 1000);
    final mean = values.reduce((a, b) => a + b) / values.length;
    for (
      var lag = (sampleRate / 4.5).ceil();
      lag <= (sampleRate / 0.65).floor() && lag < values.length ~/ 2;
      lag++
    ) {
      final score = lagCorrelation(values, lag, mean: mean);
      if (score.isNaN) return (lag: lag, score: score);
      if (score > best.score) best = (lag: lag, score: score);
    }
    return best;
  }

  static bool hasDynamicEnergy(List<double> values) {
    if (values.length < 3) return false;
    var minimum = values.first, maximum = values.first;
    for (final v in values) {
      minimum = math.min(minimum, v);
      maximum = math.max(maximum, v);
    }
    // IEEE-754 roundoff guard, not a calibrated motion threshold.
    final roundoff =
        math.max(minimum.abs(), maximum.abs()) *
        values.length *
        2.220446049250313e-16;
    return maximum - minimum > roundoff;
  }

  static double lagCorrelation(List<double> values, int lag, {double? mean}) {
    if (lag <= 0 || lag >= values.length || !hasDynamicEnergy(values)) {
      return 0;
    }
    mean ??= values.reduce((a, b) => a + b) / values.length;
    var cross = 0.0, left = 0.0, right = 0.0;
    for (var i = lag; i < values.length; i++) {
      final a = values[i] - mean, b = values[i - lag] - mean;
      cross += a * b;
      left += a * a;
      right += b * b;
    }
    return left > 0 && right > 0 ? cross / math.sqrt(left * right) : 0;
  }
}
