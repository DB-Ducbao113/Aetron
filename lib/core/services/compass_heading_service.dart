import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

double normalizeCompassHeading(double degrees) => degrees % 360;

double shortestCompassDelta(double from, double to) =>
    (to - from + 180) % 360 - 180;

class CompassHeadingSmoother {
  CompassHeadingSmoother({this.alpha = 0.25}) : assert(alpha > 0 && alpha <= 1);

  final double alpha;
  double? _heading;

  double? add(double heading) {
    if (!heading.isFinite || heading < 0) return _heading;
    final next = normalizeCompassHeading(heading);
    final previous = _heading;
    return _heading = previous == null
        ? next
        : normalizeCompassHeading(
            previous + alpha * shortestCompassDelta(previous, next),
          );
  }
}

// Portrait device axes: +Y points toward the top edge, +Z out of the screen.
double? tiltCompensatedCompassHeading({
  required List<double> gravity,
  required List<double> magnetic,
}) {
  if (gravity.length != 3 ||
      magnetic.length != 3 ||
      !gravity.every((v) => v.isFinite) ||
      !magnetic.every((v) => v.isFinite)) {
    return null;
  }
  List<double> cross(List<double> a, List<double> b) => [
    a[1] * b[2] - a[2] * b[1],
    a[2] * b[0] - a[0] * b[2],
    a[0] * b[1] - a[1] * b[0],
  ];
  List<double>? unit(List<double> v) {
    final length = math.sqrt(v.fold<double>(0, (sum, x) => sum + x * x));
    if (!length.isFinite || length < 1e-9) return null;
    return v.map((x) => x / length).toList(growable: false);
  }

  final g = unit(gravity);
  if (g == null) return null;
  final east = unit(cross(magnetic, g));
  if (east == null) return null;
  final north = cross(g, east);
  // Projection of the device's +Y axis onto the horizontal East/North plane.
  if (east[1].abs() + north[1].abs() < 1e-9) return null;
  return normalizeCompassHeading(math.atan2(east[1], north[1]) * 180 / math.pi);
}

typedef CompassSensorStream<T> = Stream<T> Function();

class CompassHeadingService {
  CompassHeadingService({
    bool? useNativeHeading,
    CompassSensorStream<dynamic>? nativeHeadings,
    CompassSensorStream<AccelerometerEvent>? accelerometer,
    CompassSensorStream<MagnetometerEvent>? magnetometer,
  }) : _useNativeHeading =
           useNativeHeading ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS),
       _nativeHeadings = nativeHeadings ?? _nativeStream,
       _accelerometer =
           accelerometer ??
           (() => accelerometerEventStream(
             samplingPeriod: SensorInterval.uiInterval,
           )),
       _magnetometer =
           magnetometer ??
           (() => magnetometerEventStream(
             samplingPeriod: SensorInterval.uiInterval,
           ));

  final bool _useNativeHeading;
  final CompassSensorStream<dynamic> _nativeHeadings;
  final CompassSensorStream<AccelerometerEvent> _accelerometer;
  final CompassSensorStream<MagnetometerEvent> _magnetometer;

  static Stream<dynamic> _nativeStream() => const EventChannel(
    'com.aetron.app/compass_heading',
  ).receiveBroadcastStream();

  // Subscription ownership stays with the auto-disposed presentation provider.
  Stream<double> watchHeading() => Stream<double>.multi((controller) {
    final smoother = CompassHeadingSmoother();
    StreamSubscription<dynamic>? native;
    StreamSubscription<double>? fallback;
    var canceled = false;
    void emit(dynamic event) {
      if (canceled || event is! num || !event.isFinite || event < 0) return;
      final heading = smoother.add(event.toDouble());
      if (heading != null) controller.add(heading);
    }

    void startFallback() {
      if (canceled || fallback != null) return;
      unawaited(native?.cancel());
      fallback = _sensorHeadings().listen(emit);
    }

    if (_useNativeHeading) {
      try {
        native = _nativeHeadings().listen(
          emit,
          onError: (Object error) => startFallback(),
          onDone: startFallback,
        );
      } catch (_) {
        startFallback();
      }
    } else {
      startFallback();
    }
    controller.onCancel = () async {
      canceled = true;
      await Future.wait([
        if (native != null) native.cancel(),
        if (fallback != null) fallback!.cancel(),
      ]);
    };
  });

  Stream<double> _sensorHeadings() => Stream<double>.multi((controller) {
    List<double>? gravity;
    List<double>? magnetic;
    final subscriptions = <StreamSubscription<dynamic>>[];
    void emit() {
      final g = gravity;
      final m = magnetic;
      if (g == null || m == null) return;
      final heading = tiltCompensatedCompassHeading(gravity: g, magnetic: m);
      if (heading != null) controller.add(heading);
    }

    try {
      subscriptions.add(
        _accelerometer().listen((event) {
          gravity = [event.x, event.y, event.z];
          emit();
        }, onError: (Object error) {}),
      );
      subscriptions.add(
        _magnetometer().listen((event) {
          magnetic = [event.x, event.y, event.z];
          emit();
        }, onError: (Object error) {}),
      );
    } catch (_) {
      // Platforms without sensors keep the North control usable.
    }
    controller.onCancel = () async {
      await Future.wait(subscriptions.map((s) => s.cancel()));
    };
  });
}

final compassHeadingServiceProvider =
    Provider.autoDispose<CompassHeadingService>(
      (ref) => CompassHeadingService(),
    );

final compassHeadingStreamProvider = StreamProvider.autoDispose<double>((ref) {
  final controller = StreamController<double>();
  final subscription = ref
      .watch(compassHeadingServiceProvider)
      .watchHeading()
      .listen(
        controller.add,
        onError: controller.addError,
        onDone: controller.close,
      );
  ref.onDispose(() {
    // Riverpod may retain a loading stream's future until its first sample.
    // Release hardware even when an unavailable sensor never emits a value.
    unawaited(subscription.cancel());
    unawaited(controller.close());
  });
  return controller.stream;
});
