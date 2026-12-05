import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test(
    'explicit historical One Euro comparator matches the official adapter',
    () {
      for (final mode in ['Walking', 'Running', 'Cycling']) {
        final service = GpsSmoothingService(
          algorithm: GpsFilterAlgorithm.oneEuro,
          enableGnssCorrection: false,
          enableShadowMode: false,
        );
        expect(service.algorithmName, 'one_euro_m025_b0_d1');
        final reference = OneEuroGpsFilter(
          const OneEuroParameters(minCutoff: .25),
        );
        final origin = DateTime.utc(2026, 12, 5);
        LatLng? raw, filtered;
        var previousUs = 0;
        for (final (us, point) in [
          (0, const LatLng(10, 106)),
          (1300000, const LatLng(10.00004, 106.00003)),
          (2100000, const LatLng(10.00008, 106.0001)),
        ]) {
          final result = service.smoothAcceptedPoint(
            activityType: mode,
            acceptedPoint: point,
            previousAcceptedPoint: raw,
            previousSmoothedPoint: filtered,
            lastSmoothedRoutePoint: filtered,
            accuracyMeters: 4,
            speedMs: 8,
            timeDeltaSec: (us - previousUs) / 1e6,
            gpsGapDurationSec: 0,
          );
          final expected = reference.update(
            point,
            origin.add(Duration(microseconds: us)),
          )!;
          expect(
            result.smoothedPoint.latitude,
            closeTo(expected.latitude, 1e-11),
          );
          expect(
            result.smoothedPoint.longitude,
            closeTo(expected.longitude, 1e-11),
          );
          raw = point;
          filtered = result.smoothedPoint;
          previousUs = us;
        }
        final reanchor = service.smoothAcceptedPoint(
          activityType: mode,
          acceptedPoint: const LatLng(11, 107),
          previousAcceptedPoint: raw,
          previousSmoothedPoint: filtered,
          lastSmoothedRoutePoint: filtered,
          accuracyMeters: 4,
          speedMs: 8,
          timeDeltaSec: 30,
          gpsGapDurationSec: 30,
        );
        expect(reanchor.smoothedPoint, const LatLng(11, 107));
      }
    },
  );
}
