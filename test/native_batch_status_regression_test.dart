import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_top_bar_labels.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'dart:io';
import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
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

DateTime at(int us) => origin.add(Duration(microseconds: us));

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
  int starts = 0;
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo implements WorkoutRepository {
  WorkoutSession? saved;
  int deleted = 0;
  @override
  Future<void> deleteSession(String id) async {
    deleted++;
  }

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
  int rawGps = 0;
  final healthEvents = <String>[];
  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {
    'version': 1,
    'gps_max_local_id': 0,
    'step_max_local_id': 0,
    'gps': <List<Object?>>[],
    'steps': <List<Object?>>[],
  };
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

class _Harness {
  int nowUs = 0;
  final environment = WorkoutEnvironmentController();
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  final coordinator = _Coordinator();
  late final container = ProviderContainer(
    overrides: [
      recordEnvironmentControllerFactoryProvider.overrideWithValue(
        () => environment,
      ),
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

  Future<void> start(WidgetTester tester) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout(
      activity,
      startupGpsLock: lock,
      guidedProgram: program,
    );
    await tester.pump();
    addTearDown(() async {
      listener.close();
      close();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  Future<void> advance(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      nowUs += 1000000;
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<void> mountStatus(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                final current = ref.watch(workoutSessionProvider);
                return Column(
                  children: [
                    KineticLiveTopBar(
                      activityType: activity,
                      isOutdoor: current.recordingSource == 'gps',
                      isGpsWeak: current.isGpsSignalWeak,
                      distanceSource: current.recordingSource,
                      isPaused: current.status == RecordingState.paused,
                      isLargeMetricsMode: false,
                      isVi: true,
                      onToggleMetricsMode: () {},
                    ),
                    const Text('AETRON © Private QA'),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}

late String activity;
late DateTime origin;
Position? lock;
StructuredRunningProgram? program;
StructuredRunningProgram plan() => StructuredRunningProgram(
  id: 'qa',
  titleKey: 'qa',
  badgeEn: 'qa',
  badgeVi: 'qa',
  targetDistance: '',
  targetPace: '',
  targetZone: '',
  cadence: '',
  descriptionEn: '',
  descriptionVi: '',
  instructionsEn: [],
  instructionsVi: [],
  steps: [
    for (final entry in [
      (ProgramPhaseType.run, 30),
      (ProgramPhaseType.walk, 30),
      (ProgramPhaseType.run, 30),
    ])
      ProgramStep(
        id: entry.$1.name,
        titleEn: 'qa',
        titleVi: 'qa',
        durationSeconds: entry.$2,
        phaseType: entry.$1,
        targetPaceDisplay: '',
        targetHrZone: '',
        tipEn: '',
        tipVi: '',
      ),
  ],
);
String _status(_Harness h) => resolveRecordTopStatusText(
  activityType: activity,
  source: h.state.recordingSource,
  environmentHint: h.state.environmentHint,
  isPaused: h.state.status == RecordingState.paused,
  isGpsWeak: h.state.isGpsSignalWeak,
  isVi: true,
  pausedCountdownSeconds: null,
);
Future<void> _settle(_Harness h, WidgetTester t, Future<void> f) async {
  bool done = false;
  f.then((_) => done = true);
  for (int i = 0; i < 70 && !done; i++) {
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
  }
  expect(done, true);
  await f;
}

void main() {
  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    test('native display capture boundary and reset ${source.name}', () {
      final timeline = RecordMotionTimeline()..observeSource(source);
      final capture = DateTime.utc(2026);
      timeline.recordNativeDisplayCapture(capture, receivedAt: capture);
      expect(
        timeline.nativeDisplayIsFresh(capture.add(const Duration(seconds: 5))),
        true,
      );
      expect(
        timeline.nativeDisplayIsFresh(
          capture.add(const Duration(microseconds: 5000001)),
        ),
        false,
      );
      final receipt = capture.add(const Duration(seconds: 7));
      timeline.recordNativeDisplayCapture(
        capture.add(const Duration(seconds: 1)),
        receivedAt: receipt,
      );
      expect(timeline.nativeDisplayIsFresh(receipt), false);
      timeline.recordNativeDisplayCapture(
        receipt.add(const Duration(seconds: 1)),
        receivedAt: receipt,
      );
      expect(timeline.nativeDisplayIsFresh(receipt), false);
      timeline.recordNativeDisplayCapture(receipt, receivedAt: receipt);
      timeline.recordNativeDisplayCapture(capture, receivedAt: receipt);
      expect(timeline.nativeDisplayIsFresh(receipt), true);
      timeline.clearMotionCapture();
      expect(timeline.nativeDisplayIsFresh(receipt), false);
      timeline.markResumed(receipt);
      timeline.recordNativeDisplayCapture(capture, receivedAt: receipt);
      expect(timeline.nativeDisplayIsFresh(receipt), false);
      timeline.recordNativeDisplayCapture(receipt, receivedAt: receipt);
      timeline.reset();
      expect(timeline.nativeDisplayIsFresh(receipt), false);
    });
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    for (final mode in ['Walking', 'Running']) {
      testWidgets('continuous $mode keeps native batch status ${source.name}', (
        tester,
      ) async {
        activity = mode;
        origin = DateTime.utc(2026);
        lock = null;
        program = null;
        final h = _Harness();
        final old = debugPrint;
        debugPrint = (String? m, {int? wrapWidth}) {};
        try {
          await h.start(tester);
          await h.mountStatus(tester);
          int auto = 0;
          final samples = <Map<String, dynamic>>[];
          for (int sec = 1; sec <= 30; sec++) {
            await h.advance(tester, 1);
            for (int k = 0; k < 3; k++) {
              await tester.runAsync(() => Future<void>.delayed(Duration.zero));
              await tester.pump();
            }
            if (sec % 5 == 0) {
              h.steps.events.add(
                WorkoutStepUpdate(
                  totalSessionSteps: sec * 2,
                  activeSessionSteps: sec * 2,
                  deltaSteps: 10,
                  currentCadenceSpm: 120,
                  avgCadenceSpm: 120,
                  timestamp: at(h.nowUs),
                  capturedAt: at(h.nowUs),
                  isPaused: false,
                  source: source,
                  nativeDistanceStartedAt:
                      source == StepSensorSource.iosCoreMotion
                      ? at(h.nowUs - 5000000)
                      : null,
                  nativeDistanceDeltaMeters:
                      source == StepSensorSource.iosCoreMotion ? 6 : null,
                ),
              );
              await tester.pump();
            }
            if (sec >= 5 && (h.state.status == RecordingState.paused)) auto++;
            if (sec >= 5) expect(find.text('Tự động dừng'), findsNothing);
            samples.add({
              't': sec,
              'auto': (h.state.status == RecordingState.paused),
              'steps': h.state.stepCount,
              'm': h.state.distanceMeters,
              'text': _status(h),
            });
          }
          final live = h.state;
          await _settle(h, tester, h.notifier.stopWorkout());
          await h.settleIo(tester);
          final saved = h.repo.saved!;
          final result = {
            'case': 'false_pause',
            'source': source.name,
            'acceptedSteps': live.stepCount,
            'savedSteps': saved.steps,
            'm': live.distanceMeters,
            'savedM': saved.distanceKm * 1000,
            'autoSecondsAfterFirstBatch': auto,
            'samples': samples,
          };
          if (Platform.environment['QA_RESULTS'] case final String output) {
            File(
              '$output/native_${mode}_${source.name}.json',
            ).writeAsStringSync(jsonEncode(result));
          }
          expect(live.stepCount, 60);
          expect(saved.steps, 60);
          expect(saved.distanceKm * 1000, closeTo(live.distanceMeters, .001));
          expect(
            auto,
            0,
            reason:
                'No false Auto-paused status while native capture windows cover continuous genuine walking',
          );
        } finally {
          h.close();
          await tester.pump();
          debugPrint = old;
        }
      });
    }
    testWidgets(
      'native status expires without extra energy and manual pause holds ${source.name}',
      (tester) async {
        activity = 'Walking';
        origin = DateTime.utc(2026);
        lock = null;
        program = null;
        final h = _Harness();
        final old = debugPrint;
        debugPrint = (String? m, {int? wrapWidth}) {};
        try {
          await h.start(tester);
          await h.mountStatus(tester);
          for (var sec = 1; sec <= 30; sec++) {
            await h.advance(tester, 1);
            if (sec % 5 == 0) {
              h.steps.events.add(
                WorkoutStepUpdate(
                  totalSessionSteps: sec * 2,
                  activeSessionSteps: sec * 2,
                  deltaSteps: 10,
                  currentCadenceSpm: 120,
                  avgCadenceSpm: 120,
                  timestamp: at(h.nowUs),
                  capturedAt: at(h.nowUs),
                  isPaused: false,
                  source: source,
                  nativeDistanceStartedAt:
                      source == StepSensorSource.iosCoreMotion
                      ? at(h.nowUs - 5000000)
                      : null,
                  nativeDistanceDeltaMeters:
                      source == StepSensorSource.iosCoreMotion ? 6 : null,
                ),
              );
              await tester.pump();
            }
          }
          final active = h.state;
          await h.advance(tester, 10);
          expect(h.state.status, RecordingState.active);
          expect(h.state.speedKmh, 0);
          expect(find.text('Tự động dừng'), findsNothing);
          expect(h.state.caloriesBurned, active.caloriesBurned);
          expect(h.state.distanceMeters, active.distanceMeters);
          expect(h.state.stepCount, active.stepCount);
          await h.advance(tester, 1);
          h.steps.events.add(
            WorkoutStepUpdate(
              totalSessionSteps: 70,
              activeSessionSteps: 70,
              deltaSteps: 10,
              currentCadenceSpm: 120,
              avgCadenceSpm: 120,
              timestamp: at(h.nowUs),
              capturedAt: at(35000000),
              isPaused: false,
              source: source,
              nativeDistanceStartedAt: source == StepSensorSource.iosCoreMotion
                  ? at(30000000)
                  : null,
              nativeDistanceDeltaMeters:
                  source == StepSensorSource.iosCoreMotion ? 6 : null,
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(h.state.stepCount, 70);
          expect(
            h.state.speedKmh,
            0,
            reason: 'An old accepted capture cannot renew display freshness',
          );
          expect(find.text('Tự động dừng'), findsNothing);
          final delayed = h.state;
          await h.advance(tester, 1);
          expect(h.state.status, RecordingState.active);
          expect(h.state.stepCount, delayed.stepCount);
          expect(h.state.distanceMeters, delayed.distanceMeters);
          expect(h.state.caloriesBurned, delayed.caloriesBurned);
          await _settle(h, tester, h.notifier.pauseWorkout());
          final paused = h.state;
          await h.advance(tester, 10);
          expect(h.state.status, RecordingState.paused);
          expect(h.state.distanceMeters, paused.distanceMeters);
          expect(h.state.stepCount, paused.stepCount);
          expect(h.state.caloriesBurned, paused.caloriesBurned);
        } finally {
          h.close();
          await tester.pumpWidget(const SizedBox.shrink());
          debugPrint = old;
        }
      },
    );
    for (final guided in [false, true]) {
      testWidgets(
        'Running run walk run valid GPS guided=$guided ${source.name}',
        (tester) async {
          activity = 'Running';
          origin = DateTime.utc(2026);
          lock = null;
          program = guided ? plan() : null;
          final h = _Harness();
          final old = debugPrint;
          debugPrint = (String? m, {int? wrapWidth}) {};
          try {
            await h.start(tester);
            double travelled = 0;
            double at30 = 0, at60 = 0;
            int auto = 0;
            for (int sec = 1; sec <= 90; sec++) {
              await h.advance(tester, 1);
              for (int k = 0; k < 3; k++) {
                await tester.runAsync(
                  () => Future<void>.delayed(Duration.zero),
                );
                await tester.pump();
              }
              final speed = sec <= 30 || sec > 60 ? 3.0 : 1.2;
              travelled += speed;
              h.gps.events.add(
                Position(
                  latitude: 10 + travelled / 111194.92664455874,
                  longitude: 106,
                  timestamp: at(h.nowUs),
                  accuracy: 3,
                  altitude: 0,
                  altitudeAccuracy: 1,
                  heading: 0,
                  headingAccuracy: 1,
                  speed: speed,
                  speedAccuracy: .1,
                ),
              );
              await tester.pump();
              if (sec % 5 == 0) {
                h.steps.events.add(
                  WorkoutStepUpdate(
                    totalSessionSteps: sec * 2,
                    activeSessionSteps: sec * 2,
                    deltaSteps: 10,
                    currentCadenceSpm: 120,
                    avgCadenceSpm: 120,
                    timestamp: at(h.nowUs),
                    capturedAt: at(h.nowUs),
                    isPaused: false,
                    source: source,
                  ),
                );
                await tester.pump();
              }
              if (sec == 30) at30 = h.state.distanceMeters;
              if (sec == 60) at60 = h.state.distanceMeters;
              if ((h.state.status == RecordingState.paused)) auto++;
            }
            final live = h.state;
            await _settle(h, tester, h.notifier.stopWorkout());
            await h.settleIo(tester);
            final saved = h.repo.saved!;
            final result = {
              'case': 'guided_GPS',
              'source': source.name,
              'acceptedSteps': live.stepCount,
              'savedSteps': saved.steps,
              'm': live.distanceMeters,
              'savedM': saved.distanceKm * 1000,
              'walkingGPSM': at60 - at30,
              'autoSeconds': auto,
              'activity': saved.activityType,
            };
            if (Platform.environment['QA_RESULTS'] case final String output) {
              File(
                '$output/running_${guided}_${source.name}.json',
              ).writeAsStringSync(jsonEncode(result));
            }
            expect(live.stepCount, 180);
            expect(at60 - at30, greaterThan(30));
            expect(auto, 0);
            expect(saved.activityType.toLowerCase(), 'running');
          } finally {
            h.close();
            await tester.pump();
            debugPrint = old;
          }
        },
      );
    }
  }
}
