import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'forest_oak_step_detector.dart';
import 'oxford_reference_step_detector.dart';
import 'oxford_step_detector.dart';
import 'xu_running_step_detector.dart';
import 'step_sensor_adapter.dart';
import 'step_sensor_types.dart';

/// Forest Oak Walking or Xu Running observations alongside OS metrics.
/// A newly selected OS counter establishes its own cumulative baseline.
class ResearchWalkingStepSensorAdapter implements StepSensorAdapter {
  static const _captureOakBenchmark =
      !kReleaseMode && bool.fromEnvironment('AETRON_OAK_CAPTURE');

  final StepSensorAdapter fallback;
  final Stream<AccelerometerEvent> Function() _rawStream;
  final bool _supported;
  final bool running;
  final bool preferOperatingSystem;
  final _walkingDetector = OxfordStepDetector();
  final OxfordReferenceStepDetector? _oxfordReference;
  final ForestOakStepDetector? _forestOak;
  final _motionIntervals = <StepMotionInterval>[];
  final _runningDetector = XuRunningStepDetector();
  final _controller = StreamController<StepSensorSample>.broadcast(sync: true);
  final _oakActivity = StreamController<OakActivityObservation>.broadcast(
    sync: true,
  );
  StreamSubscription<AccelerometerEvent>? _rawSub;
  StreamSubscription<StepSensorSample>? _osSub;
  Future<void>? _osStart;
  Future<void>? _fallbackTransition;
  StreamSubscription<StepSensorSample>? _auxDistanceSub;
  Future<void>? _auxDistanceStart;
  double? _latestAuxNativeDistance;
  Timer? _watchdog;
  DateTime? _lastReceipt, _lastEmit;
  DateTime? _clockAnchor, _lastOsTimestamp;
  StepSensorSource? _lastOsSource;
  int? _sensorAnchorUs, _lastSensorUs, _referenceStartUs;
  Duration _osTimeShift = Duration.zero;
  int _slowIntervals = 0;
  int? _fallbackOffset;
  int _count = 0, _generation = 0;
  bool _usingRaw = false;
  bool _walkingSuspended = false;
  StringBuffer? _oakBenchmarkCapture;

  ResearchWalkingStepSensorAdapter({
    required this.fallback,
    this.running = false,
    this.preferOperatingSystem = false,
    Stream<AccelerometerEvent> Function()? rawStream,
    bool? useOxfordReference,
  }) : _oxfordReference = useOxfordReference == true && !running
           ? OxfordReferenceStepDetector()
           : null,
       _forestOak = useOxfordReference == null && !running
           ? ForestOakStepDetector()
           : null,
       _rawStream =
           rawStream ??
           (() => accelerometerEventStream(
             samplingPeriod: Duration(milliseconds: running ? 20 : 10),
           )),
       _supported =
           rawStream != null ||
           (!kIsWeb && (Platform.isAndroid || Platform.isIOS)),
       assert(!preferOperatingSystem || running);

  @override
  bool get requiresSystemPermissions =>
      !preferOperatingSystem && fallback.requiresSystemPermissions;

  @override
  Stream<StepSensorSample> get sampleStream => _controller.stream;

  Stream<OakActivityObservation> get oakActivityStream => _oakActivity.stream;

  @override
  Future<StepSensorStatus> checkStatus() => fallback.checkStatus();

  StepSensorSource get _rawSource => running
      ? StepSensorSource.xuRunning
      : _forestOak != null
      ? StepSensorSource.forestOak
      : StepSensorSource.oxfordWpd;

