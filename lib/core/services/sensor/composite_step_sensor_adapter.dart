import 'dart:async';

import 'package:flutter/foundation.dart';

import 'native_step_sensor_adapter.dart';
import 'pedometer_step_sensor_adapter.dart';
import 'step_sensor_adapter.dart';
import 'step_sensor_types.dart';

/// Composite adapter that prefers native platform channel implementation,
/// falling back to the standard pedometer plugin if native is unavailable.
class CompositeStepSensorAdapter implements StepSensorAdapter {
  final NativeStepSensorAdapter _nativeAdapter;
  final PedometerStepSensorAdapter _fallbackAdapter;

  StepSensorAdapter? _activeAdapter;
  final _controller = StreamController<StepSensorSample>.broadcast();
  StreamSubscription<StepSensorSample>? _activeSub;
  Future<void> _pending = Future<void>.value();
  int _generation = 0;

  CompositeStepSensorAdapter({
    NativeStepSensorAdapter? nativeAdapter,
    PedometerStepSensorAdapter? fallbackAdapter,
  }) : _nativeAdapter = nativeAdapter ?? NativeStepSensorAdapter(),
       _fallbackAdapter = fallbackAdapter ?? PedometerStepSensorAdapter();

  @override
  Stream<StepSensorSample> get sampleStream => _controller.stream;

  @override
  bool get requiresSystemPermissions => true;

  StepSensorAdapter get activeAdapter => _activeAdapter ?? _fallbackAdapter;

  @override
  Future<StepSensorStatus> checkStatus() async {
    if (kIsWeb) {
      return _fallbackAdapter.checkStatus();
    }

    try {
      final nativeStatus = await _nativeAdapter.checkStatus();
      if (nativeStatus.isAvailable) {
        return nativeStatus;
      }
    } catch (_) {
      // Fall through to fallback
    }

    return _fallbackAdapter.checkStatus();
  }

  @override
  Future<void> startStream() {
    final generation = ++_generation;
    return _enqueue(() => _start(generation));
  }

  Future<void> _start(int generation) async {
    await _stopAdapter();
    if (generation != _generation) return;

    var useNative = false;
    if (!kIsWeb) {
      try {
        final nativeStatus = await _nativeAdapter.checkStatus();
        if (nativeStatus.isAvailable) {
          useNative = true;
        }
      } catch (_) {
        useNative = false;
      }
    }
    if (generation != _generation) return;

    if (useNative) {
      try {
        await _startAdapter(_nativeAdapter, generation);
        return;
      } catch (e) {
        debugPrint(
          '[CompositeStepSensorAdapter] Native start failed ($e), falling back',
        );
        await _stopAdapter();
      }
    }
    if (generation != _generation) return;
    try {
      await _startAdapter(_fallbackAdapter, generation);
    } catch (_) {
      await _stopAdapter();
      rethrow;
    }
  }

  Future<void> _startAdapter(StepSensorAdapter adapter, int generation) async {
    _activeAdapter = adapter;
    _activeSub = adapter.sampleStream.listen(
      (sample) {
        if (generation == _generation && !_controller.isClosed) {
          _controller.add(sample);
        }
      },
      onError: (Object error, StackTrace stack) {
        if (generation != _generation) return;
        if (adapter == _nativeAdapter) {
          unawaited(_enqueue(() => _fallbackAfterError(generation)));
        } else if (!_controller.isClosed) {
          _controller.addError(error, stack);
        }
      },
    );
    await adapter.startStream();
  }

  Future<void> _fallbackAfterError(int generation) async {
    if (generation != _generation || _activeAdapter != _nativeAdapter) return;
    try {
      await _stopAdapter();
      if (generation == _generation) {
        await _startAdapter(_fallbackAdapter, generation);
      }
    } catch (error, stack) {
      await _stopAdapter();
      if (generation == _generation && !_controller.isClosed) {
        _controller.addError(error, stack);
      }
    }
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _pending.then((_) => operation());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  @override
  Future<void> stopStream() {
    _generation++;
    return _enqueue(_stopAdapter);
  }

  Future<void> _stopAdapter() async {
    final subscription = _activeSub;
    final adapter = _activeAdapter;
    _activeSub = null;
    _activeAdapter = null;
    try {
      await subscription?.cancel();
    } finally {
      await adapter?.stopStream();
    }
  }

  @override
  Future<HistoricalStepInterval?> queryHistoricalSteps(
    DateTime start,
    DateTime end,
  ) async {
    if (_activeAdapter != null) {
      return _activeAdapter!.queryHistoricalSteps(start, end);
    }
    return _nativeAdapter.queryHistoricalSteps(start, end);
  }

  @override
  void dispose() {
    unawaited(
      stopStream().whenComplete(() {
        _nativeAdapter.dispose();
        _fallbackAdapter.dispose();
        unawaited(_controller.close());
      }),
    );
  }
}
