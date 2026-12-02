import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fftea/fftea.dart';

List<double> numbers(Object? values) =>
    (values as List).map((value) => (value as num).toDouble()).toList();

List<List<double>> matrix(Object? rows) => (rows as List).map(numbers).toList();

class _Tree {
  _Tree(Map<String, dynamic> row)
    : left = (row['left'] as List).cast<int>(),
      right = (row['right'] as List).cast<int>(),
      feature = (row['feature'] as List).cast<int>(),
      threshold = numbers(row['threshold']),
      walk = numbers(row['walk']);

  final List<int> left, right, feature;
  final List<double> threshold, walk;

  double predict(Float32List input) {
    var node = 0;
    while (left[node] >= 0) {
      node = input[feature[node]] <= threshold[node] ? left[node] : right[node];
    }
    return walk[node];
  }
}

class FrozenWalkingModels {
  FrozenWalkingModels(Map<String, dynamic> json)
    : mean = numbers(json['svm']['mean']),
      scale = numbers(json['svm']['scale']),
      gamma = json['svm']['gamma'] as double,
      intercept = json['svm']['intercept'] as double,
      weights = numbers(json['svm']['weights']),
      support = matrix(json['svm']['support']),
      _forest = (json['forest'] as List)
          .map((row) => _Tree(row as Map<String, dynamic>))
          .toList(),
      sos = matrix(json['sos']);

  final List<double> mean, scale, weights;
  final List<List<double>> support, sos;
  final List<_Tree> _forest;
  final double gamma, intercept;

  List<double> scores(List<double> input) {
    final scaled = List.generate(
      input.length,
      (i) => (input[i] - mean[i]) / scale[i],
    );
    var decision = intercept;
    for (var i = 0; i < support.length; i++) {
      final row = support[i];
      var distance = 0.0;
      for (var j = 0; j < scaled.length; j++) {
        final difference = scaled[j] - row[j];
        distance += difference * difference;
      }
      decision += weights[i] * math.exp(-gamma * distance);
    }
    final singlePrecision = Float32List.fromList(input);
    final probability =
        _forest.fold(
          0.0,
          (total, tree) => total + tree.predict(singlePrecision),
        ) /
        _forest.length;
    return [decision, probability];
  }

  List<List<double>> preprocess(
    List<List<double>> acc,
    List<List<double>> gyro,
    List<List<double>>? accq,
  ) {
    final projection = accq ?? _project(acc, gyro);
    final raw = List.generate(
      acc.length,
      (i) => [...acc[i], ...projection[i], ...gyro[i]],
    );
    for (final section in sos) {
      final z1 = Float64List(9);
      final z2 = Float64List(9);
      for (final row in raw) {
        for (var axis = 0; axis < 9; axis++) {
          final x = row[axis];
          final y = section[0] * x + z1[axis];
          z1[axis] = section[1] * x - section[4] * y + z2[axis];
          z2[axis] = section[2] * x - section[5] * y;
          row[axis] = y;
        }
      }
    }
    final prefix = List.generate(raw.length + 1, (_) => Float64List(9));
    for (var i = 0; i < raw.length; i++) {
      for (var j = 0; j < 9; j++) {
        prefix[i + 1][j] = prefix[i][j] + raw[i][j];
      }
    }
    return List.generate(raw.length, (i) {
      final from = math.max(0, i - 250);
      return List.generate(
        9,
        (j) => i == 0
            ? 0
            : raw[i][j] - (prefix[i][j] - prefix[from][j]) / (i - from),
      );
    });
  }
}

double _sqrtSumSquares(List<double> values) =>
    math.sqrt(values.fold(0.0, (s, x) => s + x * x));

