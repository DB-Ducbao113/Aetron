import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _SensorSpy implements WorkoutSensorPort {
  final gps = StreamController<Position>.broadcast(sync: true);
  final steps = StreamController<WorkoutStepUpdate>.broadcast(sync: true);
  int gpsStarts = 0;
  int gpsStops = 0;
  int stepStarts = 0;
  int stepStops = 0;

  @override
  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    gpsStarts++;
    return gps.stream.listen(onPosition, onError: onError, onDone: onDone);
  }

  @override
  Future<void> stopGpsTracking({
    required LocationTrackingService locationService,
    required StreamSubscription<Position>? subscription,
  }) async {
    gpsStops++;
    await subscription?.cancel();
  }

  @override
  Future<StreamSubscription<WorkoutStepUpdate>> startWorkoutStepTracking({
    required StepTrackingService stepService,
    required void Function(WorkoutStepUpdate update) onStepUpdate,
    String? activityType,
  }) async {
    stepStarts++;
    return steps.stream.listen(onStepUpdate);
  }

  @override
  Future<void> stopStepTracking({
    required StepTrackingService stepService,
    required StreamSubscription<dynamic>? subscription,
  }) async {
    stepStops++;
    await subscription?.cancel();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DeferredSensorSpy extends _SensorSpy {
  final completeGpsStart = Completer<void>();
  final completeStepStart = Completer<void>();

  @override
  Future<StreamSubscription<Position>> startGpsTracking({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    final subscription = await super.startGpsTracking(
      locationService: locationService,
      activityType: activityType,
      onPosition: onPosition,
      onError: onError,
      onDone: onDone,
    );
    await completeGpsStart.future;
    return subscription;
  }

  @override
  Future<StreamSubscription<WorkoutStepUpdate>> startWorkoutStepTracking({
    required StepTrackingService stepService,
    required void Function(WorkoutStepUpdate update) onStepUpdate,
    String? activityType,
  }) async {
    final subscription = await super.startWorkoutStepTracking(
      stepService: stepService,
      activityType: activityType,
      onStepUpdate: onStepUpdate,
    );
    await completeStepStart.future;
    return subscription;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 11);
  Position gpsFix() => Position(
    latitude: 10,
    longitude: 106,
    timestamp: now,
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  WorkoutStepUpdate stepUpdate() => WorkoutStepUpdate(
    totalSessionSteps: 1,
    activeSessionSteps: 1,
    deltaSteps: 1,
    currentCadenceSpm: 60,
    avgCadenceSpm: 60,
    timestamp: now,
    isPaused: false,
    source: StepSensorSource.mock,
  );

  test('GPS replacement and stop transfer exactly one subscription', () async {
    final spy = _SensorSpy();
    final subscriptions = RecordSensorSubscriptions(spy);
    final location = LocationTrackingService();
    var receives = 0;
    addTearDown(() async {
      subscriptions.dispose();
      await spy.gps.close();
      await spy.steps.close();
    });
    await subscriptions.replaceGps(
      locationService: location,
      activityType: 'Walking',
      onPosition: (_) => receives++,
    );
    expect(subscriptions.hasGps, true);
    spy.gps.add(gpsFix());
    expect(receives, 1);
    await subscriptions.replaceGps(
      locationService: location,
      activityType: 'Walking',
      onPosition: (_) => receives++,
    );
    expect(spy.gpsStarts, 2);
    spy.gps.add(gpsFix());
    expect(receives, 2);
    await subscriptions.stopGps(location);
    expect(subscriptions.hasGps, false);
    expect(spy.gpsStops, 1);
    spy.gps.add(gpsFix());
    expect(receives, 2);
  });

  test('step source is canceled before replacing a recording', () async {
    final spy = _SensorSpy();
    final subscriptions = RecordSensorSubscriptions(spy);
    final stepService = StepTrackingService();
    var receives = 0;
    addTearDown(() async {
      subscriptions.dispose();
      await spy.gps.close();
      await spy.steps.close();
    });
    await subscriptions.startWorkoutSteps(
      stepService: stepService,
      activityType: 'Running',
      onStep: (_) => receives++,
    );
    spy.steps.add(stepUpdate());
    expect(receives, 1);
    await subscriptions.cancelStepStream();
    expect(subscriptions.hasSteps, false);
    spy.steps.add(stepUpdate());
    expect(receives, 1);
    await subscriptions.startWorkoutSteps(
      stepService: stepService,
      activityType: 'Running',
      onStep: (_) => receives++,
    );
    spy.steps.add(stepUpdate());
    expect(receives, 2);
    await subscriptions.stopSteps(stepService);
    expect(spy.stepStarts, 2);
    expect(spy.stepStops, 1);
    expect(subscriptions.hasSteps, false);
  });

  test('motion evidence listener is disposed with the recording', () async {
    final spy = _SensorSpy();
    final subscriptions = RecordSensorSubscriptions(spy);
    final stream = StreamController<MotionSensorObservation>.broadcast(
      sync: true,
    );
    var received = 0;
    subscriptions.listenToMotion(stream.stream, (_) => received++);
    stream.add((
      kind: MotionSensorKind.acceleration,
      timestamp: now,
      magnitude: 1,
    ));
    expect(received, 1);
    subscriptions.dispose();
    stream.add((
      kind: MotionSensorKind.acceleration,
      timestamp: now,
      magnitude: 1,
    ));
    expect(received, 1);
    await stream.close();
    await spy.gps.close();
    await spy.steps.close();
  });

  test(
    'GPS start completing after stop cannot revive its subscription',
    () async {
      final spy = _DeferredSensorSpy();
      final subscriptions = RecordSensorSubscriptions(spy);
      final location = LocationTrackingService();
      var received = 0;
      final pending = subscriptions.startGps(
        locationService: location,
        activityType: 'Walking',
        onPosition: (_) => received++,
      );
      await Future<void>.delayed(Duration.zero);
      final stopping = subscriptions.stopGps(location);
      spy.gps.add(gpsFix());
      spy.completeGpsStart.complete();
      await pending;
      await stopping;
      spy.gps.add(gpsFix());
      expect(received, 0);
      expect(subscriptions.hasGps, false);
      subscriptions.dispose();
      await spy.gps.close();
      await spy.steps.close();
    },
  );

  test(
    'step start completing after disposal cannot publish measurements',
    () async {
      final spy = _DeferredSensorSpy();
      final subscriptions = RecordSensorSubscriptions(spy);
      final stepService = StepTrackingService();
      var received = 0;
      final pending = subscriptions.startWorkoutSteps(
        stepService: stepService,
        activityType: 'Running',
        onStep: (_) => received++,
      );
      await Future<void>.delayed(Duration.zero);
      subscriptions.dispose();
      spy.steps.add(stepUpdate());
      spy.completeStepStart.complete();
      await pending;
      spy.steps.add(stepUpdate());
      expect(received, 0);
      expect(subscriptions.hasSteps, false);
      await spy.gps.close();
      await spy.steps.close();
    },
  );
}