  @override
  Future<void> startStream() async {
    await stopStream();
    final generation = _generation;
    _count = 0;
    _forestOak?.reset();
    _walkingSuspended = false;
    _lastReceipt = _lastEmit = null;
    _clockAnchor = null;
    _sensorAnchorUs = _lastSensorUs = null;
    _slowIntervals = 0;
    _latestAuxNativeDistance = null;
    final metricStart = preferOperatingSystem
        ? _startFallback(generation, keepRaw: true)
        : null;
    if (!_supported) {
      await (metricStart ?? _startFallback(generation, propagateError: true));
      return;
    }
    if (!running && !preferOperatingSystem) {
      unawaited(_startAuxNativeDistance(generation));
    }
    final ready = Completer<void>();
    _usingRaw = true;
    if (_captureOakBenchmark && !running && Platform.isIOS) {
      _oakBenchmarkCapture = StringBuffer(
        'elapsed_us,x,y,z,${_rawSource.name}_steps\n',
      );
    }
    if (_oxfordReference != null) {
      debugPrint('[Steps] Walking using the Oxford author reference');
    }
    try {
      _rawSub = _rawStream().listen(
        (event) {
          if (!_usingRaw || generation != _generation) return;
          final sensorUs = event.timestamp.microsecondsSinceEpoch;
          final previous = _lastSensorUs;
          if (previous != null && sensorUs <= previous) return;
          final now = DateTime.now();
          // Future capture time cannot close a bout or advance its sensor clock.
          if (_forestOak != null && event.timestamp.isAfter(now)) return;
          if (!event.x.isFinite || !event.y.isFinite || !event.z.isFinite) {
            resetSegment();
            return;
          }
          _lastSensorUs = sensorUs;
          // Forest Oak resamples at 10 Hz. Keep the existing sensor-health
          // tolerance and the previous minimum rates for the other detectors.
          final maxIntervalUs = running
              ? 45000
              : _forestOak != null
              ? 105000
              : 72000;
          if (previous != null && sensorUs - previous > maxIntervalUs) {
            _slowIntervals++;
            if (_slowIntervals >= 15) {
              unawaited(_handleRawFailure(generation));
              return;
            }
          } else {
            _slowIntervals = 0;
          }
          _sensorAnchorUs ??= sensorUs;
          _clockAnchor ??= now;
          final sampleTime = _clockAnchor!.add(
            Duration(microseconds: sensorUs - _sensorAnchorUs!),
          );
          _lastReceipt = now;
          _motionIntervals.clear();
          final steps = _countSteps(event, sensorUs, previous);
          if (!ready.isCompleted) {
            ready.complete();
          }
          if (preferOperatingSystem) {
            if (steps > 0 && !_controller.isClosed) {
              _controller.add(
                StepSensorSample(
                  rawSteps: 0,
                  timestamp: sampleTime,
                  capturedAt: event.timestamp.toUtc(),
                  receivedTimestamp: now,
                  source: StepSensorSource.xuRunning,
                  observedXuSteps: steps,
                ),
              );
            }
            return;
          }
          _count += steps;
          _oakBenchmarkCapture?.writeln(
            '${sensorUs - _sensorAnchorUs!},${event.x},${event.y},${event.z},$_count',
          );
          if (steps > 0 ||
              _motionIntervals.isNotEmpty ||
              _lastEmit == null ||
              sampleTime.difference(_lastEmit!) >= const Duration(seconds: 1)) {
            _emit(
              StepSensorSample(
                rawSteps: _count,
                timestamp: sampleTime,
                capturedAt: event.timestamp.toUtc(),
                receivedTimestamp: now,
                nativeCadenceStepsPerSec: _forestOak?.cadence,
                source: _rawSource,
                motionIntervals: List.unmodifiable(_motionIntervals),
              ),
            );
          }
          final epoch = _forestOak?.activityEpoch;
          if (!_walkingSuspended && !_oakActivity.isClosed && epoch != null) {
            _oakActivity.add((
              capturedAt: event.timestamp.toUtc(),
              epoch: (
                end: DateTime.fromMicrosecondsSinceEpoch(
                  epoch.endUs,
                  isUtc: true,
                ),
                isQuiet: epoch.isQuiet,
              ),
            ));
          }
        },
        onError: (Object error) {
          if (!ready.isCompleted) {
            ready.completeError(error);
          } else {
            unawaited(_handleRawFailure(generation));
          }
        },
        onDone: () {
          if (!ready.isCompleted) {
            ready.completeError(StateError('Raw accelerometer unavailable'));
          } else {
            unawaited(_handleRawFailure(generation));
          }
        },
      );
      await ready.future.timeout(const Duration(seconds: 2));
      if (generation != _generation || !_usingRaw) return;
      _watchdog = Timer.periodic(const Duration(seconds: 1), (_) {
        final receipt = _lastReceipt;
        if (receipt != null &&
            DateTime.now().difference(receipt) > const Duration(seconds: 2)) {
          unawaited(_handleRawFailure(generation));
        }
      });
    } catch (_) {
      await _handleRawFailure(generation, propagateError: true);
    }
    await metricStart;
  }

