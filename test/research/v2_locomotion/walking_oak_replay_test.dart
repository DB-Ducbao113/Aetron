import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:isar/isar.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'walking_frozen_adapter.dart';

typedef _Evidence = ({int start, int end, int label});

final _origin = DateTime.utc(2026, 12, 2);
const _freshnessUs = 3000000;
const _fixtureStrideMeters = 0.7;

DateTime _date(int us) => _origin.add(Duration(microseconds: us));
int _us(DateTime date) => date.difference(_origin).inMicroseconds;

({int walking, int unknown}) _cover(int start, int end, List<_Evidence> spans) {
  var covered = 0, walking = 0;
  for (final span in spans) {
    final overlap = math.max<int>(
      0,
      math.min(span.end, end) - math.max(span.start, start),
    );
    if (span.label < 0) continue;
    covered += overlap;
    if (span.label == 1) walking += overlap;
  }
  return (walking: walking, unknown: end - start - covered);
}

class _ReplayLane {
  _ReplayLane() {
    accounting.changeLane('step_fallback', _origin, elapsedActiveUs: 0);
    accounting.observeStepSource(StepSensorSource.forestOak);
  }

  final accounting = WorkoutMotionAccounting();
  final engine = WorkoutTrackingEngine();
  var steps = 0;
  var meters = 0.0;
  var fallbackWithoutGps = false;
  DateTime? lastStep;
  final bounds = <(int, int)>[];

  void add(int delta, List<StepMotionInterval> intervals, int delivered) {
    final now = _date(delivered);
    final decision = engine.evaluateStepUpdate(
      sessionSteps: steps + delta,
      currentStepCount: steps,
      activityType: 'Walking',
      requiresGpsTracking: true,
      gpsFallbackActive: fallbackWithoutGps,
      recordingSource: 'gps',
      lastAcceptedPositionTime: null,
      now: now,
    );
    fallbackWithoutGps |= decision.shouldActivateGpsFallback;
    steps += decision.delta;
    if (delta > 0 && engine.supportsStepFallback('walking')) {
      meters += engine
          .computeIndoorStepContribution(
            stepDelta: delta,
            strideLengthMeters: _fixtureStrideMeters,
            now: now,
            lastStepTime: lastStep,
          )
          .addedDistanceMeters;
      lastStep = now;
    }
    for (final interval in intervals) {
      accounting.addOakInterval(interval, now, elapsedActiveUs: delivered);
      bounds.add((_us(interval.start), _us(interval.end)));
    }
  }

  ({Map<String, Object?> summary, WorkoutSession session}) result(
    int elapsed,
    List<int> binaryEnds,
    List<int> binaryStarts,
    int? refEnd,
  ) {
    final snapshot = accounting.buildSnapshot(
      elapsedActiveUs: elapsed,
      manualPausedUs: 0,
    );
    final partition = snapshot.partition();
    final state = WorkoutSessionState(
      status: RecordingState.finished,
      activityType: 'Walking',
      trackingMode: 'indoor',
      recordingSource: 'step_fallback',
      durationSeconds: elapsed ~/ 1000000,
      distanceMeters: meters,
      stepDistanceMeters: meters,
      stepCount: steps,
      startedAt: _origin,
    );
    final finalized = const WorkoutSessionFinalizer().finalize(
      state: state,
      userId: 'walking-research-replay',
      finishedAt: _date(elapsed),
      caloriesBurned: state.caloriesBurned,
      fallbackStrideLengthMeters: _fixtureStrideMeters,
      trackingEngine: engine,
      rawGpsPositions: const [],
      filteredRouteSegments: const [],
      enableTrajectoryPreprocessing: false,
      enableTrajectoryReconstruction: false,
      userProfile: UserProfile(
        id: 'test-profile',
        userId: 'walking-research-replay',
        weightKg: 70,
        heightCm: 175,
        gender: 'male',
        createdAt: _origin,
        updatedAt: _origin,
      ),
      motionCoverage: snapshot,
    );
    final coverage = extractMeasurementCoverage(
      jsonDecode(finalized.session.routeMatchMetricsJson)
          as Map<String, dynamic>,
    );
    expect(coverage.isValid, isTrue, reason: coverage.errors.toString());
    var spill = 0;
    for (var i = 0; i < binaryEnds.length; i++) {
      final endWalk = binaryEnds[i];
      if (endWalk < 0 || endWalk >= elapsed) continue;
      var until = math.min(elapsed, refEnd!);
      for (final start in binaryStarts) {
        if (start > endWalk) {
          until = math.min(until, start);
          break;
        }
      }
      for (final (a, b) in bounds) {
        spill += math.max(0, math.min(b, until) - math.max(a, endWalk));
      }
    }
    return (
      session: finalized.session,
      summary: {
        'steps': steps,
        'step_distance_m': meters,
        'finalized_distance_m': finalized.session.distanceKm * 1000,
        'gps_fallback_without_a_fix': fallbackWithoutGps,
        'calories_kcal': finalized.caloriesBurned,
        'calories_available': finalized.caloriesAvailable,
        'met_code': coverage.coverage?.metCodeUsed,
        'moving_us': snapshot.movingIntervalsUs.fold<int>(
          0,
          (sum, span) => sum + span.endUs - span.startUs,
        ),
        'stationary_ms': partition.confirmedStationaryMs,
        'unknown_ms': partition.unknownActiveMs,
        'transition_out_spill_us': refEnd == null ? null : spill,
      },
    );
  }
}

