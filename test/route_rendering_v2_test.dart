import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_cache.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test(
    'live route cache keeps singleton boundaries and detects in-place appends',
    () {
      const first = LatLng(10, 106);
      const second = LatLng(10.0001, 106);
      final segments = <List<LatLng>>[
        [first],
        [second],
      ];
      final cache = MapRouteCache();
      bool refresh(int zoom) => cache.refreshIfChanged(
        showRoute: true,
        rawPoints: const [first, second],
        rawSegments: segments,
        activityType: 'walking',
        zoomBucket: zoom,
      );
      expect(refresh(18), isTrue);
      expect(cache.displaySegments, segments);
      final inferred = cache.resolvePolylines(
        mapType: AppMapType.streets,
        isDark: true,
        useLitePolyline: false,
      );
      expect(inferred, hasLength(2));
      expect(refresh(18), isFalse);
      segments.last.add(const LatLng(10.0002, 106));
      expect(refresh(18), isTrue);
      expect(cache.displaySegments.first, [first]);
      expect(cache.displaySegments.last, segments.last);
      expect(refresh(22), isTrue);
    },
  );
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

  test('a 20m segment gap stays a dashed inference, never a solid edge', () {
    const before = <LatLng>[LatLng(10, 106), LatLng(10.0001, 106)];
    const after = <LatLng>[LatLng(10.00028, 106), LatLng(10.00038, 106)];

    final lines = buildAetronRoutePolylines(
      segments: [before, after],
      mapType: AppMapType.streets,
      isDark: true,
    );

    // Two dashed strokes followed by four Glassline layers per measured segment.
    expect(lines, hasLength(10));
    expect(lines[0].points, [before.last, after.first]);
    expect(lines[1].points, [before.last, after.first]);
    for (final line in lines.skip(2).take(4)) {
      expect(line.points, before);
    }
    for (final line in lines.skip(6)) {
      expect(line.points, after);
    }
  });

  test(
    'singleton is preserved as a gap anchor without a fabricated ribbon',
    () {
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

      expect(lines, hasLength(6));
      expect(lines[0].points, [measured.last, isolated]);
      expect(lines[1].points, [measured.last, isolated]);
      for (final line in lines.skip(2)) {
        expect(line.points, measured);
      }
    },
  );
}
