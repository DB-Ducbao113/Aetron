// http is a transitive Supabase dependency; the mock transport never uses a network.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'package:fake_async/fake_async.dart';
import 'package:fitness_exercise_application/features/workout/data/local/workout_evidence_window.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_screen_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_guided_step_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/running_programs_screen.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_session_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_acquisition_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';

import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';

import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_prediction.dart';

const _a = 'owner-a';

class _Auth extends Fake implements GoTrueClient {
  String? userId = _a;

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
}

class _Client extends SupabaseClient {
  final _Auth fakeAuth = _Auth();

  _Client(MockClient transport)
    : super(
        'https://example.invalid',
        'test-anon-key',
        httpClient: transport,
        accessToken: () async => null,
      );

  @override
  GoTrueClient get auth => fakeAuth;
}

class _PendingStore extends PendingWorkoutSyncStore {
  _PendingStore() : super(DatabaseHelper.instance);

  final List<PendingWorkoutSyncOperation> operations = [];
  final List<String> failures = [];

  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      operations.where((operation) => operation.userId == userId).toList();

  @override
  Future<List<PendingWorkoutSyncOperation>> listDue(
    String userId, {
    DateTime? now,
  }) => listForUser(userId);

  @override
  Future<void> enqueueDeleteSession({
    required String userId,
    required String sessionId,
  }) async => operations.add(
    PendingWorkoutSyncOperation.deleteSession(
      userId: userId,
      sessionId: sessionId,
    ),
  );

  @override
  Future<void> complete(String operationKey) async =>
      operations.removeWhere((operation) => operation.key == operationKey);

  @override
  Future<void> recordFailure(
    PendingWorkoutSyncOperation operation,
    Object error,
  ) async => failures.add(operation.key);
}

class _Raw extends RawTrackingRemoteDataSource {
  _Raw(super.supabase);
  final List<String> uploaded = [];
  void Function()? afterUpload;
  final stepUploads = <RawStepIntervalPayload>[];

  @override
  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) async {
    uploaded.addAll(points.map((point) => point.workoutId));
    afterUpload?.call();
  }

  @override
  Future<void> saveRawStepIntervals(
    List<RawStepIntervalPayload> intervals,
  ) async {
    stepUploads.addAll(intervals);
  }
}

class _Processing extends WorkoutProcessingRemoteDataSource {
  _Processing(super.supabase);
  final jobs = <String>[];
  @override
  Future<String?> enqueueDeterministicJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async {
    jobs.add(workoutId);
    return 'job-$workoutId';
  }
}

WorkoutSession _session(
  String id, {
  String owner = _a,
  int duration = 60,
  int day = 1,
}) => WorkoutSession(
  id: id,
  userId: owner,
  activityType: 'running',
  startedAt: DateTime.utc(2026, 1, day),
  endedAt: DateTime.utc(2026, 1, day, 0, 1),
  durationSec: duration,
  movingTimeSec: duration,
  distanceKm: duration == 0 ? 0 : 1,
  steps: 0,
  avgSpeedKmh: 0,
  caloriesKcal: 0,
  mode: 'outdoor',
  createdAt: DateTime.utc(2026, 1, day),
);

http.Response _rows(http.Request request, List<WorkoutSession> sessions) =>
    http.Response(
      jsonEncode(
        sessions
            .map((s) => WorkoutSessionModel.fromEntity(s).toJson())
            .toList(),
      ),
      200,
      headers: {'content-type': 'application/json'},
      request: request,
    );

WorkoutRepositoryImpl _repo(
  _Client client, {
  _PendingStore? store,
  _Raw? raw,
  WorkoutProcessingRemoteDataSource? processing,
}) => WorkoutRepositoryImpl(
  WorkoutRemoteDataSource(client),
  raw ?? _Raw(client),
  processing ?? WorkoutProcessingRemoteDataSource(client),
  client,
  pendingSyncStore: store ?? _PendingStore(),
);

class _IodAcquisition extends Fake implements IodSensorAcquisitionService {
  int stops = 0;
  @override
  void stop() {
    stops++;
  }
}

class _IodStorage extends Fake implements IodExperimentStorage {}

class _IodClassifier extends Fake implements IodCompositeClassifier {}

class _Iod extends IodController {
  _Iod(_IodAcquisition acquisition, String sessionId)
    : super(
        acquisitionService: acquisition,
        storage: _IodStorage(),
        classifier: _IodClassifier(),
      ) {
    state = IodState(
      isRecording: true,
      sessionId: sessionId,
      currentPrediction: IodPrediction.unknown(reason: 'test'),
    );
  }
}

class _Coordinator extends Fake implements WorkoutRecordingCoordinator {
  @override
  Future<void> drainLocalWrites() async {}
  @override
  void dispose() {}
}

class _SeededRecord extends WorkoutSessionNotifier {
  _SeededRecord(super.ref, RecordingState status) {
    state = WorkoutSessionState(
      status: status,
      sessionId: 'discarded',
      activityType: 'cycling',
      trackingMode: 'outdoor',
    );
  }
}

class _FixedWatch extends Fake implements Stopwatch {
  @override
  Duration elapsed = Duration.zero;
  bool _running = false;
  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;
  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
  @override
  bool get isRunning => _running;
  @override
  void stop() {
    _running = false;
  }

  @override
  void start() {
    _running = true;
  }

  @override
  void reset() {
    elapsed = Duration.zero;
  }
}

class _ClockTestCoordinator extends _Coordinator {
  @override
  void reset() {}
  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}
}

class _ClockTestGps implements LocationTrackingService {
  @override
  Stream<Position> get positionStream => Stream<Position>.multi((_) {});
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ClockTestSteps implements StepTrackingService {
  @override
  Stream<WorkoutStepUpdate> get updateStream =>
      Stream<WorkoutStepUpdate>.multi((_) {});
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}
  @override
  Future<void>? flushPendingWalkingSteps() => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ClockTestAcquisition extends IodSensorAcquisitionService {
  @override
  void start() {}
  @override
  void stop() {}
}

class _MutableRecord extends _SeededRecord {
  _MutableRecord(Ref ref) : super(ref, RecordingState.active);
  void publish(WorkoutSessionState next) => state = next;
}

class _RetryRepo extends WorkoutRepositoryImpl {
  _RetryRepo(_Client client, this.failFirst)
    : super(
        WorkoutRemoteDataSource(client),
        _Raw(client),
        _Processing(client),
        client,
        pendingSyncStore: _PendingStore(),
      );
  bool failFirst;
  final terminalWrites = <WorkoutSession>[];
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    terminalWrites.add(session);
    if (failFirst) {
      failFirst = false;
      throw const FileSystemException('injected I/O');
    }
    await super.cacheSessionLocal(session, isSynced: isSynced);
  }

