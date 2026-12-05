// Authors:
// Nicolas Roussel (nicolas.roussel@inria.fr)
// Géry Casiez https://gery.casiez.net
//
// Copyright 2019 Inria
//
// BSD License https://opensource.org/licenses/BSD-3-Clause
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this list of conditions
// and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions
// and the following disclaimer in the documentation and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its contributors may be used to endorse or
// promote products derived from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES,
// INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
// SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
// LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
// CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
// Source pin 3e2b68b692be3465444057698819ac258ddcdc71.
// Faithful scalar Python variant; metric GPS adapter and parameter calibration
// are Aetron adaptations. See docs/research/ADAPTIVE_CALIBRATION_PROTOCOL.md.
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

class OneEuroParameters {
  const OneEuroParameters({
    this.minCutoff = 1,
    this.beta = 0,
    this.dCutoff = 1,
  });
  final double minCutoff;
  final double beta;
  final double dCutoff;

  Map<String, double> toJson() => {
    'min_cutoff': minCutoff,
    'beta': beta,
    'd_cutoff': dCutoff,
  };
}

// Common development configuration selected by the registered multi-dataset
// grid. Author defaults remain the constructor defaults above. See the
// calibration receipt; this is not independent accuracy acceptance.
const aetronOneEuroParameters = OneEuroParameters(minCutoff: 0.25);

class OneEuroFilter {
  OneEuroFilter({
    double frequency = 1,
    this.parameters = const OneEuroParameters(),
  }) : _frequency = frequency {
    if (!frequency.isFinite ||
        frequency <= 0 ||
        !parameters.minCutoff.isFinite ||
        parameters.minCutoff <= 0 ||
        !parameters.beta.isFinite ||
        parameters.beta < 0 ||
        !parameters.dCutoff.isFinite ||
        parameters.dCutoff <= 0) {
      throw ArgumentError(
        'One Euro requires positive frequencies and nonnegative beta',
      );
    }
  }

  final OneEuroParameters parameters;
  double _frequency;
  double? _lastTime, _filtered, _derivative;

  double _alpha(double cutoff) =>
      1 / (1 + (1 / (2 * math.pi * cutoff)) / (1 / _frequency));

  double update(double value, double seconds) {
    if (!value.isFinite ||
        !seconds.isFinite ||
        (_lastTime != null && seconds <= _lastTime!)) {
      throw ArgumentError(
        'One Euro requires finite, strictly ordered observations',
      );
    }
    // Preserve the pinned author's timestamp-zero convention in the scalar port.
    // The GPS adapter uses a positive relative origin for every captured interval.
    if (_lastTime != null && _lastTime != 0 && seconds != 0) {
      _frequency = 1 / (seconds - _lastTime!);
    }
    _lastTime = seconds;
    final dx = _filtered == null ? 0.0 : (value - _filtered!) * _frequency;
    final derivativeAlpha = _alpha(parameters.dCutoff);
    _derivative = _derivative == null
        ? dx
        : derivativeAlpha * dx + (1 - derivativeAlpha) * _derivative!;
    final alpha = _alpha(
      parameters.minCutoff + parameters.beta * _derivative!.abs(),
    );
    _filtered = _filtered == null
        ? value
        : alpha * value + (1 - alpha) * _filtered!;
    return _filtered!;
  }
}

/// Aetron GPS adapter: independent metre axes, causal capture times and resets.
/// One output geometry is suitable for both route display and Haversine edges.
class OneEuroGpsFilter {
  OneEuroGpsFilter(this.parameters);
  static const radiusMeters = 6378137.0;
  final OneEuroParameters parameters;
  OneEuroFilter? _east, _north;
  LatLng? _origin;
  DateTime? _originTime, _lastCapture;
  double? _unwrappedLongitude;

  void reset() {
    _east = _north = null;
    _origin = null;
    _originTime = _lastCapture = null;
    _unwrappedLongitude = null;
  }

  LatLng? update(LatLng point, DateTime capturedAt) {
    if (!point.latitude.isFinite ||
        point.latitude.abs() > 90 ||
        !point.longitude.isFinite ||
        point.longitude.abs() > 180 ||
        (_lastCapture != null && !capturedAt.isAfter(_lastCapture!))) {
      return null;
    }
    // The local East axis is singular exactly at a pole; reanchor there.
    if (_origin?.latitude.abs() == 90) reset();
    if (_origin == null) {
      _origin = point;
      _originTime = capturedAt;
      _east = OneEuroFilter(parameters: parameters);
      _north = OneEuroFilter(parameters: parameters);
    }
    var longitude = point.longitude;
    if (_unwrappedLongitude case final previous?) {
      while (longitude - previous > 180) {
        longitude -= 360;
      }
      while (longitude - previous < -180) {
        longitude += 360;
      }
    }
    _unwrappedLongitude = longitude;
    final origin = _origin!;
    final cosine = math.cos(origin.latitude * math.pi / 180);
    final seconds =
        1 + capturedAt.difference(_originTime!).inMicroseconds / 1e6;
    final east = _east!.update(
      (longitude - origin.longitude) * math.pi / 180 * radiusMeters * cosine,
      seconds,
    );
    final north = _north!.update(
      (point.latitude - origin.latitude) * math.pi / 180 * radiusMeters,
      seconds,
    );
    _lastCapture = capturedAt;
    if (capturedAt == _originTime) return point;
    return LatLng(
      origin.latitude + north / radiusMeters * 180 / math.pi,
      ((origin.longitude +
                  east / (radiusMeters * cosine) * 180 / math.pi +
                  180) %
              360) -
          180,
    );
  }
}
