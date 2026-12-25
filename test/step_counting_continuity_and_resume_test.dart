import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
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
import 'helpers/motion_audit/replay.dart';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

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
  Future<Map<String, Object?>> captureCheckpointEvidence() async => {};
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

DateTime time(int ms) => at(ms * 1000);
void feed(
  StepMotionGate gate,
  int from,
  int to, {
  String shape = 'gait',
  int hz = 20,
}) {
  final random = math.Random(42);
  for (var ms = from; ms <= to; ms += 1000 ~/ hz) {
    gate.observe((
      kind: MotionSensorKind.acceleration,
      timestamp: time(ms),
      magnitude: shape == 'random'
          ? random.nextDouble() * 4
          : shape == 'short' && ms >= 2000
          ? 2
          : 2 + math.sin(2 * math.pi * 1.8 * ms / 1000),
    ));
    gate.observe((
      kind: MotionSensorKind.rotation,
      timestamp: time(ms),
      magnitude: shape == 'random' ? random.nextDouble() * 4 : 0,
    ));
  }
}

void conserved(StepMotionGate gate, int native) {
  expect(gate.acceptedSteps + gate.uncertainSteps + gate.rejectedSteps, native);
  final reasons = gate.validationSnapshot['step_reason_totals'] as Map;
  for (final entry in {
    'accepted': gate.acceptedSteps,
    'uncertain': gate.uncertainSteps,
    'rejected': gate.rejectedSteps,
  }.entries) {
    expect(
      (reasons[entry.key] as Map).values.fold<int>(0, (a, b) => a + (b as int)),
      entry.value,
    );
  }
}

WorkoutStepUpdate batch(
  int ms,
  int count, {
  bool paused = false,
  int? nativeStart,
  double? meters,
}) => WorkoutStepUpdate(
  totalSessionSteps: count,
  activeSessionSteps: count,
  deltaSteps: count,
  currentCadenceSpm: 120,
  avgCadenceSpm: 120,
  timestamp: time(ms),
  capturedAt: time(ms),
  isPaused: paused,
  source: StepSensorSource.iosCoreMotion,
  nativeDistanceStartedAt: nativeStart == null ? null : time(nativeStart),
  nativeDistanceDeltaMeters: meters,
);