  @override
  Future<void> syncPendingData() async {}
}

StructuredRunningProgram _pauseProgram() => const StructuredRunningProgram(
  id: 'boundary',
  titleKey: 'boundary',
  badgeEn: 'Test',
  badgeVi: 'Test',
  targetDistance: '',
  targetPace: '',
  targetZone: '',
  cadence: '',
  descriptionEn: '',
  descriptionVi: '',
  instructionsEn: [],
  instructionsVi: [],
  steps: [
    ProgramStep(
      id: 'first',
      titleEn: 'First',
      titleVi: 'First',
      durationSeconds: 30,
      phaseType: ProgramPhaseType.run,
      targetPaceDisplay: '',
      targetHrZone: '',
      tipEn: '',
      tipVi: '',
    ),
    ProgramStep(
      id: 'next',
      titleEn: 'Next',
      titleVi: 'Next',
      durationSeconds: 30,
      phaseType: ProgramPhaseType.walk,
      targetPaceDisplay: '',
      targetHrZone: '',
      tipEn: '',
      tipVi: '',
    ),
  ],
);

class _FlowRecord extends _SeededRecord {
  _FlowRecord(Ref ref) : super(ref, RecordingState.active);
  int discarded = 0, stopped = 0;
  @override
  Future<void> discardWorkout() async {
    discarded++;
  }

  @override
  Future<void> stopWorkout() async {
    stopped++;
  }
}

class _RefreshRepo extends WorkoutRepositoryImpl {
  _RefreshRepo(_Client client, this.session, {this.retryAt})
    : super(
        WorkoutRemoteDataSource(client),
        _Raw(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: _PendingStore(),
      );
  WorkoutSession? session;
  DateTime? retryAt;
  int passes = 0, fetches = 0;
  @override
  Future<DateTime?> nextPendingSyncAttempt(String userId) async => retryAt;
  @override
  Future<void> syncPendingData() async {
    passes++;
    if (retryAt != null && !DateTime.now().isBefore(retryAt!)) retryAt = null;
  }

  @override
  Future<List<WorkoutSession>> getSessionsLocal(String userId) async =>
      session == null ? [] : [session!];
  @override
  Future<List<WorkoutSession>> fetchSessionsRemote(String userId) async {
    fetches++;
    return session == null ? [] : [session!];
  }

  @override
  Future<void> replaceLocalCache(
    String userId,
    List<WorkoutSession> sessions,
  ) async {}
}

class _Sensor extends Fake implements WorkoutSensorPort {
  final gps = StreamController<Position>.broadcast();
  Completer<void>? wait;
  int starts = 0, stops = 0;
  Completer<Position?>? lastKnown;
  @override
  Future<Position?> getLastKnownPosition(
    LocationTrackingService service,
  ) async => lastKnown == null ? null : await lastKnown!.future;
  @override
  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position) onPosition,
    void Function(Object, StackTrace)? onError,
    void Function()? onDone,
  }) async {
    starts++;
    final sub = gps.stream.listen(onPosition);
    await wait?.future;
    return sub;
  }

  @override
  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  }) async {
    stops++;
    await subscription?.cancel();
  }
}

class _StepSensor extends _Sensor {
  final stepStream = StreamController<WorkoutStepUpdate>.broadcast();
  final completeStepStart = Completer<void>();
  int stepStops = 0;
  @override
  Future<StreamSubscription<WorkoutStepUpdate>> startWorkoutStepTracking({
    required StepTrackingService stepService,
    required void Function(WorkoutStepUpdate) onStepUpdate,
    String? activityType,
  }) async {
    final subscription = stepStream.stream.listen(onStepUpdate);
    await completeStepStart.future;
    return subscription;
  }

  @override
  Future<void> stopStepTracking({
    required StepTrackingService stepService,
    required StreamSubscription<dynamic>? subscription,
  }) async {
    stepStops++;
    await subscription?.cancel();
  }
}

class _Diagnostics extends Fake implements RecordGpsDiagnostics {}

