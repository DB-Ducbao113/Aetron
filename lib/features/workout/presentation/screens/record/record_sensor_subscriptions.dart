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
  int _gpsEpoch = 0;
  int _stepEpoch = 0;
  bool _disposed = false;

  bool get hasGps => _gps != null;
  bool get hasSteps => _steps != null;

  Future<void> cancelGpsStream() async {
    _gpsEpoch++;
    final previous = _gps;
    _gps = null;
    await previous?.cancel();
  }

  Future<void> startGps({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    if (_disposed) return;
    final epoch = ++_gpsEpoch;
    bool active() => !_disposed && epoch == _gpsEpoch;
    final subscription = await _sensor.startGpsTracking(
      locationService: locationService,
      activityType: activityType,
      onPosition: (position) {
        if (active()) onPosition(position);
      },
      onError: (error, stackTrace) {
        if (active()) onError?.call(error, stackTrace);
      },
      onDone: () {
        if (active()) onDone?.call();
      },
    );
    if (!active()) {
      await subscription.cancel();
      return;
    }
    final previous = _gps;
    _gps = subscription;
    await previous?.cancel();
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
    _gpsEpoch++;
    final previous = _gps;
    _gps = null;
    await _sensor.stopGpsTracking(
      locationService: locationService,
      subscription: previous,
    );
  }

  Future<void> cancelStepStream() async {
    _stepEpoch++;
    final previous = _steps;
    _steps = null;
    await previous?.cancel();
  }

  Future<void> startWorkoutSteps({
    required StepTrackingService stepService,
    required String activityType,
    required void Function(WorkoutStepUpdate) onStep,
  }) async {
    if (_disposed) return;
    final epoch = ++_stepEpoch;
    bool active() => !_disposed && epoch == _stepEpoch;
    final subscription = await _sensor.startWorkoutStepTracking(
      stepService: stepService,
      activityType: activityType,
      onStepUpdate: (update) {
        if (active()) onStep(update);
      },
    );
    if (!active()) {
      await subscription.cancel();
      return;
    }
    final previous = _steps;
    _steps = subscription;
    await previous?.cancel();
  }

  Future<void> stopSteps(StepTrackingService stepService) async {
    _stepEpoch++;
    final previous = _steps;
    _steps = null;
    await _sensor.stopStepTracking(
      stepService: stepService,
      subscription: previous,
    );
  }

  void listenToMotion(
    Stream<MotionSensorObservation> stream,
    void Function(MotionSensorObservation) onMotion,
  ) {
    if (_disposed) return;
    unawaited(_motion?.cancel());
    _motion = stream.listen(onMotion);
  }

  void dispose() {
    _disposed = true;
    _gpsEpoch++;
    _stepEpoch++;
    unawaited(_gps?.cancel());
    unawaited(_steps?.cancel());
    unawaited(_motion?.cancel());
    _gps = null;
    _steps = null;
    _motion = null;
  }
}