  int _countSteps(AccelerometerEvent event, int sensorUs, int? previousUs) {
    if (running) {
      return _runningDetector
          .addSample(sensorUs, event.x, event.y, event.z)
          .length;
    }
    final forestOak = _forestOak;
    if (forestOak != null) {
      if (_walkingSuspended) return 0;
      var steps = 0;
      if (previousUs != null &&
          sensorUs - previousUs > OxfordStepDetector.maxGapUs) {
        steps += forestOak.finishBout();
        _captureOakMotion(forestOak);
        forestOak.resetSegment();
      }
      steps += forestOak.addSample(sensorUs, event.x, event.y, event.z);
      _captureOakMotion(forestOak);
      return steps;
    }
    final reference = _oxfordReference;
    if (reference == null) {
      return _walkingDetector
          .addSample(sensorUs, event.x, event.y, event.z)
          .length;
    }
    if (previousUs != null &&
        sensorUs - previousUs > OxfordStepDetector.maxGapUs) {
      reference.reset();
      _referenceStartUs = null;
    }
    _referenceStartUs ??= sensorUs;
    // The reference uses float nanoseconds from a monotonic clock. Rebase
    // the absolute sensor timestamp before converting it to that format.
    final elapsedNs = (sensorUs - _referenceStartUs!) * 1000;
    return reference.addSample(elapsedNs, event.x, event.y, event.z);
  }

  Future<void> _startFallback(
    int generation, {
    bool propagateError = false,
    bool keepRaw = false,
  }) {
    if (generation != _generation || _osSub != null) return Future.value();
    final pending = _fallbackTransition;
    if (pending != null) return pending;
    // Claim before awaiting cancellation/startup: raw error, done and watchdog
    // can request this same handover concurrently.
    final transition = Future<void>.microtask(
      () => _startFallbackOnce(
        generation,
        propagateError: propagateError,
        keepRaw: keepRaw,
      ),
    );
    _fallbackTransition = transition;
    return transition.whenComplete(() {
      if (identical(_fallbackTransition, transition)) {
        _fallbackTransition = null;
      }
    });
  }

  Future<void> _startFallbackOnce(
    int generation, {
    required bool propagateError,
    required bool keepRaw,
  }) async {
    if (generation != _generation || _osSub != null) return;
    if (!keepRaw) {
      flushWalkingBout();
      await _stopRaw();
    }
    if (generation != _generation || _osSub != null) return;
    final auxSub = _auxDistanceSub;
    final auxStart = _auxDistanceStart;
    _auxDistanceSub = null;
    _auxDistanceStart = null;
    var reuseNativeStream = false;
    if (auxSub != null || auxStart != null) {
      await auxSub?.cancel();
      if (auxStart != null) {
        try {
          await auxStart;
          reuseNativeStream = auxSub != null;
        } catch (_) {
          // Recover failed auxiliary startup through the normal OS start.
        }
      }
      // A successful auxiliary stream already owns a continuous cumulative
      // distance epoch. Restarting it would reset distance while rebased counts
      // hide that reset from the consumer. Transfer the listener instead.
      if (!reuseNativeStream) await fallback.stopStream();
    }
    if (generation != _generation || _osSub != null) return;
    _fallbackOffset = null;
    _lastOsTimestamp = null;
    _lastOsSource = null;
    _osTimeShift = Duration.zero;
    _osSub = fallback.sampleStream.listen((sample) {
      if (generation != _generation) return;
      if (_lastOsSource != sample.source) {
        _lastOsSource = sample.source;
        _lastOsTimestamp = null;
        _fallbackOffset = null;
        _osTimeShift = Duration.zero;
      }
      if (_lastOsTimestamp != null &&
          sample.timestamp.isBefore(_lastOsTimestamp!)) {
        return;
      }
      _lastOsTimestamp = sample.timestamp;
      if (_fallbackOffset == null) {
        _fallbackOffset = _count - sample.rawSteps;
        final previous = _lastEmit;
        if (previous != null && !sample.timestamp.isAfter(previous)) {
          _osTimeShift =
              previous.difference(sample.timestamp) +
              const Duration(microseconds: 1);
        }
      }
      _count = sample.rawSteps + _fallbackOffset!;
      _emit(
        StepSensorSample(
          rawSteps: _count,
          timestamp: sample.timestamp.add(_osTimeShift),
          capturedAt: sample.capturedAt,
          receivedTimestamp: sample.receivedTimestamp,
          nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,
          nativeDistanceMeters: sample.nativeDistanceMeters,
          source: sample.source,
        ),
      );
    }, onError: _controller.addError);
    try {
      final start = reuseNativeStream
          ? Future<void>.value()
          : fallback.startStream();
      _osStart = start;
      await start;
    } catch (error, stack) {
      if (generation != _generation) return;
      await _osSub?.cancel();
      _osSub = null;
      _osStart = null;
      if (generation == _generation && !_controller.isClosed) {
        if (propagateError) rethrow;
        _controller.addError(error, stack);
      }
    }
  }

