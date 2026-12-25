import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';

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
  final liveCalls = <MethodCall>[];
  final live = _Live();
  late final container = ProviderContainer(
    overrides: [
      iosLiveActivityServiceProvider.overrideWithValue(live),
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('aetron/live_activity'), (
          call,
        ) async {
          liveCalls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('aetron/live_activity'),
            null,
          ),
    );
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
                ref.watch(workoutSessionProvider);
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      RecordTopBarLayer(
                        activityType: activity,
                        isLargeMetricsMode: false,
                        isVi: isVi,
                        onToggleMetricsMode: () {},
                      ),
                      RecordLargeMetricsLayer(
                        activityType: activity,
                        useMetricUnits: true,
                        isVi: isVi,
                      ),
                      RecordMiniMetricsLayer(
                        activityType: activity,
                        useMetricUnits: true,
                        currentLang: isVi ? AppLanguage.vi : AppLanguage.en,
                        compact: true,
                        onExpand: () {},
                      ),
                      RecordControlDockLayer(
                        isLocked: false,
                        isVi: isVi,
                        onPauseResume: (status) {
                          unawaited(
                            status == RecordingState.paused
                                ? notifier.resumeWorkout()
                                : notifier.pauseWorkout(),
                          );
                        },
                        onStop: () {},
                        onToggleLock: () {},
                      ),
                      const Text('AETRON © Private QA'),
                    ],
                  ),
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

class _Live extends IosLiveActivityService {
  final statuses = <String>[];
  @override
  bool get isSupportedPlatform => true;
  @override
  Future<void> syncWorkout({
    required String activityType,
    required String trackingMode,
    required String status,
    required int durationSeconds,
    required double distanceMeters,
    required double avgSpeedKmh,
    required int caloriesBurned,
    bool caloriesAvailable = false,
    bool caloriesPartial = false,
    bool caloriesLessThanOne = false,
    bool useMetricUnits = true,
    String languageCode = 'vi',
  }) {
    statuses.add(status);
    return super.syncWorkout(
      activityType: activityType,
      trackingMode: trackingMode,
      status: status,
      durationSeconds: durationSeconds,
      distanceMeters: distanceMeters,
      avgSpeedKmh: avgSpeedKmh,
      caloriesBurned: caloriesBurned,
      caloriesAvailable: caloriesAvailable,
      caloriesPartial: caloriesPartial,
      caloriesLessThanOne: caloriesLessThanOne,
      useMetricUnits: useMetricUnits,
      languageCode: languageCode,
    );
  }
}

late String activity;
late DateTime origin;
Position? lock;
StructuredRunningProgram? program;
bool isVi = true;

Map<String, Object?> _metrics(_Harness h) {
  final large =
      find.byType(KineticLiveMetricsHud).evaluate().single.widget
          as KineticLiveMetricsHud;
  final mini =
      find.byType(KineticMiniMetricsCard).evaluate().single.widget
          as KineticMiniMetricsCard;
  final energy = h.state.liveCaloriesAvailable == false
      ? null
      : h.state.caloriesBurned;
  expect(large.distanceMeters, h.state.distanceMeters);
  expect(large.durationSeconds, h.state.durationSeconds);
  expect(large.speedKmh, h.state.speedKmh);
  expect(large.stepCount, h.state.stepCount);
  expect(large.calories, energy);
  expect(mini.distanceMeters, h.state.distanceMeters);
  expect(mini.durationSeconds, h.state.durationSeconds);
  expect(mini.speedKmh, h.state.speedKmh);
  expect(mini.calories, energy);
  return {
    'captureReceiptUs': h.nowUs,
    'status': h.state.status.name,
    'elapsedActiveMs': h.state.elapsedActiveMs,
    'durationSeconds': h.state.durationSeconds,
    'steps': h.state.stepCount,
    'distanceM': h.state.distanceMeters,
    'gpsM': h.state.gpsDistanceMeters,
    'speedKmh': h.state.speedKmh,
    'movingSeconds': h.state.movingTimeSeconds,
    'kcal': h.state.caloriesBurned,
    'source': h.state.recordingSource,
    'liveActivityStatus': h.live.statuses.isEmpty ? null : h.live.statuses.last,
    'nativeChannelCalls': h.liveCalls.length,
    'largeMiniMetricsChecked': true,
    'autoLabelVisible': find
        .textContaining(
          RegExp('Tự động dừng|Auto.paused', caseSensitive: false),
        )
        .evaluate()
        .isNotEmpty,
  };
}