Future<({Map<String, Object?> row, List<WorkoutSession> sessions})> _replay(
  Map<String, dynamic> row,
  FrozenWalkingModels models,
) async {
  final windows = row['windows'] as List;
  final spans = <List<_Evidence>>[[], []];
  var parityWindows = 0, predictionWindows = 0;
  var maxFeatureError = 0.0, maxScoreError = 0.0, maxPreprocessError = 0.0;
  final parity = row['parity'] as Map<String, dynamic>?;
  List<List<double>>? dartCentered;
  if (parity != null) {
    dartCentered = models.preprocess(
      matrix(parity['acc']),
      matrix(parity['gyro']),
      parity['accq'] == null ? null : matrix(parity['accq']),
    );
    final expected = matrix(parity['centered']);
    for (var i = 0; i < expected.length; i++) {
      for (var j = 0; j < 9; j++) {
        maxPreprocessError = math.max(
          maxPreprocessError,
          (dartCentered[i][j] - expected[i][j]).abs(),
        );
      }
    }
    expect(maxPreprocessError, lessThan(1e-9), reason: row['id'] as String);
  }
  for (var i = 0; i < windows.length; i++) {
    final window = windows[i] as List;
    final end = window[0] as int;
    final available = window[1] as int;
    final next = i + 1 < windows.length
        ? windows[i + 1][1] as int
        : end + _freshnessUs;
    final expiry = math.min(next, end + _freshnessUs);
    if (window[2] == null) continue;
    final features = numbers(window[2]);
    final wantedScores = numbers(window[3]);
    final foundScores = models.scores(features);
    final foundLabels = [
      foundScores[0] >= 0 ? 1 : 0,
      foundScores[1] > .5 ? 1 : 0,
    ];
    expect(foundLabels, window[4], reason: row['id'] as String);
    for (var model = 0; model < 2; model++) {
      final error = (foundScores[model] - wantedScores[model]).abs();
      maxScoreError = math.max(maxScoreError, error);
      expect(error, lessThan(1e-8), reason: row['id'] as String);
      if (expiry > available) {
        spans[model].add((
          start: available,
          end: expiry,
          label: foundLabels[model],
        ));
      }
    }
    predictionWindows++;
    final offset = i * 125;
    if (dartCentered != null && offset + 250 <= dartCentered.length) {
      final extracted = walkingFeatures(
        dartCentered.sublist(offset, offset + 250),
      );
      for (var j = 0; j < 21; j++) {
        final error = (extracted[j] - features[j]).abs();
        maxFeatureError = math.max(error, maxFeatureError);
        expect(
          error,
          lessThan(1e-8),
          reason: '${row['id']} window $i feature $j',
        );
      }
      final scores = models.scores(extracted);
      expect([scores[0] >= 0 ? 1 : 0, scores[1] > .5 ? 1 : 0], foundLabels);
      parityWindows++;
    }
  }

  final samples = row['samples'] as List;
  final raw = StreamController<AccelerometerEvent>(sync: true);
  final fallback = MockStepSensorAdapter();
  final adapter = ResearchWalkingStepSensorAdapter(
    fallback: fallback,
    rawStream: () => raw.stream,
  );
  final detector = ForestOakStepDetector();
  final lanes = List.generate(3, (_) => _ReplayLane());
  var previous = 0, positiveBatches = 0, rawSteps = 0;
  final completedBoutSteps = <List<int>>[];
  final completedDurationGuard = <int>[];
  final completedConsensusVeto = <int>[];
  var durationGuardSteps = 0, boutDurationGuardSteps = 0;
  var consensusVetoSteps = 0, boutConsensusVetoSteps = 0;
  var boutSteps = [0, 0, 0];
  var nextBoutLastGridSample = 9900000;
  var lastStamp = 0;
  var oakReset = false;
  final disputed = [0, 0];
  final replay = adapter.sampleStream.listen((sample) {
    expect(sample.source, StepSensorSource.forestOak);
    final delivered = _us(sample.capturedAt!);
    final delta = sample.rawSteps - previous;
    previous = sample.rawSteps;
    final intervals = sample.motionIntervals;
    lanes[0].add(delta, intervals, delivered);
    boutSteps[0] += delta;
    DateTime? continuousStart;
    DateTime? previousEnd;
    for (final interval in intervals) {
      if (interval.start != previousEnd) continuousStart = interval.start;
      previousEnd = interval.end;
      if (previousEnd.difference(continuousStart!).inSeconds >= 3) {
        durationGuardSteps += delta;
        boutDurationGuardSteps += delta;
        break;
      }
    }
    if (delta > 0) positiveBatches++;
    var consensusNonWalking = intervals.isNotEmpty;
    for (var i = 0; i < spans.length; i++) {
      var walking = intervals.isNotEmpty;
      var unknown = intervals.isEmpty;
      for (final interval in intervals) {
        final a = _us(interval.start), b = _us(interval.end);
        expect(b, lessThanOrEqualTo(delivered));
        final state = _cover(a, b, spans[i]);
        consensusNonWalking &= state.walking == 0 && state.unknown == 0;
        walking &= state.walking == b - a;
        unknown |= state.unknown > 0;
      }
      if (delta > 0 && unknown) disputed[i]++;
      if (walking) {
        lanes[i + 1].add(delta, intervals, delivered);
        boutSteps[i + 1] += delta;
      }
    }
    if (!consensusNonWalking) {
      consensusVetoSteps += delta;
      boutConsensusVetoSteps += delta;
    }
  });
  try {
    final started = adapter.startStream();
    await Future<void>.delayed(Duration.zero);
    for (final sample in samples) {
      final [stamp, x, y, z] = numbers(sample);
      final now = stamp.toInt();
      oakReset |= now - lastStamp > OxfordStepDetector.maxGapUs;
      lastStamp = now;
      rawSteps += detector.addSample(now, x, y, z);
      raw.add(AccelerometerEvent(x, y, z, _date(now)));
      if (!oakReset && now > nextBoutLastGridSample) {
        completedBoutSteps.add(boutSteps);
        completedDurationGuard.add(boutDurationGuardSteps);
        completedConsensusVeto.add(boutConsensusVetoSteps);
        boutDurationGuardSteps = 0;
        boutConsensusVetoSteps = 0;
        boutSteps = [0, 0, 0];
        nextBoutLastGridSample += 10000000;
      }
    }
    await started;
    rawSteps += detector.finishBout();
    adapter.flushWalkingBout();
    expect(fallback.isStreaming, isFalse);
  } finally {
    await adapter.stopStream();
    await replay.cancel();
    await raw.close();
    adapter.dispose();
    fallback.dispose();
  }
  final elapsed = ((samples.last as List).first as num).toInt();
  final reference = row['reference'] as Map<String, dynamic>?;
  // Use exactly the same underlying interval as every detector arm.
  final refStart = reference?['from_us'] as int?;
  final refEnd = reference?['until_us'] as int?;
  final completeReference =
      reference != null && refStart! <= 0 && refEnd! >= elapsed;
  final peaks = (reference?['peaks'] as List?)?.cast<int>() ?? [];
  final binaryEnds = (reference?['walking_end_us'] as List?)?.cast<int>() ?? [];
  final binaryStarts = ((reference?['binary_changes'] as List?) ?? [])
      .where((state) => state[1] == 1)
      .map((state) => state[0] as int)
      .toList();
  final pureWalkingBouts = <Map<String, Object>>[];
  if (reference != null && !oakReset) {
    final changes = reference['binary_changes'] as List;
    for (var i = 0; i < completedBoutSteps.length; i++) {
      final start = i * 10000000, end = start + 10000000;
      if (start < refStart! || end > refEnd! || end > elapsed) continue;
      final state = changes.lastWhere((state) => state[0] <= start)[1];
      if (state != 1 || binaryEnds.any((us) => start < us && us < end)) {
        continue;
      }
      final count = peaks.where((us) => start <= us && us < end).length;
      if (count == 0) continue;
      pureWalkingBouts.add({
        'start_us': start,
        'reference': count,
        'steps': completedBoutSteps[i],
        'continuous_support_steps': completedDurationGuard[i],
        'consensus_veto_steps': completedConsensusVeto[i],
      });
    }
  }
  final output = [
    for (final lane in lanes)
      lane.result(elapsed, binaryEnds, binaryStarts, refEnd),
  ];
  return (
    sessions: [for (final arm in output) arm.session],
    row: {
      'id': row['id'],
      'dataset': row['dataset'],
      'user': row['user'],
      'elapsed_us': elapsed,
      'gyro_samples': row['gyro_samples'],
      'raw_oak_steps': rawSteps,
      'three_second_support_steps': durationGuardSteps,
      'consensus_veto_steps': consensusVetoSteps,
      'positive_oak_batches': positiveBatches,
      'window_count': windows.length,
      'prediction_windows': predictionWindows,
      'parity_windows': parityWindows,
      'max_preprocess_error': maxPreprocessError,
      'max_feature_error': maxFeatureError,
      'max_score_error': maxScoreError,
      'reference_steps': completeReference
          ? peaks.where((us) => us >= 0 && us < elapsed).length
          : null,
      'reference_exclusion': completeReference
          ? null
          : row['reference_exclusion'] ??
                (reference == null
                    ? null
                    : 'GTBinary does not cover full replay'),
      'step_reference_issue': row['reference_exclusion'],
      'adapter_gap_reset': oakReset,
      'pure_walking_bouts': pureWalkingBouts,
      'transition_out_count': binaryEnds
          .where((us) => us >= 0 && us < elapsed)
          .length,
      'arms': [for (final arm in output) arm.summary],
      'unknown_us': [
        for (final model in spans) _cover(0, elapsed, model).unknown,
      ],
      'after_startup_us': math.max(0, elapsed - 3500000),
      'unknown_after_startup_us': [
        for (final model in spans)
          _cover(math.min(3500000, elapsed), elapsed, model).unknown,
      ],
      'oak_positive_batches_with_unknown': disputed,
    },
  );
}

