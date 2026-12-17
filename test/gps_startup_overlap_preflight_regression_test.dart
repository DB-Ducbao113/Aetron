import 'dart:async';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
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
  for (final nextMode in ['Running', 'Walking']) {
    testWidgets(
      '$nextMode old route disposal and Skip cannot claim replacement acquisition',
      (tester) async {
        final original = GeolocatorPlatform.instance;
        final geo = _Platform();
        GeolocatorPlatform.instance = geo;
        final service = LocationTrackingService();
        late _Probe probe;
        final nav = GlobalKey<NavigatorState>();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/permissions/methods'),
          (_) async => 1,
        );
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        final old = debugPrint;
        debugPrint = (String? m, {int? wrapWidth}) {};
        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                currentUserIdProvider.overrideWith((_) => null),
                appLanguageProvider.overrideWith((_) => _English()),
                locationTrackingServiceProvider.overrideWithValue(service),
                workoutRecordingCoordinatorProvider.overrideWithValue(
                  _Coordinator(),
                ),
                workoutSessionProvider.overrideWith(
                  (ref) => probe = _Probe(ref),
                ),
              ],
              child: MaterialApp(
                navigatorKey: nav,
                theme: KineticTheme.darkTheme.copyWith(
                  platform: TargetPlatform.android,
                ),
                home: const RecordScreen(activityType: 'Walking'),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(geo.events.hasListener, isTrue);
          final oldSkip = tester
              .widget<Workout3DCountdownOverlay>(
                find.byType(Workout3DCountdownOverlay),
              )
              .onSkip;
          unawaited(
            nav.currentState!.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => RecordScreen(activityType: nextMode),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(geo.subscriptions, 2);
          final nextToken = startupGpsToken(service);
          oldSkip();
          await tester.pump();
          oldSkip();
          await tester.pump();
          expect(probe.starts, isEmpty);
          expect(startupGpsToken(service), same(nextToken));
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump();
          expect(
            geo.events.hasListener,
            isTrue,
            reason:
                'Disposal of old RecordScreen must cancel only its own acquisition token',
          );
          tester
              .widget<Workout3DCountdownOverlay>(
                find.byType(Workout3DCountdownOverlay),
              )
              .onSkip();
          await tester.pump();
          expect(probe.starts, hasLength(1));
        } finally {
          await tester.pumpWidget(const SizedBox());
          service.stopTracking();
          await tester.pump(const Duration(seconds: 7));
          await geo.events.close();
          GeolocatorPlatform.instance = original;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          messenger.setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/permissions/methods'),
            null,
          );
          debugPrint = old;
        }
      },
    );
  }
}
