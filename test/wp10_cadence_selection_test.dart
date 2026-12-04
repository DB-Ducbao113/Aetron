import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

final _origin = DateTime.utc(2026);
const _second = Duration.microsecondsPerSecond;
const _windowUs = 6 * _second;

void main() {
  test(
    'average and interval cadence preserve reported count and time support',
    () {
      expect(_spm(13, 8400000).round(), 93);
      expect(_spm(6, _second), 360);
      expect(
        CadenceCalculatorService.computeAverageCadence(
          activeSteps: 6,
          activeMovingDurationSec: 1,
        ),
        360,
      );
      expect(
        WorkoutFormatters.computeAverageCadenceSpm(
          activityType: 'walking',
          steps: 6,
          supportedMovingSec: 1,
        ),
        360,
      );
      expect(
        CadenceCalculatorService.computeIntervalCadence(
          stepDelta: 2,
          intervalDuration: const Duration(milliseconds: 1250),
        ),
        96,
      );
      expect(
        WorkoutFormatters.computeAverageCadenceSpm(
          activityType: 'running',
          steps: 6,
          supportedMovingSec: null,
        ),
        isNull,
      );
      expect(
        WorkoutFormatters.computeAverageCadenceSpm(
          activityType: 'cycling',
          steps: 6,
          supportedMovingSec: 1,
        ),
        isNull,
      );
    },
  );

  test('service average uses fractional active duration', () async {
    final adapter = MockStepSensorAdapter();
    final service = StepTrackingService(adapter: adapter);
    try {
      await service.startTracking(activityType: 'running');
      adapter.emitSample(
        rawSteps: 100,
        timestamp: _origin,
        source: StepSensorSource.iosCoreMotion,
      );
      adapter.emitSample(
        rawSteps: 102,
        timestamp: _date(1250000),
        source: StepSensorSource.iosCoreMotion,
      );
      await Future<void>.delayed(Duration.zero);
      expect(service.currentActiveSteps, 2);
      expect(service.currentAvgCadenceSpm, 96);
    } finally {
      service.dispose();
    }
  });

  test('native scalar preserves measured zero and converts steps per second', () {
    final calc = CadenceCalculatorService();
    expect(
      calc.computeInstantCadence(
        activeSteps: 0,
        timestamp: _origin,
        nativeCadenceStepsPerSec: 0,
      ),
      0,
    );
    expect(
      calc.computeInstantCadence(
        activeSteps: 0,
        timestamp: _date(_second),
        nativeCadenceStepsPerSec: 4.5,
      ),
      270,
    );
    expect(
      calc.computeInstantCadence(activeSteps: 3, timestamp: _date(2 * _second)),
      0,
    );
    expect(
      calc.computeInstantCadence(
        activeSteps: 9,
        timestamp: _date(5 * _second),
        nativeCadenceStepsPerSec: 4.6,
      ),
      276,
    );
    expect(
      calc.computeInstantCadence(
        activeSteps: 9,
        timestamp: _date(6 * _second),
        nativeCadenceStepsPerSec: 0,
      ),
      0,
    );
  });

  test('count-window fallback can retain an older than six-second anchor', () {
    final calc = CadenceCalculatorService();
    calc.computeInstantCadence(activeSteps: 0, timestamp: _origin);
    expect(
      calc.computeInstantCadence(
        activeSteps: 15,
        timestamp: _date(10 * _second),
      ),
      90,
    );
  });

  test('invalid optional native values use the count-window fallback', () {
    for (final value in [null, -1.0, double.nan, double.infinity]) {
      final calc = CadenceCalculatorService();
      calc.computeInstantCadence(activeSteps: 2, timestamp: _date(_second));
      expect(
        calc.computeInstantCadence(
          activeSteps: 8,
          timestamp: _date(4 * _second),
          nativeCadenceStepsPerSec: value,
        ),
        120,
      );
    }
  });

  test('native cadence stays distinct from stride model eligibility', () async {
    final adapter = MockStepSensorAdapter();
    final service = StepTrackingService(adapter: adapter);
    final updates = <WorkoutStepUpdate>[];
    final subscription = service.updateStream.listen(updates.add);
    try {
      await service.startTracking(activityType: 'running');
      for (final (index, (steps, cadence)) in [
        (100, 2.0),
        (102, 5.0),
        (102, 0.0),
      ].indexed) {
        adapter.emitSample(
          rawSteps: steps,
          timestamp: _date(index * _second),
          nativeCadenceStepsPerSec: cadence,
          source: StepSensorSource.iosCoreMotion,
        );
      }
      await Future<void>.delayed(Duration.zero);
      expect(updates.map((update) => update.currentCadenceSpm), [120, 300, 0]);
      expect(updates.map((update) => update.activeSessionSteps), [0, 2, 2]);
      expect(updates.last.isCadenceAvailable, isTrue);
      expect(
        ResearchRunningStepLength.estimateMeters(
          activityType: 'running',
          heightCm: 175,
          cadenceSpm: updates[1].currentCadenceSpm,
        ),
        isNull,
      );
    } finally {
      await subscription.cancel();
      service.dispose();
    }
  });

  for (final (activity, source) in [
    ('walking', StepSensorSource.androidStepCounter),
    ('running', StepSensorSource.iosCoreMotion),
  ]) {
    test(
      '$activity admits cumulative increases even with equal timestamps',
      () async {
        expect(
          await _nativeCounts(activity, source, [
            (0, 100),
            (100000, 105),
            (2100000, 114),
            (2100000, 120),
          ]),
          [0, 5, 14, 20],
        );
      },
    );

    test('$activity admits batches once and subtracts the batches received during pause', () async {
      expect(
        await _nativeCounts(activity, source, [
          (0, 100),
          (1000000, 106),
          (2000000, 106),
        ]),
        [0, 6, 6],
      );
      expect(
        await _nativeCounts(activity, source, [(0, 100), (1000000, 106)]),
        [0, 6],
      );
      expect(
        await _nativeCounts(
          activity,
          source,
          [(0, 100), (1000000, 106), (2000000, 112), (4000000, 114)],
          pauseAfter: 1,
          resumeAfter: 2,
        ),
        [0, 6, 6, 8],
      );
    });

    test(
      '$activity preserves steps across out-of-order, duplicate and reset',
      () async {
        expect(
          await _nativeCounts(activity, source, [
            (0, 100),
            (2000000, 104),
            (1000000, 2),
            (2000000, 104),
            (3000000, 2),
            (4000000, 4),
          ]),
          [0, 4, 4, 4, 4, 6],
        );
      },
    );
  }

  final walkingRoot = Platform.environment['AETRON_OXFORD_DATA'];
  test(
    'Walking cadence on paired Oxford observation windows',
    () async {
      final files =
          Directory('$walkingRoot/validation')
              .listSync()
              .whereType<File>()
              .where(
                (f) =>
                    f.uri.pathSegments.last.startsWith('user') &&
                    f.path.endsWith('.csv'),
              )
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(files, hasLength(12));
      final all = _WalkingScores();
      final paired = _WalkingScores();
      final records = <Map<String, Object>>[];
      for (final file in files) {
        final rows = _readOxford(file);
        final oak = await _replayOak(rows);
        final name = file.uri.pathSegments.last.split('_').take(2).join('_');
        final record = _WalkingScores();
        final hardwareObserved = rows.last.hw > rows.first.hw;
        final scores = [all, record, if (hardwareObserved) paired];
        final hwCalc = CadenceCalculatorService();
        var end = 0, start = 0, endOak = 0, startOak = 0;
        for (var us = 0; us <= rows.last.us; us += _second) {
          while (end + 1 < rows.length && rows[end + 1].us <= us) {
            end++;
          }
          final hwStock = hardwareObserved
              ? hwCalc.computeInstantCadence(
                  activeSteps: rows[end].hw - rows.first.hw,
                  timestamp: _date(us),
                )
              : null;
          if (us < _windowUs) continue;
          while (start + 1 < rows.length &&
              rows[start + 1].us <= us - _windowUs) {
            start++;
          }
          while (endOak + 1 < oak.live.length &&
              oak.live[endOak + 1].us <= us) {
            endOak++;
          }
          while (startOak + 1 < oak.live.length &&
              oak.live[startOak + 1].us <= us - _windowUs) {
            startOak++;
          }
          final ref = _spm(rows[end].ref - rows[start].ref, _windowUs);
          final oakCount = oak.live[endOak].count - oak.live[startOak].count;
          for (final score in scores) {
            score.addWindow(ref, {
              'oak_live': oak.live[endOak].cadence.toDouble(),
              'oak_fixed_count_rate': _spm(oakCount, _windowUs),
              if (hardwareObserved)
                'android_fixed_snapshot_rate': _spm(
                  rows[end].hw - rows[start].hw,
                  _windowUs,
                ),
              if (hwStock != null)
                'android_stock_on_1s_snapshots': hwStock.toDouble(),
            });
          }
        }
        final duration = rows.last.us;
        final ref = _spm(rows.last.ref - rows.first.ref, duration);
        for (final score in scores) {
          score.addTrial(ref, {
            'oak_whole_record': _spm(oak.finalCount, duration),
            if (hardwareObserved)
              'android_whole_record': _spm(
                rows.last.hw - rows.first.hw,
                duration,
              ),
          });
        }
        records.add({
          'group': name,
          'duration_us': duration,
          'reference_steps': rows.last.ref - rows.first.ref,
          'oak_steps': oak.finalCount,
          'android_steps': rows.last.hw - rows.first.hw,
          'android_count_observed': hardwareObserved,
          ...record.toJson(),
        });
      }
      expect(
        records.where((r) => r['android_count_observed'] == true),
        hasLength(6),
      );
      _write('WP10_WALKING_RESULT', {
        'all_walking_records': all.toJson(),
        'android_paired_records_only': paired.toJson(),
        'records': records,
      });
    },
    tags: 'external-data',
    skip: walkingRoot == null ? 'Requires AETRON_OXFORD_DATA' : false,
  );

  final runningRoot = Platform.environment['AETRON_XU_DATA'];
  test(
    'Running cadence arithmetic on prior constrained flat-running counts',
    () {
      final archived =
          jsonDecode(
                File(
                  'docs/research/wp08_results_20261201.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final input = (archived['frozen_manifest']['inputs'] as List).singleWhere(
        (item) => item['scope'] == 'constrained',
      );
      final files = Directory(
        runningRoot!,
      ).listSync().whereType<File>().toList();
      final errors = _Errors();
      final rows = <Map<String, Object>>[];
      for (final row in archived['rows'] as List) {
        final id = row['id'] as int;
        if (row['condition'] != 'constrained' || id < 11 || id > 15) continue;
        final file = files.singleWhere(
          (f) => f.uri.pathSegments.last.startsWith('${id}_'),
        );
        expect(
          sha256.convert(file.readAsBytesSync()).toString(),
          input['trial_source_sha256']['$id'],
        );
        final times = file
            .readAsLinesSync()
            .where((line) => line.trim().isNotEmpty)
            .map(
              (line) => double.parse(line.trim().split(RegExp(r'\s+')).first),
            );
        final duration = ((times.last - times.first) * _second).round();
        final truth = row['table5_truth_steps'] as int;
        final xu = row['inferred']['historical_mixed'] as int;
        final reference = _spm(truth, duration);
        final estimate = _spm(xu, duration);
        errors.add(reference, estimate);
        rows.add({
          'trial_id': id,
          'duration_us': duration,
          'reference_steps': truth,
          'xu_observer_steps': xu,
          'reference_steps_per_min_on_recorded_support': reference,
          'xu_observer_steps_per_min_on_same_support': estimate,
          'legacy_integer_time_average_spm':
              CadenceCalculatorService.computeAverageCadence(
                activeSteps: xu,
                activeMovingDurationSec: duration ~/ _second,
              ),
        });
      }
      expect(rows, hasLength(5));
      _write('WP10_RUNNING_RESULT', {
        'xu_observer_full_record_error_spm': errors.toJson(),
        'records': rows,
      });
    },
    tags: 'external-data',
    skip: runningRoot == null ? 'Requires AETRON_XU_DATA' : false,
  );
}

Future<List<int>> _nativeCounts(
  String activity,
  StepSensorSource source,
  List<(int, int)> fixture, {
  int? pauseAfter,
  int? resumeAfter,
}) async {
  final adapter = MockStepSensorAdapter();
  final service = StepTrackingService(adapter: adapter);
  try {
    await service.startTracking(activityType: activity);
    final counts = <int>[];
    for (final (index, (ts, count)) in fixture.indexed) {
      adapter.emitSample(rawSteps: count, timestamp: _date(ts), source: source);
      await Future<void>.delayed(Duration.zero);
      counts.add(service.currentActiveSteps);
      if (pauseAfter == index) service.pauseTracking(_date(ts));
      if (resumeAfter == index) service.resumeTracking(_date(ts));
    }
    return counts;
  } finally {
    service.dispose();
  }
}

typedef _OxfordRow = ({int us, double x, double y, double z, int ref, int hw});
typedef _OakUpdate = ({int us, int count, int cadence});

List<_OxfordRow> _readOxford(File file) {
  int? firstNs;
  return [
    for (final row in file.readAsLinesSync().where((row) => row.isNotEmpty))
      _parseOxford(row.split(','), (ns) {
        firstNs ??= ns;
        return (ns - firstNs!) ~/ 1000;
      }),
  ];
}

_OxfordRow _parseOxford(List<String> cells, int Function(int) relativeUs) => (
  us: relativeUs(int.parse(cells[0])),
  x: double.parse(cells[1]),
  y: double.parse(cells[2]),
  z: double.parse(cells[3]),
  ref: int.parse(cells[5]),
  hw: int.parse(cells[6]),
);

Future<({int finalCount, List<_OakUpdate> live})> _replayOak(
  List<_OxfordRow> rows,
) async {
  final raw = StreamController<AccelerometerEvent>(sync: true);
  final fallback = MockStepSensorAdapter();
  final oak = ResearchWalkingStepSensorAdapter(
    fallback: fallback,
    rawStream: () => raw.stream,
  );
  final service = StepTrackingService(adapter: fallback, researchAdapter: oak);
  final live = <_OakUpdate>[];
  final subscription = service.updateStream.listen((update) {
    final capture = update.capturedAt;
    if (capture == null || update.oakActivity != null) return;
    expect(update.source, StepSensorSource.forestOak);
    live.add((
      us: capture.difference(_origin).inMicroseconds,
      count: update.activeSessionSteps,
      cadence: update.currentCadenceSpm,
    ));
  });
  try {
    final startup = service.startTracking(
      activityType: 'walking',
      useResearchImu: true,
    );
    await Future<void>.delayed(Duration.zero);
    for (final row in rows) {
      raw.add(AccelerometerEvent(row.x, row.y, row.z, _date(row.us)));
    }
    await startup;
    await Future<void>.delayed(Duration.zero);
    expect(fallback.isStreaming, isFalse);
    expect(live.first.us, 0);
    final liveOnly = List<_OakUpdate>.of(live);
    await service.flushPendingWalkingSteps();
    return (finalCount: service.currentActiveSteps, live: liveOnly);
  } finally {
    await subscription.cancel();
    service.dispose();
    await raw.close();
  }
}

class _WalkingScores {
  final _windows = <String, _Errors>{};
  final _trials = <String, _Errors>{};

  void addWindow(double ref, Map<String, double> estimates) =>
      _add(_windows, ref, estimates);
  void addTrial(double ref, Map<String, double> estimates) =>
      _add(_trials, ref, estimates);

  void _add(
    Map<String, _Errors> group,
    double ref,
    Map<String, double> estimates,
  ) {
    for (final entry in estimates.entries) {
      group.putIfAbsent(entry.key, _Errors.new).add(ref, entry.value);
    }
  }

  Map<String, Object> toJson() => {
    'window_errors_spm': _map(_windows),
    'whole_record_errors_spm': _map(_trials),
  };

  Map<String, Object> _map(Map<String, _Errors> entries) => {
    for (final entry in entries.entries) entry.key: entry.value.toJson(),
  };
}

class _Errors {
  final _values = <double>[];

  var _zerosWhenReferencePositive = 0;
  var _ratesAboveStockCap = 0;

  void add(double reference, double estimate) {
    _values.add(estimate - reference);
    if (reference > 0 && estimate == 0) _zerosWhenReferencePositive++;
    if (estimate > CadenceCalculatorService.kMaxCadenceSpm) {
      _ratesAboveStockCap++;
    }
  }

  Map<String, num> toJson() {
    final absolute = _values.map((error) => error.abs()).toList()..sort();
    final n = _values.length;
    return {
      'n': n,
      'mae': absolute.reduce((a, b) => a + b) / n,
      'bias': _values.reduce((a, b) => a + b) / n,
      'p95_abs': absolute[(0.95 * n).ceil() - 1],
      'max_abs': absolute.last,
      'zeros_when_reference_positive': _zerosWhenReferencePositive,
      'rates_above_stock_cap': _ratesAboveStockCap,
    };
  }
}

DateTime _date(int us) => _origin.add(Duration(microseconds: us));
double _spm(int steps, int elapsedUs) => steps * 60.0 * _second / elapsedUs;

void _write(String variable, Map<String, Object> result) {
  final path = Platform.environment[variable];
  if (path != null) {
    File(path).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(result)}\n',
    );
  }
}
