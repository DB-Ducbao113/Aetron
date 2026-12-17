import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/presentation/constants/running_programs_catalog.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_workout_stop_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_session_actions.dart';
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
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_screen_shell.dart';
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
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async => throw StateError('No recovery fix in deterministic replay');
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
  }) async {}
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

class _Harness {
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
    StructuredRunningProgram? runningPlan,
    String? activity,
  }) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout(
      activity ?? (runningPlan == null ? 'Walking' : 'Running'),
      guidedProgram: runningPlan,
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

  Future<void> emit(
    WidgetTester tester,
    int total, {
    bool native = true,
  }) async {
    steps.events.add(
      WorkoutStepUpdate(
        totalSessionSteps: total,
        activeSessionSteps: total,
        deltaSteps: 10,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(nowUs),
        capturedAt: at(nowUs),
        isPaused: false,
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceStartedAt: native ? at(nowUs - 5000000) : null,
        nativeDistanceDeltaMeters: native ? 7 : null,
      ),
    );
    await tester.pump();
  }

  Future<void> walk(WidgetTester tester, int seconds) async {
    for (var i = 5; i <= seconds; i += 5) {
      await advance(tester, 5);
      await emit(tester, i * 2);
    }
  }

  Future<void> mixedWorkout(WidgetTester tester) async {
    await walk(tester, 35);
    for (var second = 35; second <= 70; second++) {
      if (second > 35) await advance(tester, 1);
      gps.events.add(
        Position(
          latitude: 10 + (second - 35) * 50 / 35 / 111194.92664455874,
          longitude: 106,
          timestamp: at(nowUs),
          accuracy: 3,
          altitude: 0,
          altitudeAccuracy: 1,
          heading: 0,
          headingAccuracy: 1,
          speed: 50 / 35,
          speedAccuracy: .1,
        ),
      );
      await tester.pump();
      if (second > 35 && second % 5 == 0) await emit(tester, second * 2);
    }
    expect(state.recordingSource, 'gps');
  }

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => runStopWorkoutFlow(
                  context: context,
                  ref: ref,
                  activityType: 'walking',
                  useMetricUnits: true,
                  currentLang: AppLanguage.en,
                  isMounted: () => context.mounted,
                  onOpenSummary: (_) => true,
                ),
                child: const Text('Finish'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> mountWithoutNavigator(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => Consumer(
                  builder: (context, ref, _) => Material(
                    child: TextButton(
                      onPressed: () => runStopWorkoutFlow(
                        context: context,
                        ref: ref,
                        activityType: 'walking',
                        useMetricUnits: true,
                        currentLang: AppLanguage.en,
                        isMounted: () => context.mounted,
                        onOpenSummary: (_) => false,
                      ),
                      child: const Text('Finish'),
                    ),
                  ),
                ),
              ),
            ],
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

  Future<KineticWorkoutStopSheet> open(WidgetTester tester) async {
    await tester.tap(find.text('Finish'));
    await settleIo(tester);
    return tester.widget<KineticWorkoutStopSheet>(
      find.byType(KineticWorkoutStopSheet),
    );
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final mixed in [false, true]) {
    testWidgets(
      'active Finish freezes exact dialog metrics across ten seconds then saves mixed=$mixed',
      (tester) async {
        final h = _Harness();
        await h.mount(tester);
        await h.start(tester);
        if (mixed) {
          await h.mixedWorkout(tester);
        } else {
          await h.walk(tester, 65);
        }
        // Finish between heartbeats: duration and average must be refreshed together.
        h.nowUs += 250000;
        final sheet = await h.open(tester);
        final dialogSteps = h.state.stepCount;
        await h.advance(tester, 10);
        await tester.tap(find.text('Finish & save session'));
        await h.settleIo(tester);
        final saved = h.repo.saved!;
        debugPrint(
          'FINISH dialog=${sheet.durationSeconds}s saved=${saved.durationSec}s '
          'avg=${sheet.avgSpeedKmh}/${saved.avgSpeedKmh} '
          'distance=${sheet.distanceMeters}/${saved.distanceKm * 1000} '
          'calories=${sheet.caloriesBurned}/${saved.caloriesKcal} steps=$dialogSteps/${saved.steps}',
        );
        expect(saved.durationSec, sheet.durationSeconds);
        expect(saved.avgSpeedKmh, sheet.avgSpeedKmh);
        expect(saved.distanceKm, sheet.distanceMeters / 1000);
        expect(saved.caloriesKcal, sheet.caloriesBurned.toDouble());
        expect(saved.steps, dialogSteps);
        expect(h.state.status, RecordingState.finished);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final alreadyPaused in [false, true]) {
    testWidgets(
      'Finish cancel preserves original paused=$alreadyPaused state',
      (tester) async {
        final h = _Harness();
        await h.mount(tester);
        await h.start(tester);
        await h.walk(tester, 10);
        if (alreadyPaused) {
          final pause = h.notifier.pauseWorkout();
          await h.settleIo(tester);
          await pause;
        }
        await h.open(tester);
        final dialogStatus = h.state.status;
        await h.advance(tester, 10);
        await tester.tap(find.text('Continue workout'));
        await h.settleIo(tester);
        final statusAfterCancel = h.state.status;
        h.close();
        await tester.pumpWidget(const SizedBox());
        expect(dialogStatus, RecordingState.paused);
        expect(
          statusAfterCancel,
          alreadyPaused ? RecordingState.paused : RecordingState.active,
        );
        expect(h.repo.deleted, 0);
      },
    );
  }
  testWidgets(
    'failed confirmation restores an automatic pause without escaping',
    (tester) async {
      final h = _Harness();
      await h.mountWithoutNavigator(tester);
      await h.start(tester);
      await h.walk(tester, 10);
      await tester.tap(find.text('Finish'));
      await h.settleIo(tester);
      final status = h.state.status;
      h.close();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      expect(status, RecordingState.active);
      expect(tester.takeException(), isNull);
      expect(h.repo.deleted, 0);
    },
  );
  testWidgets('dismissing Finish resumes an automatic pause', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.start(tester);
    await h.walk(tester, 10);
    await h.open(tester);
    expect(h.state.status, RecordingState.paused);
    final context = tester.element(find.byType(KineticWorkoutStopSheet));
    Navigator.of(context).pop();
    await h.settleIo(tester);
    final status = h.state.status;
    h.close();
    await tester.pumpWidget(const SizedBox());
    expect(status, RecordingState.active);
  });
  testWidgets('active Finish discard deletes without resuming', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.start(tester);
    await h.walk(tester, 10);
    await h.open(tester);
    final statuses = <RecordingState>[];
    final listener = h.container.listen(
      workoutSessionProvider,
      (_, next) => statuses.add(next.status),
    );
    await tester.pump();
    statuses.clear();
    await tester.ensureVisible(find.text('Discard workout'));
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await h.settleIo(tester);
    expect(h.repo.deleted, 1);
    expect(h.state.status, RecordingState.idle);
    expect(statuses, isNot(contains(RecordingState.active)));
    listener.close();
    h.close();
    await tester.pumpWidget(const SizedBox());
  });
  for (final pauseFirst in [false, true]) {
    testWidgets(
      'heartbeat before final GPS at 70s live equals saved pause=$pauseFirst',
      (tester) async {
        final h = _Harness();
        await h.start(tester);
        await h.mixedWorkout(tester);
        if (pauseFirst) {
          final pause = h.notifier.pauseWorkout();
          await h.settleIo(tester);
          await pause;
        }
        final live = h.state;
        expect(live.recordingSource, 'gps');
        final stop = h.notifier.stopWorkout();
        await h.settleIo(tester);
        await stop;
        debugPrint(
          'BOUNDARY live=${live.movingTimeSeconds} saved=${h.repo.saved!.movingTimeSec}',
        );
        expect(live.movingTimeSeconds, 70);
        expect(h.repo.saved!.movingTimeSec, live.movingTimeSeconds);
      },
    );
  }
  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    testWidgets(
      'guided run walks, skips, runs and saves one session with $source',
      (tester) async {
        final h = _Harness();
        await h.start(tester, runningPlan: kRunningProgramsCatalog.first);
        final id = h.state.sessionId;
        int total = 0;
        Future<void> batch(int steps, {double? native}) async {
          await h.advance(tester, 5);
          total += steps;
          final capture = at(h.nowUs);
          h.steps.events.add(
            WorkoutStepUpdate(
              totalSessionSteps: total,
              activeSessionSteps: total,
              deltaSteps: steps,
              currentCadenceSpm: steps * 12,
              avgCadenceSpm: steps * 12,
              timestamp: at(h.nowUs),
              capturedAt: capture,
              isPaused: false,
              source: source,
              nativeDistanceStartedAt: native == null
                  ? null
                  : capture.subtract(const Duration(seconds: 5)),
              nativeDistanceDeltaMeters: native,
            ),
          );
          await tester.pump();
        }

        await batch(10);
        expect(h.state.distanceMeters, closeTo(7.221, 1e-8));
        h.notifier.skipGuidedStep(0);
        await batch(15);
        final runMetres = h.state.distanceMeters - 7.221;
        expect(runMetres, greaterThan(0));
        h.notifier.skipGuidedStep(1);
        final ios = source == StepSensorSource.iosCoreMotion;
        await batch(10, native: ios ? 6 : null);
        expect(
          h.state.distanceMeters,
          closeTo(7.221 + runMetres + (ios ? 6 : 7.221), 1e-8),
        );
        await batch(10);
        expect(h.state.stepCount, total);
        final live = h.state.distanceMeters;
        expect(live, closeTo(14.442 + runMetres + (ios ? 6 : 7.221), 1e-8));
        final stop = h.notifier.stopWorkout();
        await h.settleIo(tester);
        await stop;
        final saved = h.repo.saved!;
        expect(saved.id, id);
        expect(saved.activityType.toLowerCase(), 'running');
        expect(saved.steps, total);
        expect(saved.distanceKm * 1000, closeTo(live, 1e-8));
        final audit = jsonDecode(saved.routeMatchMetricsJson);
        expect(audit['step_distance_source'], 'mixed_motion_estimates');
        expect(audit['step_length_model'], isNull);
        final sources = audit['step_distance_sources_m'];
        final platform = ios ? 'ios' : 'android';
        expect(
          sources['${platform}_guided_walk_pratama_population_estimate'],
          closeTo(ios ? 14.442 : 21.663, 1e-8),
        );
        if (ios) expect(sources['ios_core_motion_device_estimate'], 6);
        expect(
          sources['${platform}_rbds_height_cadence_running_development_estimate'],
          closeTo(runMetres, 1e-8),
        );
        h.close();
        await tester.pump();
      },
    );
  }
  testWidgets(
    'a walk captured before skip can arrive late, a crossing batch keeps steps only',
    (tester) async {
      final h = _Harness();
      await h.start(tester, runningPlan: kRunningProgramsCatalog.first);
      Future<void> emit(int capture, int total) async {
        h.steps.events.add(
          WorkoutStepUpdate(
            totalSessionSteps: total,
            activeSessionSteps: total,
            deltaSteps: 10,
            currentCadenceSpm: 120,
            avgCadenceSpm: 120,
            timestamp: at(h.nowUs),
            capturedAt: at(capture * 1000000),
            isPaused: false,
            source: StepSensorSource.iosCoreMotion,
          ),
        );
        await tester.pump();
      }

      await h.advance(tester, 5);
      await emit(5, 10);
      await h.advance(tester, 6);
      h.notifier.skipGuidedStep(0);
      await emit(10, 20);
      expect(h.state.distanceMeters, closeTo(14.442, 1e-8));
      await h.advance(tester, 4);
      await emit(15, 30);
      expect(h.state.distanceMeters, closeTo(14.442, 1e-8));
      expect(h.state.stepCount, 30);
      h.close();
      await tester.pump();
    },
  );

  testWidgets(
    'guided natural walk starts on active time and completion returns to Running',
    (tester) async {
      final h = _Harness();
      final plan = kRunningProgramsCatalog.first;
      await h.start(tester, runningPlan: plan);
      expect(h.notifier.skipGuidedStep(0), isTrue);
      await h.advance(tester, 55);
      final pause = h.notifier.pauseWorkout();
      await h.settleIo(tester);
      await pause;
      await h.advance(tester, 15);
      expect(h.notifier.guidedProgress, (
        index: 1,
        elapsedSeconds: 55,
        completed: false,
      ));
      final resume = h.notifier.resumeWorkout();
      await h.settleIo(tester);
      await resume;
      await h.advance(tester, 5);
      await h.emit(tester, 10);
      expect(h.notifier.guidedProgress, (
        index: 2,
        elapsedSeconds: 0,
        completed: false,
      ));
      final previous = h.state.distanceMeters;
      await h.advance(tester, 5);
      await h.emit(tester, 20, native: false);
      expect(h.state.stepCount, 20);
      expect(h.state.distanceMeters, closeTo(previous + 7.221, 1e-8));
      for (int i = 2; i < plan.steps.length; i++) {
        expect(h.notifier.skipGuidedStep(i), isTrue);
      }
      expect(h.notifier.guidedProgress!.completed, isTrue);
      await h.advance(tester, 5);
      await h.emit(tester, 30, native: false);
      expect(h.state.stepCount, 30);
      expect(h.state.distanceMeters, closeTo(previous + 7.221, 1e-8));
      h.close();
      await tester.pump();
    },
  );

  for (final activity in ['Running', 'Walking', 'Cycling']) {
    testWidgets('$activity preserves its own rules outside a guided run', (
      tester,
    ) async {
      final h = _Harness();
      await h.start(
        tester,
        activity: activity,
        runningPlan: activity == 'Running'
            ? null
            : kRunningProgramsCatalog.first,
      );
      expect(h.notifier.guidedProgress, isNull);
      await h.advance(tester, 5);
      await h.emit(tester, 10, native: false);
      expect(h.state.stepCount, activity == 'Cycling' ? 0 : 10);
      expect(
        h.state.distanceMeters,
        closeTo(activity == 'Walking' ? 7.221 : 0, 1e-8),
      );
      h.close();
      await tester.pump();
    });
  }

  for (final guided in [true, false]) {
    testWidgets('reopening Running preserves session guidance guided=$guided', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final h = _Harness();
      final plan = kRunningProgramsCatalog.first;
      await h.start(
        tester,
        activity: 'Running',
        runningPlan: guided ? plan : null,
      );
      final id = h.state.sessionId;
      if (guided) {
        h.notifier.skipGuidedStep(0);
        h.notifier.skipGuidedStep(1);
      }
      await h.advance(tester, 5);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: h.container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: RecordScreen(
              activityType: 'Running',
              requireGps: false,
              guidedProgram: guided ? null : plan,
            ),
          ),
        ),
      );
      await tester.pump();
      final config = tester
          .widget<RecordScreenShell>(find.byType(RecordScreenShell))
          .config;
      expect(config.guidedProgram, same(guided ? plan : null));
      if (guided) {
        expect(config.guidedStepIndex, 2);
        expect(config.stepElapsedSeconds, 5);
        config.onSkipStep();
        await tester.pump();
        expect(h.notifier.guidedProgress!.index, 3);
      }
      expect(h.state.sessionId, id);
      await tester.pumpWidget(const SizedBox());
      h.close();
      await tester.pump();
    });
  }

  testWidgets('guided walks defer to GPS and keep native step counts', (
    tester,
  ) async {
    final h = _Harness();
    await h.start(tester, runningPlan: kRunningProgramsCatalog.first);
    for (var second = 0; second <= 25; second++) {
      if (second > 0) await h.advance(tester, 1);
      h.gps.events.add(
        Position(
          latitude: 10 + second * 1.4 / 111194.92664455874,
          longitude: 106,
          timestamp: at(h.nowUs),
          accuracy: 3,
          altitude: 0,
          altitudeAccuracy: 1,
          heading: 0,
          headingAccuracy: 1,
          speed: 1.4,
          speedAccuracy: .1,
        ),
      );
      await tester.pump();
      if (second > 0 && second % 5 == 0) await h.emit(tester, second * 2);
    }
    expect(h.state.recordingSource, 'gps');
    expect(h.state.stepCount, 50);
    expect(h.state.stepDistanceMeters, 0);
    expect(h.state.distanceMeters, greaterThan(0));
    expect(h.state.distanceMeters, h.state.gpsDistanceMeters);
    h.close();
    await tester.pump();
  });
}
