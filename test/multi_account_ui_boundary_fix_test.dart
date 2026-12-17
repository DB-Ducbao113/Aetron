import 'dart:io';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'helpers/native_isar_library.dart';
import 'package:fitness_exercise_application/app/app.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_action_bar.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_actions_section.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_actions_helper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_details_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_body.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/workout_share_card_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';

final _owner = StateProvider<String?>((ref) => 'A');

class _EmptyList extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [];
}

class _Workouts extends Fake implements WorkoutRepository {
  final b = Completer<List<WorkoutSession>>();
  WorkoutSession? checkpoint;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    checkpoint = session;
  }

  Object? remoteError;
  WorkoutSession get a => WorkoutSession(
    id: 'session-a',
    userId: 'A',
    activityType: 'walking',
    startedAt: DateTime.utc(2026),
    endedAt: DateTime.utc(2026, 1, 1, 0, 1),
    durationSec: 60,
    movingTimeSec: 60,
    distanceKm: .1,
    steps: 100,
    avgSpeedKmh: 6,
    caloriesKcal: 5,
    mode: 'outdoor',
    createdAt: DateTime.utc(2026),
  );
  @override
  Future<List<WorkoutSession>> getSessionsLocal(String user) async =>
      user == 'A' ? [a] : await b.future;
  @override
  Future<void> syncPendingData() async {}
  @override
  Future<List<WorkoutSession>> fetchSessionsRemote(String user) async {
    if (remoteError != null) throw remoteError!;
    return user == 'A' ? [a] : [];
  }

  @override
  Future<void> replaceLocalCache(
    String user,
    List<WorkoutSession> sessions,
  ) async {}
}

class _ScheduleRepo extends _Workouts implements PendingSyncScheduleReader {
  final deadline = Completer<DateTime?>();
  @override
  Future<DateTime?> nextPendingSyncAttempt(String userId) => deadline.future;
}

class _Acquisition extends IodSensorAcquisitionService {
  int observedSteps = 0;
  @override
  void addStepDelta(int delta) {
    observedSteps += delta;
    super.addStepDelta(delta);
  }

  final events = StreamController<MotionSensorObservation>.broadcast();
  @override
  Stream<MotionSensorObservation> get motionStream => events.stream;
  @override
  void start() {}
  @override
  void stop() {}
  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }
}

