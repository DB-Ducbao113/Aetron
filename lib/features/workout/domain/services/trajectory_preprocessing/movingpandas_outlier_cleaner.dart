import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'trajectory_sample.dart';

/// Batch trajectory outlier cleaner following MovingPandas v0.23.0
/// `OutlierCleaner` (`trajectory_cleaner.py` lines 134–172, commit
/// `cd2ecb87f269ebcdeb392ef4af6948dc8e224b38`, BSD-3-Clause).
///
/// Citation:
/// Anita Graser. "MovingPandas: Efficient Structures for Movement Data in
/// Python." GI_Forum, DOI: 10.1553/giscience2019_01_s54.
///
/// Over accepted trajectory points, the default threshold is:
/// `v_max = 3 * quantile([s_1, s_1, s_2, ..., s_{n-1}], 0.95)`,
/// where `s_i` are consecutive WGS84 geodesic speeds (m/s). Points whose
/// implied speed from the last retained point exceeds `v_max` are annotated
/// as `TrajectoryQualityFlag.statisticalOutlier` with `isAccepted: false`
/// while preserving raw sample records intact.
class MovingPandasOutlierCleaner {
  static const Distance _wgs84Distance = Distance();

  /// Optional explicit speed ceiling (m/s) for source vector verification;
  /// `null` computes MovingPandas' default `3 * Q_0.95` threshold.
  final double? vMaxMs;

  const MovingPandasOutlierCleaner({this.vMaxMs});

  /// Executes MovingPandas `OutlierCleaner` across accepted points in [points].
  List<ProcessedTrajectoryPoint> clean(List<ProcessedTrajectoryPoint> points) {
    final acceptedIndices = <int>[
      for (var i = 0; i < points.length; i++)
        if (points[i].isAccepted) i,
    ];
    if (acceptedIndices.length < 2) {
      return points;
    }

    final limit = vMaxMs ?? _defaultSpeedLimitMs(points, acceptedIndices);
    if (limit == null || !limit.isFinite) {
      return points;
    }

    final kept = <int>[acceptedIndices.first];
    for (var i = 1; i < acceptedIndices.length; i++) {
      final candidateIdx = acceptedIndices[i];
      final prev = points[kept.last].rawSample;
      final curr = points[candidateIdx].rawSample;
      final dtSec =
          curr.timestamp.difference(prev.timestamp).inMicroseconds /
          Duration.microsecondsPerSecond;
      if (dtSec <= 0 || _speedMs(prev.point, curr.point, dtSec) <= limit) {
        kept.add(candidateIdx);
      }
    }

    // Source fallback: if fewer than 2 points remain, return accepted trace intact.
    if (kept.length <= 1) {
      return points;
    }

    final keptSet = kept.toSet();
    final result = <ProcessedTrajectoryPoint>[];
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      if (!pt.isAccepted || keptSet.contains(i)) {
        result.add(pt);
        continue;
      }
      final updatedFlags = Set<TrajectoryQualityFlag>.from(pt.qualityFlags)
        ..add(TrajectoryQualityFlag.statisticalOutlier)
        ..remove(TrajectoryQualityFlag.clean);
      result.add(
        ProcessedTrajectoryPoint(
          rawSample: pt.rawSample,
          qualityFlags: updatedFlags,
          segmentDistanceMeters: pt.segmentDistanceMeters,
          timeDeltaSec: pt.timeDeltaSec,
          impliedSpeedMs: pt.impliedSpeedMs,
          impliedAccelerationMs2: pt.impliedAccelerationMs2,
          forwardBearingDeg: pt.forwardBearingDeg,
          isAccepted: false,
          isGapRecovery: pt.isGapRecovery,
        ),
      );
    }
    return result;
  }

  static double? _defaultSpeedLimitMs(
    List<ProcessedTrajectoryPoint> points,
    List<int> acceptedIndices,
  ) {
    final adjacentSpeeds = <double>[];
    for (var i = 1; i < acceptedIndices.length; i++) {
      final prev = points[acceptedIndices[i - 1]].rawSample;
      final curr = points[acceptedIndices[i]].rawSample;
      final dtSec =
          curr.timestamp.difference(prev.timestamp).inMicroseconds /
          Duration.microsecondsPerSecond;
      if (dtSec > 0) {
        adjacentSpeeds.add(_speedMs(prev.point, curr.point, dtSec));
      }
    }
    if (adjacentSpeeds.isEmpty) return null;
    // Matches MovingPandas add_speed() padding row 0 with adjacent[0].
    final series = <double>[adjacentSpeeds.first, ...adjacentSpeeds];
    return 3.0 * _quantile(series, 0.95);
  }

  static double _speedMs(LatLng a, LatLng b, double dtSec) {
    if (a.latitude == b.latitude && a.longitude == b.longitude) {
      return 0.0;
    }
    final distM = _wgs84Distance.distance(a, b);
    return distM / dtSec;
  }

  /// Linear-interpolation empirical quantile matching pandas/NumPy default.
  static double _quantile(List<double> values, double fraction) {
    final ordered = List<double>.from(values)..sort();
    final index = (ordered.length - 1) * fraction;
    final low = index.floor();
    final high = math.min(ordered.length - 1, index.ceil());
    final left = ordered[low];
    final right = ordered[high];
    return left + (right - left) * (index - low);
  }
}
