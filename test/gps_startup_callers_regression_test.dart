import 'dart:async';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_3d_countdown_overlay.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _English extends AppLanguageNotifier {
  _English() {
    state = AppLanguage.en;
  }
}

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  Future<void> drainLocalWrites() async {}
  @override
  void dispose() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Position fix({
  double accuracy = 18,
  Duration age = Duration.zero,
  double latitude = 0,
}) => Position(
  latitude: latitude,
  longitude: 0,
  timestamp: DateTime.now().subtract(age),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 0,
  headingAccuracy: 1,
  speed: 0,
  speedAccuracy: 1,
);

class _Platform extends GeolocatorPlatform {
  final events = StreamController<Position>.broadcast(sync: true);
  int subscriptions = 0, permissionChecks = 0, requests = 0;
  Position? cache;
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async {
    permissionChecks++;
    return LocationPermission.always;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return LocationPermission.always;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => cache;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    subscriptions++;
    return events.stream;
  }
}

class _Probe extends WorkoutSessionNotifier {
  _Probe(super.ref);
  final starts = <Position?>[];
  @override
  void startWorkout(
    String activityType, {
    Position? startupGpsLock,
    StructuredRunningProgram? guidedProgram,
  }) {
    starts.add(startupGpsLock);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GeolocatorPlatform original;
  late _Platform platform;
  late LocationTrackingService service;
  late _Probe probe;
  const permission = MethodChannel('flutter.baseflow.com/permissions/methods');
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
  tearDownAll(() async {
    await Supabase.instance.dispose();
  });
  setUp(() {
    original = GeolocatorPlatform.instance;
    platform = _Platform();
    GeolocatorPlatform.instance = platform;
    service = LocationTrackingService();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permission, (_) async => 1);
  });
  tearDown(() async {
    service.stopTracking();
    await platform.events.close();
    GeolocatorPlatform.instance = original;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permission, null);
  });
  Future<void> mount(WidgetTester tester, String mode) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      service.stopTracking();
      await tester.pump(const Duration(seconds: 7));
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWith((_) => null),
          appLanguageProvider.overrideWith((_) => _English()),
          locationTrackingServiceProvider.overrideWithValue(service),
          workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
          workoutSessionProvider.overrideWith((ref) => probe = _Probe(ref)),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme.copyWith(
            platform: TargetPlatform.android,
          ),
          home: RecordScreen(activityType: mode),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> unmount(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }

  for (final mode in ['Walking', 'Running', 'Cycling']) {
    testWidgets(
      '$mode real countdown retains best admissible fix without extra wait',
      (t) async {
        await mount(t, mode);
        final candidate = fix(
          accuracy: mode == 'Walking'
              ? 19
              : mode == 'Running'
              ? 17
              : 22,
        );
        platform.events.add(candidate);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
        expect(
          probe.starts,
          hasLength(1),
          reason: 'Start remains at countdown end',
        );
        expect(
          probe.starts.single,
          same(candidate),
          reason: 'A usable best fix must not be abandoned at 3.6 seconds',
        );
        await unmount(t);
      },
    );
    testWidgets('$mode startup stream hands off late capture exactly once', (
      t,
    ) async {
      await mount(t, mode);
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 601));
      expect(probe.starts, hasLength(1));
      final late = fix(accuracy: 5);
      platform.events.add(late);
      await t.pump();
      final received = <Position>[];
      final subscription = await const WorkoutSensorController()
          .startGpsTracking(
            locationService: service,
            activityType: mode,
            onPosition: received.add,
          );
      await t.pump();
      expect(
        platform.subscriptions,
        1,
        reason: 'No restart gap between preflight and recording',
      );
      expect(
        received,
        [late],
        reason:
            'The late capture must survive before the live subscriber attaches',
      );
      final next = fix(accuracy: 5);
      platform.events.add(next);
      await t.pump();
      expect(received, [late, next]);
      unawaited(subscription.cancel());
      service.stopTracking();
      await t.pump();
      await unmount(t);
    });
  }
  testWidgets(
    'cancel releases preflight subscription before timeout and permits reentry',
    (t) async {
      await mount(t, 'Walking');
      expect(platform.events.hasListener, isTrue);
      await unmount(t);
      expect(platform.events.hasListener, isFalse);
      await mount(t, 'Walking');
      expect(platform.events.hasListener, isTrue);
      await unmount(t);
      expect(platform.events.hasListener, isFalse);
      expect(platform.requests, 0);
    },
  );
  testWidgets('skip rejects stale cached startup seed', (t) async {
    platform.cache = fix(accuracy: 5, age: const Duration(minutes: 2));
    await mount(t, 'Cycling');
    t
        .widget<Workout3DCountdownOverlay>(
          find.byType(Workout3DCountdownOverlay),
        )
        .onSkip();
    await t.pump();
    await t.pump();
    expect(probe.starts, hasLength(1));
    expect(probe.starts.single, isNull);
    await unmount(t);
  });
  testWidgets('future timestamp cannot become the selected startup seed', (
    t,
  ) async {
    await mount(t, 'Cycling');
    platform.events.add(fix(accuracy: 5, age: const Duration(seconds: -5)));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 601));
    expect(probe.starts.single, isNull);
    await unmount(t);
  });
  testWidgets(
    'cancel near countdown completion releases native acquisition without Start',
    (t) async {
      await mount(t, 'Running');
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 900));
      await unmount(t);
      await t.pump(const Duration(seconds: 4));
      expect(probe.starts, isEmpty);
      expect(platform.events.hasListener, isFalse);
      expect(platform.requests, 0);
    },
  );
}
