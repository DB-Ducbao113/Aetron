import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timing_feature.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';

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
  void stopTracking() {}
  @override
  bool get isCadenceAvailable => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Gps implements LocationTrackingService {
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo implements WorkoutRepository {
  WorkoutSession? saved;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved = session;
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

class _NativeRecordFixture {
  int nowUs = 0;
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  late final container = ProviderContainer(
    overrides: [
      currentUserIdProvider.overrideWith((_) => null),
      workoutRecordingClockProvider.overrideWithValue((
        now: () => at(nowUs),
        stopwatch: () => _Watch(() => nowUs),
      )),
      iodAcquisitionServiceProvider.overrideWithValue(acquisition),
      stepTrackingServiceProvider.overrideWithValue(steps),
      locationTrackingServiceProvider.overrideWithValue(gps),
      workoutRepositoryProvider.overrideWithValue(repo),
      workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
    ],
  );
  late final listener = container.listen(workoutSessionProvider, (_, _) {});
  WorkoutSessionState get state => container.read(workoutSessionProvider);
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  Future<void> start() async {
    listener;
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout('Walking');
    await pumpEventQueue();
    addTearDown(() async {
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  Future<void> gait(int fromMs, int toMs) async {
    for (var ms = fromMs; ms <= toMs; ms += 50) {
      nowUs = ms * 1000;
      acquisition.events.add((
        kind: MotionSensorKind.acceleration,
        timestamp: at(nowUs),
        magnitude: 2 + math.sin(2 * math.pi * 1.8 * ms / 1000),
      ));
      acquisition.events.add((
        kind: MotionSensorKind.rotation,
        timestamp: at(nowUs),
        magnitude: 0,
      ));
    }
    await pumpEventQueue();
  }

  Future<void> batch(
    int ms,
    int count, {
    int startMs = 0,
    double meters = 0,
  }) async {
    nowUs = ms * 1000;
    steps.events.add(
      WorkoutStepUpdate(
        totalSessionSteps: count,
        activeSessionSteps: count,
        deltaSteps: count,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(nowUs),
        capturedAt: at(nowUs),
        isPaused: false,
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceStartedAt: at(startMs * 1000),
        nativeDistanceDeltaMeters: meters,
      ),
    );
    await pumpEventQueue();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in ['first', 'second', 'promoted']) {
    test(
      'actual Record native energy $mode is coherent live Pause Stop saved',
      () async {
        final f = _NativeRecordFixture();
        await f.start();
        if (mode == 'promoted') {
          await f.gait(0, 2000);
          await f.batch(2000, 4);
          // Production hardware batches no longer wait for IMU promotion.
          expect(f.state.stepCount, 4);
          await f.gait(2050, 3500);
          expect(f.state.stepCount, 4);
        } else {
          await f.gait(0, 10000);
          await f.batch(10000, 20);
          expect(f.state.liveCaloriesAvailable, true);
          expect(f.state.caloriesBurned, greaterThan(0));
          if (mode == 'second') {
            await f.gait(10050, 20000);
            await f.batch(20000, 40, startMs: 10000, meters: 20);
          }
        }
        final live = f.state;
        expect(live.liveCaloriesAvailable, true);
        expect(
          live.distanceMeters,
          closeTo(
            mode == 'promoted'
                ? 4 * .7221
                : mode == 'second'
                ? 34.442
                : 14.442,
            1e-9,
          ),
        );
        expect(live.stepDistanceMeters, live.distanceMeters);
        await f.notifier.pauseWorkout();
        final paused = f.state;
        expect(paused.liveCaloriesAvailable, true);
        expect(paused.caloriesBurned, live.caloriesBurned);
        expect(paused.distanceMeters, live.distanceMeters);
        await f.notifier.stopWorkout();
        expect(f.state.caloriesBurned, live.caloriesBurned);
        expect(f.repo.saved!.caloriesKcal, live.caloriesBurned.toDouble());
        expect(
          f.repo.saved!.distanceKm * 1000,
          closeTo(live.distanceMeters, 1e-9),
        );
        final audit = jsonDecode(f.repo.saved!.routeMatchMetricsJson) as Map;
        final coverage = audit[kMeasurementCoverageKey] as Map;
        expect(
          coverage['distance_time_alignment'],
          'aligned_supported_step_intervals',
        );
        expect(
          coverage['metric_availability']['calories'],
          isNot('unavailable'),
        );
        expect(
          coverage['supported_moving_ms'],
          mode == 'promoted'
              ? 2000
              : mode == 'second'
              ? 20000
              : 10000,
        );
      },
    );
  }
  for (final guard in [
    'pause',
    'incompatible_source',
    'unmapped',
    'reversal',
    'future',
  ]) {
    test('native energy whole capture mapping fails closed for $guard', () {
      final a = WorkoutMotionAccounting();
      a.changeLane(
        'unavailable',
        at(guard == 'unmapped' ? 1000000 : 0),
        elapsedActiveUs: guard == 'unmapped' ? 1000000 : 0,
      );
      if (guard == 'pause') {
        a.changeLane(null, at(4000000), elapsedActiveUs: 4000000);
        a.changeLane('step_fallback', at(8000000), elapsedActiveUs: 4000000);
      } else if (guard == 'incompatible_source') {
        a.changeLane('step_fallback', at(4000000), elapsedActiveUs: 4000000);
        a.observeStepSource(StepSensorSource.forestOak);
      } else if (guard == 'reversal') {
        a.observeWallClock(at(8000000), elapsedActiveUs: 8000000);
        a.observeWallClock(at(4000000), elapsedActiveUs: 9000000);
      }
      final elapsed = guard == 'pause' ? 8000000 : 12000000;
      a.changeLane('step_fallback', at(12000000), elapsedActiveUs: elapsed);
      a.observeStepSource(StepSensorSource.iosCoreMotion);
      a.recordAcceptedNativeMotionInterval(
        start: at(0),
        end: at(12000000),
        receivedAt: at(12000000),
        elapsedActiveUs: elapsed,
        source: StepSensorSource.iosCoreMotion,
      );
      a.recordAdmittedNativeDistance(
        start: at(0),
        end: at(guard == 'future' ? 13000000 : 12000000),
        receivedAt: at(12000000),
        elapsedActiveUs: elapsed,
        meters: 12,
      );
      final coverage = a.buildSnapshot(
        elapsedActiveUs: elapsed,
        manualPausedUs: guard == 'pause' ? 4000000 : 0,
      );
      expect(coverage.nativeStepEnergySupport, isNull);
    });
  }
  test(
    'native energy retains resumed active offset and rejects overlapping whole edges',
    () {
      final a = WorkoutMotionAccounting();
      a.changeLane('unavailable', at(0), elapsedActiveUs: 0);
      a.changeLane(null, at(4000000), elapsedActiveUs: 4000000);
      a.changeLane('unavailable', at(8000000), elapsedActiveUs: 4000000);
      a.changeLane('step_fallback', at(18000000), elapsedActiveUs: 14000000);
      a.observeStepSource(StepSensorSource.iosCoreMotion);
      a.recordAcceptedNativeMotionInterval(
        start: at(8000000),
        end: at(18000000),
        receivedAt: at(18000000),
        elapsedActiveUs: 14000000,
        source: StepSensorSource.iosCoreMotion,
      );
      for (final start in [8000000, 8000000, 10000000]) {
        a.recordAdmittedNativeDistance(
          start: at(start),
          end: at(18000000),
          receivedAt: at(18000000),
          elapsedActiveUs: 14000000,
          meters: 10,
        );
      }
      final coverage = a.buildSnapshot(
        elapsedActiveUs: 14000000,
        manualPausedUs: 4000000,
      );
      expect(coverage.nativeStepEnergySupport, (
        distanceMeters: 10.0,
        movingMs: 10000,
      ));
      expect(coverage.movingIntervalsUs.single.startUs, 4000000);
      expect(coverage.movingIntervalsUs.single.endUs, 14000000);
    },
  );
  testWidgets('advancing wall clock through ticker lane callback is ordered', (
    tester,
  ) async {
    var nowUs = 0;
    final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
    final repo = _Repo();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((_) => null),
        workoutRecordingClockProvider.overrideWithValue((
          now: () => at(nowUs++),
          stopwatch: () => _Watch(() => nowUs),
        )),
        iodAcquisitionServiceProvider.overrideWithValue(acquisition),
        stepTrackingServiceProvider.overrideWithValue(steps),
        locationTrackingServiceProvider.overrideWithValue(gps),
        workoutRepositoryProvider.overrideWithValue(repo),
        workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
      ],
    );
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    final notifier = container.read(workoutSessionProvider.notifier);
    notifier.startWorkout(
      'Cycling',
      startupGpsLock: Position(
        latitude: 10,
        longitude: 106.7,
        timestamp: at(0),
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 1,
        heading: 0,
        headingAccuracy: 1,
        speed: 3,
        speedAccuracy: .2,
      ),
    );
    await tester.pump();
    nowUs = 10000000;
    await tester.pump(const Duration(seconds: 1));
    var done = false;
    final stop = notifier.stopWorkout().then((_) => done = true);
    for (var i = 0; i < 50 && !done; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 1));
    }
    await stop;
    final audit = jsonDecode(repo.saved!.routeMatchMetricsJson);
    expect(
      audit['coverage']['clock_basis']['wall_clock_reversal_observed'],
      false,
    );
    listener.close();
    container.dispose();
    acquisition.dispose();
    await steps.events.close();
    await gps.events.close();
    await tester.pump(Duration.zero);
  });
  test('genuine wall clock reversal stays latched', () {
    final accounting = WorkoutMotionAccounting()
      ..changeLane('gps', at(100), elapsedActiveUs: 0);
    accounting.observeWallClock(at(200), elapsedActiveUs: 100);
    accounting.observeWallClock(at(150), elapsedActiveUs: 200);
    accounting.observeWallClock(at(300), elapsedActiveUs: 300);
    expect(
      accounting
          .buildSnapshot(elapsedActiveUs: 300, manualPausedUs: 0)
          .wallClockReversalObserved,
      true,
    );
  });
  for (final stopPaused in [false, true]) {
    testWidgets(
      'shared lifecycle boundaries with slow callbacks stopPaused=$stopPaused',
      (tester) async {
        var nowUs = 0;
        final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
        final repo = _Repo();
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((_) => null),
            workoutRecordingClockProvider.overrideWithValue((
              now: () => at(nowUs += 1000),
              stopwatch: () => _Watch(() => nowUs),
            )),
            iodAcquisitionServiceProvider.overrideWithValue(acquisition),
            stepTrackingServiceProvider.overrideWithValue(steps),
            locationTrackingServiceProvider.overrideWithValue(gps),
            workoutRepositoryProvider.overrideWithValue(repo),
            workoutRecordingCoordinatorProvider.overrideWithValue(
              _Coordinator(),
            ),
          ],
        );
        final listener = container.listen(workoutSessionProvider, (_, _) {});
        final notifier = container.read(workoutSessionProvider.notifier);
        Future<void> settle(Future<void> future) async {
          var done = false;
          final pending = future.then((_) => done = true);
          for (var n = 0; n < 80 && !done; n++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 1));
          }
          expect(done, true);
          await pending;
        }

        notifier.startWorkout('Cycling');
        await tester.pump();
        for (var cycle = 0; cycle < 4; cycle++) {
          nowUs += 2300123;
          await tester.pump(const Duration(seconds: 1));
          await settle(notifier.pauseWorkout());
          nowUs += 1557067;
          if (cycle < 3 || !stopPaused) await settle(notifier.resumeWorkout());
        }
        if (!stopPaused) nowUs += 2000000;
        await settle(notifier.stopWorkout());
        final saved = repo.saved!;
        final audit = jsonDecode(saved.routeMatchMetricsJson);
        final snapshot = audit['adaptive_tracking'] as Map;
        final pausedUs = (snapshot['epochs'] as List)
            .cast<Map>()
            .where((e) => e['paused'] == true)
            .fold<int>(
              0,
              (v, e) => v + (e['end_us'] as int) - (e['start_us'] as int),
            );
        expect(
          snapshot['elapsed_active_ms'],
          lessThanOrEqualTo(((snapshot['end_us'] as int) - pausedUs) ~/ 1000),
        );
        expect(snapshot['manual_paused_ms'], pausedUs ~/ 1000);
        exportFixture(saved, 'cycling-pause-$stopPaused');
        listener.close();
        container.dispose();
        acquisition.dispose();
        await steps.events.close();
        await gps.events.close();
        await tester.pump(Duration.zero);
      },
    );
  }
  test(
    'one monotonic timeline partitions a hundred pause boundaries exactly',
    () {
      var us = 0;
      final timeline = RecordSessionTimeline(_Watch(() => us), () => at(us))
        ..start(at(0));
      final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
      for (var i = 0; i < 100; i++) {
        us += 1000007;
        ledger.pause(timeline.pause());
        us += 250013;
        ledger.resume(timeline.resume());
      }
      timeline.freeze();
      final snap = ledger.snapshot(
        sessionId: 'timeline',
        endUs: timeline.totalUs,
        elapsedActiveMs: timeline.activeUs ~/ 1000,
        manualPausedMs: timeline.pausedUs ~/ 1000,
        steps: 0,
        caloriesKcal: 0,
      );
      expect(
        snap['elapsed_active_ms'],
        (timeline.totalUs - timeline.pausedUs) ~/ 1000,
      );
    },
  );
  test('GPS capture can precede receipt-opened epoch by 67ms', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
    ledger.updateSources(
      atUs: 5472889,
      gpsAvailable: true,
      motionAvailable: false,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 5405777,
        endUs: 6405777,
        meters: 3,
        receivedAtUs: 6472889,
      ),
      isTrue,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 5405777,
        endUs: 6405777,
        meters: 3,
        receivedAtUs: 6472889,
      ),
      isFalse,
    );
    expect(ledger.distanceMeters, 3);
    final result = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        sessionId: '00000000-0000-4000-8000-000000000002',
        activityType: 'cycling',
        trackingMode: 'outdoor',
        startedAt: at(0),
        distanceMeters: 3,
        gpsDistanceMeters: 3,
        durationSeconds: 7,
        elapsedActiveMs: 7000,
      ),
      userId: 'u',
      finishedAt: at(7000000),
      caloriesBurned: 0,
      fallbackStrideLengthMeters: .7,
      trackingEngine: WorkoutTrackingEngine(),
      rawGpsPositions: [],
      filteredRouteSegments: [],
      motionCoverage: WorkoutMotionAccounting().buildSnapshot(
        elapsedActiveUs: 7000000,
        manualPausedUs: 0,
      ),
      distanceLedger: ledger,
      enableTrajectoryPreprocessing: false,
      enableTrajectoryReconstruction: false,
    );
    exportFixture(result.session, 'gps-capture-anchor');
  });
  test('Dart refuses the original six millisecond pause mismatch', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
    ledger.pause(1000000);
    ledger.resume(2557067);
    expect(
      () => ledger.snapshot(
        sessionId: 'bad-clock',
        endUs: 670268194,
        elapsedActiveMs: 668717,
        manualPausedMs: 1557,
        steps: 0,
        caloriesKcal: 0,
      ),
      throwsArgumentError,
    );
  });
  for (final missing in ['weight', 'moving', 'distance', 'clock']) {
    test('native calories fail closed for missing $missing', () {
      final profile = UserProfile(
        id: 'p',
        userId: 'u',
        weightKg: missing == 'weight' ? 0 : 74,
        heightCm: 170,
        gender: 'male',
        createdAt: at(0),
        updatedAt: at(0),
      );
      const span = MicrosecondInterval(startUs: 0, endUs: 60000000);
      final coverage = MotionCoverageSnapshot(
        elapsedActiveUs: 60000000,
        manualPausedUs: 0,
        movingIntervalsUs: missing == 'moving' ? [] : [span],
        stationaryIntervalsUs: [],
        movingIntervalsBySource: missing == 'moving'
            ? {}
            : {
                MovingSupportSource.nativePedometerGait: [span],
              },
        wallClockReversalObserved: missing == 'clock',
        hasUnsupportedAggregateSteps: false,
        nativeStepDistanceMeters: missing == 'distance' ? 0 : 100,
        nativeStepEnergySupport: missing == 'moving' || missing == 'distance'
            ? null
            : (distanceMeters: 100, movingMs: 60000),
      );
      final result = const StandardRecordCalorieCalculator().calculate(
        profile: profile,
        activityType: 'walking',
        distanceMeters: 100,
        durationSec: 60,
        movingDurationSec: 60,
        previousCalories: 10,
        coverage: coverage,
        requiresGpsTracking: true,
        hasDistanceLedger: true,
        weightProvenance: WeightProvenance.userProfile,
        stepDistanceMeters: 100,
      );
      expect(result.available, false);
      expect(result.value, 0);
    });
  }
  test('partial native calories use whole supported metres and time only', () {
    final profile = UserProfile(
      id: 'p',
      userId: 'u',
      weightKg: 74,
      heightCm: 170,
      gender: 'male',
      createdAt: at(0),
      updatedAt: at(0),
    );
    const span = MicrosecondInterval(startUs: 0, endUs: 30000000);
    final coverage = MotionCoverageSnapshot(
      elapsedActiveUs: 60000000,
      manualPausedUs: 0,
      movingIntervalsUs: [span],
      stationaryIntervalsUs: [],
      movingIntervalsBySource: {
        MovingSupportSource.nativePedometerGait: [span],
      },
      wallClockReversalObserved: false,
      hasUnsupportedAggregateSteps: false,
      nativeStepDistanceMeters: 50,
      nativeStepEnergySupport: (distanceMeters: 50, movingMs: 30000),
    );
    final live = const StandardRecordCalorieCalculator().calculateDisclosure(
      profile: profile,
      activityType: 'walking',
      distanceMeters: 100,
      durationSec: 60,
      movingDurationSec: 30,
      previousCalories: 10,
      coverage: coverage,
      requiresGpsTracking: true,
      hasDistanceLedger: true,
      weightProvenance: WeightProvenance.userProfile,
      stepDistanceMeters: 100,
    );
    expect(live.available, true);
    expect(live.partial, true);
    expect(live.value, 3);
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
    ledger.credit(
      DistanceSource.motion,
      startUs: 0,
      endUs: 60000000,
      meters: 100,
      receivedAtUs: 60000000,
    );
    final result = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        sessionId: '00000000-0000-4000-8000-000000000003',
        activityType: 'walking',
        trackingMode: 'indoor',
        startedAt: at(0),
        distanceMeters: 100,
        stepDistanceMeters: 100,
        stepCount: 130,
        durationSeconds: 60,
        elapsedActiveMs: 60000,
      ),
      userId: 'u',
      finishedAt: at(60000000),
      caloriesBurned: live.value,
      fallbackStrideLengthMeters: .7,
      trackingEngine: WorkoutTrackingEngine(),
      rawGpsPositions: [],
      filteredRouteSegments: [],
      userProfile: profile,
      weightProvenance: WeightProvenance.userProfile,
      motionCoverage: coverage,
      distanceLedger: ledger,
      enableTrajectoryPreprocessing: false,
      enableTrajectoryReconstruction: false,
    );
    expect(result.caloriesBurned, live.value);
    expect(result.caloriesAvailable, true);
    final audit = jsonDecode(result.session.routeMatchMetricsJson);
    expect(audit['calorie_supported_step_distance_m'], 50);
    expect(audit['calorie_supported_step_moving_ms'], 30000);
    expect(
      audit['coverage']['metric_availability']['calories'],
      'partial_estimate',
    );
    exportFixture(result.session, 'partial-walking');
  });
  for (final activity in ['walking', 'running']) {
    test('$activity native energy live final saved backend parity', () {
      final origin = at(0);
      final profile = UserProfile(
        id: 'p',
        userId: 'u',
        weightKg: 74,
        heightCm: 170,
        gender: 'male',
        createdAt: origin,
        updatedAt: origin,
      );
      final ledger = AdaptiveDistanceLedger(activityType: activity)
        ..environment = MeasurementEnvironment.indoor;
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 60000000,
          meters: 100,
          receivedAtUs: 60000000,
        ),
        true,
      );
      final accounting = WorkoutMotionAccounting()
        ..changeLane('step_fallback', origin, elapsedActiveUs: 0);
      accounting.recordAcceptedNativeMotionInterval(
        start: origin,
        end: at(60000000),
        receivedAt: at(60000000),
        elapsedActiveUs: 60000000,
        source: StepSensorSource.iosCoreMotion,
      );
      accounting.recordAdmittedNativeDistance(
        start: origin,
        end: at(60000000),
        receivedAt: at(60000000),
        elapsedActiveUs: 60000000,
        meters: 100,
      );
      final coverage = accounting.buildSnapshot(
        elapsedActiveUs: 60000000,
        manualPausedUs: 0,
      );
      final live = const StandardRecordCalorieCalculator().calculate(
        profile: profile,
        activityType: activity,
        distanceMeters: 100,
        durationSec: 60,
        movingDurationSec: 60,
        previousCalories: 0,
        coverage: coverage,
        requiresGpsTracking: true,
        hasDistanceLedger: true,
        weightProvenance: WeightProvenance.userProfile,
        stepDistanceMeters: 100,
      );
      expect(live.available, true);
      expect(live.value, greaterThan(0));
      final result = const WorkoutSessionFinalizer().finalize(
        state: WorkoutSessionState(
          status: RecordingState.stopping,
          sessionId: '00000000-0000-4000-8000-000000000001',
          activityType: activity,
          trackingMode: 'indoor',
          startedAt: origin,
          distanceMeters: 100,
          stepDistanceMeters: 100,
          stepCount: 130,
          durationSeconds: 60,
          elapsedActiveMs: 60000,
        ),
        userId: 'u',
        finishedAt: at(60000000),
        caloriesBurned: live.value,
        fallbackStrideLengthMeters: .7,
        trackingEngine: WorkoutTrackingEngine(),
        rawGpsPositions: [],
        filteredRouteSegments: [],
        userProfile: profile,
        weightProvenance: WeightProvenance.userProfile,
        motionCoverage: coverage,
        distanceLedger: ledger,
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      );
      final saved = WorkoutSessionModel.fromJson(
        WorkoutSessionModel.fromEntity(result.session).toJson(),
      ).toEntity();
      expect(result.caloriesAvailable, true);
      expect(saved.caloriesKcal, live.value);
      final claim = WorkoutRemoteDataSource.buildResearchResult(saved)!;
      final audit = claim['audit'] as Map;
      expect(
        audit['coverage']['distance_time_alignment'],
        'aligned_supported_step_intervals',
      );
      expect(parseMeasurementCoverage(audit['coverage']).isValid, true);
      expect(live.value, activity == 'walking' ? 6 : 4);
      exportFixture(saved, activity);
    });
  }
}

void exportFixture(WorkoutSession saved, String name) {
  final output = Platform.environment['AETRON_F3_FIXTURE_DIR'];
  if (output == null) return;
  final claim = WorkoutRemoteDataSource.buildResearchResult(saved)!;
  File('$output/f3-$name.json').writeAsStringSync(
    jsonEncode({
      'id': saved.id,
      'user_id': saved.userId,
      'activity_type': saved.activityType.toLowerCase(),
      'mode': saved.mode,
      'started_at': saved.startedAt.toIso8601String(),
      'ended_at': saved.endedAt.toIso8601String(),
      'duration_sec': saved.durationSec,
      'moving_time_sec': saved.movingTimeSec,
      'distance_km': saved.distanceKm,
      'avg_speed_kmh': saved.avgSpeedKmh,
      'steps': saved.steps,
      'calories_kcal': saved.caloriesKcal,
      'client_research_result_json': claim,
    }),
  );
}
