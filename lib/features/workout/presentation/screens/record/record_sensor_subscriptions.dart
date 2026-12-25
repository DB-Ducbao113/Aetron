import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:geolocator/geolocator.dart';

/// Serializes native starts/stops across Record provider generations.
final class _SourceQueue {
  final AsyncSerialQueue _queue = AsyncSerialQueue();
  Object? owner;
  Future<void> run(Future<void> Function() operation) => _queue.run(operation);
}

final class RecordSensorSubscriptions {
  RecordSensorSubscriptions(this._sensor);
  final WorkoutSensorPort _sensor;
  static final _gpsQueues = Expando<_SourceQueue>();
  static final _stepQueues = Expando<_SourceQueue>();
  LocationTrackingService? _locationService;
  StepTrackingService? _stepService;
  StreamSubscription<Position>? _gps;
  Object? _startupGpsToken;
  StreamSubscription<dynamic>? _steps;
  StreamSubscription<MotionSensorObservation>? _motion;
  int _gpsEpoch = 0;
  int _stepEpoch = 0;
  int _acquisitionGeneration = 0;
  bool _disposed = false;
  int get acquisitionGeneration => _acquisitionGeneration;
  bool get isDisposed => _disposed;
  bool get hasGps => _gps != null;
  bool get hasSteps => _steps != null;
  void invalidateAcquisition() => _acquisitionGeneration++;

  void claimStartupGps(LocationTrackingService locationService) {
    if (_disposed) return;
    _locationService = locationService;
    _startupGpsToken = handedOffStartupGpsToken(locationService);
    if (_startupGpsToken != null) {
      (_gpsQueues[locationService] ??= _SourceQueue()).owner = this;
    }
  }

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
  }) {
    if (_disposed) return Future<void>.value();
    _locationService = locationService;
    final epoch = ++_gpsEpoch;
    bool active() => !_disposed && epoch == _gpsEpoch;
    final queue = _gpsQueues[locationService] ??= _SourceQueue();
    return queue.run(() async {
      if (!active()) return;
      queue.owner = this;
      final subscription = await _sensor.startGpsTracking(
        locationService: locationService,
        activityType: activityType,
        onPosition: (position) {
          if (active()) onPosition(position);
        },
        onError: (error, stack) {
          if (active()) onError?.call(error, stack);
        },
        onDone: () {
          if (active()) onDone?.call();
        },
      );
      if (!active()) {
        if (identical(queue.owner, this) &&
            startupGpsToken(locationService) == null) {
          await _sensor.stopGpsTracking(
            locationService: locationService,
            subscription: subscription,
          );
        } else {
          await subscription.cancel();
        }
        if (identical(queue.owner, this)) queue.owner = null;
        return;
      }
      final previous = _gps;
      _gps = subscription;
      await previous?.cancel();
    });
  }

  Future<void> replaceGps({
    required LocationTrackingService locationService,
    required String activityType,
    required void Function(Position) onPosition,
    void Function(Object error, StackTrace stackTrace)? onError,
    void Function()? onDone,
  }) async {
    final generation = _acquisitionGeneration;
    await cancelGpsStream();
    if (_disposed || generation != _acquisitionGeneration) return;
    await startGps(
      locationService: locationService,
      activityType: activityType,
      onPosition: onPosition,
      onError: onError,
      onDone: onDone,
    );
  }

  Future<void> stopGps(LocationTrackingService locationService) {
    invalidateAcquisition();
    _gpsEpoch++;
    final previous = _gps;
    _gps = null;
    final queue = _gpsQueues[locationService] ??= _SourceQueue();
    return queue.run(() async {
      final pendingToken = startupGpsToken(locationService);
      if (identical(queue.owner, this) &&
          (pendingToken == null || identical(pendingToken, _startupGpsToken))) {
        await _sensor.stopGpsTracking(
          locationService: locationService,
          subscription: previous,
        );
        queue.owner = null;
      } else {
        final token = _startupGpsToken;
        if (token != null) {
          locationService.cancelStartupLock(
            acquisitionToken: token,
            includeHandoff: true,
          );
        }
        await previous?.cancel();
      }
      _startupGpsToken = null;
    });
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
  }) {
    if (_disposed) return Future<void>.value();
    _stepService = stepService;
    final epoch = ++_stepEpoch;
    bool active() => !_disposed && epoch == _stepEpoch;
    final queue = _stepQueues[stepService] ??= _SourceQueue();
    return queue.run(() async {
      if (!active()) return;
      queue.owner = this;
      final subscription = await _sensor.startWorkoutStepTracking(
        stepService: stepService,
        activityType: activityType,
        onStepUpdate: (update) {
          if (active()) onStep(update);
        },
      );
      if (!active()) {
        await _sensor.stopStepTracking(
          stepService: stepService,
          subscription: subscription,
        );
        queue.owner = null;
        return;
      }
      final previous = _steps;
      _steps = subscription;
      await previous?.cancel();
    });
  }

  Future<void> stopSteps(StepTrackingService stepService) {
    _stepEpoch++;
    final previous = _steps;
    _steps = null;
    final queue = _stepQueues[stepService] ??= _SourceQueue();
    return queue.run(() async {
      if (identical(queue.owner, this)) {
        await _sensor.stopStepTracking(
          stepService: stepService,
          subscription: previous,
        );
        queue.owner = null;
      } else {
        await previous?.cancel();
      }
    });
  }

  void listenToMotion(
    Stream<MotionSensorObservation> stream,
    void Function(MotionSensorObservation) onMotion,
  ) {
    if (_disposed) return;
    unawaited(_motion?.cancel());
    _motion = stream.listen((sample) {
      if (!_disposed) onMotion(sample);
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    invalidateAcquisition();
    _gpsEpoch++;
    _stepEpoch++;
    final location = _locationService;
    final steps = _stepService;
    if (location != null) unawaited(stopGps(location));
    if (steps != null) unawaited(stopSteps(steps));
    unawaited(_motion?.cancel());
    _motion = null;
  }
}