class _Environment extends WorkoutEnvironmentController {
  Completer<void>? wait;
  int stops = 0;
  @override
  Future<void> start({
    required String activityType,
    required void Function(ClassifierEvent) onEvent,
    EnvironmentRuleCalibration? ruleCalibration,
    String? deviceKey,
  }) async {
    await wait?.future;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

class _AcquisitionHarness {
  final sensor = _Sensor();
  late final subscriptions = RecordSensorSubscriptions(sensor);
  final location = LocationTrackingService();
  final environment = _Environment();
  final timers = RecordTimerRegistry();
  WorkoutSessionState state = WorkoutSessionState(
    status: RecordingState.active,
    sessionId: 'acquire',
    activityType: 'walking',
    trackingMode: 'outdoor',
  );
  late final feature = RecordSensorAcquisitionFeature(
    readState: () => state,
    publish: (next) => state = next,
    isMounted: () => true,
    now: DateTime.now,
    locationService: () => location,
    stepService: StepTrackingService.new,
    sensorController: sensor,
    subscriptions: subscriptions,
    environmentController: environment,
    sensorBootstrapper: const WorkoutSensorBootstrapper(),
    sessionStarter: const WorkoutSessionStarter(),
    gpsTimeline: RecordGpsTimeline(),
    timers: timers,
    diagnostics: _Diagnostics(),
    gpsFilter: () => GpsSmoothingService(),
    onPosition: (_) {},
    onStepUpdate: (_) {},
    onEnvironmentChanged: (_) {},
    recoverGps: (_, _) async {},
    reconcileDistanceSource: () {},
    refreshIndoorWatchdog: () {},
    startCalorieTimer: () {},
  );
  Future<void> close() async {
    subscriptions.dispose();
    timers.cancelAll();
    await Future<void>.delayed(Duration.zero);
    await sensor.gps.close();
  }
}

class _Live extends IosLiveActivityService {
  @override
  bool get isSupportedPlatform => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'synthetic',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() async => Supabase.instance.dispose());
  test('R2 A1-01 first and second lap dispatch preserve previous split', () {
    const first = WorkoutLapSplit(
      index: 1,
      distanceKm: 1,
      durationSeconds: 300,
      paceMinPerKm: 5,
    );
    const second = WorkoutLapSplit(
      index: 2,
      distanceKm: 1,
      durationSeconds: 310,
      paceMinPerKm: 5.16,
    );
    WorkoutSessionState state(List<WorkoutLapSplit> splits) =>
        WorkoutSessionState(
          status: RecordingState.active,
          activityType: 'running',
          trackingMode: 'outdoor',
          lapSplits: splits,
        );
    final calls = <(WorkoutLapSplit, WorkoutLapSplit?)>[];
    void dispatch(List<WorkoutLapSplit> before, List<WorkoutLapSplit> after) =>
        dispatchRecordSessionEvents(
          prev: state(before),
          next: state(after),
          requireGps: true,
          onError: (_) => fail('unexpected error'),
          onFinished: (_) => fail('unexpected finish'),
          onLap: (latest, previous) => calls.add((latest, previous)),
        );
    dispatch([], [first]);
    dispatch([first], [first, second]);
    dispatch([first, second], [first, second]);
    expect(calls, [(first, null), (second, first)]);
  });
  test('R2 A1-20 pause boundary consumes final active second', () {
    final program = RunningProgramsScreen.programs.first;
    final admitted = canAdvanceGuidedStep(
      program: program,
      isCompleted: false,
      status: RecordingState.paused,
      previousStatus: RecordingState.active,
      isPreparing: false,
    );
    expect(admitted, true);
    final result = computeGuidedStepAdvance(
      program: program,
      currentStepIndex: 1,
      currentElapsedSeconds: program.steps[1].durationSeconds - 1,
      deltaSeconds: 1,
    );
    expect(result.stepIndex, 2);
    expect(result.stepElapsedSeconds, 0);
    expect(
      canAdvanceGuidedStep(
        program: program,
        isCompleted: false,
        status: RecordingState.paused,
        previousStatus: RecordingState.paused,
        isPreparing: false,
      ),
      false,
    );
  });
  for (final lag in [1, 4]) {
    testWidgets(
      'R2 A1-20 Record listener advances at 29 to 30 Pause lag=$lag',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late _MutableRecord record;
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue(_a),
            workoutRecordingCoordinatorProvider.overrideWithValue(
              _Coordinator(),
            ),
            workoutSessionProvider.overrideWith(
              (ref) => record = _MutableRecord(ref),
            ),
            metricUnitsPreferenceProvider.overrideWith((_) async => true),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: RecordScreen(
                activityType: 'running',
                requireGps: false,
                guidedProgram: _pauseProgram(),
              ),
            ),
          ),
        );
        await tester.pump();
        record.publish(
          container
              .read(workoutSessionProvider)
              .copyWith(durationSeconds: 30 - lag),
        );
        await tester.pump();
        expect(
          tester
              .widget<RecordScreenShell>(find.byType(RecordScreenShell))
              .config
              .guidedStepIndex,
          0,
        );
        record.publish(
          container
              .read(workoutSessionProvider)
              .copyWith(status: RecordingState.paused, durationSeconds: 30),
        );
        await tester.pump();
        final hud = tester
            .widget<RecordScreenShell>(find.byType(RecordScreenShell))
            .config;
        expect(hud.guidedStepIndex, 1);
        expect(hud.stepElapsedSeconds, 0);
        record.publish(
          container
              .read(workoutSessionProvider)
              .copyWith(status: RecordingState.active),
        );
        await tester.pump();
        expect(
          tester
              .widget<RecordScreenShell>(find.byType(RecordScreenShell))
              .config
              .stepElapsedSeconds,
          0,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }
  test('S2-02 summary retains one-point route and trailing singleton', () {
    const a = LatLng(10, 106), b = LatLng(10.1, 106.1), c = LatLng(10.2, 106.2);
    final one = buildWorkoutSummaryScreen(
      'one',
      WorkoutSessionState(
        status: RecordingState.finished,
        activityType: 'walking',
        trackingMode: 'outdoor',
        filteredRoutePoints: [a],
        smoothedRouteSegments: [
          [a],
        ],
      ),
    );
    expect(one.routePoints, [a]);
    expect(one.routeSegments, [
      [a],
    ]);
    final trailing = buildWorkoutSummaryScreen(
      'trailing',
      WorkoutSessionState(
        status: RecordingState.finished,
        activityType: 'walking',
        trackingMode: 'outdoor',
        smoothedRouteSegments: [
          [a, b],
          [c],
        ],
      ),
    );
    expect(trailing.routeSegments, [
      [a, b],
      [c],
    ]);
  });
  test('S2-07 late native GPS start is stopped after Pause', () async {
    final sensor = _Sensor()..wait = Completer<void>();
    final subscriptions = RecordSensorSubscriptions(sensor);
    final location = LocationTrackingService();
    final starting = subscriptions.startGps(
      locationService: location,
      activityType: 'walking',
      onPosition: (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    final stopping = subscriptions.stopGps(location);
    final stoppedBeforeCompletion = sensor.stops;
    sensor.wait!.complete();
    await starting;
    await stopping;
    expect(sensor.stops, greaterThan(stoppedBeforeCompletion));
    subscriptions.dispose();
    await sensor.gps.close();
  });
  test(
    'S2-08 dispose stops native acquisition, not just its Dart listener',
    () async {
      final sensor = _Sensor();
      final subscriptions = RecordSensorSubscriptions(sensor);
      await subscriptions.startGps(
        locationService: LocationTrackingService(),
        activityType: 'walking',
        onPosition: (_) {},
      );
      subscriptions.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(sensor.stops, 1);
      await sensor.gps.close();
    },
  );
  test('S2-07 environment await is fenced before GPS launch', () async {
    final h = _AcquisitionHarness();
    addTearDown(h.close);
    h.environment.wait = Completer<void>();
    final plan = const WorkoutSessionStarter().createPlan(
      sessionId: 'acquire',
      activityType: 'walking',
      requiresGps: true,
      strideLengthMeters: 0,
      startedAt: DateTime.now(),
      outdoorMode: 'outdoor',
      indoorMode: 'indoor',
      recordingSource: 'unavailable',
    );
    final start = h.feature.initServicesInBackground(plan);
    await Future<void>.delayed(Duration.zero);
    h.state = h.state.copyWith(status: RecordingState.paused);
    await h.subscriptions.stopGps(h.location);
    h.environment.wait!.complete();
    await start;
    expect(h.sensor.starts, 0);
    expect(h.state.status, RecordingState.paused);
  });
  test(
    'S2-07 last-known await cannot cross Pause and Resume generation',
    () async {
      final h = _AcquisitionHarness();
      addTearDown(h.close);
      h.sensor.lastKnown = Completer<Position?>();
      final start = h.feature.startGpsBackground('walking');
      await Future<void>.delayed(Duration.zero);
      h.state = h.state.copyWith(status: RecordingState.paused);
      await h.subscriptions.stopGps(h.location);
      h.state = h.state.copyWith(status: RecordingState.active);
      h.sensor.lastKnown!.complete(null);
      await start;
      expect(h.sensor.starts, 0);
      expect(h.timers.isActive(RecordTimerKind.gpsHealth), false);
    },
  );
  test('S2-08 old disposal cannot stop a newer recording source', () async {
    final sensor = _Sensor()..wait = Completer<void>();
    final location = LocationTrackingService();
    final old = RecordSensorSubscriptions(sensor),
        fresh = RecordSensorSubscriptions(sensor);
    final first = old.startGps(
      locationService: location,
      activityType: 'walking',
      onPosition: (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    final next = fresh.startGps(
      locationService: location,
      activityType: 'walking',
      onPosition: (_) {},
    );
    old.dispose();
    sensor.wait!.complete();
    await first;
    await next;
    await Future<void>.delayed(Duration.zero);
    expect(sensor.stops, 1);
    expect(fresh.hasGps, true);
    fresh.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(sensor.stops, 2);
    await sensor.gps.close();
  });
  test('S2-08 late native step start is shut down after disposal', () async {
    final sensor = _StepSensor();
    final subscriptions = RecordSensorSubscriptions(sensor);
    final start = subscriptions.startWorkoutSteps(
      stepService: StepTrackingService(),
      activityType: 'walking',
      onStep: (_) {},
    );
    await Future<void>.delayed(Duration.zero);
    subscriptions.dispose();
    sensor.completeStepStart.complete();
    await start;
    await Future<void>.delayed(Duration.zero);
    expect(sensor.stepStops, 1);
    expect(subscriptions.hasSteps, false);
    await sensor.gps.close();
    await sensor.stepStream.close();
  });

  for (final sameSession in [true, false]) {
    test(
      'S2-08 container disposal stops only owned IOD session same=$sameSession',
      () async {
        final acquisition = _IodAcquisition();
        final iod = _Iod(acquisition, sameSession ? 'discarded' : 'newer');
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue(_a),
            iodControllerProvider.overrideWith((_) => iod),
            workoutRecordingCoordinatorProvider.overrideWithValue(
              _Coordinator(),
            ),
            workoutSessionProvider.overrideWith(
              (ref) => _SeededRecord(ref, RecordingState.active),
            ),
          ],
        );
        container.listen(workoutSessionProvider, (_, _) {});
        container.dispose();
        expect(acquisition.stops, sameSession ? 1 : 0);
        await Future<void>.delayed(Duration.zero);
      },
    );
  }
  test('S2-15 Live Activity sends explicit unavailable calories', () async {
    Map? payload;
    const channel = MethodChannel('aetron/live_activity');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          payload = call.arguments as Map;
          return null;
        });
    await _Live().syncWorkout(
      activityType: 'walking',
      trackingMode: 'outdoor',
      status: 'active',
      durationSeconds: 1,
      distanceMeters: 0,
      avgSpeedKmh: 0,
      caloriesBurned: 0,
    );
    expect(payload!.containsKey('caloriesAvailable'), true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'S2-15 payload preserves partial and sub-kcal on ended activity',
    () async {
      Map? payload;
      const channel = MethodChannel('aetron/live_activity');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            payload = call.arguments as Map;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await (_Live() as dynamic).endWorkout(
        activityType: 'walking',
        trackingMode: 'outdoor',
        durationSeconds: 30,
        distanceMeters: 20.0,
        avgSpeedKmh: 2.4,
        caloriesBurned: 0,
        caloriesAvailable: true,
        caloriesPartial: true,
        caloriesLessThanOne: true,
      );
      expect(payload!['status'], 'ended');
      expect(payload!['caloriesAvailable'], true);
      expect(payload!['caloriesPartial'], true);
      expect(payload!['caloriesLessThanOne'], true);
    },
  );
  testWidgets('S2-14 Stop sheet reaches Discard and returns without saving', (
    tester,
  ) async {
    late _FlowRecord notifier;
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWithValue(_a),
        workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
        workoutSessionProvider.overrideWith(
          (ref) => notifier = _FlowRecord(ref),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Consumer(
                      builder: (context, ref, _) => Scaffold(
                        body: TextButton(
                          onPressed: () => runStopWorkoutFlow(
                            context: context,
                            ref: ref,
                            activityType: 'cycling',
                            useMetricUnits: true,
                            currentLang: AppLanguage.en,
                            isMounted: () => context.mounted,
                            onOpenSummary: (_) => false,
                          ),
                          child: const Text('Stop'),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open record'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Discard workout'), findsOneWidget);
    await tester.ensureVisible(find.text('Discard workout'));
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();
    expect(find.text('Discard workout?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(notifier.discarded, 1);
    expect(notifier.stopped, 0);
    expect(find.text('Open record'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  test(
    'S2-15 Swift decodes legacy state and formats calorie disclosure',
    () async {
      final attributes = File(
        'ios/Shared/WorkoutLiveActivityAttributes.swift',
      ).readAsStringSync();
      final content = attributes.substring(
        attributes.indexOf('  public struct ContentState'),
        attributes.indexOf('  var workoutName'),
      );
      final widget = File(
        'ios/WorkoutLiveActivity/WorkoutLiveActivityWidget.swift',
      ).readAsStringSync();
      final formatter = widget.substring(
        widget.indexOf('private func _caloriesText'),
      );
      final temp = await Directory.systemTemp.createTemp(
        'aetron-live-activity-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final harness = File('${temp.path}/main.swift');
      await harness.writeAsString(
        'import Foundation\nstruct WorkoutLiveActivityAttributes {\n$content\n}\n$formatter\n'
        r'''
let old = #"{"activityType":"walking","trackingMode":"outdoor","status":"active","durationSeconds":1,"distanceMeters":0,"avgSpeedKmh":0,"caloriesBurned":0,"useMetricUnits":true,"languageCode":"en","updatedAt":0}"#
var state = try JSONDecoder().decode(WorkoutLiveActivityAttributes.ContentState.self, from: Data(old.utf8))
precondition(_caloriesText(state) == "--")
state.caloriesAvailable = true
state.caloriesPartial = true
state.caloriesBurned = 8
precondition(_caloriesText(state) == "~8 kcal")
state.caloriesLessThanOne = true
precondition(_caloriesText(state) == "<1 kcal")
state.status = "ended"
precondition(_caloriesText(state) == "<1 kcal")
state.caloriesAvailable = false
precondition(_caloriesText(state) == "--")
print("Live Activity disclosure 5/5 PASS")
''',
      );
      final result = await Process.run('xcrun', ['swift', harness.path]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, contains('5/5 PASS'));
    },
    skip: !Platform.isMacOS,
  );

  test('S2-05 slow shell cannot resurrect deleted UUID', () async {
    final release = Completer<void>(), started = Completer<void>();
    final writes = <String>[];
    final client = _Client(
      MockClient((request) async {
        if (request.method == 'POST') {
          started.complete();
          await release.future;
          writes.add('upsert');
        }
        if (request.method == 'DELETE') writes.add('delete');
        return http.Response('', 204, request: request);
      }),
    );
    final remote = WorkoutRemoteDataSource(client);
    final saving = remote.createSessionShell(
      id: 'race',
      userId: _a,
      activityType: 'walking',
      mode: 'outdoor',
      startedAt: DateTime.utc(2026),
      createdAt: DateTime.utc(2026),
    );
    await started.future;
    final deleting = remote.deleteSession('race');
    await Future<void>.delayed(Duration.zero);
    release.complete();
    await Future.wait([saving, deleting]);
    expect(writes, ['upsert', 'delete']);
    await client.dispose();
  });
  final nativeLib = File(
    '${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib',
  );
  group('isolated archive', () {
    late Directory temp;
    setUpAll(() async {
      temp = await Directory.systemTemp.createTemp('aetron-f1-');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => temp.path,
          );
      await Isar.initializeIsarCore(
        libraries: {
          Abi.macosArm64: nativeLib.path,
          Abi.macosX64: nativeLib.path,
        },
      );
      await LocalDB.init();
    });
    tearDownAll(() async {
      await Isar.getInstance()?.close();
      await temp.delete(recursive: true);
    });
    test(
      'R2 A1-02 terminal checkpoint replacement survives clock reversal and I/O retry',
      () async {
        for (final retry in [false, true]) {
          final id = 'r2-clock-$retry';
          final checkpoint = _session(id).copyWith(
            startedAt: DateTime.utc(2026, 1, 1, 10),
            endedAt: DateTime.utc(2026, 1, 1, 10, 5),
            routeMatchMetricsJson: '{"recording_checkpoint":true}',
          );
          await LocalDB.saveSession(LocalWorkout.fromEntity(checkpoint));
          final terminal = checkpoint.copyWith(
            endedAt: DateTime.utc(2026, 1, 1, 10, 4, 3),
            routeMatchMetricsJson: '{}',
          );
          var attempts = 0;
          Future<void> stop() async {
            if (retry && attempts++ == 0) {
              throw const FileSystemException('injected write error');
            }
            await LocalDB.saveSession(LocalWorkout.fromEntity(terminal));
          }

          if (retry) {
            await expectLater(stop(), throwsA(isA<FileSystemException>()));
          }
          await stop();
          expect(
            LocalDB.isRecordingCheckpoint((await LocalDB.getSessionById(id))!),
            false,
          );
          await expectLater(
            LocalDB.saveSession(LocalWorkout.fromEntity(checkpoint)),
            throwsStateError,
          );
          await expectLater(
            LocalDB.saveSession(
              LocalWorkout.fromEntity(
                terminal.copyWith(
                  endedAt: terminal.endedAt.subtract(
                    const Duration(seconds: 1),
                  ),
                ),
              ),
            ),
            throwsStateError,
          );
        }
      },
    );
    for (final guest in [true, false]) {
      for (final offline in [true, false]) {
        test('R2 A1-03 orphan discard guest=$guest offline=$offline', () async {
          final id = 'r2-orphan-$guest-$offline';
          final client = _Client(
            MockClient((request) async {
              if (offline) throw const SocketException('offline');
              return http.Response('', 204, request: request);
            }),
          );
          if (guest) client.fakeAuth.userId = null;
          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: _Raw(client),
            workoutRemote: WorkoutRemoteDataSource(client),
            processingRemote: _Processing(client),
            currentUserId: () => client.fakeAuth.userId,
          );
          coordinator.bufferRawGpsPoint(
            Position(
              longitude: 106,
              latitude: 10,
              timestamp: DateTime.utc(2026),
              accuracy: 5,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 1,
              speedAccuracy: 0,
            ),
            workoutId: id,
          );
          coordinator.bufferRawStepInterval(
            2,
            startedAt: DateTime.utc(2026),
            workoutId: id,
            observationTime: DateTime.utc(2026).add(const Duration(seconds: 1)),
          );
          await coordinator.drainLocalWrites();
          coordinator.dispose();
          expect(await LocalDB.getSessionById(id), isNull);
          await _repo(client).deleteSession(id);
          expect(await LocalDB.getPointsForSession(id), isEmpty);
          expect(await LocalDB.getStepIntervalsForSession(id), isEmpty);
          expect(await LocalDB.getSessionById(id), isNull);
          await client.dispose();
        });
      }
    }
    for (final futureGps in [true, false]) {
      test(
        'R2 ${futureGps ? 'A1-08 future GPS' : 'A1-10 late steps'} checkpoint custody',
        () async {
          final id = 'r2-custody-$futureGps';
          final base = _session(id);
          final point = LocalGPSPoint()
            ..sessionId = id
            ..timestamp = base.endedAt.add(
              Duration(seconds: futureGps ? 2 : -2),
            )
            ..receivedAt = base.endedAt.subtract(const Duration(seconds: 1))
            ..latitude = 10
            ..longitude = 106
            ..confidence = 'good';
          final step = LocalStepInterval()
            ..sessionId = id
            ..intervalStart = base.startedAt
            ..intervalEnd = base.endedAt.subtract(const Duration(seconds: 4))
            ..stepsCount = 1;
          await LocalDB.saveRawGpsPoint(point);
          await LocalDB.saveRawStepInterval(step);
          final evidence = {
            'version': 1,
            'gps_max_local_id': point.id,
            'step_max_local_id': step.id,
            'gps': [
              [
                point.timestamp.microsecondsSinceEpoch,
                point.latitude,
                point.longitude,
              ],
            ],
            'steps': [
              [
                step.intervalStart.microsecondsSinceEpoch,
                step.intervalEnd.microsecondsSinceEpoch,
                step.stepsCount,
                step.deviceSource,
              ],
            ],
          };
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(
              base.copyWith(
                steps: 1,
                routeMatchMetricsJson: jsonEncode({
                  'recording_recovered': true,
                  'raw_gps_fix_count': 1,
                  'checkpoint_evidence': evidence,
                  'raw_evidence_cutoff': base.endedAt.toIso8601String(),
                }),
              ),
            ),
          );
          await LocalDB.saveRawStepInterval(
            LocalStepInterval()
              ..sessionId = id
              ..intervalStart = step.intervalEnd
              ..intervalEnd = base.endedAt.subtract(const Duration(seconds: 1))
              ..stepsCount = 2,
          );
          final client = _Client(
            MockClient(
              (request) async => http.Response(
                '{}',
                200,
                headers: {'content-type': 'application/json'},
                request: request,
              ),
            ),
          );
          final raw = _Raw(client);
          final processing = _Processing(client);
          await _repo(
            client,
            raw: raw,
            processing: processing,
          ).syncPendingData();
          expect(raw.uploaded.where((w) => w == id).length, 1);
          expect(
            raw.stepUploads
                .where((w) => w.workoutId == id)
                .map((w) => w.stepsCount),
            [1],
          );
          expect(processing.jobs, contains(id));
          expect((await LocalDB.getSessionById(id))!.isSynced, true);
          expect((await LocalDB.getStepIntervalsForSession(id)).length, 2);
          await client.dispose();
        },
      );
    }
    test(
      'R2 A1-19 isolated empty unsynced session has no retry timer',
      () async {
        final client = _Client(
          MockClient((request) async => _rows(request, [])),
        );
        client.fakeAuth.userId = 'r2-empty-owner';
        final empty = _session(
          'r2-empty',
          owner: 'r2-empty-owner',
          duration: 0,
        );
        await LocalDB.saveSession(LocalWorkout.fromEntity(empty));
        final repo = _repo(client);
        final deadline = await repo.nextPendingSyncAttempt('r2-empty-owner');
        fakeAsync((clock) {
          var wakes = 0;
          if (deadline != null) {
            Timer(deadline.difference(DateTime.now()), () => wakes++);
          }
          clock.elapse(const Duration(minutes: 2));
          expect(wakes, 0);
          expect(clock.nonPeriodicTimerCount, 0);
        });
        expect(deadline, isNull);
        await client.dispose();
      },
    );
    for (final retry in [false, true]) {
      test(
        'R2 A1-02 actual Stop clock reversal retry=$retry freezes monotonic end',
        () async {
          final id = retry
              ? '00000000-0000-4000-8000-000000000021'
              : '00000000-0000-4000-8000-000000000020';
          final start = DateTime.utc(2026, 1, 1, 10);
          final checkpoint = _session(id).copyWith(
            startedAt: start,
            endedAt: start.add(const Duration(minutes: 5)),
            durationSec: 300,
            routeMatchMetricsJson: '{"recording_checkpoint":true}',
          );
          await LocalDB.saveSession(LocalWorkout.fromEntity(checkpoint));
          final client = _Client(
            MockClient((request) async => _rows(request, [])),
          );
          final repo = _RetryRepo(client, retry);
          final watch = _FixedWatch();
          var wall = start;
          final acquisition = _ClockTestAcquisition();
          addTearDown(acquisition.dispose);
          final container = ProviderContainer(
            overrides: [
              currentUserIdProvider.overrideWithValue(_a),
              workoutRepositoryProvider.overrideWithValue(repo),
              workoutListProvider.overrideWith(_EmptyList.new),
              workoutRecordingCoordinatorProvider.overrideWithValue(
                _ClockTestCoordinator(),
              ),
              userProfileProvider(_a).overrideWith((_) async => null),
              iodAcquisitionServiceProvider.overrideWithValue(acquisition),
              locationTrackingServiceProvider.overrideWithValue(
                _ClockTestGps(),
              ),
              stepTrackingServiceProvider.overrideWithValue(_ClockTestSteps()),
              workoutRecordingClockProvider.overrideWithValue((
                now: () => wall,
                stopwatch: () => watch,
              )),
              workoutSessionProvider.overrideWith((ref) => _MutableRecord(ref)),
            ],
          );
          final keep = container.listen(workoutSessionProvider, (_, _) {});
          final record =
              container.read(workoutSessionProvider.notifier) as _MutableRecord;
          record.publish(
            WorkoutSessionState(
              status: RecordingState.idle,
              activityType: 'walking',
              trackingMode: 'indoor',
            ),
          );
          record.startWorkout('walking');
          await pumpEventQueue();
          watch.elapsed = const Duration(seconds: 303);
          wall = start.add(const Duration(minutes: 4, seconds: 3));
          record.publish(
            WorkoutSessionState(
              status: RecordingState.active,
              sessionId: id,
              activityType: 'walking',
              trackingMode: 'indoor',
              startedAt: start,
              durationSeconds: 303,
            ),
          );
          await record.stopWorkout();
          if (retry) {
            expect(
              container.read(workoutSessionProvider).status,
              RecordingState.error,
            );
            await record.stopWorkout();
            expect(repo.terminalWrites.length, 2);
            expect(
              identical(repo.terminalWrites[0], repo.terminalWrites[1]),
              true,
            );
          }
          expect(
            container.read(workoutSessionProvider).status,
            RecordingState.finished,
          );
          final saved = (await LocalDB.getSessionById(id))!;
          expect(saved.durationSec, 303);
          expect(
            saved.endedAt.toUtc(),
            start.add(const Duration(seconds: 303)),
          );
          keep.close();
          container.dispose();
          await client.dispose();
        },
      );
    }
    test(
      'R2 checkpoint boundary snapshots receipt order before delayed durability',
      () async {
        const id = 'r2-boundary-admission';
        final client = _Client(
          MockClient((request) async => _rows(request, [])),
        );
        final pending = Completer<void>();
        final lateDurable = Completer<void>();
        final coordinator = WorkoutRecordingCoordinator(
          rawTracking: _Raw(client),
          workoutRemote: WorkoutRemoteDataSource(client),
          processingRemote: _Processing(client),
          currentUserId: () => _a,
          persistGps: (p) async {
            if (p.latitude == 10) await pending.future;
            await LocalDB.saveRawGpsPoint(p);
            if (p.latitude != 10) lateDurable.complete();
          },
        );
        final start = DateTime.utc(2026);
        coordinator.bufferRawGpsPoint(
          Position(
            longitude: 106,
            latitude: 10,
            timestamp: start.add(const Duration(seconds: 12)),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: 1,
            speedAccuracy: 0,
          ),
          workoutId: id,
          receivedAt: start.add(const Duration(seconds: 9)),
        );
        coordinator.bufferRawStepInterval(
          1,
          startedAt: start,
          workoutId: id,
          observationTime: start.add(const Duration(seconds: 6)),
        );
        final base = _session(id).copyWith(
          routeMatchMetricsJson:
              '{"scientific_result_version":1,"raw_gps_fix_count":1}',
        );
        final queue = RecordingPersistence<WorkoutSessionFinalization>();
        final feature = RecordCheckpointFeature(
          timers: RecordTimerRegistry(),
          store: const LocalRecordCheckpointStore(),
          readSession: () => WorkoutSessionState(
            status: RecordingState.active,
            activityType: 'walking',
            trackingMode: 'outdoor',
            durationSeconds: 60,
          ),
          isMounted: () => true,
          queue: () => queue,
          pauseSaved: () => false,
          prepareSnapshot: () => WorkoutSessionFinalization(
            sessionId: id,
            caloriesBurned: 0,
            avgSpeedKmh: 0,
            gpsAnalysis: const WorkoutGpsAnalysis(),
            session: base,
          ),
          repository: () => _repo(client),
          markPauseSaved: () {},
          captureEvidence: coordinator.captureCheckpointEvidence,
        );
        final captured = feature.persist();
        coordinator.bufferRawStepInterval(
          2,
          startedAt: start,
          workoutId: id,
          observationTime: start.add(const Duration(seconds: 9)),
        );
        coordinator.bufferRawGpsPoint(
          Position(
            longitude: 106,
            latitude: 10.1,
            timestamp: start.add(const Duration(seconds: 8)),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: 1,
            speedAccuracy: 0,
          ),
          workoutId: id,
          receivedAt: start.add(const Duration(seconds: 11)),
        );
        await lateDurable.future;
        pending.complete();
        await captured;
        final saved = (await LocalDB.getSessionById(id))!;
        expect(LocalDB.isRecordingCheckpoint(saved), true);
        final metadata = jsonDecode(saved.routeMatchMetricsJson) as Map;
        final boundary = metadata['checkpoint_evidence'] as Map;
        expect((boundary['gps'] as List).length, 1);
        expect((boundary['steps'] as List).length, 1);
        final archived = await LocalDB.getStepIntervalsForSession(id);
        expect(archived.length, 2);
        expect(boundary['step_max_local_id'], archived.first.id);
        final recovered = saved.toEntity().copyWith(
          routeMatchMetricsJson: jsonEncode({
            ...metadata,
            'recording_checkpoint': false,
            'recording_recovered': true,
          }),
        );
        final payload = WorkoutRemoteDataSource.buildResearchResult(recovered);
        expect((payload!['audit'] as Map)['checkpoint_evidence'], boundary);
        final gps = await LocalDB.getPointsForSession(id);
        expect(gps.length, 2);
        expect(gps.first.id, lessThan(gps.last.id));
        final window = WorkoutEvidenceWindow(recovered);
        expect(gps.where(window.includesGps).map((p) => p.latitude), [10.0]);
        expect(
          archived.last.id,
          greaterThan(boundary['step_max_local_id'] as int),
        );
        coordinator.dispose();
        await client.dispose();
      },
    );
    test('S2-01 rejected-only modern canonical route stays empty', () async {
      final session = _session('rejected').copyWith(
        routeMatchMetricsJson: jsonEncode({
          'distance_selection_policy': 'adaptive_exclusive_intervals_v1',
          'raw_gps_fix_count': 1,
          'coverage': {},
        }),
      );
      await LocalDB.saveSession(LocalWorkout.fromEntity(session));
      await LocalDB.savePoints([
        LocalGPSPoint()
          ..sessionId = session.id
          ..timestamp = session.endedAt
          ..latitude = 10
          ..longitude = 106
          ..confidence = 'rejected',
      ]);
      final client = _Client(MockClient((request) async => _rows(request, [])));
      final repo = _repo(client);
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue(_a),
          workoutRepositoryProvider.overrideWithValue(repo),
          workoutListProvider.overrideWith(_EmptyList.new),
        ],
      );
      final route = await container.read(
        workoutRoutePresentationProvider(session.id).future,
      );
      expect(route.routePoints, isEmpty);
      expect(route.source, 'none');
      container.dispose();
      for (final metadata in [
        '{}',
        '{"client_research_summary":{"version":1,"coverage":{}}}',
      ]) {
        final indoor = session.copyWith(
          mode: 'indoor',
          routeMatchMetricsJson: metadata,
        );
        await LocalDB.saveSession(LocalWorkout.fromEntity(indoor));
        final next = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue(_a),
            workoutRepositoryProvider.overrideWithValue(repo),
            workoutListProvider.overrideWith(_EmptyList.new),
          ],
        );
        final result = await next.read(
          workoutRoutePresentationProvider(session.id).future,
        );
        expect(result.routePoints.length, metadata == '{}' ? 1 : 0);
        next.dispose();
      }
      await client.dispose();
    });

    for (final status in [RecordingState.active, RecordingState.paused]) {
      test(
        'S2-14 discard $status removes checkpoint and never saves History',
        () async {
          final session = _session('discarded');
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(
              session.copyWith(
                routeMatchMetricsJson: '{"recording_checkpoint":true}',
              ),
            ),
          );
          final deletes = <String>[];
          final client = _Client(
            MockClient((request) async {
              if (request.method == 'DELETE') {
                deletes.add(request.url.queryParameters['id']!);
              }
              return http.Response('', 204, request: request);
            }),
          );
          final repo = _repo(client);
          final container = ProviderContainer(
            overrides: [
              currentUserIdProvider.overrideWithValue(_a),
              workoutRepositoryProvider.overrideWithValue(repo),
              workoutRecordingCoordinatorProvider.overrideWithValue(
                _Coordinator(),
              ),
              workoutSessionProvider.overrideWith(
                (ref) => _SeededRecord(ref, status),
              ),
              workoutListProvider.overrideWith(_EmptyList.new),
            ],
          );
          final keep = container.listen(workoutSessionProvider, (_, _) {});
          final notifier = container.read(workoutSessionProvider.notifier);
          await (notifier as dynamic).discardWorkout();
          expect(await LocalDB.getSessionById(session.id), isNull);
          expect(
            container.read(workoutSessionProvider).status,
            RecordingState.idle,
          );
          expect(deletes, ['eq.discarded']);
          keep.close();
          container.dispose();
          await client.dispose();
        },
      );
    }
    test(
      'S2-06 due outbox wakes foreground without another UI event',
      () async {
        final client = _Client(
          MockClient((request) async => _rows(request, [])),
        );
        final repo = _RefreshRepo(
          client,
          null,
          retryAt: DateTime.now().add(const Duration(milliseconds: 100)),
        );
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue(_a),
            workoutRepositoryProvider.overrideWithValue(repo),
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
          ],
        );
        final keep = container.listen(workoutListProvider, (_, _) {});
        await container.read(workoutListProvider.future);
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(repo.passes, greaterThanOrEqualTo(2));
        expect(repo.retryAt, isNull);
        keep.close();
        container.dispose();
        await client.dispose();
      },
    );
    test('S2-06 account change cancels pending foreground wake-up', () async {
      final client = _Client(MockClient((request) async => _rows(request, [])));
      final repo = _RefreshRepo(
        client,
        null,
        retryAt: DateTime.now().add(const Duration(milliseconds: 100)),
      );
      final selectedOwner = StateProvider<String?>((_) => _a);
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(selectedOwner)),
          workoutRepositoryProvider.overrideWithValue(repo),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
        ],
      );
      final keep = container.listen(workoutListProvider, (_, _) {});
      await container.read(workoutListProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      container.read(selectedOwner.notifier).state = null;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(repo.passes, 1);
      keep.close();
      container.dispose();
      await client.dispose();
    });
    test(
      'S2-10 open Details converges from pending to valid automatically',
      () async {
        final client = _Client(
          MockClient((request) async => _rows(request, [])),
        );
        final pending = _session('verdict');
        final repo = _RefreshRepo(client, pending);
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue(_a),
            workoutRepositoryProvider.overrideWithValue(repo),
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
          ],
        );
        final keep = container.listen(workoutProvider('verdict'), (_, _) {});
        await container.read(workoutProvider('verdict').future);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        repo.session = pending.copyWith(
          routeMatchMetricsJson: jsonEncode({
            'achievement_eligibility': {
              'version': 1,
              'authority': 'server',
              'status': 'valid',
              'evidence': {
                'credit_contract': {
                  'version': 1,
                  'distance': true,
                  'duration': true,
                  'steps': false,
                  'calories': false,
                  'workout': true,
                  'personal_records': true,
                  'distance_km': 1,
                  'duration_sec': 60,
                  'steps_count': null,
                  'calories_kcal': null,
                },
              },
            },
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 5200));
        expect(
          container
              .read(workoutProvider('verdict'))
              .valueOrNull
              ?.routeMatchMetricsJson,
          contains('"status":"valid"'),
        );
        final completedFetches = repo.fetches;
        await Future<void>.delayed(const Duration(milliseconds: 5100));
        expect(repo.fetches, completedFetches);
        keep.close();
        container.dispose();
        await client.dispose();
      },
    );
    test(
      'S2-09 recovery uploads only checkpoint evidence and retains later archive',
      () async {
        final session = _session('recovered').copyWith(
          steps: 1,
          routeMatchMetricsJson: jsonEncode({
            'recording_recovered': true,
            'raw_gps_fix_count': 1,
          }),
        );
        await LocalDB.saveSession(LocalWorkout.fromEntity(session));
        await LocalDB.savePoints([
          LocalGPSPoint()
            ..sessionId = session.id
            ..timestamp = session.endedAt
            ..latitude = 10
            ..longitude = 106
            ..confidence = 'good',
          LocalGPSPoint()
            ..sessionId = session.id
            ..timestamp = session.endedAt.add(const Duration(seconds: 1))
            ..latitude = 10.1
            ..longitude = 106.1
            ..confidence = 'good',
        ]);
        final client = _Client(
          MockClient(
            (request) async => http.Response(
              '{}',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            ),
          ),
        );
        await LocalDB.saveRawStepInterval(
          LocalStepInterval()
            ..sessionId = session.id
            ..intervalStart = session.startedAt
            ..intervalEnd = session.endedAt
            ..stepsCount = 1,
        );
        await LocalDB.saveRawStepInterval(
          LocalStepInterval()
            ..sessionId = session.id
            ..intervalStart = session.endedAt
            ..intervalEnd = session.endedAt.add(const Duration(seconds: 1))
            ..stepsCount = 2,
        );
        final raw = _Raw(client);
        final processing = _Processing(client);
        final repo = _repo(client, raw: raw, processing: processing);
        await repo.syncPendingData();
        expect(raw.uploaded.where((id) => id == session.id).length, 1);
        expect(
          raw.stepUploads
              .where((row) => row.workoutId == session.id)
              .map((row) => row.stepsCount),
          [1],
        );
        expect(processing.jobs, contains(session.id));
        expect((await LocalDB.getSessionById(session.id))!.isSynced, true);
        expect((await LocalDB.getPointsForSession(session.id)).length, 2);
        expect(
          (await LocalDB.getUnsyncedGpsPointsForSession(session.id)).length,
          1,
        );
        expect(
          (await LocalDB.getStepIntervalsForSession(
            session.id,
          )).map((row) => row.stepsCount),
          [1, 2],
        );
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(
            session.id,
          )).single.stepsCount,
          2,
        );
        await client.dispose();
      },
    );
  }, skip: !Platform.isMacOS || !nativeLib.existsSync());
}

class _EmptyList extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [];
}
