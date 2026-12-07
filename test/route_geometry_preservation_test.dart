import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

LatLng _point(double x, double y) => LatLng(y / 111320, x / 111320);

void main() {
  test('20m cycling right angle is not a spike (old sanitizer deleted it)', () {
    final route = [_point(0, 0), _point(0, 20), _point(20, 20)];
    expect(sanitizeRouteForDisplay(route, activityType: 'cycling'), route);
    expect(refineRouteForSavedDisplay(route, activityType: 'cycling'), route);
  });

  test('U-turn and unclassified spike keep their evidence', () {
    for (final route in [
      [_point(0, 0), _point(0, 20), _point(1, 0)],
      [_point(0, 0), _point(10, 20), _point(20, 0)],
    ]) {
      expect(sanitizeRouteForDisplay(route, activityType: 'cycling'), route);
    }
  });

  test(
    'roundabout and gentle curves are bounded against original geometry',
    () {
      final route = List.generate(
        13,
        (i) => _point(
          22 * math.cos(i * math.pi / 6),
          22 * math.sin(i * math.pi / 6),
        ),
      );
      final out = sanitizeRouteForDisplay(
        route,
        activityType: 'cycling',
        zoom: 22,
      );
      expect(out.first, route.first);
      expect(out.last, route.last);
      expect(out.length, greaterThan(route.length));
      final distance = const Distance(
        roundResult: false,
        calculator: Haversine(),
      );
      // Each original vertex is within the same local geometry budget of a
      // displayed point, not just the reverse direction.
      for (final p in route) {
        expect(
          out.map((q) => distance(p, q)).reduce(math.min),
          lessThanOrEqualTo(2.4),
        );
      }
    },
  );

  test(
    'zoom LOD changes tessellation while preserving anchors and hard turns',
    () {
      final route = [
        _point(0, 0),
        _point(0, 20),
        _point(10, 40),
        _point(30, 50),
        _point(40, 30),
      ];
      final low = sanitizeRouteForDisplay(
        route,
        activityType: 'cycling',
        zoom: 12,
      );
      final high = sanitizeRouteForDisplay(
        route,
        activityType: 'cycling',
        zoom: 22,
      );
      expect(low, route);
      expect(high.length, greaterThan(low.length));
      expect(high.first, low.first);
      expect(high.last, low.last);
      expect(high, contains(route[3]));
    },
  );

  test(
    'cache preserves completed segments and unaffected prefix on append',
    () {
      final cache = RouteDisplayGeometryCache();
      final closed = [_point(0, 0), _point(0, 20)];
      final open = [
        _point(10, 40),
        _point(20, 60),
        _point(40, 70),
        _point(60, 70),
      ];
      List<List<LatLng>> update(List<LatLng> segment) => cache.update(
        routePoints: [],
        routeSegments: [closed, segment],
        activityType: 'cycling',
        zoom: 22,
      );
      final old = update(open);
      final extended = [...open, _point(70, 80)];
      final next = update(extended);
      expect(identical(old.first, next.first), isTrue);
      expect(
        next.last,
        sanitizeRouteForDisplay(extended, activityType: 'cycling', zoom: 22),
      );
      expect(
        next.last.take(old.last.length - 1),
        old.last.take(old.last.length - 1),
      );
      expect(open.length, 4);
      expect(update(extended), next);
      expect(update(open).last, old.last); // truncation/recovery
    },
  );
}
