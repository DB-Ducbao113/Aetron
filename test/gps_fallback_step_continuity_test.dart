import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_environment_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

final _origin = DateTime.utc(2026);
DateTime _at(int ms) => _origin.add(Duration(milliseconds: ms));

WorkoutStepUpdate _batch(int ms, int steps, {int? startMs, double? meters}) =>
    WorkoutStepUpdate(
      totalSessionSteps: steps,
      activeSessionSteps: steps,
      deltaSteps: 0,
      currentCadenceSpm: 120,
      avgCadenceSpm: 120,
      timestamp: _at(ms),
      capturedAt: _at(ms),
      isPaused: false,
      source: StepSensorSource.iosCoreMotion,
      nativeDistanceStartedAt: startMs == null ? null : _at(startMs),
      nativeDistanceDeltaMeters: meters,
    );

Iterable<MotionSensorObservation> _gait(int startMs, int endMs) sync* {
  for (var ms = startMs; ms <= endMs; ms += 50) {
    yield (
      kind: MotionSensorKind.acceleration,
      timestamp: _at(ms),
      magnitude: 2 + math.sin(2 * math.pi * 1.8 * ms / 1000),
    );
    yield (kind: MotionSensorKind.rotation, timestamp: _at(ms), magnitude: 0.0);
  }
}

class _Filter extends Fake implements RecordGpsFilterPort {
  @override
  void reset() {}
}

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

class _Steps extends Fake implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}
  @override
  void stopTracking() {}
  @override
  bool get isCadenceAvailable => true;
}

class _Gps extends Fake implements LocationTrackingService {
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}
}

class _Coordinator extends Fake implements WorkoutRecordingCoordinator {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {}
  @override
  void reset() {}
  @override
  void dispose() {}
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {}
  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}
}

class _CoupledWatch extends Fake implements Stopwatch {
  _CoupledWatch(this.nowMs);
  final int Function() nowMs;
  int accumulatedMs = 0;
  int? startedMs;
  @override
  void start() {
    startedMs ??= nowMs();
  }

  @override
  void stop() {
    if (startedMs != null) accumulatedMs += nowMs() - startedMs!;
    startedMs = null;
  }

  @override
  void reset() {
    accumulatedMs = 0;
    if (startedMs != null) startedMs = nowMs();
  }

