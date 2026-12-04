import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/estimation/state_estimator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/estimation/unified_bayesian_estimator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart'
    show computeStrideLength;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'helpers/benchmark/uliss_replay.dart';

part 'helpers/benchmark/uliss_fixed_fusion_replay.dart';

const _second = 1000000;
const _gapSeconds = 10;
const _interval = 60 * _second;
typedef _Local = ({double east, double north});
typedef _Reference = ({int time, _Local point});
typedef _Fix = ({int time, LatLng point, double accuracy});

void main() {
  final dataset = Platform.environment['AETRON_ULISS_DATA'];
  final pvt = Platform.environment['AETRON_ULISS_PVT'];
  if (Platform.environment['AETRON_WP14_FIXED_ULISS'] == 'true') {
    _registerFixedFusionReplay(dataset!, pvt!);
    return;
  }
  test(
    'ULISS masked GNSS gaps use handheld acceleration and independent foot trajectory',
    () {
      final results = <Map<String, Object>>[];
      final pooled = _Metrics();
      for (var i = 1; i <= 6; i++) {
        final id = 'TEST_0$i';
        final base = '$dataset/S${i <= 3 ? 1 : 2}/$id';
        final scores = _evaluate(
          fixes: [
            for (final row in readUlissNumericRows(File('$pvt/$id.csv')))
              (
                time: (row[0] * 1000).round(),
                point: LatLng(row[1], row[2]),
                accuracy: row[3],
              ),
          ],
          acceleration: readUlissAcceleration(
            File('$base/raw_measurement/acceleration.csv'),
          ),
          angularRate: readUlissAcceleration(
            File('$base/raw_measurement/rotation.csv'),
          ),
          reference: [
            for (final row in readUlissNumericRows(
              File('$base/ground_truth/gt_trajectory.csv'),
            ))
              (
                time: (row[1] * _second).round(),
                point: (east: row[3], north: row[2]),
              ),
          ],
          heightCm: i <= 3 ? 166 : 180,
          pooled: pooled,
        );
        expect(scores.gaps, greaterThan(0), reason: id);
        results.add({'session': id, ...scores.toJson()});
      }
      expect(pooled.gaps, greaterThanOrEqualTo(20));
      stdout.writeln(
        jsonEncode({'sessions': results, 'pooled': pooled.toJson()}),
      );
    },
    skip: dataset == null || pvt == null
        ? 'Set AETRON_ULISS_DATA and AETRON_ULISS_PVT after preparing NAV-PVT.'
        : false,
    tags: 'external-data',
  );
}

