import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:geolocator/geolocator.dart';

/// Sole owner of native subscription lifetimes for one recording.
/// Neither native subscription nor cancellation is allowed to credit metres.
final class RecordSensorSubscriptions {
  RecordSensorSubscriptions(this._sensor);

  final WorkoutSensorPort _sensor;
  StreamSubscription<Position>? _gps;
  StreamSubscription<dynamic>? _steps;
  StreamSubscription<MotionSensorObservation>? _motion;

  bool get hasGps => _gps != null;
  bool get hasSteps => _steps != null;

  Future<void> cancelGpsStream() async {
    await _gps?.cancel();
    _gps = null;
  }

  Future<void> startGps({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    _gps = await _sensor.startGpsTracking(
      locationService: locationService,
      activityType: activityType,
      onPosition: onPosition,
      onError: onError,
      onDone: onDone,
    );
  }

  Future<void> replaceGps({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    await cancelGpsStream();
    await startGps(
      locationService: locationService,
      activityType: activityType,
      onPosition: onPosition,
      onError: onError,
      onDone: onDone,
    );
  }

  Future<void> stopGps(LocationTrackingService locationService) async {
    await _sensor.stopGpsTracking(
      locationService: locationService,
      subscription: _gps,
    );
    _gps = null;
  }

  Future<void> cancelStepStream() async {
    await _steps?.cancel();
    _steps = null;
  }

  Future<void> startWorkoutSteps({
    required StepTrackingService stepService,
    required String activityType,
    required void Function(WorkoutStepUpdate) onStep,
  }) async {
    _steps = await _sensor.startWorkoutStepTracking(
      stepService: stepService,
      activityType: activityType,
      onStepUpdate: onStep,
    );
  }

  Future<void> stopSteps(StepTrackingService stepService) async {
    await _sensor.stopStepTracking(
      stepService: stepService,
      subscription: _steps,
    );
    _steps = null;
  }

  void listenToMotion(
    Stream<MotionSensorObservation> stream,
    void Function(MotionSensorObservation) onMotion,
  ) {
    unawaited(_motion?.cancel());
    _motion = stream.listen(onMotion);
  }

  void dispose() {
    unawaited(_gps?.cancel());
    unawaited(_steps?.cancel());
    unawaited(_motion?.cancel());
    _gps = null;
    _steps = null;
    _motion = null;
  }
}
