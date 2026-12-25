import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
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

class _Gps extends LocationTrackingService {
  Position? cache;
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  int starts = 0;
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => cache;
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
  final rawGps = <Position>[];
  final sources = <String>[];
  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {
    rawGps.add(position);
    sources.add(deviceSource);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final mode in ['Walking', 'Running', 'Cycling']) {
    final strideMeters = mode == 'Cycling' ? 5.0 : 1.4;
    testWidgets(
      '$mode manual Resume reopens GPS with a zero-credit first anchor',
      (t) async {
        final gps = _Gps();
        final acquisition = _Acquisition();
        final steps = _Steps();
        final raw = _Coordinator();
        var nowUs = 0;
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((_) => null),
            workoutRecordingClockProvider.overrideWithValue((
              now: () => at(nowUs),
              stopwatch: () => _Watch(() => nowUs),
            )),
            iodAcquisitionServiceProvider.overrideWithValue(acquisition),
            stepTrackingServiceProvider.overrideWithValue(steps),
            locationTrackingServiceProvider.overrideWithValue(gps),
            workoutRepositoryProvider.overrideWithValue(_Repo()),
            workoutRecordingCoordinatorProvider.overrideWithValue(raw),
          ],
        );
        final listener = container.listen(workoutSessionProvider, (_, _) {});
        final notifier = container.read(workoutSessionProvider.notifier);
        Future<void> settle() async {
          for (var i = 0; i < 8; i++) {
            await t.runAsync(() => Future<void>.delayed(Duration.zero));
            await t.pump();
          }
        }

        Future<void> emit(int second, double meters) async {
          nowUs = second * 1000000;
          await t.pump(const Duration(seconds: 1));
          gps.events.add(
            Position(
              latitude: 0,
              longitude: meters / 111194.92664455874,
              timestamp: at(nowUs),
              accuracy: 3,
              altitude: 0,
              altitudeAccuracy: 1,
              heading: 90,
              headingAccuracy: 1,
              speed: strideMeters,
              speedAccuracy: .1,
            ),
          );
          await t.pump();
        }

        try {
          notifier.startWorkout(mode);
          await settle();
          expect(gps.starts, 1);
          await emit(1, 0);
          await emit(2, strideMeters);
          final beforePause = container
              .read(workoutSessionProvider)
              .distanceMeters;
          expect(beforePause, greaterThan(0));
          final pausing = notifier.pauseWorkout();
          await settle();
          await pausing;
          await emit(3, 20);
          expect(raw.rawGps, hasLength(2));
          expect(
            container.read(workoutSessionProvider).distanceMeters,
            beforePause,
          );
          final resuming = notifier.resumeWorkout();
          await settle();
          await resuming;
          expect(
            container.read(workoutSessionProvider).status,
            RecordingState.active,
          );
          expect(
            gps.starts,
            2,
            reason: 'Resume must activate before the GPS ownership guard',
          );
          await emit(4, 40);
          expect(raw.rawGps, hasLength(3));
          expect(
            container.read(workoutSessionProvider).distanceMeters,
            beforePause,
            reason: 'The first resumed fix cannot credit the paused chord',
          );
          await emit(5, 40 + strideMeters);
          expect(raw.rawGps, hasLength(4));
          final resumed = container.read(workoutSessionProvider).distanceMeters;
          expect(resumed, greaterThan(beforePause));
          expect(
            resumed - beforePause,
            lessThan(strideMeters * 2),
            reason: 'Only post-anchor movement is eligible',
          );
        } finally {
          listener.close();
          container.dispose();
          acquisition.dispose();
          await steps.events.close();
          await gps.events.close();
          await t.pump(const Duration(milliseconds: 1));
        }
      },
    );
  }
}