Future<void> _saveCandidateFixtures(
  String library,
  File output,
  Map<String, WorkoutSession> sessions,
) async {
  final directory = await Directory.systemTemp.createTemp(
    'aetron-walking-replay-',
  );
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(pathProvider, (_) async => directory.path);
  try {
    await Isar.initializeIsarCore(libraries: {Abi.current(): library});
    await LocalDB.init();
    expect(Isar.getInstance()?.directory, directory.path);
    for (final session in sessions.values) {
      await LocalDB.saveSession(LocalWorkout.fromEntity(session));
    }
    await Isar.getInstance()!.close();
    await LocalDB.init();
    final payloads = <Map<String, dynamic>>[];
    for (final entry in sessions.entries) {
      final stored = (await LocalDB.getSessionById(entry.value.id))!.toEntity();
      expect(stored.steps, entry.value.steps);
      expect(stored.distanceKm, entry.value.distanceKm);
      expect(stored.movingTimeSec, entry.value.movingTimeSec);
      expect(stored.caloriesKcal, entry.value.caloriesKcal);
      expect(stored.routeMatchMetricsJson, entry.value.routeMatchMetricsJson);
      final research = WorkoutRemoteDataSource.buildResearchResult(stored);
      expect(research, isNotNull);
      payloads.add({
        'fixture': entry.key,
        'workout': {
          ...WorkoutSessionModel.fromEntity(stored).toJson(),
          'client_research_result_json': research,
        },
      });
    }
    output.writeAsStringSync(jsonEncode(payloads));
  } finally {
    await Isar.getInstance()?.close(deleteFromDisk: true);
    messenger.setMockMethodCallHandler(pathProvider, null);
    final lock = File('${directory.path}/default.isar-lck');
    if (await lock.exists()) await lock.delete();
    await directory.delete();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final path = Platform.environment['AETRON_V2_WALKING_REPLAY'];
  final isarLibrary = Platform.environment['AETRON_V2_WALKING_ISAR'];
  test(
    'Recognition coverage only starts on availability and expires without fresh evidence',
    () {
      final spans = <_Evidence>[
        (start: 2500001, end: 3750000, label: 1),
        (start: 3800000, end: 5000000, label: 0),
      ];
      expect(_cover(2000000, 3000000, spans), (
        walking: 499999,
        unknown: 500001,
      ));
      expect(_cover(3000000, 4000000, spans), (
        walking: 750000,
        unknown: 50000,
      ));
    },
  );

  test(
    'Replay matched ShakeUnlock and CiTIUS through the actual Walking detector and adapter',
    () async {
      final models = FrozenWalkingModels(
        jsonDecode(File('$path/models.json').readAsStringSync())
            as Map<String, dynamic>,
      );
      final input = File(
        '$path/records.jsonl',
      ).openRead().transform(utf8.decoder).transform(const LineSplitter());
      final results = <Map<String, Object?>>[];
      final persistenceSamples = <String, WorkoutSession>{};
      await for (final line in input) {
        final replay = await _replay(
          jsonDecode(line) as Map<String, dynamic>,
          models,
        );
        results.add(replay.row);
        final [baseline, svm, rf] = replay.sessions;
        final dataset = replay.row['dataset'];
        if (baseline.steps > 0 && dataset == 'shake_standing') {
          if (svm.steps == 0 && rf.steps == 0) {
            persistenceSamples.putIfAbsent('standing_oak', () => baseline);
            persistenceSamples.putIfAbsent('standing_svm_denied', () => svm);
            persistenceSamples.putIfAbsent('standing_rf_denied', () => rf);
          }
          if (svm.steps > 0) {
            persistenceSamples.putIfAbsent('standing_svm_residual', () => svm);
          }
          if (rf.steps > 0) {
            persistenceSamples.putIfAbsent('standing_rf_residual', () => rf);
          }
        }
        if (dataset == 'citius_validation' && svm.steps > 0 && rf.steps > 0) {
          persistenceSamples.putIfAbsent('citius_svm', () => svm);
          persistenceSamples.putIfAbsent('citius_rf', () => rf);
        }
      }
      final standing = results.where(
        (row) => row['dataset'] == 'shake_standing',
      );
      final sitting = results.where((row) => row['dataset'] == 'shake_sitting');
      expect(standing.length, 290);
      expect(sitting.length, 290);
      expect(
        standing
            .where((row) => (row['arms'] as List).first['steps'] > 0)
            .length,
        97,
      );
      expect(
        results.where((row) => row['dataset'] == 'citius_development').length,
        68,
      );
      expect(
        results.where((row) => row['dataset'] == 'citius_validation').length,
        13,
      );
      expect(
        results.fold(0, (n, row) => n + (row['parity_windows'] as int)),
        greaterThan(0),
      );
      if (isarLibrary != null) {
        expect(persistenceSamples, hasLength(7));
        await _saveCandidateFixtures(
          isarLibrary,
          File('$path/worker_inputs.json'),
          persistenceSamples,
        );
      }
      File('$path/results.json').writeAsStringSync(jsonEncode(results));
    },
    skip: path == null,
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
