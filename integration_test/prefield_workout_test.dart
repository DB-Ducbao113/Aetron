import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_export.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/field_trial_controls.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';

import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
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
  testWidgets('local application records, pauses, saves, syncs and opens history', (
    tester,
  ) async {
    const endpoint = String.fromEnvironment('SUPABASE_URL');
    const username = String.fromEnvironment('AETRON_QA_USERNAME');
    const password = String.fromEnvironment('AETRON_QA_PASSWORD');
    const activity = String.fromEnvironment(
      'AETRON_QA_ACTIVITY',
      defaultValue: 'Cycling',
    );
    const offline = bool.fromEnvironment('AETRON_QA_OFFLINE');
    const background = bool.fromEnvironment('AETRON_QA_BACKGROUND');
    const fieldDispatcher = bool.fromEnvironment('AETRON_QA_EXPECT_DISPATCHER');
    expect(
      endpoint,
      fieldDispatcher ? 'http://127.0.0.1:57321' : 'http://127.0.0.1:56321',
    );
    expect(['Walking', 'Running', 'Cycling'], contains(activity));
    expect(username, isNotEmpty);
    expect(password, isNotEmpty);
    final previousGps = GeolocatorPlatform.instance;
    final gps = _ControlledGps(switch (activity) {
      'Walking' => 1.4,
      'Running' => 3,
      _ => 6,
    });
    GeolocatorPlatform.instance = gps;
    final previousHttp = HttpOverrides.current;
    final network = _BackendOutage(Uri.parse(endpoint).port);
    HttpOverrides.global = network;
    final lifecycle = _LifecycleProbe();
    tester.binding.addObserver(lifecycle);
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(highContrast: true);
    ProviderSubscription<WorkoutSessionState>? listener;
    Future<void> until(
      FutureOr<bool> Function() ready,
      String reason, {
      Duration timeout = const Duration(seconds: 45),
    }) async {
      final timer = Stopwatch()..start();
      while (!await ready() && timer.elapsed < timeout) {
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
      // A reused simulator can restore a session that routes to onboarding or
      // password upgrade. Establish the synthetic account precondition through
      // normal signout before asserting the recording flow.
      await until(
        () => find.byType(AuthWrapper).evaluate().isNotEmpty,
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
      await tap(find.text(activity));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainShell)),
      );
      await tap(find.text('Start $activity'));
      listener = container.listen(workoutSessionProvider, (_, _) {});
      WorkoutSessionState state() => container.read(workoutSessionProvider);
      if (kFieldBenchmarkMode) {
        await until(
          () => find.byType(FieldTrialSetupDialog).evaluate().isNotEmpty,
          'Field setup',
        );
        final form = find.descendant(
          of: find.byType(FieldTrialSetupDialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(form.at(0), 'SIM-QA-01');
        await tester.enterText(form.at(1), 'synthetic');
        await tester.enterText(form.at(2), '100');
        await tester.enterText(form.at(3), '0');
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        await tester.pump();
        await tap(find.text('Start trial'));
      }
      if (activity != 'Cycling') {
        await until(
          () =>
              state().status == RecordingState.active ||
              find.text('Not now').evaluate().isNotEmpty,
          'GPS workout or optional motion rationale',
        );
        if (find.text('Not now').evaluate().isNotEmpty) {
          // Exercise GPS recording when the user declines motion access.
          // Sensor hardware and native counter accuracy are separate checks.
          await tap(find.text('Not now'));
        }
      }
      await until(
        () => state().status == RecordingState.active,
        'Workout active',
      );
      gps.moving = true;
      if (kFieldBenchmarkMode) {
        await tap(find.text('Mark indoor'));
      }
      await until(() => state().distanceMeters > 15, 'Measured GPS distance');
      if (kFieldBenchmarkMode) {
        await tap(find.text('Mark outdoor'));
        expect(find.text('Ground truth: outdoor'), findsOneWidget);
      }
      expect(state().stepDistanceMeters, 0);
      if (background) {
        final before = state().distanceMeters;
        lifecycle.states.clear();
        // The host must background/activate this simulator through simctl.
        // No synthetic lifecycle notifications are dispatched by this test.
        debugPrint('AETRON_QA_OS_BACKGROUND_READY');
        await until(
          () =>
              lifecycle.states.contains(AppLifecycleState.paused) &&
              lifecycle.states.last == AppLifecycleState.resumed,
          'Actual OS background and foreground',
        );
        expect(state().status, RecordingState.active);
        expect(state().distanceMeters, greaterThanOrEqualTo(before));
        await until(
          () => state().distanceMeters > before + 5,
          'GPS recording after foreground',
        );
      }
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
      if (offline) {
        network.offline = true;
        final before = state().distanceMeters;
        await until(
          () => state().distanceMeters > before + 10,
          'Recording continues without backend',
        );
      }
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
      final localRaw = await LocalDB.getPointsForSession(sessionId);
      expect(localRaw, isNotEmpty);
      if (kFieldBenchmarkMode) {
        final owner = Supabase.instance.client.auth.currentUser!.id;
        final file = await exportFieldTrial(
          workoutId: sessionId,
          ownerId: owner,
          stamp: container
              .read(refreshOwnerDomainLaneProvider)
              .beginRead(
                container.read(refreshDataViewSamplerProvider).sample(owner)!,
                RefreshDomain.workouts,
              ),
          readMetadata: container
              .read(workoutRepositoryProvider)
              .readEligibleFieldMetadata,
          isEligible: (stamp, {required featureOwner, required workoutId}) {
            final lane = container.read(refreshOwnerDomainLaneProvider);
            return lane is SharedOwnerDomainLane &&
                lane.accepts(stamp, featureOwner, entityOwner: featureOwner) &&
                !lane.isQuarantined(featureOwner, RefreshDomain.workouts) &&
                !LocalDB.isRecordingActive(workoutId);
          },
          fetchRemote: () => WorkoutRemoteDataSource(
            Supabase.instance.client,
          ).getFieldEvidence(sessionId, owner),
          referenceStepsAfter: 0,
        );
        final data = jsonDecode(await file.readAsString()) as Map;
        expect(data['trial']['trial_id'], 'SIM-QA-01');
        expect(data['trial']['simulated_test_build'], isTrue);
        expect(data['trial']['reference_m'], 100);
        expect(data['journal'].last['type'], 'finalized');
        expect(
          (data['journal'] as List)
              .where((e) => e['type'] == 'ground_truth')
              .map((e) => e['environment']),
          ['indoor', 'outdoor'],
        );
        expect(data['raw_gps'].length, localRaw.length);
        expect(data['original_client']['workout_id'], sessionId);
        expect(data['reference_steps_after'], 0);
        expect(data['local_evidence_status'], 'journal_and_archive_present');
        if (activity != 'Cycling') {
          expect(data['iod_status'], 'recorded');
          expect(data['iod_samples'], isNotEmpty);
          expect(
            (data['iod_samples'] as List).every(
              (row) => row['prediction_at'] != null,
            ),
            isTrue,
          );
        }
        await until(
          () => find.text('Export field results').evaluate().isNotEmpty,
          'Export button in summary',
        );
        debugPrint('AETRON_FIELD_EXPORT_VERIFIED');
      }
      if (offline) {
        expect(network.blockedConnections, greaterThan(0));
        expect(local.isSynced, isFalse);
        expect(
          await LocalDB.getUnsyncedGpsPointsForSession(sessionId),
          isNotEmpty,
        );
        await tap(find.text('Done'));
        await tap(find.text('History'));
        await until(
          () => find
              .byWidgetPredicate(
                (widget) =>
                    widget is KineticWorkoutHistoryCard &&
                    widget.workout.id == sessionId,
              )
              .evaluate()
              .isNotEmpty,
          'Offline workout visible from Isar',
        );
        network.offline = false;
        final scrollable = find
            .descendant(
              of: find.byType(RefreshIndicator),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.drag(scrollable, const Offset(0, 450));
        await tester.pump(const Duration(milliseconds: 500));
        await until(
          () async => (await LocalDB.getSessionById(sessionId))!.isSynced,
          'Pending workout retried after backend recovery',
        );
      }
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
            ((rows.single['distance_km'] as num).toDouble() - local.distanceKm)
                    .abs() <
                1e-12;
      }, 'Synchronized client ledger distance');
      List<Map<String, dynamic>> raw = [];
      await until(() async {
        raw = await client
            .from('raw_gps_points')
            .select(
              'timestamp,received_at,latitude,longitude,altitude,speed,'
              'accuracy,heading,heading_accuracy,speed_accuracy,'
              'altitude_accuracy,is_mocked,device_source',
            )
            .eq('workout_id', sessionId)
            .order('timestamp', ascending: true);
        return raw.length == localRaw.length;
      }, 'All durable raw GPS points synchronized without duplicates');
      expect(
        raw.every((r) => r['received_at'] != null && r['is_mocked'] == true),
        isTrue,
      );
      localRaw.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      for (var i = 0; i < raw.length; i++) {
        final expected = LocalDB.rawGpsPointToPayload(localRaw[i]).toJson();
        for (final key in raw[i].keys) {
          if (key == 'timestamp' || key == 'received_at') {
            expect(
              DateTime.parse(raw[i][key] as String),
              DateTime.parse(expected[key] as String),
              reason: '$activity raw GPS $i $key',
            );
          } else if (expected[key] is num) {
            // Float8 JSON serialization can differ by a few ULPs.
            expect(
              raw[i][key],
              closeTo(expected[key] as num, 1e-12),
              reason: '$activity raw GPS $i $key',
            );
          } else {
            expect(
              raw[i][key],
              expected[key],
              reason: '$activity raw GPS $i $key',
            );
          }
        }
      }
      if (!offline) {
        await tap(find.text('Done'));
        await tap(find.text('History'));
      }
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
      Map<String, dynamic>? processed;
      if (fieldDispatcher) {
        await until(
          () async {
            final row = await client
                .from('workout_sessions')
                .select(
                  'processing_status,metrics_version,achievement_eligibility_status,'
                  'achievement_raw_revision,achievement_decided_revision',
                )
                .eq('id', sessionId)
                .single();
            if (row['processing_status'] != 'client_finalized' ||
                row['achievement_eligibility_status'] == 'pending' ||
                row['achievement_raw_revision'] !=
                    row['achievement_decided_revision']) {
              return false;
            }
            processed = row;
            return true;
          },
          'Real cron and Edge Runtime finalized the synced workout',
          timeout: const Duration(seconds: 100),
        );
        expect(
          processed!['achievement_eligibility_status'],
          isNot('valid'),
          reason: 'Controlled mocked GPS is not valid physical credit',
        );
      }
      binding.reportData = {
        'scope':
            '${Platform.operatingSystem} emulator/simulator high-contrast Flutter UI; controlled GPS; real Isar and isolated HTTP',
        'distance_m': meters,
        'activity': activity,
        'backend_outage_tested': offline,
        'blocked_backend_connections': network.blockedConnections,
        'os_background_tested': background,
        'steps': local.steps,
        'raw_gps_rows': raw.length,
        'live_local_remote_equal': true,
        'history_opened': true,
        'automatic_worker_result': ?processed,
        'synthetic_workout_id': sessionId,
      };
    } finally {
      listener?.close();
      tester.binding.removeObserver(lifecycle);
      HttpOverrides.global = previousHttp;
      semantics.dispose();
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      gps.dispose();
      GeolocatorPlatform.instance = previousGps;
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}

class _ControlledGps extends GeolocatorPlatform {
  final double speed;
  final _positions = StreamController<Position>.broadcast();
  late final Timer _timer;
  LatLng _point = const LatLng(10, 106);
  bool moving = false;

  _ControlledGps(this.speed) {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (moving) {
        _point = const Distance(roundResult: false).offset(_point, speed, 0);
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
    speed: moving ? speed : 0,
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

class _BackendOutage extends HttpOverrides {
  _BackendOutage(this.port);
  final int port;
  bool offline = false;
  int blockedConnections = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    // Do not reuse an idle TCP connection across the controlled outage.
    client.idleTimeout = Duration.zero;
    client.connectionFactory = (uri, proxyHost, proxyPort) {
      if (offline && uri.host == '127.0.0.1' && uri.port == this.port) {
        blockedConnections++;
        return Future.error(
          const SocketException('Controlled localhost backend outage'),
        );
      }
      final host = proxyHost ?? uri.host;
      final port = proxyPort ?? uri.port;
      return uri.scheme == 'https' && proxyHost == null
          ? SecureSocket.startConnect(host, port, context: context)
          : Socket.startConnect(host, port);
    };
    return client;
  }
}

class _LifecycleProbe extends WidgetsBindingObserver {
  final states = <AppLifecycleState>[];
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => states.add(state);
}
