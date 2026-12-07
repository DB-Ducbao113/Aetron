import 'dart:async';

import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Run only with a disposable localhost backend and synthetic test account.
// Sensor events are controlled; UI, recording, Isar and HTTP remain real.
// High contrast exercises the supported Flutter controls: WidgetTester cannot
// drive UIKit platform-view controls. Native glass interactions need device QA.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'local application records, pauses, saves, syncs and opens history',
    (tester) async {
      const endpoint = String.fromEnvironment('SUPABASE_URL');
      const username = String.fromEnvironment('AETRON_QA_USERNAME');
      const password = String.fromEnvironment('AETRON_QA_PASSWORD');
      expect(endpoint, 'http://127.0.0.1:56321');
      expect(username, isNotEmpty);
      expect(password, isNotEmpty);
      final previousGps = GeolocatorPlatform.instance;
      final gps = _ControlledGps();
      GeolocatorPlatform.instance = gps;
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(highContrast: true);
      ProviderSubscription<WorkoutSessionState>? listener;
      Future<void> until(FutureOr<bool> Function() ready, String reason) async {
        final timer = Stopwatch()..start();
        while (!await ready() && timer.elapsed < const Duration(seconds: 45)) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(await ready(), isTrue, reason: reason);
      }

      Future<void> tap(Finder finder) async {
        await until(() => finder.evaluate().isNotEmpty, 'Control is present');
        await tester.ensureVisible(finder.last);
        await tester.tap(finder.last);
        await tester.pump(const Duration(milliseconds: 300));
      }

      try {
        app.main();
        await until(
          () =>
              find.byType(TextFormField).evaluate().length == 2 ||
              find.byType(MainShell).evaluate().isNotEmpty,
          'Application bootstrap',
        );
        if (Supabase.instance.client.auth.currentSession != null) {
          await Supabase.instance.client.auth.signOut();
        }
        await until(
          () => find.byType(LoginScreen).evaluate().isNotEmpty,
          'Login screen',
        );
        await tester.enterText(find.byType(TextFormField).at(0), username);
        await tester.enterText(find.byType(TextFormField).at(1), password);
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        await tester.pump(const Duration(milliseconds: 300));
        await tap(find.text('Sign in'));
        await until(
          () => find.byType(MainShell).evaluate().isNotEmpty,
          'Authenticated shell',
        );
        await tap(find.bySemanticsLabel('Record'));
        await tap(find.text('Cycling'));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(MainShell)),
        );
        await tap(find.text('Start Cycling'));
        listener = container.listen(workoutSessionProvider, (_, _) {});
        WorkoutSessionState state() => container.read(workoutSessionProvider);
        await until(
          () => state().status == RecordingState.active,
          'Workout active',
        );
        gps.moving = true;
        await until(() => state().distanceMeters > 15, 'Measured GPS distance');
        expect(state().stepDistanceMeters, 0);
        await tap(find.bySemanticsLabel('Pause workout'));
        await until(() => state().status == RecordingState.paused, 'Paused');
        final pausedMeters = state().distanceMeters;
        await tester.pump(const Duration(seconds: 3));
        expect(state().distanceMeters, pausedMeters);
        await tap(find.bySemanticsLabel('Resume workout'));
        await until(() => state().status == RecordingState.active, 'Resumed');
        await until(
          () => state().distanceMeters > pausedMeters + 10,
          'GPS recovery after resume',
        );
        final sessionId = state().sessionId!;
        await tap(find.bySemanticsLabel('Finish workout'));
        await tap(find.text('Finish & save session'));
        await until(
          () => state().status == RecordingState.finished,
          'Durable final save',
        );
        final meters = state().distanceMeters;
        final local = await LocalDB.getSessionById(sessionId);
        expect(local, isNotNull);
        expect(local!.distanceKm, closeTo(meters / 1000, 1e-9));
        expect(local.steps, 0);
        final client = Supabase.instance.client;
        await until(() async {
          final rows = await client
              .from('workout_sessions')
              .select('id,distance_km,user_id')
              .eq('id', sessionId);
          // Postgres JSON float8 serialization can differ by a few ULPs.
          // One nanometre in km avoids requiring identical decimal spellings.
          return rows.length == 1 &&
              rows.single['user_id'] == client.auth.currentUser!.id &&
              ((rows.single['distance_km'] as num).toDouble() -
                          local.distanceKm)
                      .abs() <
                  1e-12;
        }, 'Synchronized client ledger distance');
        final raw = await client
            .from('raw_gps_points')
            .select('received_at,heading_accuracy,speed_accuracy,is_mocked')
            .eq('workout_id', sessionId);
        expect(raw, isNotEmpty);
        expect(
          raw.every((r) => r['received_at'] != null && r['is_mocked'] == true),
          isTrue,
        );
        await tap(find.text('Done'));
        await tap(find.text('History'));
        final historyCard = find.byWidgetPredicate(
          (widget) =>
              widget is KineticWorkoutHistoryCard &&
              widget.workout.id == sessionId,
        );
        await until(
          () => historyCard.evaluate().isNotEmpty,
          'Saved workout in history',
        );
        expect(
          tester
              .widget<KineticWorkoutHistoryCard>(historyCard)
              .workout
              .distanceKm,
          closeTo(local.distanceKm, 1e-12),
        );
        binding.reportData = {
          'scope':
              'iOS simulator high-contrast Flutter UI; controlled GPS; real Isar and isolated HTTP',
          'distance_m': meters,
          'steps': local.steps,
          'raw_gps_rows': raw.length,
          'live_local_remote_equal': true,
          'history_opened': true,
        };
      } finally {
        listener?.close();
        semantics.dispose();
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
        gps.dispose();
        GeolocatorPlatform.instance = previousGps;
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

class _ControlledGps extends GeolocatorPlatform {
  final _positions = StreamController<Position>.broadcast();
  late final Timer _timer;
  LatLng _point = const LatLng(10, 106);
  bool moving = false;

  _ControlledGps() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (moving) {
        _point = const Distance(roundResult: false).offset(_point, 6, 0);
      }
      _positions.add(_fix());
    });
  }
  Position _fix() => Position(
    latitude: _point.latitude,
    longitude: _point.longitude,
    timestamp: DateTime.now().toUtc(),
    accuracy: 3,
    altitude: 10,
    altitudeAccuracy: 2,
    heading: 0,
    headingAccuracy: 3,
    speed: moving ? 6 : 0,
    speedAccuracy: 0.5,
    isMocked: true,
  );
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => _fix();
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => _fix();
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      _positions.stream;
  @override
  Stream<ServiceStatus> getServiceStatusStream() =>
      Stream.value(ServiceStatus.enabled);
  void dispose() {
    _timer.cancel();
    _positions.close();
  }
}