class _Fixture {
  _Fixture({this.nativeSteps});
  final StepTrackingService? nativeSteps;
  int nowMs = 0;
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo(), raw = _Coordinator();
  late final ProviderContainer container = ProviderContainer(
    overrides: [
      currentUserIdProvider.overrideWith((_) => null),
      workoutRecordingClockProvider.overrideWithValue((
        now: () => time(nowMs),
        stopwatch: () => _Watch(() => nowMs * 1000),
      )),
      iodAcquisitionServiceProvider.overrideWithValue(acquisition),
      stepTrackingServiceProvider.overrideWithValue(nativeSteps ?? steps),
      locationTrackingServiceProvider.overrideWithValue(gps),
      workoutRepositoryProvider.overrideWithValue(repo),
      workoutRecordingCoordinatorProvider.overrideWithValue(raw),
    ],
  );
  late final listener = container.listen(workoutSessionProvider, (_, _) {});
  WorkoutSessionState get state => container.read(workoutSessionProvider);
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  Future<void> start() async {
    listener;
    notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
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

  Future<void> motion(int from, int to, {String shape = 'gait'}) async {
    for (var ms = from; ms <= to; ms += 50) {
      nowMs = ms;
      acquisition.events.add((
        kind: MotionSensorKind.acceleration,
        timestamp: time(ms),
        magnitude: shape == 'short' && ms - from >= 2000
            ? 2
            : 2 + math.sin(2 * math.pi * 1.8 * (ms - from) / 1000),
      ));
      acquisition.events.add((
        kind: MotionSensorKind.rotation,
        timestamp: time(ms),
        magnitude: 0,
      ));
    }
    await pumpEventQueue();
  }

  Future<void> emit(int ms, int count, {bool paused = false}) async {
    nowMs = ms;
    steps.events.add(batch(ms, count, paused: paused));
    await pumpEventQueue();
  }
}

// Owner 2026-12-15: valid native batches credit immediately, without IMU rhythm.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'A1-04 real service to Record excludes straddling batch and recovers next batch',
    () async {
      final adapter = MockStepSensorAdapter();
      late _Fixture f;
      final service = StepTrackingService(
        adapter: adapter,
        now: () => time(f.nowMs),
      );
      f = _Fixture(nativeSteps: service);
      addTearDown(service.dispose);
      await f.start();
      Future<void> native(int ms, int count) async {
        f.nowMs = ms;
        adapter.emitSample(
          rawSteps: count,
          timestamp: time(ms),
          capturedAt: time(ms),
          source: StepSensorSource.androidStepCounter,
        );
        await pumpEventQueue();
      }

      await native(0, 1000);
      await f.motion(0, 4000);
      await native(4000, 1008);
      expect(f.state.stepCount, 8);
      f.nowMs = 5000;
      await f.notifier.pauseWorkout();
      f.nowMs = 10000;
      await f.notifier.resumeWorkout();
      await f.motion(10000, 14000);
      await native(14000, 1018);
      expect(
        f.state.stepCount,
        8,
        reason: '2 paused plus 8 active are indivisible',
      );
      await f.motion(14050, 18000);
      await native(18000, 1026);
      expect(f.state.stepCount, 16);
      await f.notifier.stopWorkout();
      expect(f.repo.saved!.steps, 16);
      final motion =
          (jsonDecode(f.repo.saved!.routeMatchMetricsJson)
                  as Map)['motion_validation']
              as Map;
      expect(motion['uncertain_steps'], 10);
      expect(motion['accepted_steps'], 16);
      expect(f.raw.rawSteps, 26);
    },
  );
  test(
    'S6b-B01 early paused callback preserves uncertainty and next batch recovery',
    () async {
      final adapter = MockStepSensorAdapter();
      late _Fixture f;
      final service = StepTrackingService(
        adapter: adapter,
        now: () => time(f.nowMs),
      );
      f = _Fixture(nativeSteps: service);
      addTearDown(service.dispose);
      await f.start();
      Future<void> native(int ms, int count) async {
        f.nowMs = ms;
        adapter.emitSample(
          rawSteps: count,
          timestamp: time(ms),
          capturedAt: time(ms),
          source: StepSensorSource.androidStepCounter,
        );
        await pumpEventQueue();
      }

      await native(0, 1000);
      await f.motion(0, 4000);
      await native(4000, 1008);
      expect(f.state.stepCount, 8);
      f.nowMs = 5000;
      await f.notifier.pauseWorkout();
      await native(6000, 1009);
      f.nowMs = 10000;
      await f.notifier.resumeWorkout();
      await f.motion(10000, 14000);
      await native(14000, 1019);
      expect(
        f.state.stepCount,
        8,
        reason: '2 paused plus 8 active are indivisible',
      );
      await f.motion(14050, 18000);
      await native(18000, 1027);
      expect(f.state.stepCount, 16);
      await f.notifier.stopWorkout();
      expect(f.repo.saved!.steps, 16);
      final motion =
          (jsonDecode(f.repo.saved!.routeMatchMetricsJson)
                  as Map)['motion_validation']
              as Map;
      expect(motion['uncertain_steps'], 10);
      expect(motion['accepted_steps'], 16);
      expect((motion['step_reason_totals'] as Map)['uncertain'], {
        'missing_capture_support': 10,
      });
      expect(f.repo.saved!.caloriesKcal, f.state.caloriesBurned.toDouble());
      expect(f.raw.rawSteps, 26);
    },
  );
  for (final pausedCaptureMs in [null, 2000, 10000]) {
    test(
      'A1-04 native service boundary paused capture=$pausedCaptureMs',
      () async {
        var now = time(0);
        final adapter = MockStepSensorAdapter();
        final service = StepTrackingService(adapter: adapter, now: () => now);
        final gate = StepMotionGate(), timeline = RecordMotionTimeline();
        final validator = RecordMotionEvidenceValidator(
          accounting: WorkoutMotionAccounting(),
          coordinator: _Coordinator(),
          timeline: timeline,
          gate: gate,
          gpsSupportsMotion: (_, _) => true,
        );
        final updates = <WorkoutStepUpdate>[];
        final subscription = service.updateStream.listen(updates.add);
        addTearDown(() async {
          await subscription.cancel();
          service.dispose();
        });
        await service.startTracking();
        Future<void> emit(int ms, int count) async {
          now = time(ms);
          adapter.emitSample(
            rawSteps: count,
            timestamp: now,
            capturedAt: now,
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
        }

        await emit(0, 1000);
        now = time(1000);
        service.pauseTracking(now);
        if (pausedCaptureMs != null) await emit(pausedCaptureMs, 1002);
        now = time(10000);
        service.resumeTracking(now);
        timeline.markResumed(now);
        await pumpEventQueue();
        expect(
          updates.where((u) => u.capturedAt == time(10000)),
          hasLength(pausedCaptureMs == 10000 ? 1 : 0),
          reason: 'Resume must not manufacture a native observation',
        );
        updates.clear();
        await emit(14000, 1010);
        final positive = updates.where((u) => u.deltaSteps > 0).single;
        expect(positive.deltaSteps, pausedCaptureMs != null ? 8 : 10);
        if (pausedCaptureMs != null) {
          timeline.recordMotionCapture(time(pausedCaptureMs));
        }
        final result = validator.validate(
          input: RecordMotionEvidenceInput(
            update: positive,
            rawDelta: positive.deltaSteps,
            capturedAt: positive.capturedAt,
            receivedAt: now,
            activityType: 'walking',
            startedAt: time(0),
            sessionId: 'test',
            currentMovingTimeSeconds: 0,
            stationaryGpsLock: false,
            isOutdoor: true,
            pedestrianStepMeters: .7,
          ),
          elapsedActiveUs: () => 4000000,
          elapsedSeconds: () => 4,
        );
        expect(
          result.validation.decision,
          pausedCaptureMs == 10000
              ? MotionDecision.accepted
              : MotionDecision.uncertain,
        );
        if (pausedCaptureMs != 10000) {
          expect(result.validation.reason, 'missing_capture_support');
        }
        expect(positive.capturedAt, time(14000));
        expect(timeline.lastMotionCapture, time(14000));
        conserved(gate, pausedCaptureMs != null ? 8 : 10);
      },
    );
  }
  for (final seconds in [600, 1200]) {
    test(
      'A1-18 accepted native counts require no pending GPS checks $seconds',
      () {
        final gate = StepMotionGate();
        var checks = 0;
        for (var ms = 0; ms <= seconds * 1000; ms += 50) {
          gate.observe((
            kind: MotionSensorKind.rotation,
            timestamp: time(ms),
            magnitude: 0,
          ));
          if (ms > 0 && ms % 1000 == 0) {
            gate.validateInterval(
              steps: 2,
              start: time(ms - 1000),
              end: time(ms),
              receivedAt: time(ms),
            );
          }
          gate.reconcileGpsSupport(
            (_, _) {
              checks++;
              return false;
            },
            now: time(ms),
            gpsRevision: 0,
          );
        }
        expect(checks, 0);
        conserved(gate, 2 * seconds);
        gate.reconcileGpsSupport(
          (_, _) {
            checks++;
            return true;
          },
          now: time(seconds * 1000),
          gpsRevision: 1,
        );
        expect(gate.acceptedSteps, seconds * 2);
        expect(checks, 0);
        conserved(gate, 2 * seconds);
      },
    );
  }
  for (final value in [0.1, 1.0, 9.81, 0.0]) {
    test('A1-05 flat $value cannot confirm native steps', () {
      final gate = StepMotionGate();
      for (var ms = 0; ms <= 3500; ms += 50) {
        gate.observe((
          kind: MotionSensorKind.acceleration,
          timestamp: time(ms),
          magnitude: value,
        ));
        gate.observe((
          kind: MotionSensorKind.rotation,
          timestamp: time(ms),
          magnitude: 0,
        ));
        if (ms == 2000) {
          gate.validateInterval(
            steps: 4,
            start: time(0),
            end: time(ms),
            receivedAt: time(ms),
          );
        }
      }
      gate.reconcileGpsSupport((_, _) => false, now: time(3500));
      expect(gate.acceptedSteps, 0);
      conserved(gate, 4);
    });
  }
  test('A1-06 still batch cannot borrow late gait', () {
    final gate = StepMotionGate();
    for (var ms = 0; ms <= 3500; ms += 50) {
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: time(ms),
        magnitude: ms <= 500
            ? 0.0
            : 1 - math.cos(2 * math.pi * 2 * (ms - 500) / 1000),
      ));
      gate.observe((
        kind: MotionSensorKind.rotation,
        timestamp: time(ms),
        magnitude: 0,
      ));
      if (ms == 500) {
        gate.validateInterval(
          steps: 1,
          start: time(0),
          end: time(ms),
          receivedAt: time(ms),
        );
      }
    }
    gate.reconcileGpsSupport((_, _) => false, now: time(3500));
    expect(gate.acceptedSteps, 0);
    conserved(gate, 1);
  });
  for (final seconds in [600, 1200]) {
    test('A1-18 GPS callback bound at $seconds seconds', () {
      final gate = StepMotionGate();
      var checks = 0;
      for (var ms = 0; ms <= seconds * 1000; ms += 50) {
        gate.observe((
          kind: MotionSensorKind.rotation,
          timestamp: time(ms),
          magnitude: 0,
        ));
        if (ms > 0 && ms % 1000 == 0) {
          gate.validateInterval(
            steps: 2,
            start: time(ms - 1000),
            end: time(ms),
            receivedAt: time(ms),
          );
        }
        gate.reconcileGpsSupport((_, _) {
          checks++;
          return false;
        }, now: time(ms));
      }
      expect(checks, lessThanOrEqualTo(seconds * 31 * 20));
      expect(
        gate.validationSnapshot['pending_intervals'],
        lessThanOrEqualTo(31),
      );
      conserved(gate, seconds * 2);
    });
  }
  test('A1-04 first resumed straddling batch remains uncertain', () {
    final gate = StepMotionGate(), timeline = RecordMotionTimeline();
    timeline.markResumed(time(10000));
    feed(gate, 10000, 14000);
    final validator = RecordMotionEvidenceValidator(
      accounting: WorkoutMotionAccounting(),
      coordinator: _Coordinator(),
      timeline: timeline,
      gate: gate,
      gpsSupportsMotion: (_, _) => true,
    );
    final result = validator.validate(
      input: RecordMotionEvidenceInput(
        update: batch(14000, 10),
        rawDelta: 10,
        capturedAt: time(14000),
        receivedAt: time(14000),
        activityType: 'walking',
        startedAt: time(0),
        sessionId: 'test',
        currentMovingTimeSeconds: 0,
        stationaryGpsLock: false,
        isOutdoor: false,
        pedestrianStepMeters: .7,
      ),
      elapsedActiveUs: () => 4000000,
      elapsedSeconds: () => 4,
    );
    expect(result.validation.decision, MotionDecision.uncertain);
    expect(result.validation.reason, 'missing_capture_support');
    expect(gate.acceptedSteps, 0);
    gate.reconcileGpsSupport((_, _) => true, now: time(15000));
    expect(gate.acceptedSteps, 0);
    conserved(gate, 10);
  });
  for (final observationMs in [6000, 10000, 11000]) {
    for (final nativeStart in [null, 10000]) {
      test(
        'S6b-B01 Resume support observation=$observationMs nativeStart=$nativeStart',
        () {
          final gate = StepMotionGate(), timeline = RecordMotionTimeline();
          timeline.markResumed(time(10000));
          timeline.recordMotionCapture(time(observationMs));
          final validator = RecordMotionEvidenceValidator(
            accounting: WorkoutMotionAccounting(),
            coordinator: _Coordinator(),
            timeline: timeline,
            gate: gate,
            gpsSupportsMotion: (_, _) => true,
          );
          final result = validator.validate(
            input: RecordMotionEvidenceInput(
              update: batch(14000, 8, nativeStart: nativeStart),
              rawDelta: 8,
              capturedAt: time(14000),
              receivedAt: time(14000),
              activityType: 'walking',
              startedAt: time(0),
              sessionId: 'test',
              currentMovingTimeSeconds: 0,
              stationaryGpsLock: false,
              isOutdoor: true,
              pedestrianStepMeters: .7,
            ),
            elapsedActiveUs: () => 4000000,
            elapsedSeconds: () => 4,
          );
          final supported = observationMs >= 10000 || nativeStart != null;
          expect(
            result.validation.decision,
            supported ? MotionDecision.accepted : MotionDecision.uncertain,
          );
          if (!supported) {
            expect(result.validation.reason, 'missing_capture_support');
          }
          expect(timeline.lastMotionCapture, time(14000));
          conserved(gate, 8);
        },
      );
    }
  }
  test(
    'A1-07 iOS session producer preserves immediate first four steps',
    () async {
      final source = File(
        'ios/Runner/AetronStepSensorPlugin.swift',
      ).readAsStringSync();
      expect(
        source,
        isNot(contains('dateOfLastReboot')),
        reason: 'Core Motion must count from the session, not reboot',
      );
      final adapter = MockStepSensorAdapter(initialRawSteps: 0);
      var now = time(0);
      final service = StepTrackingService(adapter: adapter, now: () => now);
      addTearDown(service.dispose);
      await service.startTracking();
      adapter.emitSample(
        rawSteps: 0,
        timestamp: now,
        capturedAt: now,
        source: StepSensorSource.iosCoreMotion,
      );
      await pumpEventQueue();
      now = time(2000);
      adapter.emitSample(
        rawSteps: 4,
        timestamp: now,
        capturedAt: now,
        source: StepSensorSource.iosCoreMotion,
      );
      await pumpEventQueue();
      expect(service.currentActiveSteps, 4);
    },
  );
  test(
    'A1-17 indoor native metres credit immediately once with exact batch',
    () async {
      final f = _Fixture();
      await f.start();
      await f.motion(0, 4000);
      await f.emit(4000, 8);
      expect(f.state.recordingSource, 'step_fallback');
      f.nowMs = 5000;
      await f.notifier.pauseWorkout();
      f.nowMs = 10000;
      await f.notifier.resumeWorkout();
      f.steps.events.add(batch(10000, 8));
      await pumpEventQueue();
      await f.motion(10000, 12000);
      f.steps.events.add(batch(12000, 12, nativeStart: 10000, meters: 2.8));
      await pumpEventQueue();
      expect(f.state.stepCount, 12);
      final before = f.state.distanceMeters - 2.8;
      await f.motion(12050, 13500);
      expect(f.state.stepCount, 12);
      expect(f.state.distanceMeters - before, closeTo(2.8, 1e-9));
      await f.motion(13550, 14000);
      expect(f.state.distanceMeters - before, closeTo(2.8, 1e-9));
      await f.notifier.stopWorkout();
      expect(
        f.repo.saved!.distanceKm * 1000,
        closeTo(f.state.distanceMeters, 1e-9),
      );
    },
  );

  for (final conflict in [
    'pause',
    'lane',
    'generation',
    'overlap',
    'rejected',
    'expired',
  ]) {
    test('A1-17 deferred native distance is cleared on $conflict', () {
      final gate = StepMotionGate();
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      final authority = NativeStepDistanceAuthority();
      authority.accept(
        batch(0, 0),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: time(0),
      );
      final meters = authority.accept(
        batch(2000, 4, nativeStart: 0, meters: 2.8),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: time(2000),
      );
      expect(meters, 2.8);
      authority.deferDistance(
        capture: time(2000),
        start: time(0),
        end: time(2000),
        meters: meters!,
        generation: ledger.generation,
      );
      gate.validateInterval(
        steps: 4,
        start: time(0),
        end: time(2000),
        receivedAt: time(2000),
        stationaryGps: conflict == 'rejected',
        gpsMovement: conflict != 'rejected',
      );
      if (conflict == 'pause') ledger.pause(3000000);
      if (conflict == 'lane') authority.changeLane('gps', time(3000));
      if (conflict == 'generation') {
        ledger.updateSources(
          atUs: 2500000,
          gpsAvailable: false,
          motionAvailable: false,
        );
        ledger.updateSources(
          atUs: 3000000,
          gpsAvailable: false,
          motionAvailable: true,
        );
      }
      if (conflict == 'overlap') {
        expect(
          ledger.credit(
            DistanceSource.motion,
            startUs: 0,
            endUs: 2000000,
            meters: 2.8,
            receivedAtUs: 2000000,
          ),
          isTrue,
        );
      }
      final before = ledger.distanceMeters;
      expect(
        authority.drainValidated(
          gate: gate,
          ledger: ledger,
          origin: time(0),
          receivedAt: time(conflict == 'expired' ? 33000 : 3500),
        ),
        isEmpty,
      );
      expect(ledger.distanceMeters, before);
      expect(authority.pendingDistanceCount, 0);
    });
  }
  for (final resumed in [false, true]) {
    for (final gps in [false, true]) {
      test('first positive batch anchor resumed=$resumed gps=$gps', () {
        final gate = StepMotionGate(), timeline = RecordMotionTimeline();
        final segment = resumed ? 10000 : 0;
        if (resumed) timeline.markResumed(time(segment));
        final validator = RecordMotionEvidenceValidator(
          accounting: WorkoutMotionAccounting(),
          coordinator: _Coordinator(),
          timeline: timeline,
          gate: gate,
          gpsSupportsMotion: (a, b) {
            expect(a, time(segment));
            return gps;
          },
        );
        feed(gate, segment, segment + 4000);
        final result = validator.validate(
          input: RecordMotionEvidenceInput(
            update: batch(
              segment + 4000,
              8,
              nativeStart: resumed ? segment : null,
            ),
            rawDelta: 8,
            capturedAt: time(segment + 4000),
            receivedAt: time(segment + 4000),
            activityType: 'walking',
            startedAt: time(0),
            sessionId: 'test',
            currentMovingTimeSeconds: 0,
            stationaryGpsLock: false,
            isOutdoor: gps,
            pedestrianStepMeters: .7,
          ),
          elapsedActiveUs: () => 4000000,
          elapsedSeconds: () => 4,
        );
        expect(result.validation.decision, MotionDecision.accepted);
        expect(gate.acceptedSteps, 8);
        conserved(gate, 8);
      });
    }
    test(
      'Record short startup batch accepts immediately before later IMU resumed=$resumed',
      () async {
        final f = _Fixture();
        await f.start();
        var segment = 0;
        if (resumed) {
          await f.emit(0, 0);
          f.nowMs = 1000;
          await f.notifier.pauseWorkout();
          await f.emit(2000, 20, paused: true);
          f.nowMs = 10000;
          await f.notifier.resumeWorkout();
          segment = 10000;
          await f.emit(
            9000,
            21,
          ); // Delayed paused capture must remain excluded.
          await f.emit(10000, 21); // Real Resume boundary observation.
        }
        await f.motion(segment, segment + 2000);
        await f.emit(segment + 2000, resumed ? 25 : 4);
        expect(f.state.stepCount, 4);
        await f.motion(segment + 2050, segment + 3500);
        expect(f.state.stepCount, 4);
        final live = f.state;
        await f.notifier.pauseWorkout();
        expect(f.state.stepCount, 4);
        expect(f.state.caloriesBurned, live.caloriesBurned);
        await f.notifier.stopWorkout();
        expect(f.repo.saved!.steps, 4);
        expect(f.repo.saved!.caloriesKcal, live.caloriesBurned.toDouble());
        expect(f.raw.rawSteps, 4);
        final audit = jsonDecode(f.repo.saved!.routeMatchMetricsJson) as Map;
        expect(audit['motion_validation']['accepted_steps'], 4);
        expect(audit['motion_validation']['uncertain_steps'], 0);
        expect(audit['motion_validation']['rejected_steps'], 0);
      },
    );
  }
  test('late GPS promotion updates capture time monotonically', () {
    final gate = StepMotionGate();
    gate.validateInterval(
      steps: 4,
      start: time(0),
      end: time(2000),
      receivedAt: time(2000),
    );
    gate.reconcileGpsSupport((_, _) => true, now: time(3500));
    expect(gate.lastAcceptedStepTime, time(2000));
    conserved(gate, 4);
    gate.validateInterval(
      steps: 2,
      start: time(3500),
      end: time(4500),
      receivedAt: time(4500),
      gpsMovement: true,
    );
    gate.reconcileGpsSupport((_, _) => true, now: time(4500));
    expect(gate.lastAcceptedStepTime, time(4500));
    conserved(gate, 6);
  });
  for (final shape in ['random', 'gait', 'short']) {
    for (final stationary in [false, true]) {
      if (shape == 'gait' && !stationary) continue;
      test(
        'native trust and stationary GPS shape=$shape stationary=$stationary',
        () {
          final gate = StepMotionGate();
          feed(gate, 0, 2000, shape: shape);
          gate.validateInterval(
            steps: 4,
            start: time(0),
            end: time(2000),
            receivedAt: time(2000),
            stationaryGps: stationary,
          );
          feed(gate, 2050, 7000, shape: shape);
          gate.reconcileGpsSupport((_, _) => false, now: time(7000));
          expect(gate.acceptedSteps, stationary ? 0 : 4);
          conserved(gate, 4);
        },
      );
    }
  }
  test('impossible first rate never revives', () {
    final gate = StepMotionGate();
    feed(gate, 0, 2000);
    gate.validateInterval(
      steps: 10,
      start: time(0),
      end: time(2000),
      receivedAt: time(2000),
    );
    feed(gate, 2050, 7000);
    gate.reconcileGpsSupport((_, _) => true, now: time(7000));
    expect(gate.acceptedSteps, 0);
    expect(gate.rejectedSteps, 10);
    conserved(gate, 10);
  });
  for (final shape in ['gait', 'random']) {
    test('short native batch is fixed before later $shape motion', () {
      final gate = StepMotionGate();
      feed(gate, 0, 2000, shape: 'random');
      gate.validateInterval(
        steps: 4,
        start: time(0),
        end: time(2000),
        receivedAt: time(2000),
      );
      feed(gate, 2050, 7000, shape: shape);
      gate.reconcileGpsSupport((_, _) => false, now: time(7000));
      expect(gate.acceptedSteps, 4);
      conserved(gate, 4);
    });
  }
  test('short native batch stays accepted after later random motion', () {
    final gate = StepMotionGate();
    feed(gate, 0, 2000);
    gate.validateInterval(
      steps: 4,
      start: time(0),
      end: time(2000),
      receivedAt: time(2000),
    );
    feed(gate, 2050, 7000, shape: 'random');
    gate.reconcileGpsSupport((_, _) => false, now: time(7000));
    expect(gate.acceptedSteps, 4);
    conserved(gate, 4);
  });
  for (final mode in ['future', 'gap', 'low_rate']) {
    test('startup native batch needs no later IMU window: $mode', () {
      final gate = StepMotionGate();
      feed(gate, 0, 2000, hz: mode == 'low_rate' ? 5 : 20);
      gate.validateInterval(
        steps: 4,
        start: time(0),
        end: time(2000),
        receivedAt: time(2000),
      );
      feed(
        gate,
        mode == 'gap' ? 2500 : 2050,
        3500,
        hz: mode == 'low_rate' ? 5 : 20,
      );
      gate.reconcileGpsSupport(
        (_, _) => false,
        now: time(mode == 'future' ? 3400 : 3500),
      );
      expect(gate.acceptedSteps, 4);
      conserved(gate, 4);
    });
  }
  test(
    'startup reconciliation is idempotent and never moves capture time to receipt',
    () {
      final gate = StepMotionGate();
      feed(gate, 0, 2000);
      gate.validateInterval(
        steps: 4,
        start: time(0),
        end: time(2000),
        receivedAt: time(2000),
      );
      feed(gate, 2050, 3500);
      gate.reconcileGpsSupport((_, _) => false, now: time(3500));
      gate.reconcileGpsSupport((_, _) => true, now: time(7000));
      expect(gate.acceptedSteps, 4);
      expect(gate.lastAcceptedStepTime, time(2000));
      conserved(gate, 4);
    },
  );
  for (final nativeStart in [-1000, 1000, 4000, 5000]) {
    test(
      'first anchor selects only native lower bound in active segment: $nativeStart',
      () {
        final gate = StepMotionGate(), timeline = RecordMotionTimeline();
        timeline.markResumed(time(0));
        DateTime? seen;
        final validator = RecordMotionEvidenceValidator(
          accounting: WorkoutMotionAccounting(),
          coordinator: _Coordinator(),
          timeline: timeline,
          gate: gate,
          gpsSupportsMotion: (a, b) {
            seen = a;
            return true;
          },
        );
        final result = validator.validate(
          input: RecordMotionEvidenceInput(
            update: batch(4000, 4, nativeStart: nativeStart),
            rawDelta: 4,
            capturedAt: time(4000),
            receivedAt: time(4000),
            activityType: 'walking',
            startedAt: time(-10000),
            sessionId: 'test',
            currentMovingTimeSeconds: 0,
            stationaryGpsLock: false,
            isOutdoor: true,
            pedestrianStepMeters: .7,
          ),
          elapsedActiveUs: () => 4000000,
          elapsedSeconds: () => 4,
        );
        expect(seen, nativeStart == 1000 ? time(1000) : null);
        expect(
          result.validation.decision,
          nativeStart == 1000
              ? MotionDecision.accepted
              : MotionDecision.uncertain,
        );
        conserved(gate, 4);
      },
    );
  }
  test('later quiet sensor noise does not change an accepted native batch', () {
    final gate = StepMotionGate();
    feed(gate, 0, 2000);
    gate.validateInterval(
      steps: 4,
      start: time(0),
      end: time(2000),
      receivedAt: time(2000),
    );
    final random = math.Random(43);
    for (var ms = 2050; ms <= 3500; ms += 50) {
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: time(ms),
        magnitude: 2 + random.nextDouble() * .001,
      ));
      gate.observe((
        kind: MotionSensorKind.rotation,
        timestamp: time(ms),
        magnitude: random.nextDouble() * .001,
      ));
    }
    gate.reconcileGpsSupport((_, _) => false, now: time(3500));
    expect(gate.acceptedSteps, 4);
    conserved(gate, 4);
  });

  for (final hz in [10, 20]) {
    for (final cadence in [.65, 1.8, 3.0, 4.5]) {
      for (final captureMs in [500, 1000, 2000, 3000, 3400]) {
        test(
          'complete first window accepts continuous gait $cadence Hz at $hz Hz capture $captureMs ms',
          () {
            final gate = StepMotionGate();
            for (var ms = 0; ms <= 3500; ms += 1000 ~/ hz) {
              gate.observe((
                kind: MotionSensorKind.acceleration,
                timestamp: time(ms),
                magnitude: 2 + math.sin(2 * math.pi * cadence * ms / 1000),
              ));
              gate.observe((
                kind: MotionSensorKind.rotation,
                timestamp: time(ms),
                magnitude: 0,
              ));
              if (ms == captureMs) {
                gate.validateInterval(
                  steps: 1,
                  start: time(0),
                  end: time(captureMs),
                  receivedAt: time(captureMs),
                );
              }
            }
            gate.reconcileGpsSupport((_, _) => false, now: time(3500));
            expect(gate.acceptedSteps, 1);
            conserved(gate, 1);
          },
        );
      }
    }
  }
  for (final pause in [false, true]) {
    test(
      'late first batch already accepted at ${pause ? 'Pause' : 'Stop'} before freeze',
      () async {
        final f = _Fixture();
        await f.start();
        await f.motion(0, 3500);
        f.steps.events.add(batch(2000, 4));
        await pumpEventQueue();
        expect(f.state.stepCount, 4);
        if (pause) {
          await f.notifier.pauseWorkout();
          expect(f.state.stepCount, 4);
        }
        await f.notifier.stopWorkout();
        expect(f.state.stepCount, 4);
        expect(f.repo.saved!.steps, 4);
        expect(f.repo.saved!.caloriesKcal, f.state.caloriesBurned.toDouble());
        final motion =
            (jsonDecode(f.repo.saved!.routeMatchMetricsJson)
                    as Map)['motion_validation']
                as Map;
        expect(motion['accepted_steps'], 4);
        expect(motion['uncertain_steps'], 0);
        expect(motion['rejected_steps'], 0);
        expect((motion['step_reason_totals'] as Map)['accepted'], {
          'acceleration_rhythm': 4,
        });
      },
    );
  }
  test('late promotion cannot rewind a newer accepted capture', () {
    final gate = StepMotionGate();
    gate.validateInterval(
      steps: 4,
      start: time(0),
      end: time(2000),
      receivedAt: time(2000),
    );
    gate.validateInterval(
      steps: 2,
      start: time(3500),
      end: time(4500),
      receivedAt: time(4500),
      gpsMovement: true,
    );
    gate.reconcileGpsSupport((_, _) => true, now: time(4500));
    expect(gate.lastAcceptedStepTime, time(4500));
    conserved(gate, 6);
  });

  test(
    'F2 Record keeps first iOS batch, fallback distance and saved moving support',
    () async {
      final adapter = MockStepSensorAdapter();
      late _Fixture f;
      final service = StepTrackingService(
        adapter: adapter,
        now: () => time(f.nowMs),
      );
      f = _Fixture(nativeSteps: service);
      addTearDown(service.dispose);
      await f.start();
      f.notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
      await f.motion(0, 4000);
      adapter.emitSample(
        rawSteps: 8,
        timestamp: time(4000),
        capturedAt: time(4000),
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceMeters: 0,
      );
      await pumpEventQueue();
      expect(f.state.stepCount, 8);
      expect(f.state.distanceMeters, closeTo(8 * .7221, 1e-9));
      expect(f.state.movingTimeSeconds, 4);
      final live = f.state;
      await f.notifier.pauseWorkout();
      expect(f.state.stepCount, live.stepCount);
      expect(f.state.distanceMeters, live.distanceMeters);
      await f.notifier.stopWorkout();
      expect(f.repo.saved!.steps, 8);
      expect(
        f.repo.saved!.distanceKm * 1000,
        closeTo(live.distanceMeters, 1e-9),
      );
      final audit = jsonDecode(f.repo.saved!.routeMatchMetricsJson) as Map;
      final coverage = audit[kMeasurementCoverageKey] as Map;
      expect(coverage['supported_moving_ms'], 4000);
      expect(
        coverage['moving_support_sources'],
        contains('native_pedometer_gait'),
      );
    },
  );

  test(
    'F2 Record startup immediately credits native zero-distance gait once',
    () async {
      final f = _Fixture();
      await f.start();
      f.notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
      await f.emit(0, 0);
      await f.motion(0, 2000);
      f.steps.events.add(batch(2000, 4, nativeStart: 0, meters: 0));
      await pumpEventQueue();
      expect(f.state.stepCount, 4);
      await f.motion(2050, 3500);
      expect(f.state.stepCount, 4);
      expect(f.state.distanceMeters, closeTo(4 * .7221, 1e-9));
      expect(f.state.movingTimeSeconds, 2);
      await f.motion(3550, 4000);
      expect(f.state.distanceMeters, closeTo(4 * .7221, 1e-9));
      await f.notifier.stopWorkout();
      expect(f.repo.saved!.steps, 4);
      expect(f.repo.saved!.distanceKm * 1000, closeTo(4 * .7221, 1e-9));
      final coverage =
          (jsonDecode(f.repo.saved!.routeMatchMetricsJson)
                  as Map)[kMeasurementCoverageKey]
              as Map;
      expect(coverage['supported_moving_ms'], 2000);
    },
  );
  test(
    'F2 Record distance veto keeps counts and the next heartbeat-spanning anchor',
    () async {
      final f = _Fixture();
      await f.start();
      f.notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
      await f.motion(0, 5353);
      f.nowMs = 5353;
      f.steps.events.add(batch(5353, 10, nativeStart: 0, meters: 20));
      await pumpEventQueue();
      expect(f.state.stepCount, 10);
      expect(f.state.distanceMeters, closeTo(7.221, 1e-9));
      await f.motion(5400, 8000);
      f.steps.events.add(batch(8000, 10, nativeStart: 5353, meters: 0));
      await pumpEventQueue();
      await f.motion(8050, 10353);
      f.nowMs = 10353;
      f.steps.events.add(batch(10353, 20, nativeStart: 8000, meters: 0));
      await pumpEventQueue();
      expect(f.state.stepCount, 20);
      expect(f.state.distanceMeters, closeTo(14.442, 1e-9));
      expect(f.state.movingTimeSeconds, 10);
      await f.notifier.stopWorkout();
      expect(f.repo.saved!.steps, 20);
      expect(f.repo.saved!.distanceKm * 1000, closeTo(14.442, 1e-9));
      final audit = jsonDecode(f.repo.saved!.routeMatchMetricsJson) as Map;
      expect((audit['motion_validation'] as Map)['rejected_steps'], 0);
      final coverage = audit[kMeasurementCoverageKey] as Map;
      expect(coverage['supported_moving_ms'], 10353);
    },
  );
  for (final imu in ['missing', 'sparse', 'random']) {
    test(
      'native indoor $imu IMU keeps moving distance calories and saved equality',
      () async {
        final f = _Fixture();
        await f.start();
        f.notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
        // No zero-step baseline callback and no minimum IMU acquisition window.
        final random = math.Random(815);
        if (imu != 'missing') {
          for (var ms = 0; ms <= 60000; ms += imu == 'sparse' ? 1500 : 50) {
            f.acquisition.events.add((
              kind: MotionSensorKind.acceleration,
              timestamp: time(ms),
              magnitude: random.nextDouble() * 2,
            ));
          }
          await pumpEventQueue();
        }
        f.nowMs = 60000;
        f.steps.events.add(batch(60000, 120, nativeStart: 0, meters: 84));
        await pumpEventQueue();
        final live = f.state;
        expect(live.stepCount, 120);
        expect(live.distanceMeters, closeTo(84, 1e-9));
        expect(live.movingTimeSeconds, 60);
        expect(live.liveCaloriesAvailable, isTrue);
        expect(live.caloriesBurned, greaterThan(0));
        await f.notifier.pauseWorkout();
        expect(f.state.stepCount, live.stepCount);
        expect(f.state.caloriesBurned, live.caloriesBurned);
        await f.notifier.stopWorkout();
        expect(f.repo.saved!.steps, live.stepCount);
        expect(
          f.repo.saved!.distanceKm * 1000,
          closeTo(live.distanceMeters, 1e-9),
        );
        expect(f.repo.saved!.caloriesKcal, live.caloriesBurned.toDouble());
        final coverage =
            (jsonDecode(f.repo.saved!.routeMatchMetricsJson)
                    as Map)[kMeasurementCoverageKey]
                as Map;
        expect(
          coverage['moving_support_sources'],
          contains('native_pedometer_gait'),
        );
        expect(coverage['supported_moving_ms'], 60000);
        expect(
          coverage['energy_basis'],
          'gross_compendium_2024_1kcal_per_kg_h',
        );
      },
    );
  }
}
