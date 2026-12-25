import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';
import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/guided_run_progress.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'motion_gate_refinement_test.dart' show populated;
import 'package:fitness_exercise_application/features/workout/presentation/screens/running_programs_screen.dart';
import 'helpers/motion_audit/replay.dart' show signals;
import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));

class _Acquisition extends IodSensorAcquisitionService {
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
  int starts = 0;
  Object? startupError;
  Object? restartError;
  bool rescueThrows = false;
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
    if (starts == 1 && startupError != null) throw startupError!;
    if (starts > 1 && restartError != null) throw restartError!;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (rescueThrows) throw TimeoutException('rescue');
    return null;
  }

  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo extends Fake implements WorkoutRepository {
  WorkoutSession? saved;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved = session;
  }
}

class _Coordinator implements WorkoutRecordingCoordinator {
  final healthEvents = <String>[];
  @override
  Future<void> logProcessingEvent({
    required String workoutId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {
    healthEvents.add(eventType);
  }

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

AndroidStepLengthCalibration _runningCalibration() {
  AndroidStepCalibrationTrial trial(String group, int steps) =>
      AndroidStepCalibrationTrial(
        trialId: group,
        groupId: group,
        evidenceId: 'synthetic-only-$group',
        deviceKey: 'synthetic',
        participantKey: 'synthetic',
        placementKey: 'hand',
        gait: AndroidStepGait.running,
        distanceReference: AndroidDistanceReference.measuringWheel,
        stepReference: AndroidStepCountReference.manualCount,
        referenceDistanceMeters: steps * 1.2,
        referenceSteps: steps,
        androidCounterSteps: steps,
      );
  return AndroidStepLengthDevelopmentCalibrator.fit(
    evidenceRevision: 'synthetic-unit-only',
    gait: AndroidStepGait.running,
    deviceKey: 'synthetic',
    participantKey: 'synthetic',
    placementKey: 'hand',
    preregisteredAcceptance: const AndroidStepCalibrationAcceptance(
      maxNativeCountRelativeError: 0,
      maxValidationDistanceRelativeError: .05,
    ),
    development: [trial('dev', 100)],
    validation: [trial('validation', 80)],
  ).calibration!;
}

class _Harness {
  _Harness({this.calibrated = false});
  final bool calibrated;
  int nowUs = 0;
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  final coordinator = _Coordinator();
  late final container = ProviderContainer(
    overrides: [
      if (calibrated)
        androidRunningCalibrationProvider.overrideWithValue((
          profile: _runningCalibration(),
          deviceKey: 'synthetic',
          participantKey: 'synthetic',
          placementKey: 'hand',
        )),
      currentUserIdProvider.overrideWith((_) => null),
      workoutRecordingClockProvider.overrideWithValue((
        now: () => at(nowUs),
        stopwatch: () => _Watch(() => nowUs),
      )),
      iodAcquisitionServiceProvider.overrideWithValue(acquisition),
      stepTrackingServiceProvider.overrideWithValue(steps),
      locationTrackingServiceProvider.overrideWithValue(gps),
      workoutRepositoryProvider.overrideWithValue(repo),
      workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
    ],
  );
  WorkoutSessionState get state => container.read(workoutSessionProvider);
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  bool _closed = false;
  void close() {
    if (_closed) return;
    _closed = true;
    container.dispose();
  }

  Future<void> start(
    WidgetTester tester, {
    String activity = 'Running',
    bool guided = true,
    bool profile = true,
  }) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    if (profile) {
      notifier.setUserProfile(heightCm: 175, weightKg: 74, gender: 'male');
    }
    notifier.startWorkout(
      activity,
      guidedProgram: guided ? RunningProgramsScreen.programs.first : null,
    );
    await tester.pump(Duration.zero);
    addTearDown(() async {
      listener.close();
      close();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  int sampleIndex = 0;
  final samples = signals('gait', seconds: 50);
  Future<void> emit(
    WidgetTester tester,
    int captureSec,
    int total,
    StepSensorSource source, {
    double? meters,
    int? nativeStart,
    int cadence = 120,
  }) async {
    while (sampleIndex < samples.length && samples[sampleIndex].us <= nowUs) {
      acquisition.events.add(samples[sampleIndex++].observation);
    }
    await tester.pump();
    steps.events.add(
      WorkoutStepUpdate(
        totalSessionSteps: total,
        activeSessionSteps: total,
        deltaSteps: 0,
        currentCadenceSpm: cadence,
        avgCadenceSpm: cadence,
        timestamp: at(captureSec * 1000000),
        capturedAt: at(captureSec * 1000000),
        source: source,
        isPaused: false,
        nativeDistanceDeltaMeters: meters,
        nativeDistanceStartedAt: nativeStart == null
            ? null
            : at(nativeStart * 1000000),
      ),
    );
    await tester.pump();
  }

  Future<void> anchor(WidgetTester tester, StepSensorSource source) async {
    await emit(tester, 0, 0, source);
    await advance(tester, 4);
    await emit(tester, 4, 0, source);
    await advance(tester, 1);
    await emit(tester, 5, 0, source);
    await advance(tester, 1);
    await emit(tester, 6, 0, source);
  }

  Future<void> finish(WidgetTester tester) async {
    final pending = notifier.stopWorkout();
    await settleIo(tester);
    await pending;
  }

  Future<void> advance(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      nowUs += 1000000;
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'progress exact boundaries skips historical captures and completion',
    () {
      final p = GuidedRunProgress(RunningProgramsScreen.programs.first);
      p.advance(299999999);
      expect(p.snapshot.index, 0);
      p.advance(300000000);
      expect(p.snapshot.index, 1);
      expect(p.walkingDuring(290000000, 300000000), true);
      expect(p.walkingDuring(295000000, 305000000), isNull);
      p.advance(305000000);
      expect(p.walkingDuring(295000000, 305000000), isNull);
      expect(p.walkingDuring(300000000, 305000000), false);
      final natural = GuidedRunProgress(RunningProgramsScreen.programs.first)
        ..advance(360000000);
      expect(natural.snapshot.index, 2);
      expect(natural.snapshot.elapsedUs, 0);
      expect(natural.walkingDuring(300000000, 360000000), false);
      natural.advance(370000000);
      expect(natural.walkingDuring(360000000, 370000000), true);
      p.skip(305000000);
      expect(p.snapshot.index, 2);
      p.advance(315000000);
      expect(p.walkingDuring(305000000, 315000000), true);
      expect(p.walkingDuring(300000000, 305000000), false);
      expect(p.walkingDuring(304000000, 306000000), isNull);
      while (!p.snapshot.completed) {
        p.skip(315000000);
      }
      p.advance(325000000);
      expect(p.walkingDuring(315000000, 325000000), false);
      expect(p.walkingDuring(305000000, 315000000), true);
      p.skip(325000000);
      expect(p.snapshot.completed, true);
    },
  );

  test('empty program and large active jump complete finitely', () {
    final empty = GuidedRunProgress(
      const StructuredRunningProgram(
        id: 'empty',
        titleKey: '',
        badgeEn: '',
        badgeVi: '',
        targetDistance: '',
        targetPace: '',
        targetZone: '',
        cadence: '',
        descriptionEn: '',
        descriptionVi: '',
        instructionsEn: [],
        instructionsVi: [],
        steps: [],
      ),
    );
    empty.advance(0);
    empty.skip(1);
    expect(empty.snapshot.completed, true);
    empty.advance(10);
    expect(empty.walkingDuring(1, 10), false);
    final original = RunningProgramsScreen.programs.first;
    final p = GuidedRunProgress(original)..advance(99999999999);
    expect(p.snapshot.completed, true);
    expect(p.walkingDuring(0, 99999999999), isNull);
  });

  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    testWidgets(
      'provider guided 120 spm distance and saved provenance $source',
      (t) async {
        final h = _Harness();
        await h.start(t);
        await h.anchor(t, source);
        await h.advance(t, 10);
        await h.emit(t, 16, 20, source);
        expect(h.state.activityType.toLowerCase(), 'running');
        expect(h.state.stepCount, 20);
        expect(h.state.distanceMeters, closeTo(14.525, 1e-9));
        final session = h.state.sessionId;
        final live = h.state.distanceMeters;
        final liveDuration = h.state.durationSeconds;
        await h.finish(t);
        expect(h.state.status, RecordingState.finished);
        expect(h.repo.saved!.id, session);
        expect(h.repo.saved!.userId, 'local_user');
        expect(h.repo.saved!.durationSec, liveDuration);
        expect(h.repo.saved!.activityType.toLowerCase(), 'running');
        expect(h.repo.saved!.steps, 20);
        expect(h.repo.saved!.distanceKm * 1000, closeTo(live, 1e-9));
        final audit = jsonDecode(h.repo.saved!.routeMatchMetricsJson) as Map;
        final platform = source == StepSensorSource.iosCoreMotion
            ? 'ios'
            : 'android';
        expect(audit['step_distance_sources_m'], {
          '${platform}_guided_walk_pratama_population_estimate': closeTo(
            live,
            1e-9,
          ),
        });
      },
    );
  }
  testWidgets(
    'late pre-skip capture and mixed batch never use receipt intent',
    (t) async {
      final h = _Harness();
      await h.start(t);
      const source = StepSensorSource.androidStepCounter;
      await h.anchor(t, source);
      await h.advance(t, 10);
      await h.emit(t, 16, 20, source);
      await h.advance(t, 4);
      h.notifier.skipGuidedRunStep(); // Walk ends at active 20 s.
      await h.emit(t, 18, 24, source); // Captured wholly during walk.
      expect(h.state.distanceMeters, closeTo(24 * .72625, 1e-9));
      await h.advance(t, 2);
      await h.emit(t, 22, 32, source); // [18,22] crosses actual Skip.
      expect(h.state.stepCount, 32);
      expect(h.state.distanceMeters, closeTo(24 * .72625, 1e-9));
      await h.advance(t, 2);
      await h.emit(t, 24, 38, source, cadence: 180);
      final stride = ResearchRunningStepLength.estimateMeters(
        activityType: 'running',
        heightCm: 175,
        cadenceSpm: 180,
      )!;
      final mixed = 24 * .72625 + 6 * stride;
      expect(h.state.distanceMeters, closeTo(mixed, 1e-9));
      while (!h.notifier.guidedRunSnapshot!.completed) {
        h.notifier.skipGuidedRunStep();
      }
      await h.advance(t, 4);
      await h.emit(t, 28, 46, source);
      expect(h.state.stepCount, 46);
      expect(h.state.distanceMeters, closeTo(mixed, 1e-9));
      await h.finish(t);
      final audit = jsonDecode(h.repo.saved!.routeMatchMetricsJson) as Map;
      expect(audit['step_distance_sources_m'], {
        'android_guided_walk_pratama_population_estimate': closeTo(
          24 * .72625,
          1e-9,
        ),
        'android_rbds_height_cadence_running_development_estimate': closeTo(
          6 * stride,
          1e-9,
        ),
      });
      expect(h.repo.saved!.steps, 46);
      expect(h.repo.saved!.distanceKm * 1000, closeTo(mixed, 1e-9));
    },
  );

  testWidgets(
    'valid device metres replace guided estimate and retain native key',
    (t) async {
      final h = _Harness();
      await h.start(t);
      const source = StepSensorSource.iosCoreMotion;
      await h.anchor(t, source);
      await h.advance(t, 10);
      await h.emit(t, 16, 20, source, meters: 12, nativeStart: 6);
      expect(h.state.distanceMeters, 12);
      await h.finish(t);
      final audit = jsonDecode(h.repo.saved!.routeMatchMetricsJson) as Map;
      expect(audit['step_distance_sources_m'], {
        'ios_core_motion_device_estimate': 12,
      });
    },
  );

  testWidgets(
    'pause final fraction skip while paused and new session clear intent',
    (t) async {
      final h = _Harness();
      await h.start(t);
      h.nowUs = 5500000;
      final pausing = h.notifier.pauseWorkout();
      await h.settleIo(t);
      await pausing;
      expect(h.notifier.guidedRunSnapshot!.elapsedUs, 5500000);
      h.notifier.skipGuidedRunStep();
      expect(h.notifier.guidedRunSnapshot!.index, 1);
      h.nowUs += 10000000;
      expect(h.notifier.guidedRunSnapshot!.elapsedUs, 0);
      final resuming = h.notifier.resumeWorkout();
      await h.settleIo(t);
      await resuming;
      h.nowUs += 2000000;
      expect(h.notifier.guidedRunSnapshot!.elapsedUs, 2000000);
      await h.finish(t);
      h.notifier.startWorkout('Running');
      expect(h.notifier.guidedRunSnapshot, isNull);
      await h.settleIo(t);
      await h.finish(t);
    },
  );

  for (final activity in ['Running', 'Walking', 'Cycling']) {
    testWidgets('non-guided $activity control retains existing calculation', (
      t,
    ) async {
      final h = _Harness();
      await h.start(t, activity: activity, guided: false);
      const source = StepSensorSource.androidStepCounter;
      await h.anchor(t, source);
      await h.advance(t, 10);
      await h.emit(t, 16, 20, source);
      expect(h.notifier.guidedRunSnapshot, isNull);
      expect(h.state.stepCount, activity == 'Cycling' ? 0 : 20);
      expect(
        h.state.distanceMeters,
        closeTo(activity == 'Walking' ? 14.525 : 0, 1e-9),
      );
      await h.finish(t);
    });
  }

  test(
    'capture query rejects pause gaps future reversals and missing coverage',
    () {
      final a = WorkoutMotionAccounting();
      a.changeLane('step_fallback', at(0), elapsedActiveUs: 0);
      expect(
        a
            .activeCaptureInterval(
              at(0),
              at(1000000),
              at(2000000),
              elapsedActiveUs: 2000000,
            )!
            .endUs,
        1000000,
      );
      a.changeLane(null, at(2000000), elapsedActiveUs: 2000000);
      a.changeLane('step_fallback', at(5000000), elapsedActiveUs: 2000000);
      expect(
        a.activeCaptureInterval(
          at(1000000),
          at(6000000),
          at(6000000),
          elapsedActiveUs: 3000000,
        ),
        isNull,
      );
      expect(
        a.activeCaptureInterval(
          at(5000000),
          at(7000000),
          at(6000000),
          elapsedActiveUs: 3000000,
        ),
        isNull,
      );
      a.observeWallClock(at(6000000), elapsedActiveUs: 3000000);
      a.observeWallClock(at(1000000), elapsedActiveUs: 4000000);
      expect(
        a.activeCaptureInterval(
          at(1000000),
          at(2000000),
          at(2500000),
          elapsedActiveUs: 5500000,
        ),
        isNull,
      );
    },
  );

  test(
    'deferred guided model keeps original provenance after producer advances',
    () {
      final authority = NativeStepDistanceAuthority();
      final ledger = AdaptiveDistanceLedger(activityType: 'running');
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      final gate = populated('gait');
      WorkoutStepUpdate count(int s, int steps) => WorkoutStepUpdate(
        totalSessionSteps: steps,
        activeSessionSteps: steps,
        deltaSteps: steps,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(s * 1000000),
        capturedAt: at(s * 1000000),
        isPaused: false,
        source: StepSensorSource.androidStepCounter,
      );
      StepDistanceEstimate? estimate(DateTime start, DateTime end, int steps) =>
          (
            meters: steps * .72625,
            sourceKey: 'android_guided_walk_pratama_population_estimate',
          );
      authority.changeLane('step_fallback', at(0));
      authority.accept(
        count(0, 0),
        lane: 'step_fallback',
        activityType: 'running',
        active: true,
        receivedAt: at(0),
        estimateStepDistance: estimate,
      );
      final meters = authority.accept(
        count(1, 2),
        lane: 'step_fallback',
        activityType: 'running',
        active: true,
        receivedAt: at(1000000),
        estimateStepDistance: estimate,
      )!;
      gate.validateInterval(
        steps: 2,
        start: at(0),
        end: at(1000000),
        receivedAt: at(1000000),
      );
      authority.deferDistance(
        capture: at(1000000),
        start: at(0),
        end: at(1000000),
        meters: meters,
        generation: ledger.generation,
      );
      authority.accept(
        count(2, 4),
        lane: 'step_fallback',
        activityType: 'running',
        active: true,
        receivedAt: at(2000000),
        metersPerStep: 1.2,
        stepSourceKey: 'android_personally_calibrated_running_estimate',
      );
      gate.resolvePending(at(4000000));
      final credits = authority.drainValidated(
        gate: gate,
        ledger: ledger,
        origin: at(0),
        receivedAt: at(4000000),
      );
      expect(
        credits.single.sourceKey,
        'android_guided_walk_pratama_population_estimate',
      );
      expect(credits.single.meters, 1.4525);
      expect(ledger.distanceMeters, 1.4525);
    },
  );
  testWidgets('missing measured profile never manufactures guided metres', (
    t,
  ) async {
    final h = _Harness();
    await h.start(t, profile: false);
    const source = StepSensorSource.androidStepCounter;
    await h.anchor(t, source);
    await h.advance(t, 10);
    await h.emit(t, 16, 20, source);
    expect(h.state.stepCount, 20);
    expect(h.state.distanceMeters, 0);
    await h.finish(t);
  });

  testWidgets(
    'GPS takeover owns metres without adding guided motion distance',
    (t) async {
      final h = _Harness();
      await h.start(t);
      const source = StepSensorSource.androidStepCounter;
      await h.anchor(t, source);
      await h.advance(t, 10);
      await h.emit(t, 16, 20, source);
      final motion = h.state.stepDistanceMeters;
      await h.settleIo(t);
      for (var second = 17; second <= 28; second++) {
        await h.advance(t, 1);
        h.gps.events.add(
          Position(
            latitude: 0,
            longitude: (second - 17) * .000015,
            timestamp: at(second * 1000000),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 1,
            heading: 90,
            headingAccuracy: 1,
            speed: 1.6,
            speedAccuracy: .1,
          ),
        );
        await t.pump();
        if (second == 20) await h.emit(t, 20, 20, source);
      }
      expect(h.state.recordingSource, 'gps');
      final gpsTotal = h.state.distanceMeters;
      expect(gpsTotal, greaterThan(motion));
      await h.emit(t, 28, 44, source);
      expect(h.state.stepCount, 44);
      expect(h.state.stepDistanceMeters, motion);
      expect(h.state.distanceMeters, gpsTotal);
      await h.finish(t);
      expect(h.repo.saved!.distanceKm * 1000, closeTo(gpsTotal, 1e-9));
      final audit = jsonDecode(h.repo.saved!.routeMatchMetricsJson) as Map;
      expect(audit['step_distance_sources_m'], {
        'android_guided_walk_pratama_population_estimate': closeTo(
          motion,
          1e-9,
        ),
      });
    },
  );
  for (final guided in [true, false]) {
    testWidgets(
      'Running calibration is retained only outside prescribed walk guided=$guided',
      (t) async {
        final h = _Harness(calibrated: true);
        await h.start(t, guided: guided);
        const source = StepSensorSource.androidStepCounter;
        await h.anchor(t, source);
        await h.advance(t, 10);
        await h.emit(t, 16, 20, source);
        final expected = guided ? 14.525 : 24.0;
        expect(h.state.distanceMeters, closeTo(expected, 1e-9));
        await h.finish(t);
        final audit = jsonDecode(h.repo.saved!.routeMatchMetricsJson) as Map;
        expect(audit['step_distance_sources_m'], {
          guided
              ? 'android_guided_walk_pratama_population_estimate'
              : 'android_personally_calibrated_running_estimate': closeTo(
            expected,
            1e-9,
          ),
        });
      },
    );
  }
}