_Metrics _evaluate({
  required List<_Fix> fixes,
  required List<UlissAcceleration> acceleration,
  required List<UlissAcceleration> angularRate,
  required List<_Reference> reference,
  required double heightCm,
  required _Metrics pooled,
}) {
  final cadence = UlissCadenceReplay();
  final scores = _Metrics();
  final constantVelocity = UnifiedBayesianEstimator(
    enablePdrFusion: false,
    enableImm: false,
  );
  final inertial = UnifiedBayesianEstimator(enableImm: false);
  final rotating = UnifiedBayesianEstimator(enableImm: false);
  final fallback = computeStrideLength(
    activityType: 'Walking',
    heightCm: heightCm,
    gender: 'male',
  );
  var gnssIndex = 0;
  var imuIndex = 0;
  var anchorIndex = 0;
  var accelForHeading = 0;
  var gyroIndex = 0;
  var course = 0.0;

  // Fixed before scoring: first fix at or after each scheduled 60 s boundary.
  for (
    var scheduled = fixes.first.time + _interval;
    scheduled + _gapSeconds * _second <= fixes.last.time;
    scheduled += _interval
  ) {
    while (fixes[anchorIndex].time < scheduled) {
      anchorIndex++;
    }
    final start = fixes[anchorIndex].time;
    final end = start + _gapSeconds * _second;
    if (start > scheduled + _second ||
        acceleration.first.$1 > start - 6 * _second ||
        acceleration.last.$1 < end ||
        angularRate.first.$1 > start ||
        angularRate.last.$1 < end ||
        reference.first.time > start ||
        reference.last.time < end) {
      continue;
    }
    // Require GNSS observations that can actually be hidden. Check the
    // timestamps only. No fix, speed or heading in (start, end] is fed in.
    var lastFix = anchorIndex;
    while (lastFix + 1 < fixes.length &&
        fixes[lastFix + 1].time <= end &&
        fixes[lastFix + 1].time - fixes[lastFix].time <= 1500000) {
      lastFix++;
    }
    if (end - fixes[lastFix].time > _second) continue;

    while (gnssIndex <= anchorIndex) {
      final fix = fixes[gnssIndex++];
      final reading = GnssObs(
        point: fix.point,
        timestamp: _timestamp(fix.time),
        accuracyMeters: fix.accuracy,
      );
      constantVelocity.updateGnss(reading);
      inertial.updateGnss(reading);
      rotating.updateGnss(reading);
      final estimate = inertial.estimate!;
      if (estimate.speedMs > 0.4) {
        course = math.atan2(estimate.velocityEastMs, estimate.velocityNorthMs);
      }
    }
    final cvAnchor = constantVelocity.estimate!.position;
    final imuAnchor = inertial.estimate!.position;
    expect(cvAnchor, imuAnchor);
    expect(rotating.estimate!.position, imuAnchor);
    while (acceleration[accelForHeading].$1 < start - _second) {
      accelForHeading++;
    }
    final heading = _GyroHeading(course, acceleration, accelForHeading, start);
    while (angularRate[gyroIndex].$1 <= start) {
      gyroIndex++;
    }
    final origin = _referenceAt(reference, start);
    final truthPath = <_Local>[];
    final paths = {
      'hold': <_Local>[],
      'constant_velocity': <_Local>[],
      'aetron_pdr_imu': <_Local>[],
      'pdr_gyro_heading': <_Local>[],
    };
    for (var step = 1; step <= _gapSeconds; step++) {
      final time = start + step * _second;
      while (imuIndex < acceleration.length &&
          acceleration[imuIndex].$1 <= time) {
        cadence.add(acceleration[imuIndex++]);
      }
      final spm = cadence.cadenceSpm;
      final length =
          ResearchWalkingStepLength.estimateMeters(
            activityType: 'Walking',
            heightCm: heightCm,
            cadenceSpm: spm,
          ) ??
          fallback;
      constantVelocity.predict(_timestamp(time));
      inertial.updatePdr(
        PdrObs(
          timestamp: _timestamp(time),
          stepLengthMeters: length,
          cadenceSpm: spm.toDouble(),
        ),
      );
      while (gyroIndex < angularRate.length &&
          angularRate[gyroIndex].$1 <= time) {
        heading.add(angularRate[gyroIndex++]);
      }
      rotating.updatePdr(
        PdrObs(
          timestamp: _timestamp(time),
          stepLengthMeters: length,
          cadenceSpm: spm.toDouble(),
          headingRad: heading.radians,
        ),
      );
      expect(inertial.estimate!.timestamp, _timestamp(time));
      expect(constantVelocity.estimate!.timestamp, _timestamp(time));
      final actual = _referenceAt(reference, time);
      truthPath.add(_delta(actual, origin));
      paths['hold']!.add((east: 0, north: 0));
      paths['constant_velocity']!.add(
        _localDelta(constantVelocity.estimate!.position, cvAnchor),
      );
      paths['aetron_pdr_imu']!.add(
        _localDelta(inertial.estimate!.position, imuAnchor),
      );
      paths['pdr_gyro_heading']!.add(
        _localDelta(rotating.estimate!.position, imuAnchor),
      );
    }
    scores.add(truthPath, paths);
    pooled.add(truthPath, paths);
    // Deliberately skip the same recorded fixes for all three variants.
    gnssIndex = lastFix + 1;
  }
  return scores;
}

typedef _Vector = ({double x, double y, double z});

/// Rehman Eq. 7–8: integrate angular rate projected on local vertical.
/// Replay initializes vertical from the last second of accelerometer samples.
/// Carry the same vertical in device coordinates as the handset rotates.
class _GyroHeading {
  double radians;
  int _lastTime;
  late _Vector _up;

