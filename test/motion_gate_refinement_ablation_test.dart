import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'helpers/motion_audit/replay.dart';
import 'motion_gate_refinement_test.dart' show evaluationPolicy;

void main() {
  final traces = syntheticTraces();
  final controls = [
    for (final varying in [false, true])
      Trace(
        'magnetic_rotation_conflict_${varying ? "varying" : "quiet"}',
        signals(
          'rotating_walk',
          seconds: 4,
          varyingField: varying,
        ).where((s) => s.us <= 3500000).toList(),
        [const NativeBatch(3500000, 3500000, 6, 4.2, genuine: true)],
      ),
    Trace(
      'missing_sensors',
      [],
      traces.firstWhere((t) => t.name == 'normal_walking').batches,
    ),
  ];
  Map<String, Object?> run(Trace trace, int variant) {
    final result = replay(
      trace,
      variant == 0 ? Ablation.nativeOnly : Ablation.allSensors,
      experimentalPolicy: variant < 2
          ? null
          : evaluationPolicy(magnetic: variant == 3),
    );
    result['variant'] = ['A', 'B', 'C', 'D'][variant];
    return result;
  }

  test('paired native/current/refined ablation preserves all 17 raw traces', () {
    final archive =
        jsonDecode(
              utf8.decode(
                gzip.decode(
                  File(
                    'test/fixtures/motion_gate_audit/ablation.json.raw.json.gz',
                  ).readAsBytesSync(),
                ),
              ),
            )
            as Map;
    expect(archive['traces'], traces.map((t) => t.toJson()).toList());
    final rows = <Map<String, Object?>>[];
    final baseline =
        jsonDecode(
              utf8.decode(
                gzip.decode(
                  File(
                    'test/fixtures/motion_gate_refinement/comparison.json.gz',
                  ).readAsBytesSync(),
                ),
              ),
            )
            as Map;
    for (final trace in traces) {
      final before = jsonEncode(trace.toJson());
      final results = [for (var i = 0; i < 4; i++) run(trace, i)];
      final old =
          (baseline['rows'] as List).singleWhere(
                (r) => r['trace'] == trace.name,
              )['results']
              as List;
      for (var i = 0; i < 4; i++) {
        for (final metric in [
          'genuine_confirmed_steps',
          'genuine_retained_steps',
          'genuine_credited_m',
          'false_confirmed_steps',
          'false_credited_m',
          'accepted_steps',
          'uncertain_steps',
          'rejected_steps',
        ]) {
          final correctedRamp =
              i >= 2 && trace.name == 'monotonic_non_gait_ramp';
          final stationaryConflict =
              i == 1 && trace.name == 'rhythmic_shaking_stationary_gps';
          final heldStartup = i == 1 && trace.name.startsWith('streaming_');
          final confirmed = old[i]['genuine_confirmed_steps'] as int;
          var expected = old[i][metric];
          if (correctedRamp) {
            expected =
                (metric == 'rejected_steps' && i == 3) ||
                    (metric == 'uncertain_steps' && i == 2)
                ? 12
                : 0;
          }
          if (stationaryConflict) {
            expected = metric == 'uncertain_steps' ? 12 : 0;
          } else if (heldStartup && metric == 'genuine_retained_steps') {
            expected = confirmed;
          } else if (heldStartup && metric == 'genuine_credited_m') {
            // First accepted packet re-establishes distance authority.
            final anchor = trace.batches.firstWhere(
              (b) =>
                  b.captureUs >=
                  StepMotionGate.kActiveBoutTimeout.inMicroseconds,
            );
            expected = (confirmed - anchor.steps) * .7;
          }
          expect(
            results[i][metric],
            metric.endsWith('_credited_m')
                ? closeTo((expected as num).toDouble(), 1e-9)
                : expected,
            reason: '${trace.name}/$i/$metric',
          );
        }
      }
      expect(jsonEncode(trace.toJson()), before);
      rows.add({'trace': trace.name, 'results': results});
    }
    final path = Platform.environment['AETRON_MOTION_REFINEMENT_OUTPUT'];
    if (path != null) {
      final timings = <String, Object?>{};
      for (final trace in traces) {
        final times = List.generate(4, (_) => <int>[]);
        var checksum = 0;
        for (var n = -20; n < 101; n++) {
          for (var j = 0; j < 4; j++) {
            final v = (j + n.abs()) % 4;
            final watch = Stopwatch()..start();
            final result = run(trace, v);
            watch.stop();
            checksum += result['accepted_steps'] as int;
            if (n >= 0) times[v].add(watch.elapsedMicroseconds);
          }
        }
        timings[trace.name] = {
          for (var v = 0; v < 4; v++)
            ['A', 'B', 'C', 'D'][v]: {
              'median_us': (times[v]..sort())[50],
              'p95_us': times[v][95],
              'sorted_samples_us': times[v],
            },
          'checksum': checksum,
        };
      }
      final controlledRows = [
        for (final trace in controls)
          {
            'trace': trace.name,
            'results': [for (var v = 0; v < 4; v++) run(trace, v)],
          },
      ];
      final output = {
        'provenance': 'synthetic_only',
        'production_fallback': '759781f9',
        'raw_archive':
            '5a5e8fc4:test/fixtures/motion_gate_audit/ablation.json.raw.json.gz',
        'evaluation_policy': evaluationPolicy().toJson(),
        'rows': rows,
        'controlled_rows': controlledRows,
        'cpu_replay_timing': timings,
        'warmup_replays': 20,
        'timed_replays': 101,
        'runtime': Platform.version,
        'recorded_phone_trials': 0,
      };
      File(path).parent.createSync(recursive: true);
      File(path).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(output)}\n',
      );
      File('$path.controls.raw.json.gz').writeAsBytesSync(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'provenance': 'synthetic_only',
              'traces': controls.map((t) => t.toJson()).toList(),
            }),
          ),
        ),
      );
    }
  });
  test('production holds stationary rhythmic conflict without credit', () {
    final trace = traces.singleWhere(
      (trace) => trace.name == 'rhythmic_shaking_stationary_gps',
    );
    final result = run(trace, 1);
    expect(result['accepted_steps'], 0);
    expect(result['uncertain_steps'], 12);
    expect(result['false_retained_steps'], 0);
    expect(result['false_credited_m'], 0.0);
    expect(result['total_credited_m'], 0.0);
  });
  test(
    'magnetic controls retain identical acceleration, rotation and native reports',
    () {
      final quiet = controls[0], varying = controls[1];
      List<List<Object>> withoutField(Trace t) => t.samples
          .where((s) => s.kind.name != 'magneticField')
          .map((s) => s.toJson())
          .toList();
      expect(withoutField(quiet), withoutField(varying));
      expect(
        quiet.batches.map((b) => b.toJson()),
        varying.batches.map((b) => b.toJson()),
      );
      expect(run(quiet, 2)['uncertain_steps'], 6);
      expect(run(varying, 2)['uncertain_steps'], 6);
      expect(run(quiet, 3)['uncertain_steps'], 6);
      expect(run(quiet, 3)['genuine_credited_m'], 0);
      expect(run(varying, 3)['genuine_confirmed_steps'], 6);
      expect(run(varying, 3)['genuine_credited_m'], 4.2);
    },
  );
  test(
    'experimental startup retains confirmed steps and never credits unresolved distance',
    () {
      for (final trace in traces.where(
        (t) => t.name.startsWith('streaming_'),
      )) {
        final result = run(trace, 3);
        expect(result['confirmed_retention'], 1);
        expect(result['uncertain_steps'], 0);
        expect(
          result['genuine_credited_m'] as double,
          closeTo((result['genuine_input_steps'] as int) * .7, 1e-9),
        );
      }
      final missing = Trace('missing_sensors', [], traces[8].batches);
      expect(run(missing, 1)['genuine_credited_m'], 0);
      expect(run(missing, 1)['genuine_retained_steps'], 0);
      expect(run(missing, 1)['uncertain_steps'], 12);
      expect(run(missing, 3)['genuine_credited_m'], 0);
      expect(run(missing, 3)['uncertain_steps'], 12);
    },
  );
  test(
    'rotation, treadmill and matched rhythmic shaking are not forcibly rejected',
    () {
      for (final name in [
        'slow_walking',
        'running',
        'treadmill',
        'walking_rotating_phone',
      ]) {
        final trace = traces.firstWhere((t) => t.name == name);
        expect(run(trace, 3)['confirmed_retention'], 1, reason: name);
      }
      final shake = traces.firstWhere(
        (t) => t.name == 'rhythmic_shaking_flat_field',
      );
      expect(run(shake, 3)['false_confirmed_steps'], 12);
    },
  );
}