void _saveEvidence(String name, Object value) {
  final output = Platform.environment['AUTOPAUSE_QA_RESULTS'];
  if (output != null) {
    File(
      '$output/$name.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(value));
  }
}

Future<void> _settle(_Harness h, WidgetTester t, Future<void> f) async {
  var done = false;
  f.then((_) => done = true);
  for (var i = 0; i < 70 && !done; i++) {
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
  }
  expect(done, true);
  await f;
}

Future<void> _batch(
  _Harness h,
  WidgetTester t,
  StepSensorSource source, {
  required int total,
  required int captureSec,
  int delta = 10,
}) async {
  h.steps.events.add(
    WorkoutStepUpdate(
      totalSessionSteps: total,
      activeSessionSteps: total,
      deltaSteps: delta,
      currentCadenceSpm: 120,
      avgCadenceSpm: 120,
      timestamp: at(h.nowUs),
      capturedAt: at(captureSec * 1000000),
      isPaused: false,
      source: source,
      nativeDistanceStartedAt: source == StepSensorSource.iosCoreMotion
          ? at((captureSec - 5) * 1000000)
          : null,
      nativeDistanceDeltaMeters: source == StepSensorSource.iosCoreMotion
          ? 6
          : null,
    ),
  );
  await t.pump();
  await t.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    for (final mode in ['Walking', 'Running']) {
      for (final vi in [true, false]) {
        testWidgets(
          'active silent stale and manual lifecycle $mode ${source.name} vi=$vi',
          (t) async {
            activity = mode;
            origin = DateTime.utc(2026, 12, 17);
            lock = null;
            program = null;
            isVi = vi;
            final h = _Harness();
            final samples = <Map<String, Object?>>[];
            final violations = <String>[];
            final old = debugPrint;
            debugPrint = (String? _, {int? wrapWidth}) {};
            try {
              await h.start(t);
              await h.mountStatus(t);
              for (var sec = 1; sec <= 30; sec++) {
                await h.advance(t, 1);
                for (var i = 0; i < 3; i++) {
                  await t.runAsync(() => Future<void>.delayed(Duration.zero));
                  await t.pump();
                }
                if (sec % 5 == 0) {
                  await _batch(h, t, source, total: sec * 2, captureSec: sec);
                }
                samples.add(_metrics(h));
              }
              expect(h.live.statuses, isNotEmpty);
              final moving = h.state;
              expect(moving.stepCount, 60);
              _saveEvidence('debug_${mode}_${source.name}_$vi', samples);
              if (mode == 'Running' &&
                  source == StepSensorSource.androidStepCounter) {
                expect(
                  moving.distanceMeters,
                  0,
                  reason:
                      'This uncalibrated cadence fixture has no eligible Running distance',
                );
              } else {
                expect(moving.distanceMeters, greaterThan(0));
              }

              for (var sec = 31; sec <= 40; sec++) {
                await h.advance(t, 1);
                samples.add(_metrics(h));
              }
              final silent = h.state;
              expect(silent.status, RecordingState.active);
              expect(silent.durationSeconds, 40);
              expect(silent.speedKmh, 0);
              expect(silent.distanceMeters, moving.distanceMeters);
              expect(silent.stepCount, moving.stepCount);
              expect(silent.caloriesBurned, moving.caloriesBurned);
              final silentEnergy = silent.movingTimeSeconds;
              await h.advance(t, 1);
              await _batch(h, t, source, total: 70, captureSec: 35);
              samples.add(_metrics(h));
              expect(
                h.state.stepCount,
                70,
                reason: 'Late valid credit remains admitted',
              );
              final delayed = h.state;
              await h.advance(t, 1);
              samples.add(_metrics(h));
              expect(
                h.state.speedKmh,
                0,
                reason: 'Six-second-old capture must not renew live speed',
              );
              expect(h.state.caloriesBurned, delayed.caloriesBurned);
              expect(h.state.distanceMeters, delayed.distanceMeters);
              await t.ensureVisible(find.text(vi ? 'Tạm dừng' : 'Pause'));
              await t.tap(find.text(vi ? 'Tạm dừng' : 'Pause'));
              await h.settleIo(t);
              final paused = h.state;
              expect(paused.status, RecordingState.paused);
              expect(
                find.textContaining(vi ? 'Tạm dừng' : 'Paused'),
                findsWidgets,
              );
              await h.advance(t, 4);
              await _batch(h, t, source, total: 80, captureSec: 46);
              expect(h.state.status, RecordingState.paused);
              expect(h.state.durationSeconds, paused.durationSeconds);
              expect(h.state.stepCount, paused.stepCount);
              expect(h.state.distanceMeters, paused.distanceMeters);
              expect(h.state.caloriesBurned, paused.caloriesBurned);
              samples.add(_metrics(h));
              await t.ensureVisible(find.text(vi ? 'Tiếp tục' : 'Resume'));
              await t.tap(find.text(vi ? 'Tiếp tục' : 'Resume'));
              await h.settleIo(t);
              expect(h.state.status, RecordingState.active);
              final resumedAt = h.nowUs;
              await h.advance(t, 5);
              expect(h.state.durationSeconds, paused.durationSeconds + 5);
              await _batch(
                h,
                t,
                source,
                total: 90,
                captureSec: h.nowUs ~/ 1000000,
              );
              await h.advance(t, 1);
              samples.add(_metrics(h));
              final live = h.state;
              await _settle(h, t, h.notifier.stopWorkout());
              await h.settleIo(t);
              final saved = h.repo.saved;
              expect(saved, isNotNull);
              expect(saved!.steps, live.stepCount);
              expect(
                saved.distanceKm * 1000,
                closeTo(live.distanceMeters, 0.001),
              );
              expect(saved.durationSec, live.durationSeconds);
              expect(saved.caloriesKcal, live.caloriesBurned.toDouble());
              for (final x in samples) {
                if (x['status'] == 'active' &&
                    (x['autoLabelVisible'] == true ||
                        x['liveActivityStatus'] == 'paused')) {
                  violations.add(
                    'active at ${x['captureReceiptUs']} emitted auto label or paused Live Activity',
                  );
                }
              }
              _saveEvidence('${mode}_${source.name}_$vi', {
                'fixture':
                    'explicit supplied profile: 174cm,74kg,male; capture=UTC elapsed, receipt=clock; five-second native batches; delayed capture35 receipt41; manual pause42 resume46',
                'profileGiven': true,
                'source': source.name,
                'activity': mode,
                'isVi': vi,
                'movingAt30': {
                  'steps': moving.stepCount,
                  'm': moving.distanceMeters,
                  'gpsM': moving.gpsDistanceMeters,
                  'kcal': moving.caloriesBurned,
                  'movingSec': moving.movingTimeSeconds,
                },
                'silentMovingSec': silentEnergy,
                'resumedAtUs': resumedAt,
                'live': _metrics(h),
                'saved': {
                  'steps': saved.steps,
                  'm': saved.distanceKm * 1000,
                  'seconds': saved.durationSec,
                  'kcal': saved.caloriesKcal,
                },
                'samples': samples,
                'violations': violations,
              });
              expect(
                violations,
                isEmpty,
                reason:
                    'Owner removed Auto Pause; active session must never emit paused presentation',
              );
            } finally {
              h.close();
              await t.pumpWidget(const SizedBox.shrink());
              debugPrint = old;
            }
          },
        );
      }
    }
  }
}
