import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_route_cache.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_anchor_markers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_markers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _mapHost(Widget map) => ProviderScope(
  child: MaterialApp(
    theme: KineticTheme.lightTheme,
    home: Scaffold(body: map),
  ),
);

void _expectNoIntermediateMarkers(WidgetTester tester) {
  expect(find.byKey(const ValueKey('route-observation-dot')), findsNothing);
  expect(
    find.byKey(const ValueKey('live-route-observation-dot')),
    findsNothing,
  );
  expect(
    find.byWidgetPredicate(
      (widget) => const {
        '_RouteObservationDot',
        'MapRouteObservationMarker',
        'MapGpsGapAnchorMarker',
      }.contains(widget.runtimeType.toString()),
    ),
    findsNothing,
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'recap GPS gaps and singleton points show exactly two endpoints',
    (tester) async {
      const segments = <List<LatLng>>[
        [LatLng(10, 106), LatLng(10.0001, 106)],
        [LatLng(10.03, 106)],
        [LatLng(10.06, 106), LatLng(10.0601, 106)],
      ];
      await tester.pumpWidget(
        _mapHost(
          const WorkoutRoutePreviewMap(
            routePoints: [],
            routeSegments: segments,
            activityType: 'walking',
            showMapTiles: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final markers = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers;
      expect(markers, hasLength(2));
      expect(markers.map((marker) => marker.point), [
        segments.first.first,
        segments.last.last,
      ]);
      expect(
        markers.map((marker) => marker.child.runtimeType.toString()),
        everyElement('_RouteAnchorOrb'),
      );
      expect(find.byKey(const ValueKey('route-start-anchor')), findsOneWidget);
      expect(find.byKey(const ValueKey('route-end-anchor')), findsOneWidget);
      _expectNoIntermediateMarkers(tester);
      expect(find.byType(AetronRoutePolylineLayer), findsOneWidget);
      final lines = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(lines.polylines, isNotEmpty);
      // Large GPS outages remain disconnected, without invented bridging lines.
      for (final line in lines.polylines) {
        expect(line.pattern.segments, isNull);
        expect(
          line.points,
          anyOf(equals(segments.first), equals(segments.last)),
        );
      }
    },
  );

  testWidgets('recap singleton shows only Start and no fabricated line', (
    tester,
  ) async {
    const point = LatLng(10, 106);
    await tester.pumpWidget(
      _mapHost(
        const WorkoutRoutePreviewMap(
          routePoints: [point],
          activityType: 'walking',
          showMapTiles: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final markers = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers;
    expect(markers, hasLength(1));
    expect(markers.single.point, point);
    expect(markers.single.child.runtimeType.toString(), '_RouteAnchorOrb');
    expect(find.byKey(const ValueKey('route-start-anchor')), findsOneWidget);
    expect(find.byKey(const ValueKey('route-end-anchor')), findsNothing);
    _expectNoIntermediateMarkers(tester);
    expect(
      tester.widget<PolylineLayer>(find.byType(PolylineLayer)).polylines,
      isEmpty,
    );
  });

  testWidgets('live GPS gaps and singleton segments keep only Start and user', (
    tester,
  ) async {
    const start = LatLng(10, 106);
    const current = LatLng(10.0006, 106);
    const segments = <List<LatLng>>[
      [start, LatLng(10.0001, 106)],
      [LatLng(10.0003, 106)],
      [LatLng(10.0005, 106), current],
    ];
    await tester.pumpWidget(
      _mapHost(
        const TrackingMapWidget(
          routePoints: [],
          routeSegments: segments,
          activityType: 'walking',
          currentLocation: current,
          gpsGapMarker: LatLng(10.0003, 106),
          isGpsSignalWeak: true,
          showMapTiles: false,
          showControls: false,
          enableTilt: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final markers = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers;
    expect(markers, hasLength(2));
    expect(markers.first.point, start);
    expect(markers.first.child, isA<MapStartAnchorMarker>());
    expect(markers.last.point, current);
    expect(find.byType(MapUserAvatarMarker), findsOneWidget);
    _expectNoIntermediateMarkers(tester);
    final routeLayer = tester.widget<AetronRoutePolylineLayer>(
      find.byType(AetronRoutePolylineLayer),
    );
    expect(routeLayer.routeSegments, segments);
    expect(
      tester.widget<PolylineLayer>(find.byType(PolylineLayer)).polylines,
      isNotEmpty,
    );
  });

  testWidgets(
    'live singleton still has a Start anchor beside the user marker',
    (tester) async {
      const point = LatLng(10, 106);
      await tester.pumpWidget(
        _mapHost(
          const TrackingMapWidget(
            routePoints: [point],
            activityType: 'walking',
            currentLocation: point,
            showMapTiles: false,
            showControls: false,
            enableTilt: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final markers = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers;
      expect(markers, hasLength(2));
      expect(markers.first.point, point);
      expect(markers.first.child, isA<MapStartAnchorMarker>());
      expect(find.byType(MapUserAvatarMarker), findsOneWidget);
      _expectNoIntermediateMarkers(tester);
      expect(
        tester.widget<PolylineLayer>(find.byType(PolylineLayer)).polylines,
        isEmpty,
      );
    },
  );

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
