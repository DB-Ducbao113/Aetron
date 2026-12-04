import 'dart:async';

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an earlier start failure leaves a restarted session active', () async {
    final adapter = _LateStartAdapter();
    final service = StepTrackingService(adapter: adapter);
    addTearDown(service.dispose);

    final failed = expectLater(service.startTracking(), throwsStateError);
    await adapter.entered.future;
    service.stopTracking();
    await service.startTracking();
    adapter.firstStart.completeError(StateError('late native startup error'));
    await failed;

    final now = DateTime.now();
    adapter.emitSample(rawSteps: 100, timestamp: now);
    adapter.emitSample(
      rawSteps: 103,
      timestamp: now.add(const Duration(seconds: 1)),
    );
    await Future<void>.delayed(Duration.zero);
    expect(service.isTracking, isTrue);
    expect(service.currentActiveSteps, 3);
  });

  test('a stale permission result cannot start a second listener', () async {
    final adapter = _PermissionAdapter();
    final service = _DelayedPermissionService(adapter);
    addTearDown(service.dispose);

    final first = service.startTracking();
    await service.enteredPermission.future;
    service.stopTracking();
    await service.startTracking();
    service.firstPermission.complete();
    await first;
    expect(adapter.starts, 1);
    expect(service.isTracking, isTrue);
  });

  test('restart waits for all earlier sensor releases', () async {
    final adapter = _SlowStopAdapter();
    final service = StepTrackingService(adapter: adapter);
    addTearDown(service.dispose);

    await service.startTracking();
    service.stopTracking();
    await adapter.stopEntered.future;
    service.stopTracking();
    final restart = service.startTracking();
    try {
      await Future<void>.delayed(Duration.zero);
      expect(adapter.starts, 1);
    } finally {
      adapter.releaseFirstStop.complete();
      await restart;
    }
    expect(adapter.starts, 2);
    expect(adapter.isStreaming, isTrue);
  });

  test('repeated start and stop release each sensor subscription', () async {
    final adapter = _CountingAdapter();
    final service = StepTrackingService(adapter: adapter);
    addTearDown(service.dispose);

    for (var i = 0; i < 40; i++) {
      await service.startTracking();
      expect(adapter.listeners, 1);
      service.stopTracking();
      await Future<void>.delayed(Duration.zero);
      expect(adapter.listeners, 0);
      expect(adapter.isStreaming, isFalse);
    }
    expect(adapter.totalListeners, 40);
  });
}

class _LateStartAdapter extends MockStepSensorAdapter {
  final entered = Completer<void>();
  final firstStart = Completer<void>();

  @override
  Future<void> startStream() {
    if (entered.isCompleted) return super.startStream();
    entered.complete();
    return firstStart.future;
  }
}

class _PermissionAdapter extends MockStepSensorAdapter {
  int starts = 0;

  @override
  bool get requiresSystemPermissions => true;

  @override
  Future<void> startStream() {
    starts++;
    return super.startStream();
  }
}

class _DelayedPermissionService extends StepTrackingService {
  _DelayedPermissionService(_PermissionAdapter adapter)
    : super(adapter: adapter);

  final enteredPermission = Completer<void>();
  final firstPermission = Completer<void>();

  @override
  Future<void> ensurePermissionsOrThrow() async {
    if (enteredPermission.isCompleted) return;
    enteredPermission.complete();
    await firstPermission.future;
  }
}

class _CountingAdapter extends MockStepSensorAdapter {
  int listeners = 0;
  int totalListeners = 0;

  @override
  Stream<StepSensorSample> get sampleStream => Stream.multi((stream) {
    totalListeners++;
    listeners++;
    final sub = super.sampleStream.listen(stream.add);
    stream.onCancel = () async {
      await sub.cancel();
      listeners--;
    };
  });
}

class _SlowStopAdapter extends MockStepSensorAdapter {
  final stopEntered = Completer<void>();
  final releaseFirstStop = Completer<void>();
  var starts = 0;

  @override
  Future<void> startStream() {
    starts++;
    return super.startStream();
  }

  @override
  Future<void> stopStream() async {
    if (!stopEntered.isCompleted) {
      stopEntered.complete();
      await releaseFirstStop.future;
    }
    await super.stopStream();
  }
}