  @override
  bool get isRunning => startedMs != null;
  @override
  Duration get elapsed => Duration(milliseconds: elapsedMilliseconds);
  @override
  int get elapsedMilliseconds =>
      accumulatedMs + (startedMs == null ? 0 : nowMs() - startedMs!);
  @override
  int get elapsedMicroseconds => elapsedMilliseconds * 1000;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final activity in ['walking', 'running']) {
    test('$activity GPS lock survives alternating indoor weak fixes', () {
      final arbiter = AdaptiveSourceArbiter(activityType: activity);
      for (var second = 0; second <= 20; second++) {
        arbiter.observeGps(
          capturedAt: _at(second * 1000),
          receivedAt: _at(second * 1000),
          valid: true,
          strong: second.isEven,
        );
        expect(
          arbiter.resolve(
            now: _at(second * 1000),
            environment: second.isOdd
                ? MeasurementEnvironment.indoor
                : MeasurementEnvironment.uncertain,
            motionAvailable: true,
            active: true,
          ),
          DistanceSource.gps,
        );
      }
    });
    test(
      '$activity sustained weak indoor evidence falls back within freshness',
      () {
        final arbiter = AdaptiveSourceArbiter(activityType: activity);
        arbiter.observeGps(
          capturedAt: _at(0),
          receivedAt: _at(0),
          valid: true,
          strong: true,
        );
        expect(
          arbiter.resolve(
            now: _at(0),
            environment: MeasurementEnvironment.outdoor,
            motionAvailable: true,
            active: true,
          ),
          DistanceSource.gps,
        );
        for (var second = 1; second <= 6; second++) {
          arbiter.observeGps(
            capturedAt: _at(second * 1000),
            receivedAt: _at(second * 1000),
            valid: true,
            strong: false,
          );
          expect(
            arbiter.resolve(
              now: _at(second * 1000),
              environment: MeasurementEnvironment.indoor,
              motionAvailable: true,
              active: true,
            ),
            second < 6 ? DistanceSource.gps : DistanceSource.motion,
          );
        }
        for (var second = 7; second <= 8; second++) {
          arbiter.observeGps(
            capturedAt: _at(second * 1000),
            receivedAt: _at(second * 1000),
            valid: true,
            strong: true,
          );
          // Indoor strong GPS flicker must not steal available pedestrian motion.
          expect(
            arbiter.resolve(
              now: _at(second * 1000),
              environment: MeasurementEnvironment.indoor,
              motionAvailable: true,
              active: true,
            ),
            DistanceSource.motion,
          );
        }
        // Moving back outdoors with two consecutive valid fixes recovers GPS.
        for (var second = 9; second <= 10; second++) {
          arbiter.observeGps(
            capturedAt: _at(second * 1000),
            receivedAt: _at(second * 1000),
            valid: true,
            strong: true,
          );
          expect(
            arbiter.resolve(
              now: _at(second * 1000),
              environment: MeasurementEnvironment.outdoor,
              motionAvailable: true,
              active: true,
            ),
            second == 9 ? DistanceSource.motion : DistanceSource.gps,
          );
        }
        expect(
          arbiter.resolve(
            now: _at(15001),
            environment: MeasurementEnvironment.outdoor,
            motionAvailable: true,
            active: true,
          ),
          DistanceSource.motion,
        );
      },
    );
  }

  test('motion batch credits a never-measured GPS outage before its epoch', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 2000000,
        meters: 2,
        receivedAtUs: 2000000,
      ),
      isTrue,
    );
    ledger.updateSources(
      atUs: 5000000,
      gpsAvailable: false,
      motionAvailable: true,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 2000000,
        endUs: 6000000,
        meters: 4,
        receivedAtUs: 6000000,
      ),
      isTrue,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 4000000,
        endUs: 7000000,
        meters: 3,
        receivedAtUs: 7000000,
      ),
      isFalse,
    );
    final snapshot = ledger.snapshot(
      sessionId: 'outage',
      endUs: 7000000,
      elapsedActiveMs: 7000,
      steps: 8,
      caloriesKcal: 0,
    );
    final intervals = (snapshot['intervals'] as List).cast<Map>();
    expect(
      intervals.fold<double>(
        0,
        (sum, i) => sum + (i['meters'] as num).toDouble(),
      ),
      ledger.distanceMeters,
    );
    expect(intervals[0]['end_us'], lessThanOrEqualTo(intervals[1]['start_us']));
    expect(ledger.distanceMeters, 6);
  });
  test(
    'startup motion batch can precede first motion epoch without any GPS credit',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'running');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      ledger.updateSources(
        atUs: 3000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 5000000,
          meters: 5,
          receivedAtUs: 5000000,
        ),
        isTrue,
      );
    },
  );
  test(
    'motion pre-epoch exception cannot cross pause or end in an old epoch',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      ledger.pause(1000000);
      ledger.resume(3000000);
      ledger.updateSources(
        atUs: 4000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      for (final span in [
        (0, 5000000),
        (1000000, 5000000),
        (3000000, 3500000),
        (-1, 5000000),
      ]) {
        expect(
          ledger.credit(
            DistanceSource.motion,
            startUs: span.$1,
            endUs: span.$2,
            meters: 1,
            receivedAtUs: 5000000,
          ),
          isFalse,
        );
      }
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 3000000,
          endUs: 5000000,
          meters: 2,
          receivedAtUs: 5000000,
        ),
        isTrue,
      );
    },
  );
  test(
    'GPS rejection can leave a motion gap but never releases credited time',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 1000000,
          meters: 1,
          receivedAtUs: 1000000,
        ),
        isTrue,
      );
      ledger.rejectThrough(3000000, offered: DistanceSource.gps);
      ledger.updateSources(
        atUs: 4000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 500000,
          endUs: 5000000,
          meters: 4,
          receivedAtUs: 5000000,
        ),
        isFalse,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 1000000,
          endUs: 5000000,
          meters: 4,
          receivedAtUs: 5000000,
        ),
        isTrue,
      );
      expect(ledger.distanceMeters, 5);
    },
  );
  test(
    'motion gap exception retains receipt, kinematic and source controls',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
      ledger.updateSources(
        atUs: 3000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      for (final proposal in [
        (
          source: DistanceSource.gps,
          end: 5000000,
          receipt: 5000000,
          meters: 2.0,
        ),
        (
          source: DistanceSource.motion,
          end: 5000000,
          receipt: 4000000,
          meters: 2.0,
        ),
        (
          source: DistanceSource.motion,
          end: 2000000,
          receipt: 2000000,
          meters: 2.0,
        ),
        (
          source: DistanceSource.motion,
          end: 5000000,
          receipt: 5000000,
          meters: double.nan,
        ),
        (
          source: DistanceSource.motion,
          end: 5000000,
          receipt: 5000000,
          meters: 200.0,
        ),
      ]) {
        expect(
          ledger.credit(
            proposal.source,
            startUs: 0,
            endUs: proposal.end,
            meters: proposal.meters,
            receivedAtUs: proposal.receipt,
          ),
          isFalse,
        );
      }
      expect(ledger.distanceMeters, 0);
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 6000000,
          meters: 3,
          receivedAtUs: 6000000,
        ),
        isFalse,
        reason: 'A rejected motion interval consumes its own support',
      );
    },
  );
  test('cycling never receives motion credit through the gap exception', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: true);
    ledger.updateSources(
      atUs: 3000000,
      gpsAvailable: false,
      motionAvailable: true,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 0,
        endUs: 5000000,
        meters: 5,
        receivedAtUs: 5000000,
      ),
      isFalse,
    );
    expect(ledger.distanceMeters, 0);
  });
  test('lost GPS fixes use real freshness, not a single invalid callback', () {
    final arbiter = AdaptiveSourceArbiter(activityType: 'walking');
    arbiter.observeGps(
      capturedAt: _at(0),
      receivedAt: _at(0),
      valid: true,
      strong: true,
    );
    expect(
      arbiter.resolve(
        now: _at(0),
        environment: MeasurementEnvironment.outdoor,
        motionAvailable: true,
        active: true,
      ),
      DistanceSource.gps,
    );
    arbiter.observeGps(
      capturedAt: _at(1000),
      receivedAt: _at(1000),
      valid: false,
      strong: false,
    );
    expect(
      arbiter.resolve(
        now: _at(1000),
        environment: MeasurementEnvironment.outdoor,
        motionAvailable: true,
        active: true,
      ),
      DistanceSource.gps,
    );
    expect(
      arbiter.resolve(
        now: _at(5001),
        environment: MeasurementEnvironment.outdoor,
        motionAvailable: true,
        active: true,
      ),
      DistanceSource.motion,
    );
  });
  test(
    'stationary GPS blocks native steps while missing IMU trusts hardware',
    () {
      for (final stationary in [false, true]) {
        final gate = StepMotionGate();
        if (stationary) {
          for (final sample in _gait(0, 5000)) {
            gate.observe(sample);
          }
        }
        final decision = gate.validateInterval(
          steps: 10,
          start: _at(0),
          end: _at(5000),
          receivedAt: _at(5000),
          stationaryGps: stationary,
        );
        // Owner 2026-12-15: missing IMU no longer holds native gait.
        expect(
          decision.decision,
          stationary ? MotionDecision.rejected : MotionDecision.accepted,
        );
        expect(gate.acceptedSteps, stationary ? 0 : 10);
        gate.clearObservationWindow();
        gate.reconcileGpsSupport((_, _) => true);
        expect(
          gate.acceptedSteps,
          stationary ? 0 : 10,
          reason: 'Pause/source reset cannot duplicate or revive counts',
        );
      }
    },
  );
  test(
    'first native callback after GPS loss can use its explicit active span',
    () {
      final authority = NativeStepDistanceAuthority()
        ..changeLane('gps', _at(0));
      authority.changeLane('step_fallback', _at(5000));
      expect(
        authority.accept(
          _batch(6000, 12, startMs: 2000, meters: 4),
          lane: 'step_fallback',
          activityType: 'walking',
          active: true,
          receivedAt: _at(6000),
        ),
        4,
      );
      expect(authority.acceptedStart, _at(2000));
      authority.reset();
      authority.changeLane('step_fallback', _at(7000));
      expect(
        authority.accept(
          _batch(8000, 16, startMs: 6000, meters: 2),
          lane: 'step_fallback',
          activityType: 'walking',
          active: true,
          receivedAt: _at(8000),
        ),
        isNull,
      );
    },
  );
  test(
    'native first fallback batch keeps explicit capture span across GPS switch',
    () {
      final authority = NativeStepDistanceAuthority()
        ..changeLane('gps', _at(0));
      expect(
        authority.accept(
          _batch(2000, 4),
          lane: 'gps',
          activityType: 'walking',
          active: true,
          receivedAt: _at(2000),
        ),
        isNull,
      );
      authority.changeLane('unavailable', _at(4000));
      authority.changeLane('step_fallback', _at(5000));
      expect(
        authority.accept(
          _batch(6000, 12, startMs: 2000, meters: 4),
          lane: 'step_fallback',
          activityType: 'walking',
          active: true,
          receivedAt: _at(6000),
        ),
        4,
      );
      expect(authority.acceptedStart, _at(2000));
      expect(
        authority.accept(
          _batch(6000, 12, startMs: 2000, meters: 4),
          lane: 'step_fallback',
          activityType: 'walking',
          active: true,
          receivedAt: _at(6000),
        ),
        isNull,
      );
      authority.changeLane(null, _at(7000));
      authority.resume(_at(9000));
      authority.changeLane('step_fallback', _at(9000));
      expect(
        authority.accept(
          _batch(10000, 20, startMs: 6000, meters: 4),
          lane: 'step_fallback',
          activityType: 'walking',
          active: true,
          receivedAt: _at(10000),
        ),
        isNull,
      );
    },
  );
  for (final activity in ['walking', 'running']) {
    for (final outdoor in [false, true]) {
      test(
        '$activity stationary GPS conflicts only with outdoor native motion outdoor=$outdoor',
        () {
          final gate = StepMotionGate();
          for (final sample in _gait(0, 5000)) {
            gate.observe(sample);
          }
          final validator = RecordMotionEvidenceValidator(
            accounting: WorkoutMotionAccounting(),
            coordinator: _Coordinator(),
            timeline: RecordMotionTimeline()..recordMotionCapture(_at(0)),
            gate: gate,
            gpsSupportsMotion: (_, _) => false,
          );
          final result = validator.validate(
            input: RecordMotionEvidenceInput(
              update: _batch(5000, 10, startMs: 0, meters: 5),
              rawDelta: 10,
              capturedAt: _at(5000),
              receivedAt: _at(5000),
              activityType: activity,
              startedAt: _at(0),
              sessionId: 'stationary',
              currentMovingTimeSeconds: 0,
              stationaryGpsLock: true,
              isOutdoor: outdoor,
              pedestrianStepMeters: .7,
            ),
            elapsedActiveUs: () => 5000000,
            elapsedSeconds: () => 5,
          );
          expect(
            result.validation.decision,
            outdoor ? MotionDecision.rejected : MotionDecision.accepted,
          );
          expect(gate.acceptedSteps, outdoor ? 0 : 10);
        },
      );
    }
  }
  test(
    'routine lane switch preserves capture; cleared IMU still trusts native counts',
    () {
      final gate = StepMotionGate();
      final timeline = RecordMotionTimeline()..recordMotionCapture(_at(5000));
      gate.validateInterval(
        steps: 8,
        start: _at(0),
        end: _at(5000),
        receivedAt: _at(5000),
      );
      var state = WorkoutSessionState(
        status: RecordingState.active,
        activityType: 'Walking',
        trackingMode: 'outdoor',
        recordingSource: 'gps',
      );
      final feature = RecordEnvironmentFeature(
        readState: () => state,
        publish: (next) => state = next,
        now: () => _at(5000),
        isMounted: () => true,
        motionAvailable: () => true,
        arbiter: () => AdaptiveSourceArbiter(activityType: 'walking'),
        gpsFilter: () => _Filter(),
        controller: WorkoutEnvironmentController(),
        requestGpsAnchorReset: () {},
        speedWindow: RecordSpeedWindow(),
        refreshIndoorWatchdog: () {},
        clearMotionObservations: () {
          gate.clearObservationWindow();
          timeline.clearMotionCapture();
        },
      );
      feature.beforeLaneChange();
      expect(timeline.lastMotionCapture, _at(5000));
      gate.reconcileGpsSupport((_, _) => true);
      expect(gate.acceptedSteps, 8);
      state = state.copyWith(recordingSource: 'step_fallback');
      for (final sample in _gait(1500, 5000)) {
        gate.observe(sample);
      }
      feature.beforeLaneChange();
      expect(
        gate
            .validateInterval(
              steps: 2,
              start: _at(4000),
              end: _at(5000),
              receivedAt: _at(5000),
            )
            .decision,
        MotionDecision.accepted,
      );
      state = state.copyWith(status: RecordingState.paused);
      feature.beforeLaneChange();
      expect(timeline.lastMotionCapture, isNull);
      expect(
        gate
            .validateInterval(
              steps: 2,
              start: _at(4000),
              end: _at(5000),
              receivedAt: _at(5000),
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test(
    'verified IMU gait survives real Record GPS-to-fallback batch and next batch',
    () async {
      var nowMs = 0;
      final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((_) => null),
          workoutRecordingClockProvider.overrideWithValue((
            now: () => _at(nowMs),
            stopwatch: () => _CoupledWatch(() => nowMs),
          )),
          iodAcquisitionServiceProvider.overrideWithValue(acquisition),
          stepTrackingServiceProvider.overrideWithValue(steps),
          locationTrackingServiceProvider.overrideWithValue(gps),
          workoutRecordingCoordinatorProvider.overrideWithValue(_Coordinator()),
        ],
      );
      final subscription = container.listen(workoutSessionProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        container.dispose();
        acquisition.dispose();
        await steps.events.close();
        await gps.events.close();
      });
      final notifier = container.read(workoutSessionProvider.notifier);
      notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
      notifier.startWorkout('Walking');
      await pumpEventQueue();
      steps.events.add(_batch(0, 0));
      await pumpEventQueue();
      // Real startup obtains GPS before losing it; all later motion is synthetic.
      for (var second = 1; second <= 3; second++) {
        nowMs = second * 1000;
        gps.events.add(
          Position(
            latitude: 10 + second * 0.00002,
            longitude: 106,
            timestamp: _at(nowMs),
            accuracy: 3,
            altitude: 0,
            altitudeAccuracy: 1,
            heading: 0,
            headingAccuracy: 1,
            speed: 1,
            speedAccuracy: 0.1,
          ),
        );
        await pumpEventQueue();
      }
      for (final sample in _gait(0, 5000)) {
        acquisition.events.add(sample);
      }
      nowMs = 5000;
      await pumpEventQueue();
      steps.events.add(_batch(5000, 10, startMs: 0, meters: 5));
      await pumpEventQueue();
      expect(container.read(workoutSessionProvider).stepCount, 10);
      for (final sample in _gait(5050, 10000)) {
        acquisition.events.add(sample);
      }
      nowMs = 10000;
      await pumpEventQueue();
      steps.events.add(_batch(10000, 20, startMs: 5000, meters: 5));
      await pumpEventQueue();
      final fallback = container.read(workoutSessionProvider);
      expect(fallback.recordingSource, 'step_fallback');
      expect(fallback.stepCount, 20);
      expect(fallback.stepDistanceMeters, 5);
      for (final sample in _gait(10050, 12000)) {
        acquisition.events.add(sample);
      }
      nowMs = 12000;
      await pumpEventQueue();
      steps.events.add(_batch(12000, 24, startMs: 10000, meters: 2));
      await pumpEventQueue();
      expect(container.read(workoutSessionProvider).stepCount, 24);
      expect(container.read(workoutSessionProvider).stepDistanceMeters, 7);
    },
  );
}
