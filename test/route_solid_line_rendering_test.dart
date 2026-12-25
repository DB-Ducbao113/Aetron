import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_recent_activity_card.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_route_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_route_recap.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _segments = <List<LatLng>>[
  [LatLng(10, 106)],
  [LatLng(10.0001, 106)],
  [LatLng(10.0002, 106), LatLng(10.0003, 106), LatLng(10.0004, 106)],
];
final _points = _segments.expand((segment) => segment).toList();

void _expectSolid(List<Polyline> lines) {
  expect(lines, isNotEmpty);
  for (final line in lines) {
    expect(
      line.pattern.segments,
      isNull,
      reason: 'Every route stroke is solid',
    );
    expect(line.pattern.spacingFactor, isNull, reason: 'No dotted strokes');
  }
}

void _expectNoDots(WidgetTester tester) {
  for (final key in ['route-observation-dot', 'live-route-observation-dot']) {
    expect(find.byKey(ValueKey(key)), findsNothing);
  }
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

  test('singleton prefixes and sequential gaps form one solid ribbon', () {
    for (final mapType in AppMapType.values) {
      for (final dark in [false, true]) {
        for (final lite in [false, true]) {
          final lines = buildAetronRoutePolylines(
            segments: _segments,
            mapType: mapType,
            isDark: dark,
            lite: lite,
          );
          _expectSolid(lines);
          expect(lines, hasLength(lite ? 2 : 4));
          for (final line in lines) {
            expect(line.points, _points);
          }
        }
      }
    }
  });

  test('sub-half-metre singleton gaps remain visible and connected', () {
    const points = [LatLng(10, 106), LatLng(10.000001, 106)];
    final lines = buildAetronRoutePolylines(
      segments: [
        for (final point in points) [point],
      ],
      mapType: AppMapType.streets,
      isDark: false,
    );
    _expectSolid(lines);
    for (final line in lines) {
      expect(line.points, points);
    }
  });

  test('invalid points and adjacent duplicates cannot corrupt the ribbon', () {
    final input = <List<LatLng>>[
      const [LatLng(double.nan, 106), LatLng(10, double.infinity)],
      const [LatLng(91, 106), LatLng(10, 181)],
      [_points.first, _points.first],
      const [],
      [_points[1]],
      _points.skip(2).toList(),
    ];
    final sizes = input.map((segment) => segment.length).toList();
    final lines = buildAetronRoutePolylines(
      segments: input,
      mapType: AppMapType.streets,
      isDark: true,
    );
    _expectSolid(lines);
    for (final line in lines) {
      expect(line.points, _points);
    }
    expect(input.map((segment) => segment.length), sizes);
    expect(input[2], [_points.first, _points.first]);
  });

  test(
    'cross-city jumps break safely, including inside a legacy flat route',
    () {
      const before = [LatLng(10, 106), LatLng(10.0001, 106)];
      const after = [LatLng(11, 107), LatLng(11.0001, 107)];
      for (final input in [
        [before, after],
        [
          [...before, ...after],
        ],
      ]) {
        final lines = buildAetronRoutePolylines(
          segments: input,
          mapType: AppMapType.streets,
          isDark: false,
        );
        _expectSolid(lines);
        expect(lines, hasLength(8));
        for (final line in lines) {
          expect(line.points, anyOf(equals(before), equals(after)));
        }
      }
    },
  );

  test('empty, invalid-only and duplicate-only routes have no line', () {
    for (final input in <List<List<LatLng>>>[
      [],
      [const []],
      [
        const [LatLng(double.nan, 106)],
      ],
      [
        [_points.first],
        [_points.first],
      ],
    ]) {
      expect(
        buildAetronRoutePolylines(
          segments: input,
          mapType: AppMapType.streets,
          isDark: false,
        ),
        isEmpty,
      );
    }
  });

  test(
    'the display gap limit rejects large edges and guards invalid limits',
    () {
      const a = LatLng(10, 106);
      const b = LatLng(10.0001, 106);
      for (final budget in [double.nan, double.infinity, -1.0, 2000.0]) {
        final lines = buildAetronRoutePolylines(
          segments: const [
            [a],
            [b],
          ],
          mapType: AppMapType.streets,
          isDark: false,
          maxBridgeMeters: budget,
          coreWidth: double.nan,
        );
        _expectSolid(lines);
        expect(lines, hasLength(4));
        expect(lines.every((line) => line.strokeWidth.isFinite), isTrue);
      }
      for (final budget in [0.0, 1.0]) {
        expect(
          buildAetronRoutePolylines(
            segments: const [
              [a],
              [b],
            ],
            mapType: AppMapType.streets,
            isDark: false,
            maxBridgeMeters: budget,
          ),
          isEmpty,
        );
      }
      const distance = Distance(roundResult: false);
      for (final metres in [1999.0, 2001.0]) {
        final lines = buildAetronRoutePolylines(
          segments: [
            [a],
            [distance.offset(a, metres, 0)],
          ],
          mapType: AppMapType.streets,
          isDark: false,
        );
        expect(lines, hasLength(metres < 2000 ? 4 : 0));
      }
    },
  );

  testWidgets('a saved single fix shows only Start and no line', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const Scaffold(
            body: WorkoutRoutePreviewMap(
              icon: Icons.directions_walk,
              accentColor: Colors.blue,
              glowColor: Colors.blue,
              highlightColor: Colors.blue,
              startColor: Colors.green,
              endColor: Colors.red,
              routePoints: [LatLng(10, 106)],
              activityType: 'walking',
              showMapTiles: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final markers = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers;
    expect(markers, hasLength(1));
    expect(markers.single.child.key, const ValueKey('route-start'));
    for (final layer in tester.widgetList<PolylineLayer>(
      find.byType(PolylineLayer),
    )) {
      expect(layer.polylines, isEmpty);
    }
    _expectNoDots(tester);
  });
  final consumers = <String, Widget>{
    'saved preview': const WorkoutRoutePreviewMap(
      icon: Icons.directions_walk,
      accentColor: Colors.blue,
      glowColor: Colors.blue,
      highlightColor: Colors.blue,
      startColor: Colors.green,
      endColor: Colors.red,
      routePoints: [],
      routeSegments: _segments,
      activityType: 'walking',
      showMapTiles: false,
    ),
    'Details card': const KineticDetailsRouteCard(
      routePoints: [],
      routeSegments: _segments,
      activityType: 'walking',
      currentLang: AppLanguage.vi,
      showMapTiles: false,
    ),
    'Summary recap': const KineticSummaryRouteRecap(
      showMapTiles: false,
      routePoints: [],
      routeSegments: _segments,
      activityType: 'walking',
      currentLang: AppLanguage.vi,
    ),
    'full-screen route': const WorkoutRouteFullMapScreen(
      routePoints: [],
      routeSegments: _segments,
      activityType: 'walking',
      currentLang: AppLanguage.vi,
      showMapTiles: false,
    ),
    'live Record': TrackingMapWidget(
      routePoints: const [],
      routeSegments: _segments,
      activityType: 'walking',
      currentLocation: _points.last,
      gpsGapMarker: _points[1],
      isGpsSignalWeak: true,
      showMapTiles: false,
      showControls: false,
      enableTilt: false,
    ),
  };
  for (final consumer in consumers.entries) {
    testWidgets(
      '${consumer.key} renders a solid route and exactly two endpoints',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: KineticTheme.lightTheme,
              home: Scaffold(body: consumer.value),
            ),
          ),
        );
        // The live endpoint animates continuously.
        await tester.pump(const Duration(milliseconds: 300));
        final lines = tester
            .widget<PolylineLayer>(find.byType(PolylineLayer))
            .polylines;
        _expectSolid(lines);
        for (final line in lines) {
          expect(line.points, _points);
        }
        final markers = tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers;
        expect(markers, hasLength(2));
        expect(markers.first.point, _points.first);
        expect(markers.last.point, _points.last);
        _expectNoDots(tester);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Home thumbnail renders a solid route and exactly two endpoints',
    (tester) async {
      final now = DateTime(2026, 12, 15);
      final workout = WorkoutSession(
        id: 'route-solid-home',
        userId: 'route-test',
        activityType: 'walking',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 1)),
        durationSec: 60,
        distanceKm: 0.1,
        steps: 100,
        avgSpeedKmh: 6,
        caloriesKcal: 4,
        mode: 'outdoor',
        createdAt: now,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutRoutePresentationProvider(workout.id).overrideWith(
              (ref) async => WorkoutRoutePresentation(
                routePoints: _points,
                routeSegments: _segments,
                source: 'filtered',
                matchStatus: 'not_requested',
              ),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Scaffold(
              body: KineticRecentActivityCard(
                workouts: [workout],
                useMetricUnits: true,
                isVi: true,
                showMapTiles: false,
                onSeeAllTap: () {},
                onStartFirstWorkoutTap: () {},
                onWorkoutTap: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final lines = tester
          .widget<PolylineLayer>(find.byType(PolylineLayer))
          .polylines;
      _expectSolid(lines);
      for (final line in lines) {
        expect(line.points, _points);
      }
      final markers = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers;
      expect(markers, hasLength(2));
      expect(markers.map((marker) => marker.point), [
        _points.first,
        _points.last,
      ]);
      _expectNoDots(tester);
      expect(tester.takeException(), isNull);
    },
  );
}
