import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
// The HTTP transport and sensor streams in this test are local fakes.
// ignore_for_file: depend_on_referenced_packages
import 'dart:ffi';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));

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
  void start() {
    starts++;
  }

  int starts = 0;
  int stops = 0;
  @override
  void stop() {
    stops++;
  }

  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }
}

class _Steps implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {
    starts++;
  }

  int starts = 0;
  int stops = 0;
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
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  int starts = 0;
  int stops = 0;
  int permissions = 0;
  @override
  Future<void> ensurePermissionsOrThrow() async {
    permissions++;
  }

  @override
  Future<void> startTracking(String activityType) async {
    starts++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {
    stops++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends Fake implements GoTrueClient {
  _Auth(this.session);
  final Session session;
  @override
  Session get currentSession => session;
  @override
  User get currentUser => session.user;
}

class _Client extends SupabaseClient {
  _Client(this.fakeAuth, http.Client transport)
    : super(
        'https://example.invalid',
        'key',
        httpClient: transport,
        accessToken: () async => null,
      );
  final _Auth fakeAuth;
  @override
  GoTrueClient get auth => fakeAuth;
}

class _Store extends PendingWorkoutSyncStore {
  _Store() : super(DatabaseHelper.instance);
  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      [];
  @override
  Future<List<PendingWorkoutSyncOperation>> listDue(
    String userId, {
    DateTime? now,
  }) async => [];
}

class _Remote extends WorkoutRemoteDataSource {
  _Remote(super.client);
  int fetches = 0;
  Completer<void>? started;
  Completer<List<WorkoutSession>>? held;
  @override
  Future<List<WorkoutSession>> getSessionsByUser(String userId) {
    fetches++;
    final gate = held;
    if (gate != null) {
      if (!started!.isCompleted) started!.complete();
      return gate.future;
    }
    return Future.value([]);
  }
}

class _Repo extends WorkoutRepositoryImpl {
  _Repo(
    _Client client,
    _Remote remote,
    DataViewSampler sampler,
    OwnerDomainLane lane,
  ) : super(
        remote,
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: _Store(),
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
}

class _Coordinator implements WorkoutRecordingCoordinator {
  int rawGps = 0;
  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {
    rawGps++;
  }

  @override
  void queueLiveRouteSnapshot({
    required String? workoutId,
    required List<List<LatLng>> routeSegments,
    required double lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) {}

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

class _Watch extends Fake implements Stopwatch {
  _Watch(this.now);
  final int Function() now;
  int accumulated = 0;
  int? started;
  @override
  void start() {
    started ??= now();
  }

  @override
  void stop() {
    if (started != null) accumulated += now() - started!;
    started = null;
  }

  @override
  void reset() {
    accumulated = 0;
    if (started != null) started = now();
  }

  @override
  Duration get elapsed => Duration(
    microseconds: accumulated + (started == null ? 0 : now() - started!),
  );
  @override
  bool get isRunning => started != null;
  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;
  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}

class _Profile extends Fake implements UserProfileRepository {
  @override
  Future<ProfileReadResult> refreshProfile(OperationStamp stamp) async =>
      const ProfileReadResult(
        profile: null,
        fetch: FetchOutcome.empty,
        persistence: PersistOutcome.notApplicable,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('refresh-record-continuity-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => temp.path);
    final cache =
        Platform.environment['PUB_CACHE'] ??
        '${Platform.environment['HOME']}/.pub-cache';
    final library =
        '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
    await Isar.initializeIsarCore(
      libraries: {Abi.macosArm64: library, Abi.macosX64: library},
    );
    await LocalDB.init();
  });
  tearDownAll(() async {
    await Isar.getInstance()?.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await temp.delete(recursive: true);
  });
  testWidgets(
    'app refresh preserves active Record clock, raw capture and lifecycle',
    (tester) async {
      var nowUs = 0;
      final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
      final raw = _Coordinator();
      final user = User(
        id: 'a',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00Z',
      );
      final session = Session(
        accessToken: 'token',
        tokenType: 'bearer',
        user: user,
      );
      final sampler = LiveDataViewSampler(() => session, () => 'a');
      final lane = SharedOwnerDomainLane(sampler);
      final client = _Client(
        _Auth(session),
        MockClient(
          (request) async => http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          ),
        ),
      );
      final remote = _Remote(client);
      final repo = _Repo(client, remote, sampler, lane);
      const okay = DomainResult(
        fetch: FetchOutcome.empty,
        publication: PublishOutcome.remote,
        persistence: PersistOutcome.notApplicable,
      );
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((_) => 'a'),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          supabaseClientProvider.overrideWithValue(client),
          refreshDataViewSamplerProvider.overrideWithValue(sampler),
          refreshOwnerDomainLaneProvider.overrideWithValue(lane),
          userProfileRepositoryProvider.overrideWithValue(_Profile()),
          goalRefreshHandlerProvider.overrideWithValue((_) async => okay),
          workoutRecordingClockProvider.overrideWithValue((
            now: () => at(nowUs),
            stopwatch: () => _Watch(() => nowUs),
          )),
          iodAcquisitionServiceProvider.overrideWithValue(acquisition),
          stepTrackingServiceProvider.overrideWithValue(steps),
          locationTrackingServiceProvider.overrideWithValue(gps),
          workoutRepositoryProvider.overrideWithValue(repo),
          workoutRecordingCoordinatorProvider.overrideWithValue(raw),
        ],
      );
      final listener = container.listen(workoutSessionProvider, (_, _) {});
      final notifier = container.read(workoutSessionProvider.notifier);
      Position fix(int us, int i) => Position(
        latitude: 10 + i * .000018,
        longitude: 106.7,
        timestamp: at(us),
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 1,
        heading: 0,
        headingAccuracy: 1,
        speed: 2,
        speedAccuracy: .2,
      );
      notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
      notifier.startWorkout('Walking', startupGpsLock: fix(0, 0));
      await tester.pump();
      notifier.replayEnvironmentEvent(
        const ClassifierEvent(
          TrackingEnvironment.outdoor,
          'synthetic test',
          confidence: 1,
        ),
      );
      nowUs = 1000000;
      gps.events.add(fix(nowUs, 1));
      steps.events.add(
        WorkoutStepUpdate(
          totalSessionSteps: 0,
          activeSessionSteps: 0,
          deltaSteps: 0,
          currentCadenceSpm: 0,
          avgCadenceSpm: 0,
          timestamp: at(nowUs),
          capturedAt: at(nowUs),
          isPaused: false,
          source: StepSensorSource.iosCoreMotion,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final before = container.read(workoutSessionProvider);
      final starts = gps.starts, stops = gps.stops, captured = raw.rawGps;
      final permissions = gps.permissions,
          stepStarts = steps.starts,
          stepStops = steps.stops;
      final motionStarts = acquisition.starts, motionStops = acquisition.stops;
      final cycle = (await tester.runAsync(
        () => container.read(appRefreshCoordinatorProvider).refresh('a'),
      ))!;
      expect(
        cycle.domains.keys,
        containsAll([
          RefreshDomain.profile,
          RefreshDomain.goal,
          RefreshDomain.workouts,
        ]),
      );
      expect(cycle.domains[RefreshDomain.workouts]!.fetch, FetchOutcome.empty);
      expect(remote.fetches, greaterThan(0));
      final during = container.read(workoutSessionProvider);
      expect(during.sessionId, before.sessionId);
      expect(during.status, RecordingState.active);
      expect(during.durationSeconds, before.durationSeconds);
      expect(gps.starts, starts);
      expect(gps.stops, stops);
      expect(gps.permissions, permissions);
      expect(steps.starts, stepStarts);
      expect(steps.stops, stepStops);
      expect(acquisition.starts, motionStarts);
      expect(acquisition.stops, motionStops);
      nowUs = 2000000;
      steps.events.add(
        WorkoutStepUpdate(
          totalSessionSteps: 2,
          activeSessionSteps: 2,
          deltaSteps: 2,
          currentCadenceSpm: 120,
          avgCadenceSpm: 120,
          timestamp: at(nowUs),
          capturedAt: at(nowUs),
          isPaused: false,
          source: StepSensorSource.iosCoreMotion,
        ),
      );
      gps.events.add(fix(nowUs, 2));
      await tester.pump(const Duration(seconds: 1));
      nowUs = 3000000;
      gps.events.add(fix(nowUs, 3));
      await tester.pump(const Duration(seconds: 1));
      expect(raw.rawGps, greaterThan(captured));
      expect(raw.rawSteps, 2);
      expect(
        container.read(workoutSessionProvider).distanceMeters,
        greaterThan(before.distanceMeters),
      );
      expect(
        container.read(workoutSessionProvider).durationSeconds,
        greaterThanOrEqualTo(during.durationSeconds),
      );
      Future<void> settle(Future<void> operation) async {
        var done = false;
        final pending = operation.then((_) => done = true);
        for (var attempt = 0; attempt < 50 && !done; attempt++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(done, isTrue);
        await pending;
      }

      await settle(notifier.pauseWorkout());
      final checkpoint = await tester.runAsync(
        () => LocalDB.getSessionById(before.sessionId!),
      );
      expect(checkpoint, isNotNull);
      expect(LocalDB.isRecordingCheckpoint(checkpoint!), isTrue);
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.paused,
      );
      await settle(notifier.resumeWorkout());
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.active,
      );
      expect(
        container.read(workoutSessionProvider).sessionId,
        before.sessionId,
      );
      final beforeResumeFix = raw.rawGps;
      nowUs = 4000000;
      gps.events.add(fix(nowUs, 4));
      await tester.pump(const Duration(seconds: 1));
      expect(raw.rawGps, greaterThan(beforeResumeFix));
      listener.close();
      container.dispose();
      await client.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
      await tester.pump(Duration.zero);
    },
  );
}