List<List<double>> _project(List<List<double>> acc, List<List<double>> gyro) {
  var q = [1.0, 0.0, 0.0, 0.0];
  final result = <List<double>>[];
  for (var i = 0; i < acc.length; i++) {
    final [ax, ay, az] = acc[i];
    final [gx, gy, gz] = gyro[i];
    final [w, x, y, z] = q;
    final derivative = [
      .5 * (-x * gx - y * gy - z * gz),
      .5 * (w * gx + y * gz - z * gy),
      .5 * (w * gy - x * gz + z * gx),
      .5 * (w * gz + x * gy - y * gx),
    ];
    final norm = _sqrtSumSquares(acc[i]);
    if (norm > 1e-9) {
      final f1 = 2 * (x * z - w * y) - ax / norm;
      final f2 = 2 * (w * x + y * z) - ay / norm;
      final f3 = 2 * (.5 - x * x - y * y) - az / norm;
      final gradient = [
        -2 * y * f1 + 2 * x * f2,
        2 * z * f1 + 2 * w * f2 - 4 * x * f3,
        -2 * w * f1 + 2 * z * f2 - 4 * y * f3,
        2 * x * f1 + 2 * y * f2,
      ];
      final length = _sqrtSumSquares(gradient);
      if (length > 1e-12) {
        for (var j = 0; j < 4; j++) {
          derivative[j] -= .041 * (gradient[j] / length);
        }
      }
    }
    q = List.generate(4, (j) => q[j] + derivative[j] / 100);
    final length = _sqrtSumSquares(q);
    if (length > 1e-12) q = q.map((v) => v / length).toList();
    final [qw, qx, qy, qz] = q;
    result.add([
      (1 - 2 * (qy * qy + qz * qz)) * ax +
          2 * (qx * qy - qw * qz) * ay +
          2 * (qx * qz + qw * qy) * az,
      2 * (qx * qy + qw * qz) * ax +
          (1 - 2 * (qx * qx + qz * qz)) * ay +
          2 * (qy * qz - qw * qx) * az,
      2 * (qx * qz - qw * qy) * ax +
          2 * (qy * qz + qw * qx) * ay +
          (1 - 2 * (qx * qx + qy * qy)) * az,
    ]);
  }
  return result;
}

double _mean(List<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

List<double> _centered(List<double> values) {
  final mean = _mean(values);
  return values.map((value) => value - mean).toList();
}

double _moment(List<double> centered, int power) =>
    centered.fold(0.0, (sum, x) => sum + math.pow(x, power)) / centered.length;

double _skew(List<double> values) {
  final centered = _centered(values);
  final sd = math.sqrt(_moment(centered, 2));
  final n = values.length;
  return sd < 1e-12
      ? 0
      : math.sqrt(n * (n - 1)) /
            (n - 2) *
            _moment(centered, 3) /
            (sd * sd * sd);
}

double _kurtosis(List<double> values) {
  final centered = _centered(values);
  final variance = _moment(centered, 2);
  final n = values.length;
  return math.sqrt(variance) < 1e-12
      ? 0
      : ((n.toDouble() * n - 1) * _moment(centered, 4) / (variance * variance) -
                3 * (n - 1) * (n - 1)) /
            ((n - 2) * (n - 3));
}

double _maxima(List<double> values) {
  var count = 0.0;
  for (var i = 1; i + 1 < values.length; i++) {
    if (values[i] > values[i - 1] && values[i] >= values[i + 1]) count++;
  }
  return count;
}

List<double> walkingFeatures(List<List<double>> window) {
  final a = window.map((r) => _sqrtSumSquares(r.sublist(0, 3))).toList();
  final w = window.map((r) => _sqrtSumSquares(r.sublist(6))).toList();
  final vertical = window.map((r) => r[5]).toList();
  final centeredA = _centered(a);
  var changes = 0;
  for (var i = 1; i < a.length; i++) {
    if ((centeredA[i] >= 0) != (centeredA[i - 1] >= 0)) changes++;
  }
  final fft = FFT(window.length);
  List<double> spectrum(List<double> values) {
    final bins = fft.realFft(values);
    return List.generate(values.length ~/ 2, (i) {
      final bin = bins[i + 1];
      return math.sqrt(bin.x * bin.x + bin.y * bin.y);
    });
  }

  final pv = spectrum(vertical);
  final pa = spectrum(centeredA);
  double binHz(int i) => (i + 1) * 100 / window.length;
  double peakHz(List<double> bins) => bins.reduce((a, b) => a + b) > 1e-12
      ? binHz(bins.indexOf(bins.reduce(math.max)))
      : 0;
  final sum = pv.reduce((a, b) => a + b);
  var meanHz = 0.0, spread = 0.0, median = 0.0, cumulative = 0.0;
  if (sum > 1e-12) {
    for (var i = 0; i < pv.length; i++) {
      meanHz += binHz(i) * pv[i] / sum;
    }
    for (var i = 0; i < pv.length; i++) {
      spread += math.pow(binHz(i) - meanHz, 2) * pv[i] / sum;
      cumulative += pv[i] / sum;
      if (cumulative >= .5 && median == 0) median = binHz(i);
    }
  }
  return [
    _mean(vertical.map((v) => v.abs()).toList()),
    _mean(w),
    _moment(_centered(w), 2),
    for (var j = 0; j < 6; j++)
      math.sqrt(_moment(_centered(window.map((r) => r[j]).toList()), 2)),
    .5 * changes / (a.length - 1),
    _maxima(a),
    _maxima(vertical),
    _skew(vertical),
    _skew(w),
    _kurtosis(vertical),
    meanHz,
    math.sqrt(spread),
    median,
    peakHz(pv),
    peakHz(pa),
    sum > 1e-12 ? _kurtosis(pv) : 0,
  ];
}
