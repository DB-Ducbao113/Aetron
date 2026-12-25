import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_map_controls.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_markers.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import "package:fitness_exercise_application/core/services/compass_heading_service.dart";
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Locations extends LocationTrackingService {
  @override
  Stream<Position> get positionStream => const Stream.empty();
}

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  Future<void> drainLocalWrites() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Session extends WorkoutSessionNotifier {
  _Session(super.ref);
  @override
  void terminateForAuthChange() {}

  void display(
    RecordingState status, {
    bool stationary = false,
    String source = 'gps',
  }) {
    state = state.copyWith(
      status: status,
      isStationaryByGps: stationary,
      recordingSource: source,
    );
  }
}

double _angle(WidgetTester tester, String key) {
  final t = tester.widget<Transform>(find.byKey(Key(key)));
  return math.atan2(t.transform.entry(1, 0), t.transform.entry(0, 0));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'qa-placeholder',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  test('tilt compensation retains azimuth under pitch and roll', () {
    // Rotate both measured vectors into a phone pitched 60 degrees.
    expect(
      tiltCompensatedCompassHeading(
        gravity: [0, 8.4957, 4.905],
        magnetic: [0, .5, -.866],
      ),
      closeTo(0, .01),
    );
    expect(
      tiltCompensatedCompassHeading(
        gravity: [0, 8.4957, 4.905],
        magnetic: [-1, 0, 0],
      ),
      closeTo(90, .01),
    );
    expect(
      tiltCompensatedCompassHeading(
        gravity: [8.4957, 0, 4.905],
        magnetic: [0, 1, 0],
      ),
      closeTo(0, .01),
    );
  });
  test('invalid and degenerate compass vectors do not invent a heading', () {
    for (final g in <List<double>>[
      [0.0, 0, 0],
      [double.nan, 0, 1],
      [0.0, 0],
    ]) {
      expect(
        tiltCompensatedCompassHeading(gravity: g, magnetic: [0, 1, 0]),
        isNull,
      );
    }
    expect(
      tiltCompensatedCompassHeading(gravity: [0, 0, 1], magnetic: [0, 0, 1]),
      isNull,
    );
    expect(
      tiltCompensatedCompassHeading(gravity: [0, 1, 0], magnetic: [1, 0, 0]),
      isNull,
    );
    final smoother = CompassHeadingSmoother(alpha: .5);
    expect(smoother.add(double.nan), isNull);
    expect(smoother.add(2), 2);
    expect(smoother.add(358), 0);
    expect(smoother.add(-1), 0);
    expect(shortestCompassDelta(359, 1), 2);
    expect(shortestCompassDelta(1, 359), -2);
  });

  test(
    'native heading is primary, lazy and canceled with its listener',
    () async {
      var nativeStarts = 0;
      var nativeStops = 0;
      var fallbackStarts = 0;
      final native = StreamController<double>(
        onListen: () => nativeStarts++,
        onCancel: () => nativeStops++,
      );
      final service = CompassHeadingService(
        useNativeHeading: true,
        nativeHeadings: () => native.stream,
        accelerometer: () {
          fallbackStarts++;
          return const Stream.empty();
        },
        magnetometer: () => const Stream.empty(),
      );
      final stream = service.watchHeading();
      expect(nativeStarts, 0);
      final values = <double>[];
      final sub = stream.listen(values.add);
      await Future<void>.delayed(Duration.zero);
      native.add(359);
      native.add(1);
      native.add(double.nan);
      native.add(-1);
      await Future<void>.delayed(Duration.zero);
      expect(values, [359, 359.5]);
      expect(fallbackStarts, 0);
      await sub.cancel();
      expect(nativeStops, 1);
      expect(fallbackStarts, 0);
      await native.close();
    },
  );

  test(
    'native failure falls back to sensors and cancels both subscriptions',
    () async {
      var stops = 0;
      final accelerometer = StreamController<AccelerometerEvent>(
        onCancel: () => stops++,
      );
      final magnetometer = StreamController<MagnetometerEvent>(
        onCancel: () => stops++,
      );
      final service = CompassHeadingService(
        useNativeHeading: true,
        nativeHeadings: () => Stream.error(StateError('unavailable')),
        accelerometer: () => accelerometer.stream,
        magnetometer: () => magnetometer.stream,
      );
      final values = <double>[];
      final sub = service.watchHeading().listen(values.add);
      await Future<void>.delayed(Duration.zero);
      accelerometer.add(AccelerometerEvent(0, 0, 9.81, DateTime(2026)));
      magnetometer.add(MagnetometerEvent(0, 1, 0, DateTime(2026)));
      await Future<void>.delayed(Duration.zero);
      expect(values, [0]);
      accelerometer.addError(StateError('sensor lost'));
      magnetometer.addError(StateError('sensor lost'));
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(stops, 2);
      await accelerometer.close();
      await magnetometer.close();
    },
  );

  test(
    'missing platform sensors and synchronous failures are harmless',
    () async {
      final service = CompassHeadingService(
        useNativeHeading: false,
        accelerometer: () => throw UnsupportedError('absent'),
        magnetometer: () => throw UnsupportedError('absent'),
      );
      final sub = service.watchHeading().listen(
        (_) => fail('no heading expected'),
      );
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
    },
  );

  test('GPS course is preferred only for fresh reliable outdoor movement', () {
    final now = DateTime(2026, 12, 15);
    Position fix({
      double speed = 1.2,
      double accuracy = 45,
      double heading = 450,
      int ageMs = 6000,
    }) => Position(
      latitude: 10,
      longitude: 106,
      timestamp: now.subtract(Duration(milliseconds: ageMs)),
      accuracy: 4,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: heading,
      headingAccuracy: accuracy,
      speed: speed,
      speedAccuracy: .1,
    );
    double? resolve({
      Position? position,
      RecordingState status = RecordingState.active,
      String source = 'gps',
      bool stationary = false,
      bool weak = false,
      double? device = 33,
    }) => resolveRecordMapHeading(
      position: position,
      status: status,
      recordingSource: source,
      isStationary: stationary,
      isGpsSignalWeak: weak,
      now: now,
      deviceHeadingDegrees: device,
    );
    expect(resolve(position: fix()), 90);
    expect(resolve(position: fix(heading: 0)), 0);
    expect(resolve(position: null), 33);
    for (final status in RecordingState.values.where(
      (s) => s != RecordingState.active,
    )) {
      expect(resolve(position: fix(), status: status), 33);
    }
    expect(resolve(position: fix(), stationary: true), 33);
    expect(resolve(position: fix(), source: 'steps'), 33);
    expect(resolve(position: fix(), weak: true), 33);
    for (final position in [
      fix(speed: 1.199),
      fix(speed: 0),
      fix(speed: double.nan),
      fix(accuracy: -1),
      fix(accuracy: 45.001),
      fix(accuracy: double.nan),
      fix(ageMs: 6001),
      fix(ageMs: -6001),
      fix(heading: -1),
      fix(heading: double.nan),
    ]) {
      expect(resolve(position: position), 33);
    }
    expect(resolve(position: null, device: double.nan), isNull);
    expect(resolve(position: null, device: -1), isNull);
    expect(resolve(position: null, device: 360), 0);
  });

  testWidgets('two-finger twist rotates the pre-record map and compass', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final first = await tester.startGesture(const Offset(200, 180), pointer: 1);
    final second = await tester.startGesture(
      const Offset(280, 180),
      pointer: 2,
    );
    await first.moveTo(const Offset(210, 150));
    await second.moveTo(const Offset(270, 210));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump();
    expect(map.mapController!.camera.rotation.abs(), greaterThan(10));
    expect(_angle(tester, 'compass-north-dial').abs(), greaterThan(.1));
    await tester.tap(find.byKey(const Key('record-direction-compass')));
    await tester.pumpAndSettle();
    expect(map.mapController!.camera.rotation, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'inactive retained Record tab releases its heading subscription',
    (tester) async {
      var starts = 0;
      var stops = 0;
      final headings = StreamController<double>.broadcast(
        onListen: () => starts++,
        onCancel: () => stops++,
      );
      final active = ValueNotifier(true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            compassHeadingServiceProvider.overrideWithValue(
              CompassHeadingService(
                useNativeHeading: true,
                nativeHeadings: () => headings.stream,
                accelerometer: () => const Stream.empty(),
                magnetometer: () => const Stream.empty(),
              ),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: ValueListenableBuilder<bool>(
              valueListenable: active,
              builder: (context, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
              child: const ActivityScreen(showMapTiles: false),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(starts, 1);
      headings.add(45);
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<TrackingMapWidget>(find.byType(TrackingMapWidget))
            .headingDegrees,
        45,
      );
      active.value = false;
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<TrackingMapWidget>(find.byType(TrackingMapWidget))
            .headingDegrees,
        isNull,
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(stops, 1);
      active.value = true;
      await tester.pump();
      await tester.pump();
      expect(starts, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 1));
      expect(stops, 2);
      active.dispose();
      unawaited(headings.close());
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(1200, 800),
  ]) {
    testWidgets('pre-record live heading rotation and North reset at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final headings = StreamController<double>();
      final container = ProviderContainer(
        overrides: [
          compassHeadingStreamProvider.overrideWith((ref) => headings.stream),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const ActivityScreen(showMapTiles: false),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('record-direction-compass')), findsOneWidget);
      headings.add(40);
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<TrackingMapWidget>(find.byType(TrackingMapWidget))
            .headingDegrees,
        40,
      );
      expect(
        _angle(tester, 'compass-direction-pointer'),
        closeTo(40 * math.pi / 180, .001),
      );
      headings.add(90);
      await tester.pump();
      await tester.pump();
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(
        InteractiveFlag.hasFlag(
          map.options.interactionOptions.flags,
          InteractiveFlag.rotate,
        ),
        isTrue,
      );
      map.mapController!.rotate(60);
      await tester.pump();
      expect(_angle(tester, 'compass-north-dial'), closeTo(math.pi / 3, .001));
      expect(
        _angle(tester, 'compass-direction-pointer'),
        closeTo(150 * math.pi / 180, .001),
      );
      final compassRect = tester.getRect(
        find.byKey(const Key('record-direction-compass')),
      );
      final sheet = find.byType(
        ActivityMapControls,
      ); // Controls stay separate from the start sheet.
      expect(sheet, findsOneWidget);
      expect(compassRect.top, greaterThanOrEqualTo(0));
      expect(compassRect.bottom, lessThanOrEqualTo(size.height));
      await tester.tap(find.byKey(const Key('record-direction-compass')));
      await tester.pumpAndSettle();
      expect(map.mapController!.camera.rotation, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      unawaited(headings.close());
    });
  }

  testWidgets(
    'record map keeps device direction for preparing active paused stationary indoor',
    (tester) async {
      final headings = StreamController<double>();
      late _Session session;
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('compass-test-owner'),
          currentAvatarDisplayProvider.overrideWithValue(
            const AvatarDisplayState(),
          ),
          locationTrackingServiceProvider.overrideWithValue(_Locations()),
          workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
          workoutSessionProvider.overrideWith((ref) => session = _Session(ref)),
          compassHeadingStreamProvider.overrideWith((ref) => headings.stream),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Scaffold(
              body: RecordMapLayer(
                activityType: 'walking',
                currentLang: AppLanguage.en,
                topControlOffset: 24,
                showMapTiles: false,
                onTileErrorChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      headings.add(72);
      await tester.pump();
      await tester.pump();
      for (final status in [
        RecordingState.idle,
        RecordingState.initializing,
        RecordingState.active,
        RecordingState.paused,
      ]) {
        session.display(status);
        await tester.pump();
        expect(
          find.byKey(const Key('record-direction-compass')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<TrackingMapWidget>(find.byType(TrackingMapWidget))
              .headingDegrees,
          72,
        );
      }
      session.display(RecordingState.active, stationary: true);
      await tester.pump();
      expect(
        tester
            .widget<MapDirectionCompass>(find.byType(MapDirectionCompass))
            .headingDegrees,
        72,
      );
      session.display(RecordingState.active, source: 'steps');
      await tester.pump();
      expect(
        tester
            .widget<MapDirectionCompass>(find.byType(MapDirectionCompass))
            .headingDegrees,
        72,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      unawaited(headings.close());
    },
  );

  testWidgets(
    'marker remains upright and its pointer follows geographic heading on rotated map',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const Scaffold(
              body: TrackingMapWidget(
                routePoints: [],
                activityType: 'walking',
                initialPosition: LatLng(10, 106),
                headingDegrees: 90,
                showMapTiles: false,
                enableTilt: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      map.mapController!.rotate(30);
      await tester.pump();
      final marker = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers
          .single;
      expect(marker.rotate, isTrue);
      expect(
        tester
            .widget<MapUserAvatarMarker>(find.byType(MapUserAvatarMarker))
            .mapRotationDegrees,
        30,
      );
      expect(
        _angle(tester, 'map-user-direction-pointer'),
        closeTo(120 * math.pi / 180, .001),
      );
      expect(find.byKey(const Key('map-user-blue-dot')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(MapUserAvatarMarker),
          matching: find.byIcon(Icons.navigation_rounded),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test("tilt compass points North East South West", () {
    for (final sample in <(List<double>, double)>[
      ([0, 1, 0], 0),
      ([-1, 0, 0], 90),
      ([0, -1, 0], 180),
      ([1, 0, 0], 270),
    ]) {
      expect(
        tiltCompensatedCompassHeading(
          gravity: [0, 0, 9.81],
          magnetic: sample.$1,
        ),
        closeTo(sample.$2, 0.001),
      );
    }
  });
  test("circular smoothing crosses North on the short arc", () {
    final s = CompassHeadingSmoother(alpha: 0.5);
    expect(s.add(358), 358);
    expect(s.add(2), 0);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('pre-record compass is immediately visible without sensors', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('record-direction-compass')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tracking maps allow rotation and reset North without a heading',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const Scaffold(
              body: TrackingMapWidget(
                routePoints: [],
                activityType: 'walking',
                showMapTiles: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(
        InteractiveFlag.hasFlag(
          map.options.interactionOptions.flags,
          InteractiveFlag.rotate,
        ),
        isTrue,
      );
      map.mapController!.rotate(70);
      await tester.pump();
      expect(find.byKey(const Key('record-direction-compass')), findsOneWidget);
      await tester.tap(find.byKey(const Key('record-direction-compass')));
      await tester.pumpAndSettle();
      expect(map.mapController!.camera.rotation, 0);
    },
  );
}
