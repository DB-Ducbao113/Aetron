import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _GpsProbe extends LocationTrackingService {
  final controller = StreamController<Position>.broadcast();
  bool failStart = false;

  @override
  Stream<Position> get positionStream => controller.stream;

  @override
  Future<void> startTracking(String activityType) async {
    if (failStart) throw StateError('GPS unavailable');
    controller.add(
      Position(
        latitude: 10,
        longitude: 106,
        timestamp: DateTime.utc(2026),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );
  }
}

class _StepProbe implements StepTrackingService {
  final controller = StreamController<int>.broadcast();
  bool failStart = false;

  @override
  Stream<int> get stepStream => controller.stream;

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {
    if (failStart) throw StateError('Steps unavailable');
    controller.add(7);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const sensorController = WorkoutSensorController();

  test('GPS startup does not lose the first synchronous fix', () async {
    final gps = _GpsProbe();
    final received = <Position>[];
    final sub = await sensorController.startGpsTracking(
      locationService: gps,
      activityType: 'walking',
      onPosition: received.add,
    );
    await Future<void>.delayed(Duration.zero);
    expect(received, hasLength(1));
    await sub.cancel();
    await gps.controller.close();
  });

  test('GPS startup failure releases its listener', () async {
    final gps = _GpsProbe()..failStart = true;
    await expectLater(
      sensorController.startGpsTracking(
        locationService: gps,
        activityType: 'running',
        onPosition: (_) {},
      ),
      throwsStateError,
    );
    expect(gps.controller.hasListener, isFalse);
    await gps.controller.close();
  });

  test('step startup does not lose the first synchronous count', () async {
    final steps = _StepProbe();
    final received = <int>[];
    final sub = await sensorController.startStepTracking(
      stepService: steps,
      onStep: received.add,
    );
    await Future<void>.delayed(Duration.zero);
    expect(received, [7]);
    await sub.cancel();
    await steps.controller.close();
  });

  test('step startup failure releases its listener', () async {
    final steps = _StepProbe()..failStart = true;
    await expectLater(
      sensorController.startStepTracking(stepService: steps, onStep: (_) {}),
      throwsStateError,
    );
    expect(steps.controller.hasListener, isFalse);
    await steps.controller.close();
  });
}
