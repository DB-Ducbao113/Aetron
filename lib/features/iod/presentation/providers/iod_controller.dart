import 'dart:async';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/datasources/iod_sensor_acquisition_service.dart';
import '../../data/repositories/iod_experiment_storage.dart';
import '../../domain/models/ground_truth_label.dart';
import '../../domain/models/iod_prediction.dart';
import '../../domain/models/iod_record_entry.dart';
import '../../domain/models/iod_sensor_snapshot.dart';
import '../../domain/models/indoor_outdoor_state.dart';
import '../../domain/services/iod_composite_classifier.dart';

class IodState {
  final bool isRecording;
  final String? sessionId;
  final IodPrediction currentPrediction;
  final IodSensorSnapshot? latestSnapshot;
  final GroundTruthEnvironment? activeGroundTruth;
  final int totalSamplesCount;
  final String? statusMessage;

  const IodState({
    this.isRecording = false,
    this.sessionId,
    required this.currentPrediction,
    this.latestSnapshot,
    this.activeGroundTruth,
    this.totalSamplesCount = 0,
    this.statusMessage,
  });

  IodState copyWith({
    bool? isRecording,
    String? sessionId,
    IodPrediction? currentPrediction,
    IodSensorSnapshot? latestSnapshot,
    GroundTruthEnvironment? activeGroundTruth,
    int? totalSamplesCount,
    String? statusMessage,
  }) {
    return IodState(
      isRecording: isRecording ?? this.isRecording,
      sessionId: sessionId ?? this.sessionId,
      currentPrediction: currentPrediction ?? this.currentPrediction,
      latestSnapshot: latestSnapshot ?? this.latestSnapshot,
      activeGroundTruth: activeGroundTruth ?? this.activeGroundTruth,
      totalSamplesCount: totalSamplesCount ?? this.totalSamplesCount,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

final iodStorageProvider = Provider<IodExperimentStorage>((ref) {
  return IodExperimentStorage();
});

final iodAcquisitionServiceProvider = Provider<IodSensorAcquisitionService>((
  ref,
) {
  final service = IodSensorAcquisitionService();
  ref.onDispose(() => service.dispose());
  return service;
});

final iodClassifierProvider = Provider<IodCompositeClassifier>((ref) {
  return IodCompositeClassifier.liveMobile();
});

final iodControllerProvider = StateNotifierProvider<IodController, IodState>((
  ref,
) {
  final acquisition = ref.watch(iodAcquisitionServiceProvider);
  final storage = ref.watch(iodStorageProvider);
  final classifier = ref.watch(iodClassifierProvider);
  return IodController(
    acquisitionService: acquisition,
    storage: storage,
    classifier: classifier,
  );
});

class IodController extends StateNotifier<IodState> {
  final IodSensorAcquisitionService _acquisition;
  final IodExperimentStorage _storage;
  final IodCompositeClassifier _classifier;
  RuleBasedEnvironmentClassifier? _workoutRules;
  static const workoutRuleVersion = 'aetron-rule-temporal-advio-development-v1';

  StreamSubscription<IodSensorSnapshot>? _snapshotSub;
  int _epochCounter = 0;
  GroundTruthEnvironment? _currentGroundTruth;
  String? _currentGroundTruthNote;
  Future<void> _writeTail = Future.value();
  bool _writeFailed = false;

  bool get writeFailed => _writeFailed;
  Future<void> get drained => _writeTail;

  Future<void> _queueWrite(Future<void> Function() write) {
    _writeTail = _writeTail.then((_) async {
      try {
        await write();
      } catch (_) {
        _writeFailed = true;
      }
    });
    return _writeTail;
  }

  IodController({
    required IodSensorAcquisitionService acquisitionService,
    required IodExperimentStorage storage,
    required IodCompositeClassifier classifier,
  }) : _acquisition = acquisitionService,
       _storage = storage,
       _classifier = classifier,
       super(
         IodState(
           currentPrediction: IodPrediction.unknown(reason: 'initialized_idle'),
         ),
       );

  /// Starts IOD recording linked to the active workout session ID.
  void startSession(String sessionId, {bool ruleBasedWorkout = false}) {
    if (state.isRecording) stopSession();

    _epochCounter = 0;
    _writeFailed = false;
    _currentGroundTruth = null;
    _currentGroundTruthNote = null;
    _workoutRules = ruleBasedWorkout ? RuleBasedEnvironmentClassifier() : null;
    if (!ruleBasedWorkout) _classifier.reset();

    state = IodState(
      isRecording: true,
      sessionId: sessionId,
      currentPrediction: IodPrediction.unknown(
        reason: 'new_session_warmup',
        modelVersion: ruleBasedWorkout
            ? workoutRuleVersion
            : _classifier.activeModelVersion,
      ),
      totalSamplesCount: 0,
      activeGroundTruth: null,
      statusMessage: 'Recording started',
    );

    if (ruleBasedWorkout) {
      _acquisition.startWorkoutMotion();
    } else {
      _acquisition.start();
    }
    _snapshotSub?.cancel();
    _snapshotSub = _acquisition.snapshotStream.listen(_handleSnapshot);
  }

  /// Stops IOD acquisition and detaches stream listeners.
  void stopSession() {
    _snapshotSub?.cancel();
    _snapshotSub = null;
    _acquisition.stop();

    state = state.copyWith(
      isRecording: false,
      statusMessage: 'Recording stopped',
    );
  }

  /// Ingests a new GPS fix into the acquisition layer.
  void onPositionUpdate(Position position) {
    _acquisition.updatePosition(position);
  }

  /// Ingests step count delta.
  void onStepDelta(int delta) {
    _acquisition.addStepDelta(delta);
  }

  /// Manually marks a ground-truth environment label during field recording.
  Future<void> markGroundTruth(
    GroundTruthEnvironment env, {
    String? note,
    String? transitionDescription,
    DateTime? markedAt,
  }) async {
    _currentGroundTruth = env;
    _currentGroundTruthNote = note;

    state = state.copyWith(
      activeGroundTruth: env,
      statusMessage: 'Ground truth: ${env.code}',
    );

    final sessionId = state.sessionId;
    if (sessionId != null && state.isRecording) {
      final event = GroundTruthEvent(
        timestamp: markedAt ?? DateTime.now(),
        environment: env,
        note: note,
        transitionDescription: transitionDescription,
      );
      await _queueWrite(
        () => _storage.appendGroundTruthEvent(sessionId, event),
      );
    }
  }

  void _handleSnapshot(IodSensorSnapshot snapshot) {
    if (!state.isRecording) return;

    final rules = _workoutRules;
    // The workout path never invokes historical neural/HMM research models.
    // Both Record and this telemetry archive use the selected shared rule.
    final verdict = rules?.classify(snapshot);
    final prediction = verdict == null
        ? _classifier.predict(snapshot)
        : IodPrediction(
            state: switch (verdict.environment) {
              TrackingEnvironment.indoor => IndoorOutdoorState.indoor,
              TrackingEnvironment.outdoor => IndoorOutdoorState.outdoor,
              TrackingEnvironment.detecting => IndoorOutdoorState.unknown,
            },
            confidence: verdict.confidence,
            nativeClass: verdict.environment.name,
            modelVersion: workoutRuleVersion,
            inferenceLatencyMs: 0,
            sensorAvailability: {
              'mag':
                  snapshot.hasImuData && snapshot.magneticMagnitudeMean != null,
              'gps': snapshot.hasGpsFix,
              'light': snapshot.hasLightSensor,
            },
            reasoningSummary: verdict.reason,
          );
    final sessionId = state.sessionId ?? 'unknown_session';

    final entry = IodRecordEntry(
      sessionId: sessionId,
      epochIndex: _epochCounter++,
      timestamp: snapshot.timestamp,
      predictionAt: DateTime.now(),
      snapshot: snapshot,
      prediction: prediction,
      groundTruth: _currentGroundTruth,
      groundTruthNote: _currentGroundTruthNote,
    );

    // Persist entry asynchronously without blocking UI or tracking loop
    unawaited(_queueWrite(() => _storage.appendRecord(entry)));

    state = state.copyWith(
      currentPrediction: prediction,
      latestSnapshot: snapshot,
      totalSamplesCount: _epochCounter,
    );
  }

  /// Exports current session to CSV.
  Future<String?> exportCsv() async {
    final sessionId = state.sessionId;
    if (sessionId == null) return null;
    await drained;
    final file = await _storage.exportSessionToCsv(sessionId);
    return file.path;
  }

  /// Exports current session to JSON.
  Future<String?> exportJson() async {
    final sessionId = state.sessionId;
    if (sessionId == null) return null;
    await drained;
    final file = await _storage.exportSessionToJson(sessionId);
    return file.path;
  }

  @override
  void dispose() {
    _snapshotSub?.cancel();
    super.dispose();
  }
}
