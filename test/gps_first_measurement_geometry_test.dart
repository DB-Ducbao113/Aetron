import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_measurement_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test(
    'display mutation cannot move measurement bearing or filtered anchors',
    () {
      final display = [const LatLng(0, 0), const LatLng(.00001, 0)];
      final geometry = RecordGpsMeasurementGeometry();
      final measurement = geometry.forSession(
        session: 'one',
        existingPoints: display,
        displayed: display.last,
        lastSmoothed: display.last,
      );
      display.add(const LatLng(.00002, 0));
      display.removeAt(0);
      geometry.forSession(
        session: 'one',
        existingPoints: display,
        displayed: display.last,
        lastSmoothed: display.last,
      );
      expect(measurement, [const LatLng(0, 0), const LatLng(.00001, 0)]);
      expect(geometry.displayedPoint, const LatLng(.00001, 0));
      expect(geometry.lastSmoothedPoint, const LatLng(.00001, 0));
    },
  );
  test(
    'measurement recovery anchor clears old bearing and session resets custody',
    () {
      final geometry = RecordGpsMeasurementGeometry();
      geometry.forSession(
        session: 'one',
        existingPoints: [const LatLng(0, 0)],
        displayed: const LatLng(0, 0),
        lastSmoothed: const LatLng(0, 0),
      );
      geometry.accept(
        point: const LatLng(.00001, 0),
        displayed: const LatLng(.00001, 0),
        breakRoute: false,
        appendSmoothed: true,
      );
      geometry.accept(
        point: const LatLng(0, .00001),
        displayed: const LatLng(0, .00001),
        breakRoute: true,
        appendSmoothed: true,
      );
      expect(
        geometry.forSession(
          session: 'one',
          existingPoints: [],
          displayed: null,
          lastSmoothed: null,
        ),
        [const LatLng(0, .00001)],
      );
      expect(
        geometry.forSession(
          session: 'two',
          existingPoints: [],
          displayed: null,
          lastSmoothed: null,
        ),
        isEmpty,
      );
      expect(geometry.displayedPoint, isNull);
      expect(geometry.lastSmoothedPoint, isNull);
    },
  );
  test(
    'held filtered endpoint keeps its capture time until measured movement',
    () {
      final geometry = RecordGpsMeasurementGeometry();
      final origin = DateTime.utc(2026);
      geometry.forSession(
        session: 'held',
        existingPoints: [const LatLng(0, 0)],
        displayed: const LatLng(0, 0),
        lastSmoothed: const LatLng(0, 0),
        capturedAt: origin,
      );
      geometry.accept(
        point: const LatLng(.00001, 0),
        displayed: const LatLng(0, 0),
        breakRoute: false,
        appendSmoothed: false,
        capturedAt: origin.add(const Duration(seconds: 1)),
        holdDistanceCapture: true,
      );
      expect(geometry.distanceCapture, origin);
      geometry.accept(
        point: const LatLng(.00002, 0),
        displayed: const LatLng(.00002, 0),
        breakRoute: false,
        appendSmoothed: true,
        capturedAt: origin.add(const Duration(seconds: 2)),
      );
      expect(geometry.distanceCapture, origin.add(const Duration(seconds: 2)));
    },
  );
}