  Future<void> _startAuxNativeDistance(int generation) async {
    try {
      final status = await fallback.checkStatus();
      if (generation != _generation ||
          _osSub != null ||
          _auxDistanceSub != null ||
          !status.isDistanceAvailable) {
        return;
      }
      _auxDistanceSub = fallback.sampleStream.listen((sample) {
        if (generation != _generation || _osSub != null) return;
        final distance = sample.nativeDistanceMeters;
        if (distance == null || !distance.isFinite || distance < 0) return;
        final prevDistance = _latestAuxNativeDistance;
        if (prevDistance != null && distance <= prevDistance) return;
        _latestAuxNativeDistance = distance;
        _emit(
          StepSensorSample(
            rawSteps: _count,
            timestamp: sample.timestamp,
            capturedAt: sample.capturedAt,
            receivedTimestamp: sample.receivedTimestamp,
            nativeDistanceMeters: distance,
            source: _rawSource,
          ),
        );
      }, onError: (_) {});
      final start = fallback.startStream();
      _auxDistanceStart = start;
      await start;
    } catch (_) {
      await _auxDistanceSub?.cancel();
      _auxDistanceSub = null;
      _auxDistanceStart = null;
    }
  }

  Future<void> _handleRawFailure(
    int generation, {
    bool propagateError = false,
  }) async {
    if (generation != _generation) return;
    if (preferOperatingSystem) {
      await _stopRaw();
    } else {
      await _startFallback(generation, propagateError: propagateError);
    }
  }

  Future<void> _stopRaw() async {
    _usingRaw = false;
    _watchdog?.cancel();
    final raw = _rawSub;
    _rawSub = null;
    resetSegment();
    await raw?.cancel();
  }

  void _emit(StepSensorSample sample) {
    if (_controller.isClosed) return;
    final prevEmit = _lastEmit;
    final effectiveTimestamp =
        prevEmit != null && sample.timestamp.isBefore(prevEmit)
        ? prevEmit.add(const Duration(microseconds: 1))
        : sample.timestamp;
    final outgoing = effectiveTimestamp == sample.timestamp
        ? sample
        : StepSensorSample(
            rawSteps: sample.rawSteps,
            timestamp: effectiveTimestamp,
            capturedAt: sample.capturedAt,
            receivedTimestamp: sample.receivedTimestamp,
            nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,
            nativeDistanceMeters: sample.nativeDistanceMeters,
            source: sample.source,
            observedXuSteps: sample.observedXuSteps,
            motionIntervals: sample.motionIntervals,
          );
    _lastEmit = effectiveTimestamp;
    _controller.add(outgoing);
  }