class _Steps implements StepTrackingService {
  int stops = 0;
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}
  @override
  Future<void>? flushPendingWalkingSteps() => null;
  @override
  void pauseTracking([DateTime? timestamp]) {}
  @override
  void resumeTracking([DateTime? timestamp]) {}
  @override
  void stopTracking() {
    stops++;
  }

  @override
  bool get isCadenceAvailable => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Gps implements LocationTrackingService {
  int stops = 0;
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {
    stops++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {}
  @override
  void queueLiveRouteSnapshot({
    required String? workoutId,
    required List<List<LatLng>> routeSegments,
    required double lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) {}

  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {};

  int rawSteps = 0;
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {
    rawSteps += stepsCount;
  }

  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}
  @override
  Future<void> drainLocalWrites() async {}
  @override
  void dispose() {}
  @override
  void reset() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  late Directory directory;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('aetron-rq2-checkpoint-');
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    await initializeBundledIsar();
    await LocalDB.init();
    expect(Isar.getInstance()?.directory, directory.path);
  });
  tearDownAll(() async {
    await Isar.getInstance()?.close();
    messenger.setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });
  test(
    'Q15 A to null with recording and history alive has zero Riverpod assertions',
    () async {
      String? owner = 'A';
      final acquisition = _Acquisition();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => owner),
          iodAcquisitionServiceProvider.overrideWithValue(acquisition),
          workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
          workoutRepositoryProvider.overrideWithValue(_Workouts()),
          appConnectionProvider.overrideWith((_) => const Stream<bool>.empty()),
        ],
      );
      final recording = scope.listen(workoutSessionProvider, (_, _) {});
      final history = scope.listen(workoutListProvider, (_, _) {});
      await scope.read(workoutListProvider.future);
      expect(scope.read(workoutListProvider).requireValue.single.userId, 'A');
      owner = null;
      scope.invalidate(currentUserIdProvider);
      scope.invalidate(workoutSessionProvider);
      scope.invalidate(workoutRecordingCoordinatorProvider);
      expect(scope.read(workoutSessionProvider).status, RecordingState.idle);
      expect(scope.read(workoutListProvider).valueOrNull ?? [], isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 1));
      history.close();
      recording.close();
      scope.dispose();
      acquisition.dispose();
    },
  );

  group('B1 real recording checkpoint custody', () {
    for (final paused in [false, true]) {
      for (final nextOwner in <String?>[null, 'B']) {
        test(
          'B1 ${paused ? "paused" : "active"} to $nextOwner persists A through reopen and hides it from B',
          () async {
            var networkCalls = 0;
            final client = _CheckpointClient(
              MockClient((request) async {
                networkCalls++;
                return http.Response(
                  '[]',
                  200,
                  request: request,
                  headers: {'content-type': 'application/json'},
                );
              }),
            );
            final repository = WorkoutRepositoryImpl(
              WorkoutRemoteDataSource(client),
              RawTrackingRemoteDataSource(client),
              WorkoutProcessingRemoteDataSource(client),
              client,
              pendingSyncStore: _NoPendingDeletes(),
            );
            final steps = _Steps(), gps = _Gps(), acquisition = _Acquisition();
            final clock = _CheckpointClock();
            final scope = ProviderContainer(
              overrides: [
                workoutRecordingClockProvider.overrideWithValue((
                  now: clock.now,
                  stopwatch: clock.stopwatch,
                )),
                currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
                iodAcquisitionServiceProvider.overrideWithValue(acquisition),
                stepTrackingServiceProvider.overrideWithValue(steps),
                locationTrackingServiceProvider.overrideWithValue(gps),
                workoutRecordingCoordinatorProvider.overrideWithValue(
                  _Coordinator(),
                ),
                workoutRepositoryProvider.overrideWithValue(repository),
              ],
            );
            final subscription = scope.listen(
              workoutSessionProvider,
              (_, _) {},
            );
            try {
              final notifier = scope.read(workoutSessionProvider.notifier);
              notifier.startWorkout('Walking');
              clock.elapse(const Duration(seconds: 2));
              await pumpEventQueue();
              if (paused) {
                await notifier.pauseWorkout();
                await pumpEventQueue();
              }
              final id = scope.read(workoutSessionProvider).sessionId!;
              // Discard any earlier Pause checkpoint to prove this auth boundary wrote.
              await LocalDB.deleteSessionData(id, ownerId: 'A');
              client.owner.owner = nextOwner;
              scope.read(_owner.notifier).state = nextOwner;
              expect(
                scope.read(workoutSessionProvider).status,
                RecordingState.idle,
              );
              await pumpEventQueue();
              final saved = await (() async {
                for (var i = 0; i < 100; i++) {
                  final row = await LocalDB.getSessionById(id);
                  if (row != null) return row;
                  await Future<void>.delayed(const Duration(milliseconds: 5));
                }
                return null;
              })();
              expect(saved?.userId, 'A');
              expect(saved?.isSynced, isFalse);
              final metadata =
                  jsonDecode(saved!.toEntity().routeMatchMetricsJson) as Map;
              expect(metadata['recording_checkpoint'], isTrue);
              expect(metadata['checkpoint_evidence'], isA<Map>());
              expect(metadata['raw_evidence_cutoff'], isNotEmpty);
              expect(steps.stops, greaterThanOrEqualTo(1));
              expect(steps.events.hasListener, isFalse);
              expect(gps.events.hasListener, isFalse);
              await (() async {
                await Isar.getInstance()!.close();
                await LocalDB.init();
                expect((await LocalDB.getSessionById(id))?.userId, 'A');
                client.owner.owner = 'B';
                expect(await repository.getSessionById(id), isNull);
                expect(await repository.getSessionsLocal('A'), isEmpty);
                expect(await repository.getSessionsLocal('B'), isEmpty);
                client.owner.owner = 'A';
                expect((await repository.getSessionById(id))?.userId, 'A');
                expect(networkCalls, 0);
                await LocalDB.deleteSessionData(id, ownerId: 'A');
              })();
            } finally {
              subscription.close();
              await pumpEventQueue();
              scope.dispose();
              acquisition.dispose();
              await steps.events.close();
              await gps.events.close();
              await client.dispose();
            }
          },
        );
      }
    }
  });
  testWidgets('Details owner invalidation stays latched after A to B to A', (
    tester,
  ) async {
    final scope = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        workoutProvider('session-a').overrideWith((_) async => _Workouts().a),
        workoutRoutePresentationProvider('session-a').overrideWith(
          (_) async => const WorkoutRoutePresentation(
            routePoints: [LatLng(1, 1)],
            routeSegments: [],
            source: 'local',
            matchStatus: 'none',
          ),
        ),
        metricUnitsPreferenceProvider.overrideWith((_) async => true),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: WorkoutDetailsScreen(
            workoutId: 'session-a',
            initialWorkout: _Workouts().a,
            showMapTiles: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<WorkoutDetailsBody>(find.byType(WorkoutDetailsBody))
          .resolvedWorkout
          ?.userId,
      'A',
    );
    scope.read(_owner.notifier).state = 'B';
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailsBody), findsNothing);
    scope.read(_owner.notifier).state = 'A';
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailsBody), findsNothing);
  });

  testWidgets('Share preview with unavailable auth renders but cannot export', (
    tester,
  ) async {
    var exports = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in const [
      MethodChannel('dev.fluttercommunity.plus/share'),
      MethodChannel('com.fluttercandies/photo_manager'),
      MethodChannel('plugins.flutter.io/path_provider'),
    ]) {
      messenger.setMockMethodCallHandler(channel, (_) async {
        exports++;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    final scope = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (_) => throw StateError('auth adapter unavailable'),
        ),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const WorkoutShareCardSheet(
            activityType: 'walking',
            distanceKm: 1,
            durationSeconds: 600,
            avgSpeedKmh: 6,
            calories: 40,
            steps: 1000,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controls = tester.widget<ShareSheetControls>(
      find.byType(ShareSheetControls),
    );
    controls.onShare();
    controls.onSave();
    await tester.pumpAndSettle();
    expect(exports, 0);
    expect(tester.takeException(), isNull);
    expect(find.byType(ShareSheetControls), findsOneWidget);
  });

  test(
    'M2-R07 account-switch loading value must not expose prior owner workouts',
    () async {
      final repo = _Workouts();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          workoutRepositoryProvider.overrideWithValue(repo),
          appConnectionProvider.overrideWith(
            (ref) => const Stream<bool>.empty(),
          ),
        ],
      );
      addTearDown(scope.dispose);
      final sub = scope.listen(workoutListProvider, (_, _) {});
      addTearDown(sub.close);
      expect((await scope.read(workoutListProvider.future)).single.userId, 'A');
      scope.read(_owner.notifier).state = 'B';
      final transitional = scope.read(workoutListProvider);
      final leaked =
          transitional.valueOrNull?.where((w) => w.userId != 'B').toList() ??
          [];
      repo.b.complete([]);
      await scope.read(workoutListProvider.future);
      expect(
        leaked,
        isEmpty,
        reason:
            'AsyncLoading retains A via valueOrNull until B local fetch finishes',
      );
    },
  );

  testWidgets(
    'M2-R09 pushed share sheet must close when its owner session changes',
    (tester) async {
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Column(
                  children: [
                    Text(ref.watch(currentUserIdProvider) ?? 'logged out'),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WorkoutShareCardSheet(
                            activityType: 'walking',
                            distanceKm: 1.234,
                            durationSeconds: 600,
                            avgSpeedKmh: 7.4,
                            calories: 50,
                            steps: 1500,
                            useMetricUnits: true,
                            currentLang: AppLanguage.en,
                          ),
                        ),
                      ),
                      child: const Text('Open A share'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open A share'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutShareCardSheet), findsOneWidget);
      scope.read(_owner.notifier).state = 'B';
      await tester.pumpAndSettle();
      expect(
        find.byType(WorkoutShareCardSheet),
        findsNothing,
        reason: 'Auth root rebuild leaves pushed private A share route on top',
      );
    },
  );

  testWidgets(
    'M2-R13 Details initialWorkout must be owner checked during loading',
    (tester) async {
      final gate = Completer<WorkoutSession?>();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('B'),
          workoutProvider('session-a').overrideWith((_) => gate.future),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          workoutRoutePresentationProvider('session-a').overrideWith(
            (_) async => const WorkoutRoutePresentation(
              routePoints: [],
              routeSegments: [],
              source: 'none',
              matchStatus: 'not_found',
            ),
          ),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: WorkoutDetailsScreen(
              workoutId: 'session-a',
              initialWorkout: _Workouts().a,
              showMapTiles: false,
            ),
          ),
        ),
      );
      await tester.pump();
      final exposed = tester
          .widget<WorkoutDetailsBody>(find.byType(WorkoutDetailsBody))
          .resolvedWorkout;
      gate.complete(null);
      await tester.pumpAndSettle();
      expect(
        exposed,
        isNull,
        reason:
            'B initial loading frame rendered initialWorkout owned by A before repository authorizes it',
      );
    },
  );

  testWidgets(
    'M2-R14 Summary must not fall back to captured A arguments under B',
    (tester) async {
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('B'),
          workoutProvider('session-a').overrideWith((_) async => null),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const WorkoutSummaryScreen(
              sessionId: 'session-a',
              activityType: 'walking',
              trackingMode: 'indoor',
              durationSeconds: 600,
              movingTimeSeconds: 600,
              distanceMeters: 1234,
              avgSpeedKmh: 7.4,
              calories: 50,
              steps: 1500,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(WorkoutSummaryBody),
        findsNothing,
        reason:
            'Denied/missing saved owner session still displays captured A summary and active Share',
      );
    },
  );

  testWidgets('M2-R18 Logout must not claim unsynced data is safely synced', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => unawaited(
                  runSettingsSignOut(context: context, lang: AppLanguage.en),
                ),
                child: const Text('Settings logout'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Settings logout'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your workout data is safely synced.'),
      findsNothing,
      reason:
          'Copy asserts cloud durability without reading pending local/sync status',
    );
  });

  testWidgets('M2-R15 Profile repeated callbacks open one confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue(null),
          currentUserProfileProvider.overrideWithValue(const AsyncData(null)),
          workoutListProvider.overrideWith(_EmptyList.new),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final actions = tester.widget<ProfileActionsSection>(
      find.byType(ProfileActionsSection),
    );
    actions.onLogout();
    actions.onLogout();
    await tester.pumpAndSettle();
    expect(
      find.byType(KineticGlassDialog, skipOffstage: false),
      findsOneWidget,
    );
  });

  for (final paused in [false, true]) {
    for (final nextOwner in <String?>[null, 'B']) {
      testWidgets(
        'M2-G01 ${paused ? "paused" : "active"} to $nextOwner stops acquisition and resets UI',
        (tester) async {
          final steps = _Steps(), gps = _Gps(), acquisition = _Acquisition();
          final repository = _Workouts();
          final scope = ProviderContainer(
            overrides: [
              currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
              iodAcquisitionServiceProvider.overrideWithValue(acquisition),
              stepTrackingServiceProvider.overrideWithValue(steps),
              locationTrackingServiceProvider.overrideWithValue(gps),
              workoutRecordingCoordinatorProvider.overrideWithValue(
                _Coordinator(),
              ),
              workoutRepositoryProvider.overrideWithValue(repository),
            ],
          );
          final sub = scope.listen(workoutSessionProvider, (_, _) {});
          final notifier = scope.read(workoutSessionProvider.notifier);
          notifier.startWorkout('Walking');
          await tester.pump();
          if (paused) {
            await tester.runAsync(notifier.pauseWorkout);
            await tester.pump();
          }
          expect(
            scope.read(workoutSessionProvider).status,
            paused ? RecordingState.paused : RecordingState.active,
          );
          scope.read(_owner.notifier).state = nextOwner;
          expect(
            scope.read(workoutSessionProvider).status,
            RecordingState.idle,
          );
          await tester.pump();
          expect(steps.stops, greaterThanOrEqualTo(1));
          expect(repository.checkpoint?.userId, 'A');
          final metadata = jsonDecode(
            repository.checkpoint!.routeMatchMetricsJson,
          );
          expect(metadata['recording_checkpoint'], isTrue);
          expect(metadata['checkpoint_evidence'], isA<Map>());
          expect(gps.events.hasListener, isFalse);
          expect(steps.events.hasListener, isFalse);
          await tester.pump(const Duration(seconds: 6));
          expect(scope.read(workoutSessionProvider).sessionId, isNull);
          expect(tester.takeException(), isNull);
          sub.close();
          await tester.pump(const Duration(milliseconds: 1));
          scope.dispose();
          acquisition.dispose();
          await steps.events.close();
          await gps.events.close();
          await tester.pump(const Duration(milliseconds: 1));
        },
      );
    }
  }

  testWidgets('M2-F05 FullMap closes on owner switch', (tester) async {
    final scope = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WorkoutRouteFullMapScreen(
                    routePoints: [LatLng(1, 1), LatLng(1.1, 1.1)],
                    activityType: 'walking',
                    currentLang: AppLanguage.en,
                    showMapTiles: false,
                  ),
                ),
              ),
              child: const Text('Map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    scope.read(_owner.notifier).state = 'B';
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutRouteFullMapScreen), findsNothing);
  });
  for (final nextOwner in <String?>[null, 'B']) {
    testWidgets(
      'M2-F05 root navigator clears all pushed routes for $nextOwner',
      (tester) async {
        final scope = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          ],
        );
        addTearDown(scope.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope,
            child: AuthNavigatorBoundary(
              child: MaterialApp(
                navigatorKey: aetronNavigatorKey,
                home: Consumer(
                  builder: (_, ref, _) =>
                      Text(ref.watch(currentUserIdProvider) ?? 'signed out'),
                ),
              ),
            ),
          ),
        );
        final navigator = aetronNavigatorKey.currentState!;
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Text('Record A')),
          ),
        );
        await tester.pumpAndSettle();
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Text('Summary A')),
          ),
        );
        await tester.pumpAndSettle();
        scope.read(_owner.notifier).state = nextOwner;
        await tester.pumpAndSettle();
        expect(navigator.canPop(), isFalse);
        expect(find.text('Record A'), findsNothing);
        expect(find.text('Summary A'), findsNothing);
        expect(find.text(nextOwner ?? 'signed out'), findsOneWidget);
      },
    );
  }

  testWidgets('M2-R13 same-owner Details retains its loading snapshot', (
    tester,
  ) async {
    final gate = Completer<WorkoutSession?>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          workoutProvider('session-a').overrideWith((_) => gate.future),
          workoutRoutePresentationProvider('session-a').overrideWith(
            (_) async => const WorkoutRoutePresentation(
              routePoints: [],
              routeSegments: [],
              source: 'none',
              matchStatus: 'none',
            ),
          ),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: WorkoutDetailsScreen(
            workoutId: 'session-a',
            initialWorkout: _Workouts().a,
            showMapTiles: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester
          .widget<WorkoutDetailsBody>(find.byType(WorkoutDetailsBody))
          .resolvedWorkout
          ?.userId,
      'A',
    );
    gate.complete(_Workouts().a);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'M2-R14 same-owner unsynced Summary stays available only for its opening lifecycle',
    (tester) async {
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          workoutProvider('session-a').overrideWith((_) async => null),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const WorkoutSummaryScreen(
              expectedUserId: 'A',
              sessionId: 'session-a',
              activityType: 'walking',
              trackingMode: 'indoor',
              durationSeconds: 600,
              movingTimeSeconds: 600,
              distanceMeters: 1234,
              avgSpeedKmh: 7.4,
              calories: 50,
              steps: 1500,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WorkoutSummaryBody>(find.byType(WorkoutSummaryBody))
            .distanceKm,
        1.234,
      );
      scope.read(_owner.notifier).state = 'B';
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutSummaryBody), findsNothing);
      scope.read(_owner.notifier).state = 'A';
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutSummaryBody), findsNothing);
    },
  );

  for (final save in [false, true]) {
    testWidgets(
      'M2-R09 owner switch aborts pending ${save ? "save" : "share"} capture',
      (tester) async {
        var exports = 0;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const channels = [
          MethodChannel('dev.fluttercommunity.plus/share'),
          MethodChannel('com.fluttercandies/photo_manager'),
          MethodChannel('plugins.flutter.io/path_provider'),
        ];
        for (final channel in channels) {
          messenger.setMockMethodCallHandler(channel, (_) async {
            exports++;
            return null;
          });
          addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        }
        final scope = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          ],
        );
        addTearDown(scope.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope,
            child: MaterialApp(
              theme: KineticTheme.lightTheme,
              home: const WorkoutShareCardSheet(
                activityType: 'walking',
                distanceKm: 1,
                durationSeconds: 600,
                avgSpeedKmh: 6,
                calories: 50,
                steps: 1000,
                useMetricUnits: true,
                currentLang: AppLanguage.en,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final controls = tester.widget<ShareSheetControls>(
          find.byType(ShareSheetControls),
        );
        if (save) {
          controls.onSave();
        } else {
          controls.onShare();
        }
        scope.read(_owner.notifier).state = 'B';
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
        expect(exports, 0);
        expect(find.byType(ShareSheetControls), findsNothing);
      },
    );
  }

  test(
    'M2-R07 A to null to B to A has no cross-owner loading values',
    () async {
      final repo = _Workouts();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          workoutRepositoryProvider.overrideWithValue(repo),
          appConnectionProvider.overrideWith((_) => const Stream<bool>.empty()),
        ],
      );
      addTearDown(scope.dispose);
      final sub = scope.listen(workoutListProvider, (_, _) {});
      addTearDown(sub.close);
      await scope.read(workoutListProvider.future);
      for (final owner in <String?>[null, 'B', 'A']) {
        scope.read(_owner.notifier).state = owner;
        expect(
          scope
                  .read(workoutListProvider)
                  .valueOrNull
                  ?.where((w) => w.userId != owner) ??
              [],
          isEmpty,
        );
      }
      repo.b.complete([]);
      expect((await scope.read(workoutListProvider.future)).single.userId, 'A');
    },
  );
  test(
    'M2-R07 subclass refresh finishing after disposal never reads a dead container',
    () async {
      final repository = _ScheduleRepo();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          workoutRepositoryProvider.overrideWithValue(repository),
          workoutListProvider.overrideWith(_EmptyList.new),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
        ],
      );
      final subscription = scope.listen(workoutListProvider, (_, _) {});
      await scope.read(workoutListProvider.future);
      await scope.read(workoutListProvider.notifier).refresh();
      subscription.close();
      scope.dispose();
      repository.deadline.complete(
        DateTime.now().add(const Duration(seconds: 1)),
      );
      await pumpEventQueue();
    },
  );
  testWidgets(
    'M2-G01 stale countdown callback cannot restart after owner change',
    (tester) async {
      final steps = _Steps(), gps = _Gps(), acquisition = _Acquisition();
      final scope = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
          iodAcquisitionServiceProvider.overrideWithValue(acquisition),
          stepTrackingServiceProvider.overrideWithValue(steps),
          locationTrackingServiceProvider.overrideWithValue(gps),
          workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
        ],
      );
      final sub = scope.listen(workoutSessionProvider, (_, _) {});
      final preflightNotifier = scope.read(workoutSessionProvider.notifier);
      scope.read(_owner.notifier).state = 'B';
      expect(scope.read(workoutSessionProvider).status, RecordingState.idle);
      preflightNotifier.startWorkout('Walking');
      await tester.pump(const Duration(seconds: 4));
      expect(scope.read(workoutSessionProvider).status, RecordingState.idle);
      expect(steps.events.hasListener, isFalse);
      expect(gps.events.hasListener, isFalse);
      sub.close();
      await tester.pump(const Duration(milliseconds: 1));
      scope.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
      await tester.pump(const Duration(milliseconds: 1));
    },
  );
}

