import 'dart:math' as math;

/// Independently implements the scalar derivatives of Fritsch's DPCHIM.
/// See https://netlib.org/slatec/pchip/dpchim.f, lines 155–252.
({List<double> derivatives, int directionChanges}) fritschButlandDerivatives(
  List<double> knots,
  List<double> values,
) {
  if (knots.length < 2 || knots.length != values.length) {
    throw ArgumentError('At least two paired knots are required');
  }
  final widths = <double>[];
  final secants = <double>[];
  for (var i = 1; i < knots.length; i++) {
    final width = knots[i] - knots[i - 1];
    if (!width.isFinite || width <= 0) {
      throw ArgumentError('Knots must be finite and strictly increasing');
    }
    widths.add(width);
    secants.add((values[i] - values[i - 1]) / width);
  }
  if (secants.length == 1) {
    return (derivatives: [secants.single, secants.single], directionChanges: 0);
  }

  final derivatives = List<double>.filled(knots.length, 0);
  derivatives.first = _endpoint(widths, secants, 0, 1);
  derivatives.last = _endpoint(
    widths,
    secants,
    secants.length - 1,
    secants.length - 2,
  );
  for (var i = 1; i < secants.length; i++) {
    final left = secants[i - 1];
    final right = secants[i];
    if (left == 0 || left.sign != right.sign) continue;
    final leftWidth = widths[i - 1];
    final rightWidth = widths[i];
    final support = leftWidth + rightWidth;
    final scale = 3 * support;
    final weightLeft = (support + leftWidth) / scale;
    final weightRight = (support + rightWidth) / scale;
    final large = math.max(left.abs(), right.abs());
    final small = math.min(left.abs(), right.abs());
    derivatives[i] =
        small / (weightLeft * (left / large) + weightRight * (right / large));
  }
  var directionChanges = 0;
  var priorDirection = 0.0;
  for (final secant in secants) {
    if (secant == 0) continue;
    if (priorDirection != 0 && secant.sign != priorDirection) {
      directionChanges++;
    }
    priorDirection = secant.sign;
  }
  return (derivatives: derivatives, directionChanges: directionChanges);
}

double _endpoint(List<double> widths, List<double> secants, int end, int next) {
  final widthFraction = widths[end] / (widths[end] + widths[next]);
  final slope = secants[end];
  final adjacent = secants[next];
  final result = (1 + widthFraction) * slope - widthFraction * adjacent;
  if (slope == 0 || result.sign != slope.sign) return 0;
  final limit = 3 * slope;
  if (adjacent != 0 &&
      adjacent.sign != slope.sign &&
      result.abs() > limit.abs()) {
    return limit;
  }
  return result;
}

/// Scalar Horner evaluation in DCHFEV, lines 119–133.
/// The replay only supplies evaluation offsets inside the known interval.
double fritschButlandInterval({
  required double leftValue,
  required double rightValue,
  required double leftDerivative,
  required double rightDerivative,
  required double width,
  required double elapsed,
}) {
  final secant = (rightValue - leftValue) / width;
  final leftDelta = (leftDerivative - secant) / width;
  final rightDelta = (rightDerivative - secant) / width;
  final quadratic = -(2 * leftDelta + rightDelta);
  final cubic = (leftDelta + rightDelta) / width;
  return leftValue +
      elapsed * (leftDerivative + elapsed * (quadratic + elapsed * cubic));
}
