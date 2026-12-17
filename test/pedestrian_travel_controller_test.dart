import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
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
  }) async => throw StateError('No recovery fix in synthetic replay');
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
  final coordinator = _Coordinator();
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
      workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
    ],
  );
  WorkoutSessionState get state => container.read(workoutSessionProvider);
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  Future<void> start(WidgetTester tester, String activity) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout(activity);
    await tester.pump();
    addTearDown(() async {
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  Future<void> tick(WidgetTester tester) async {
    nowUs += 1000000;
    await tester.pump(const Duration(seconds: 1));
  }

  void indoor() => notifier.replayEnvironmentEvent(
    const ClassifierEvent(TrackingEnvironment.indoor, 'repeated_sensor_hint'),
  );
  Future<void> batch(WidgetTester tester, int total) async {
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
        nativeDistanceStartedAt: at(nowUs < 5000000 ? 0 : nowUs - 5000000),
        nativeDistanceDeltaMeters: 7,
      ),
    );
    await tester.pump();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final activity in ['Walking', 'Running']) {
    testWidgets(
      '$activity controller publishes recovery, expiry and saved parity',
      (tester) async {
        final previousPrint = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) {};
        try {
          final h = _Harness();
          await h.start(tester, activity);
          await h.batch(tester, 0);
          for (var second = 1; second <= 35; second++) {
            await h.tick(tester);
            h.indoor();
            if (second % 5 == 0) await h.batch(tester, (second - 5) * 2);
          }
          final acceptedBeforeGps = h.state.stepCount;
          expect(acceptedBeforeGps, greaterThan(0));
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: h.container,
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                home: Scaffold(
                  body: Consumer(
                    builder: (context, ref, _) {
                      final state = ref.watch(workoutSessionProvider);
                      return Column(
                        children: [
                          RecordTopBarLayer(
                            activityType: activity,
                            isLargeMetricsMode: false,
                            isVi: true,
                            onToggleMetricsMode: () {},
                          ),
                          WorkoutEnvironmentBadge(
                            environmentHint: state.environmentHint,
                            isVi: true,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          h.indoor();
          await tester.pump();
          expect(h.state.sensorEnvironmentHint, 'indoor');
          expect(find.text('Trong nhà'), findsOneWidget);
          for (var second = 36; second <= 60; second++) {
            await h.tick(tester);
            h.indoor();
            final progress = second - 36;
            h.gps.events.add(
              Position(
                latitude: (progress <= 12 ? progress : 12) * 1.4 / 111195,
                longitude: (progress <= 12 ? 0 : progress - 12) * 1.4 / 111195,
                timestamp: at(h.nowUs),
                accuracy: 3,
                altitude: 0,
                altitudeAccuracy: 1,
                heading: progress <= 12 ? 0 : 90,
                headingAccuracy: 1,
                speed: second.isEven ? 1.4 : .9,
                speedAccuracy: 1,
              ),
            );
            await tester.pump();
          }
          h.indoor();
          await tester.pump();
          expect(h.state.sensorEnvironmentHint, 'indoor');
          expect(h.state.gpsTravelConfirmed, isTrue);
          expect(find.text('Ngoài trời'), findsOneWidget);
          expect(find.textContaining('Ngoài trời · GPS'), findsOneWidget);
          expect(h.state.recordingSource, 'gps');
          final metres = h.state.distanceMeters;
          expect(metres, greaterThan(0));
          for (var second = 61; second <= 67; second++) {
            await h.tick(tester);
            h.indoor();
            await tester.pump();
          }
          expect(h.state.gpsTravelConfirmed, isFalse);
          expect(find.text('Trong nhà'), findsOneWidget);
          expect(find.textContaining('Trong nhà ·'), findsOneWidget);
          expect(h.state.distanceMeters, metres);
          expect(h.state.stepCount, acceptedBeforeGps);
          final pause = h.notifier.pauseWorkout();
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await pause;
          final resume = h.notifier.resumeWorkout();
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await resume;
          expect(h.state.gpsTravelConfirmed, isFalse);
          await tester.pumpWidget(const SizedBox.shrink());
          final live = h.state;
          var stopped = false;
          final stop = h.notifier.stopWorkout().then((_) => stopped = true);
          for (var i = 0; i < 50 && !stopped; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(stopped, isTrue);
          await stop;
          final saved = h.repo.saved!;
          expect(saved.distanceKm * 1000, closeTo(live.distanceMeters, .001));
          expect(saved.steps, live.stepCount);
          expect(saved.durationSec, live.durationSeconds);
          expect(tester.takeException(), isNull);
        } finally {
          debugPrint = previousPrint;
        }
      },
    );
  }
}
