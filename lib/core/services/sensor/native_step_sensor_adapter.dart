import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'step_sensor_adapter.dart';
import 'step_sensor_types.dart';

/// Native platform channel adapter for direct Android TYPE_STEP_COUNTER and iOS CMPedometer.
class NativeStepSensorAdapter implements StepSensorAdapter {
  NativeStepSensorAdapter({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  static const MethodChannel _methodChannel = MethodChannel(
    'com.aetron.app/step_sensor',
  );
  static const EventChannel _eventChannel = EventChannel(
    'com.aetron.app/step_sensor_events',
  );

  final _controller = StreamController<StepSensorSample>.broadcast();
  StreamSubscription<dynamic>? _eventSub;
  bool _isStreaming = false;
  double? _baselineDistanceMeters;
  double? _lastRawDistanceMeters;
  DateTime? _lastCaptureTime;
  int? _lastRawSteps;

  @override
  Stream<StepSensorSample> get sampleStream => _controller.stream;

  /// Optional observation of the original platform report, before validation
  /// and distance rebasing. Reuses the existing native subscription.
  final _reportController =
      StreamController<
        ({DateTime receivedAt, Map<Object?, Object?> report})
      >.broadcast();
  Stream<({DateTime receivedAt, Map<Object?, Object?> report})>
  get nativeReportStream => _reportController.stream;

  @override
  bool get requiresSystemPermissions => true;

  @override
  Future<StepSensorStatus> checkStatus() async {
    if (kIsWeb) {
      return const StepSensorStatus(
        isAvailable: false,
        hasPermission: false,
        message: 'Native step sensor is not supported on Web',
      );
    }

    try {
      final res = await _methodChannel.invokeMapMethod<String, dynamic>(
        'checkStatus',
      );
      if (res == null) {
        return const StepSensorStatus(
          isAvailable: false,
          hasPermission: false,
          message: 'No response from native step sensor platform channel',
        );
      }

      return StepSensorStatus(
        isAvailable: res['isAvailable'] == true,
        hasPermission: res['hasPermission'] == true,
        isCadenceAvailable: res['isCadenceAvailable'] == true,
        isDistanceAvailable: res['isDistanceAvailable'] == true,
        isHistoricalQueryAvailable: res['isHistoricalQueryAvailable'] == true,
        message: res['message'] as String?,
      );
    } on MissingPluginException {
      return const StepSensorStatus(
        isAvailable: false,
        hasPermission: false,
        message: 'Native step sensor plugin channel not registered',
      );
    } catch (e) {
      return StepSensorStatus(
        isAvailable: false,
        hasPermission: false,
        message: 'Native status check error: $e',
      );
    }
  }

  @override
  Future<void> startStream() async {
    if (_isStreaming) return;
    if (kIsWeb) return;

    final status = await checkStatus();
    if (!status.isAvailable) {
      throw Exception('sensor_unavailable: ${status.message}');
    }
    if (!status.hasPermission) {
      // Request permission natively
      final granted = await _methodChannel.invokeMethod<bool>(
        'requestPermission',
      );
      if (granted != true) {
        throw Exception('activity_permission_denied');
      }
    }

    await _eventSub?.cancel();
    _isStreaming = true;
    _baselineDistanceMeters = null;
    _lastRawDistanceMeters = null;
    _lastCaptureTime = null;
    _lastRawSteps = null;

    try {
      _eventSub = _eventChannel.receiveBroadcastStream().listen(
        _onNativeEvent,
        onError: (err) {
          debugPrint('[NativeStepSensorAdapter] Stream error: $err');
          if (!_controller.isClosed) {
            _controller.addError(err);
          }
        },
        cancelOnError: false,
      );
      await _methodChannel.invokeMethod('startTracking');
    } catch (e) {
      _isStreaming = false;
      debugPrint('[NativeStepSensorAdapter] Start failed: $e');
      rethrow;
    }
  }

  void _onNativeEvent(dynamic event) {
    if (!_isStreaming || event is! Map) return;
    if (_reportController.hasListener) {
      _reportController.add((
        receivedAt: _now().toUtc(),
        report: Map<Object?, Object?>.unmodifiable(event),
      ));
    }

    final rawSteps = event['rawSteps'];
    // Both native producers send an integer. A missing count cannot stand in
    // for a measured zero and reset the cumulative counter.
    if (rawSteps is! int || rawSteps < 0) return;
    final timestampMs = event['timestampMs'];
    // Both producers send capture time in epoch milliseconds. Receipt time
    // cannot order native counts. Restrict the value to Dart's DateTime range.
    const maximumTimestampMs = 100000000 * Duration.millisecondsPerDay;
    if (timestampMs is! int ||
        timestampMs < -maximumTimestampMs ||
        timestampMs > maximumTimestampMs) {
      return;
    }
    final timestamp = DateTime.fromMillisecondsSinceEpoch(
      timestampMs,
      isUtc: true,
    );
    final receivedTimestamp = _now().toUtc();
    // Reject late captures before they can mutate cumulative distance state.
    if (timestamp.isAfter(receivedTimestamp) ||
        (_lastCaptureTime != null && !timestamp.isAfter(_lastCaptureTime!))) {
      return;
    }
    if (_lastRawSteps != null && rawSteps < _lastRawSteps!) {
      // A strictly newer counter reset starts a new cumulative distance epoch.
      _baselineDistanceMeters = null;
      _lastRawDistanceMeters = null;
    }
    _lastCaptureTime = timestamp;
    _lastRawSteps = rawSteps;

    final rawCadence = event['nativeCadenceSps'];
    final nativeCadence =
        rawCadence is num && rawCadence.isFinite && rawCadence >= 0
        ? rawCadence.toDouble()
        : null;

    double? nativeDistanceMeters;
    final rawDistance = event['distance'];
    if (rawDistance is num) {
      final candidate = rawDistance.toDouble();
      if (candidate.isFinite &&
          candidate >= 0 &&
          (_lastRawDistanceMeters == null ||
              candidate >= _lastRawDistanceMeters!)) {
        _baselineDistanceMeters ??= candidate;
        _lastRawDistanceMeters = candidate;
        nativeDistanceMeters = candidate - _baselineDistanceMeters!;
      }
    }

    final sourceStr = event['source'] as String? ?? '';
    StepSensorSource source = StepSensorSource.unknown;
    if (sourceStr == 'androidStepCounter' || (!kIsWeb && Platform.isAndroid)) {
      source = StepSensorSource.androidStepCounter;
    } else if (sourceStr == 'iosCoreMotion' || (!kIsWeb && Platform.isIOS)) {
      source = StepSensorSource.iosCoreMotion;
    }

    if (!_controller.isClosed) {
      _controller.add(
        StepSensorSample(
          rawSteps: rawSteps,
          timestamp: timestamp,
          capturedAt: timestamp,
          receivedTimestamp: receivedTimestamp,
          nativeCadenceStepsPerSec: nativeCadence,
          nativeDistanceMeters: nativeDistanceMeters,
          source: source,
        ),
      );
    }
  }

  @override
  Future<void> stopStream() async {
    _isStreaming = false;
    _baselineDistanceMeters = null;
    _lastRawDistanceMeters = null;
    _lastCaptureTime = null;
    _lastRawSteps = null;
    try {
      await _methodChannel.invokeMethod('stopTracking');
    } catch (_) {}
    await _eventSub?.cancel();
    _eventSub = null;
  }

  @override
  Future<HistoricalStepInterval?> queryHistoricalSteps(
    DateTime start,
    DateTime end,
  ) async {
    if (kIsWeb) return null;

    try {
      final res = await _methodChannel
          .invokeMapMethod<String, dynamic>('queryHistoricalSteps', {
            'startMs': start.toUtc().millisecondsSinceEpoch,
            'endMs': end.toUtc().millisecondsSinceEpoch,
          });

      if (res == null) return null;
      final steps = (res['steps'] as num?)?.toInt() ?? 0;
      final startResMs =
          (res['startMs'] as num?)?.toInt() ?? start.millisecondsSinceEpoch;
      final endResMs =
          (res['endMs'] as num?)?.toInt() ?? end.millisecondsSinceEpoch;

      return HistoricalStepInterval(
        start: DateTime.fromMillisecondsSinceEpoch(startResMs, isUtc: true),
        end: DateTime.fromMillisecondsSinceEpoch(endResMs, isUtc: true),
        steps: steps,
      );
    } catch (e) {
      debugPrint('[NativeStepSensorAdapter] Query historical error: $e');
      return null;
    }
  }

  @override
  void dispose() {
    stopStream();
    _controller.close();
    _reportController.close();
  }
}
