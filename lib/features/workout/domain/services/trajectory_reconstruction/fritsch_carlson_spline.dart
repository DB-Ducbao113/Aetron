import 'dart:math' as math;

/// Fritsch–Carlson (1980), §4 and Fig. 4d, DOI 10.1137/0717021.
/// Bessel slopes are limited to S2, with one shared derivative per knot.
class FritschCarlsonSpline {
  final List<double> _time;
  final List<double> _values;
  final List<double> _slopes;

  FritschCarlsonSpline(List<double> time, List<double> values)
    : _time = time,
      _values = values,
      _slopes = _buildSlopes(time, values);

  static List<double> _buildSlopes(List<double> time, List<double> values) {
    final widths = [
      for (var i = 0; i < time.length - 1; i++) time[i + 1] - time[i],
    ];
    final secants = [
      for (var i = 0; i < widths.length; i++)
        (values[i + 1] - values[i]) / widths[i],
    ];
    if (secants.length == 1) return [secants.single, secants.single];

    double endpoint(int a, int b) =>
        ((2 * widths[a] + widths[b]) * secants[a] - widths[a] * secants[b]) /
        (widths[a] + widths[b]);
    final slopes = [
      endpoint(0, 1),
      for (var i = 1; i < widths.length; i++)
        (widths[i] * secants[i - 1] + widths[i - 1] * secants[i]) /
            (widths[i - 1] + widths[i]),
      endpoint(widths.length - 1, widths.length - 2),
    ];

    for (var i = 0; i < secants.length; i++) {
      final secant = secants[i];
      if (secant == 0 || slopes[i] * secant < 0) slopes[i] = 0;
      if (secant == 0 || slopes[i + 1] * secant < 0) slopes[i + 1] = 0;
    }
    for (var i = 0; i < secants.length; i++) {
      final secant = secants[i];
      if (secant == 0) continue;
      final alpha = slopes[i] / secant;
      final beta = slopes[i + 1] / secant;
      final radiusSquared = alpha * alpha + beta * beta;
      if (radiusSquared > 9) {
        final scale = 3 / math.sqrt(radiusSquared);
        slopes[i] *= scale;
        slopes[i + 1] *= scale;
      }
    }
    return slopes;
  }

  double evaluateInterval(int i, double fraction) {
    final u2 = fraction * fraction;
    final u3 = u2 * fraction;
    final width = _time[i + 1] - _time[i];
    return _values[i] +
        (3 * u2 - 2 * u3) * (_values[i + 1] - _values[i]) +
        width *
            ((u3 - 2 * u2 + fraction) * _slopes[i] +
                (u3 - u2) * _slopes[i + 1]);
  }
}