  _GyroHeading(
    this.radians,
    List<UlissAcceleration> ax,
    int index,
    this._lastTime,
  ) {
    var x = 0.0, y = 0.0, z = 0.0;
    while (ax[index].$1 <= _lastTime) {
      final (_, vx, vy, vz) = ax[index++];
      x += vx;
      y += vy;
      z += vz;
    }
    _up = _normalized((x: x, y: y, z: z));
  }

  void add(UlissAcceleration sample) {
    final (time, wx, wy, wz) = sample;
    final dt = (time - _lastTime) / _second;
    if (dt <= 0) return;
    expect(dt, lessThan(0.1), reason: 'Gap in ULISS angular-rate samples');
    _lastTime = time;
    final (x: ux, y: uy, z: uz) = _up;
    // Mathematical yaw about up has the opposite sign to compass bearing.
    radians -= (wx * ux + wy * uy + wz * uz) * dt;
    _up = _normalized((
      x: ux - (wy * uz - wz * uy) * dt,
      y: uy - (wz * ux - wx * uz) * dt,
      z: uz - (wx * uy - wy * ux) * dt,
    ));
  }

  static _Vector _normalized(_Vector v) {
    final norm = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
    expect(norm, isPositive);
    return (x: v.x / norm, y: v.y / norm, z: v.z / norm);
  }
}

DateTime _timestamp(int us) =>
    DateTime.fromMicrosecondsSinceEpoch(us, isUtc: true);

_Local _referenceAt(List<_Reference> reference, int time) {
  var low = 0;
  var high = reference.length - 1;
  while (low + 1 < high) {
    final mid = (low + high) ~/ 2;
    if (reference[mid].time > time) {
      high = mid;
    } else {
      low = mid;
    }
  }
  final a = reference[low];
  final b = reference[high];
  expect(time, inInclusiveRange(a.time, b.time));
  expect(b.time - a.time, lessThan(100000), reason: 'Foot truth gap');
  final fraction = (time - a.time) / (b.time - a.time);
  return (
    east: a.point.east + fraction * (b.point.east - a.point.east),
    north: a.point.north + fraction * (b.point.north - a.point.north),
  );
}

_Local _delta(_Local a, _Local b) =>
    (east: a.east - b.east, north: a.north - b.north);

_Local _localDelta(LatLng point, LatLng origin) => (
  east:
      (point.longitude - origin.longitude) *
      111320 *
      math.cos(origin.latitude * math.pi / 180),
  north: (point.latitude - origin.latitude) * 111320,
);

double _distance(_Local a, _Local b) {
  final (east: e, north: n) = _delta(a, b);
  return math.sqrt(e * e + n * n);
}

double _pathLength(List<_Local> path) {
  var from = (east: 0.0, north: 0.0);
  var meters = 0.0;
  for (final to in path) {
    meters += _distance(to, from);
    from = to;
  }
  return meters;
}

class _Metrics {
  var gaps = 0;
  var epochs = 0;
  final _totals =
      <
        String,
        ({
          double square,
          double absolute,
          double finalSquare,
          double lengthError,
        })
      >{};

  void add(List<_Local> truth, Map<String, List<_Local>> predicted) {
    gaps++;
    epochs += truth.length;
    final length = _pathLength(truth);
    for (final entry in predicted.entries) {
      final old =
          _totals[entry.key] ??
          (square: 0.0, absolute: 0.0, finalSquare: 0.0, lengthError: 0.0);
      var square = old.square;
      var absolute = old.absolute;
      var last = 0.0;
      for (var i = 0; i < truth.length; i++) {
        last = _distance(entry.value[i], truth[i]);
        square += last * last;
        absolute += last;
      }
      _totals[entry.key] = (
        square: square,
        absolute: absolute,
        finalSquare: old.finalSquare + last * last,
        lengthError:
            old.lengthError + (_pathLength(entry.value) - length).abs(),
      );
    }
  }

  Map<String, Object> toJson() => {
    'gaps': gaps,
    'epochs': epochs,
    for (final e in _totals.entries)
      e.key: {
        'relative_position_rmse_m': math.sqrt(e.value.square / epochs),
        'relative_position_mae_m': e.value.absolute / epochs,
        'endpoint_rmse_m': math.sqrt(e.value.finalSquare / gaps),
        'gap_distance_mae_m': e.value.lengthError / gaps,
      },
  };
}