class _CheckpointAuth extends Fake implements GoTrueClient {
  String? owner = 'A';
  @override
  User? get currentUser => owner == null
      ? null
      : User(
          id: owner!,
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
}

class _CheckpointClient extends SupabaseClient {
  _CheckpointClient(http.Client client)
    : super(
        'https://example.invalid',
        'synthetic',
        httpClient: client,
        accessToken: () async => null,
      );
  final owner = _CheckpointAuth();
  @override
  GoTrueClient get auth => owner;
}

class _NoPendingDeletes extends PendingWorkoutSyncStore {
  _NoPendingDeletes() : super(DatabaseHelper.instance);
  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      [];
}

class _CheckpointClock {
  int microseconds = 0;
  DateTime now() =>
      DateTime.utc(2026).add(Duration(microseconds: microseconds));
  Stopwatch stopwatch() => _CheckpointStopwatch(this);
  void elapse(Duration duration) => microseconds += duration.inMicroseconds;
}

class _CheckpointStopwatch extends Fake implements Stopwatch {
  _CheckpointStopwatch(this.clock);
  final _CheckpointClock clock;
  int stored = 0;
  int? started;
  @override
  int get elapsedMicroseconds =>
      stored + (started == null ? 0 : clock.microseconds - started!);
  @override
  int get elapsedMilliseconds => elapsedMicroseconds ~/ 1000;
  @override
  Duration get elapsed => Duration(microseconds: elapsedMicroseconds);
  @override
  bool get isRunning => started != null;
  @override
  void start() => started ??= clock.microseconds;
  @override
  void stop() {
    stored = elapsedMicroseconds;
    started = null;
  }

  @override
  void reset() {
    stored = 0;
    if (started != null) started = clock.microseconds;
  }
}
