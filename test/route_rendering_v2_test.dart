import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('viewport culling retains crossings, margins and wrapped geometry', () {
    final viewport = LatLngBounds(const LatLng(10, 106), const LatLng(11, 107));
    LatLngBounds bounds(LatLng a, LatLng b) => LatLngBounds(a, b);
    expect(
      routePolylineMayBeVisible(
        bounds(const LatLng(9, 106.5), const LatLng(12, 106.5)),
        viewport,
      ),
      isTrue,
    );
    expect(
      routePolylineMayBeVisible(
        bounds(const LatLng(10, 107.1), const LatLng(11, 107.1)),
        viewport,
      ),
      isTrue,
    );
    expect(
      routePolylineMayBeVisible(
        bounds(const LatLng(10, 108), const LatLng(11, 108)),
        viewport,
      ),
      isFalse,
    );
    expect(
      routePolylineMayBeVisible(
        bounds(const LatLng(10, -179), const LatLng(11, 179)),
        viewport,
      ),
      isTrue,
    );
  });

  test('a 20m segment gap joins the same continuous solid ribbon', () {
    const before = <LatLng>[LatLng(10, 106), LatLng(10.0001, 106)];
    const after = <LatLng>[LatLng(10.00028, 106), LatLng(10.00038, 106)];

    final lines = buildAetronRoutePolylines(
      segments: [before, after],
      mapType: AppMapType.streets,
      isDark: true,
    );

    expect(lines, hasLength(4));
    for (final line in lines) {
      expect(line.pattern.segments, isNull);
      expect(line.points, [...before, ...after]);
    }
  });

  test('a sequential singleton extends the solid display ribbon', () {
    const measured = <LatLng>[LatLng(10, 106), LatLng(10.0001, 106)];
    const isolated = LatLng(10.00028, 106);
    final lines = buildAetronRoutePolylines(
      segments: [
        measured,
        [isolated],
      ],
      mapType: AppMapType.streets,
      isDark: true,
    );

    expect(lines, hasLength(4));
    for (final line in lines) {
      expect(line.pattern.segments, isNull);
      expect(line.points, [...measured, isolated]);
    }
  });
}
