import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('adaptive GNSS correction rejection cannot publish predicted movement as a measured fix', () {
    final service = GpsSmoothingService.forActivity('Cycling');
    const first = LatLng(10, 106);
    const north = LatLng(10.00018, 106);
    const east = LatLng(10.00018, 106.00018);
    LatLng? previous, displayed;
    GpsSmoothingUpdate apply(LatLng point) {
      final result = service.smoothAcceptedPoint(
        activityType: 'Cycling',
        acceptedPoint: point,
        previousAcceptedPoint: previous,
        previousSmoothedPoint: displayed,
        lastSmoothedRoutePoint: displayed,
        accuracyMeters: 1,
        speedMs: 20,
        timeDeltaSec: 1,
        gpsGapDurationSec: 0,
      );
      previous = point;
      displayed = result.smoothedPoint;
      return result;
    }

    apply(first);
    apply(north);
    final anchor = displayed;
    final rejected = apply(east);
    expect(rejected.isMeasurementApplied, isFalse);
    expect(rejected.smoothedPoint, anchor);
    expect(rejected.shouldAppendRoutePoint, isFalse);
  });
}
