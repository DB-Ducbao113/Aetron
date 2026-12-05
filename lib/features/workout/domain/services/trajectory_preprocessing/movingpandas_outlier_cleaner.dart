// BSD 3-Clause License
//
// Copyright (c) 2018-2026, MovingPandas developers
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this
//    list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its
//    contributors may be used to endorse or promote products derived from
//    this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:aetron_geodesic/aetron_geodesic.dart';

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
  /// Unrounded WGS84 inverse, using the same Karney method/units as geopy.
  static double distanceMetres(LatLng a, LatLng b) =>
      wgs84GeodesicMetres(a.latitude, a.longitude, b.latitude, b.longitude);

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

    for (var i = 1; i < acceptedIndices.length; i++) {
      if (!points[acceptedIndices[i]].timestamp.isAfter(
        points[acceptedIndices[i - 1]].timestamp,
      )) {
        throw ArgumentError(
          'OutlierCleaner requires the ordered unique source trajectory',
        );
      }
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
      if (_speedMs(prev.point, curr.point, dtSec) <= limit) {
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
    final distM = distanceMetres(a, b);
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