  void _captureOakMotion(ForestOakStepDetector detector) {
    for (final interval in detector.movingIntervals) {
      _motionIntervals.add((
        start: DateTime.fromMicrosecondsSinceEpoch(
          interval.startUs,
          isUtc: true,
        ),
        end: DateTime.fromMicrosecondsSinceEpoch(interval.endUs, isUtc: true),
      ));
    }
  }

  /// Finalizes the current Forest Oak bout before freezing workout totals.
  bool flushWalkingBout() {
    final detector = _forestOak;
    final sensorUs = _lastSensorUs;
    final firstUs = _sensorAnchorUs;
    final anchor = _clockAnchor;
    if (detector == null ||
        !_usingRaw ||
        _walkingSuspended ||
        sensorUs == null ||
        firstUs == null ||
        anchor == null) {
      return false;
    }
    _walkingSuspended = true;
    final steps = detector.finishBout();
    _motionIntervals.clear();
    _captureOakMotion(detector);
    if (steps == 0 && _motionIntervals.isEmpty) return false;
    _count += steps;
    _emit(
      StepSensorSample(
        rawSteps: _count,
        timestamp: anchor.add(Duration(microseconds: sensorUs - firstUs)),
        capturedAt: DateTime.fromMicrosecondsSinceEpoch(sensorUs, isUtc: true),
        receivedTimestamp: _lastReceipt,
        nativeCadenceStepsPerSec: detector.cadence,
        source: StepSensorSource.forestOak,
        motionIntervals: List.unmodifiable(_motionIntervals),
      ),
    );
    return true;
  }

  void resumeWalkingBouts() {
    _walkingSuspended = false;
  }

  /// Discard delayed evidence across explicit pause/resume; preserve count.
  void resetSegment() {
    _walkingDetector.reset();
    _oxfordReference?.reset();
    _forestOak?.resetSegment();
    _referenceStartUs = null;
    _runningDetector.reset();
  }

  @override
  Future<void> stopStream() async {
    _generation++;
    _usingRaw = false;
    _watchdog?.cancel();
    _watchdog = null;
    final raw = _rawSub;
    final os = _osSub;
    final startingOs = _osStart;
    final switching = _fallbackTransition;
    _fallbackTransition = null;
    final aux = _auxDistanceSub;
    final startingAux = _auxDistanceStart;
    final capture = _oakBenchmarkCapture;
    final capturedSteps = _count;
    _oakBenchmarkCapture = null;
    _rawSub = _osSub = _auxDistanceSub = null;
    _osStart = _auxDistanceStart = null;
    _latestAuxNativeDistance = null;
    resetSegment();
    await raw?.cancel();
    await os?.cancel();
    await aux?.cancel();
    if (startingOs != null) {
      try {
        await startingOs;
      } catch (_) {
        // Startup already failed; still release platform resources.
      }
    }
    if (startingAux != null) {
      try {
        await startingAux;
      } catch (_) {
        // Auxiliary startup already failed; still release platform resources.
      }
    }
    if (switching != null) {
      try {
        await switching;
      } catch (_) {
        // A canceled/failed handover still releases the platform stream.
      }
    }
    if (os != null ||
        switching != null ||
        startingOs != null ||
        aux != null ||
        startingAux != null) {
      await fallback.stopStream();
    }
    if (capture != null) {
      try {
        final documents = await getApplicationDocumentsDirectory();
        final id = DateTime.now().microsecondsSinceEpoch;
        capture.writeln('# final_steps=$capturedSteps');
        await File(
          '${documents.path}/aetron-oak-$id.csv',
        ).writeAsString(capture.toString());
      } on Exception catch (error) {
        debugPrint(
          '[Oak benchmark] Unable to save accelerometer trace: $error',
        );
      }
    }
  }

  @override
  Future<HistoricalStepInterval?> queryHistoricalSteps(
    DateTime start,
    DateTime end,
  ) async => null; // Raw-IMU counts have no OS historical equivalence.

  @override
  void dispose() {
    unawaited(stopStream());
    unawaited(_controller.close());
    unawaited(_oakActivity.close());
    // The parent service owns the fallback adapter.
  }
}
