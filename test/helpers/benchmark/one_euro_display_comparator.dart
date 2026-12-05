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
// Fixed constructor-default branch only: mincutoff=1, beta=0, dcutoff=1.
// Benchmark comparator, not an active GNSS estimator.
import 'dart:math' as math;

class OneEuroDefaultComparator {
  OneEuroDefaultComparator(this.frequency);
  double frequency;
  double? _lastTime, _x, _dx;

  double update(double value, double timestamp) {
    final last = _lastTime;
    if (last != null && last != 0 && timestamp != 0 && timestamp > last) {
      frequency = 1 / (timestamp - last);
    }
    _lastTime = timestamp;
    final alpha = 1 / (1 + (1 / (2 * math.pi)) / (1 / frequency));
    final dx = _x == null ? 0.0 : (value - _x!) * frequency;
    _dx = _dx == null ? dx : alpha * dx + (1 - alpha) * _dx!;
    // beta=0: the smoothed derivative cannot change the 1 Hz cutoff.
    _x = _x == null ? value : alpha * value + (1 - alpha) * _x!;
    return _x!;
  }
}

// Aetron component adapter: two independent scalar default branches. This
// post-filters the already held marker, never measurement distance/stillness.
// Reset boundaries and admitted-epoch support come from the existing service.
class OneEuroMarkerComparator {
  OneEuroDefaultComparator? _lat, _lon;
  double? _unwrappedLongitude;

  (double, double) update(
    double latitude,
    double longitude,
    double seconds, {
    required bool reset,
  }) {
    if (reset || _lat == null) {
      _lat = OneEuroDefaultComparator(1);
      _lon = OneEuroDefaultComparator(1);
      _unwrappedLongitude = null;
    }
    final previous = _unwrappedLongitude;
    if (previous != null) {
      while (longitude - previous > 180) {
        longitude -= 360;
      }
      while (longitude - previous < -180) {
        longitude += 360;
      }
    }
    _unwrappedLongitude = longitude;
    // Positive time origin preserves all intervals and avoids author Python's
    // false-y timestamp zero; first output is identity regardless of bootstrap.
    return (
      _lat!.update(latitude, seconds + 1),
      ((_lon!.update(longitude, seconds + 1) + 180) % 360) - 180,
    );
  }
}
