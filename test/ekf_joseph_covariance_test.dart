import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  for (final withSpeedAndHeading in [false, true]) {
    test(
      'heading EKF retains measured position uncertainty '
      'when gain rounds to one (full update: $withSpeedAndHeading)',
      () {
        const origin = LatLng(10.77, 106.70);
        final filter = ExtendedKalmanFilter(
          processPosStd: 1e9,
          processSpeedStd: 1e9,
          enableGnssCorrection: false,
        )..init(initialPoint: origin);

        // The prior position variance is about 1e18 m². At that scale
        // Float64 rounds P + R to P. Joseph form still retains K R Kᵀ.
        final estimate = filter.update(
          measurementPoint: origin,
          accuracyMeters: 1.5,
          timeDeltaSec: 1,
          speedMs: withSpeedAndHeading ? 2 : null,
          headingDeg: withSpeedAndHeading ? 90 : null,
        );
        expect(estimate.isMeasurementApplied, isTrue);
        expect(estimate.position.latitude, closeTo(origin.latitude, 0.0001));
        expect(estimate.position.longitude, closeTo(origin.longitude, 0.0001));
        expect(estimate.positionVariance, closeTo(2.25, 1e-9));
      },
    );
  }
}
