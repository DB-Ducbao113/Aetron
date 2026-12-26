import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

import 'helpers/motion_audit/replay.dart';
import 'motion_validation_test.dart' as original;

Map<String, String> iodProbe() {
  String classify(bool varying) {
    final classifier = RuleBasedEnvironmentClassifier();
    ClassifierEvent? event;
    for (var second = 0; second < 10; second++) {
      event = classifier.classify(
        IodSensorSnapshot(
          timestamp: at(second * 1000000),
          hasImuData: true,
          magneticMagnitudeMean: varying ? (second.isEven ? 40 : 60) : 45,
          hasGpsFix: true,
          horizontalAccuracy: 5,
          gpsFixAgeSeconds: 0,
        ),
      );
    }
    return event!.environment.name;
  }

  return {
    'flat_field_good_gps': classify(false),
    'varying_field_good_gps': classify(true),
  };
}

// Owner 2026-12-15: production trusts native detections regardless of IMU rhythm.
void main() {
  final traces = syntheticTraces();
  test(
    'A/B/C/D use identical immutable inputs and real gate/distance components',
    () {
      final rows = <Map<String, Object?>>[];
      for (final trace in traces) {
        final before = jsonEncode(trace.toJson());
        final variants = [
          for (final variant in Ablation.values) replay(trace, variant),
        ];
        expect(jsonEncode(trace.toJson()), before);
        final c = Map.of(variants[2])
          ..remove('variant')
          ..remove('magnetic_variance_ut2');
        final d = Map.of(variants[3])
          ..remove('variant')
          ..remove('magnetic_variance_ut2');
        expect(
          d,
          c,
          reason: '${trace.name}: adding magnetometer changes diagnostics only',
        );
        rows.add({'trace': trace.name, 'results': variants});
      }
      final path = Platform.environment['AETRON_MOTION_ABLATION_OUTPUT'];
      if (path != null) {
        // Times measure CPU replay only. Actual sensor acquisition and delivery,
        // battery use and physical ground truth are absent from this experiment.
        final timing = <String, Map<String, Object?>>{};
        const repeats = 101;
        for (final trace in traces) {
          final us = {for (final variant in Ablation.values) variant: <int>[]};
          var checksum = 0;
          for (var n = -20; n < repeats; n++) {
            for (var v = 0; v < 4; v++) {
              final variant = Ablation.values[(v + n.abs()) % 4];
              final watch = Stopwatch()..start();
              final result = replay(trace, variant);
              watch.stop();
              checksum += result['accepted_steps'] as int;
              if (n >= 0) us[variant]!.add(watch.elapsedMicroseconds);
            }
          }
          final stats = <String, Object?>{};
          for (final variant in Ablation.values) {
            final times = us[variant]!..sort();
            stats[variant.id] = {'median_us': times[50], 'p95_us': times[95]};
          }
          stats['checksum'] = checksum;
          timing[trace.name] = stats;
        }
        File(path).parent.createSync(recursive: true);
        final report = <String, Object?>{
          'implementation_commit': '759781f982daab40d2cbdbc60d5ae122b29e0315',
          'provenance': 'synthetic_only',
          'recorded_device_observations': 0,
          'warmup_replays_per_variant_per_trace': 20,
          'timed_replays_per_variant_per_trace': repeats,
          'method':
              'Fixed scene/GPS/source; real gate, native authority, ledger. No native hardware detector is run.',
          'rows': rows,
          'cpu_replay_timing': timing,
          'indirect_iod_probe': iodProbe(),
          'host_runtime': Platform.version,
          'os': Platform.operatingSystem,
          'timing_scope':
              'Desktop Flutter test JIT, fresh replay objects and common native-authority/ledger path. Sensor I/O, OS step detection and battery excluded.',
        };
        File(path).writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(report)}\n',
        );
        File('$path.raw.json.gz').writeAsBytesSync(
          gzip.encode(
            utf8.encode(
              jsonEncode({
                'provenance': 'synthetic_only',
                'origin_epoch_us': originUs,
                'traces': traces.map((t) => t.toJson()).toList(),
              }),
            ),
          ),
        );
      }
    },
  );

  test(
    'B/C/D trust the same plausible native counts without a rhythm veto',
    () {
      final trace = traces.first;
      final b = replay(trace, Ablation.accelerometer);
      final d = replay(trace, Ablation.allSensors);
      expect(b['false_confirmed_steps'], 12);
      expect(b['uncertain_steps'], 0);
      expect(b['false_retained_steps'], 12);
      expect(b['false_credited_m'], closeTo(8.4, 1e-12));
      expect(d['false_confirmed_steps'], 12);
      expect(d['false_retained_steps'], 12);
      expect(d['false_credited_m'], closeTo(8.4, 1e-12));
    },
  );

  test(
    'the original 12/12 shaking fixture remains accepted with all sensors',
    () {
      final raw = original.observations('gait', 1.8);
      final trace = Trace(
        'original_12_of_12',
        [
          for (final s in raw)
            RawImu(
              s.kind,
              s.timestamp.microsecondsSinceEpoch - originUs,
              s.magnitude,
              0,
              0,
            ),
        ],
        [const NativeBatch(7000000, 7000000, 12, 8.4, genuine: false)],
      );
      final result = replay(trace, Ablation.allSensors);
      expect(result['false_confirmed_steps'], 12);
      expect(result['false_credited_m'], closeTo(8.4, 1e-12));
      expect(result['magnetic_variance_ut2'], 0);
    },
  );

  test(
    'the field feature changes while every motion decision stays unchanged',
    () {
      final flat = replay(traces[1], Ablation.allSensors);
      final varying = replay(traces[2], Ablation.allSensors);
      expect(flat['magnetic_variance_ut2'], 0);
      expect(varying['magnetic_variance_ut2'] as double, greaterThan(0));
      flat.remove('magnetic_variance_ut2');
      varying.remove('magnetic_variance_ut2');
      expect(varying, flat);
    },
  );

  test(
    'one-second native delivery immediately credits every plausible packet',
    () {
      const expected = {
        'streaming_slow_walking': (input: 4, accepted: 4, meters: 2.8),
        'streaming_normal_walking': (input: 12, accepted: 12, meters: 8.4),
        'streaming_running': (input: 21, accepted: 21, meters: 14.7),
      };
      for (final trace in traces.where(
        (t) => t.name.startsWith('streaming_'),
      )) {
        final result = replay(trace, Ablation.allSensors);
        final counts = expected[trace.name]!;
        expect(
          result['first_accept_receipt_s'],
          trace.batches.firstWhere((b) => b.steps > 0).receiptUs / 1000000,
        );
        expect(result['genuine_input_steps'], counts.input);
        expect(result['genuine_confirmed_steps'], counts.accepted);
        expect(result['genuine_retained_steps'], counts.accepted);
        expect(result['uncertain_steps'], counts.input - counts.accepted);
        expect(result['retained_retention'], counts.accepted / counts.input);
        // Every valid native packet credits its own original capture span.
        expect(result['genuine_credited_m'], closeTo(counts.meters, 1e-12));
      }
    },
  );

  test(
    'magnetometer affects the separate IOD scene policy, not the gate feature branch',
    () {
      expect(iodProbe(), {
        'flat_field_good_gps': 'outdoor',
        'varying_field_good_gps': 'detecting',
      });
    },
  );

  test('archived raw synthetic observations match the experiment inputs', () {
    final archive = File(
      'test/fixtures/motion_gate_audit/ablation.json.raw.json.gz',
    );
    final input =
        jsonDecode(utf8.decode(gzip.decode(archive.readAsBytesSync()))) as Map;
    expect(input['provenance'], 'synthetic_only');
    expect(input['origin_epoch_us'], originUs);
    expect(
      jsonDifference(input['traces'], traces.map((t) => t.toJson()).toList()),
      isNull,
    );
  });

  test(
    'gyro-only or missing IMU does not veto valid native hardware counts',
    () {
      for (final retained in [
        <MotionSensorKind>{},
        {MotionSensorKind.rotation},
        {MotionSensorKind.magneticField},
      ]) {
        final raw = traces[8];
        final trace = Trace(
          'missing_sensors',
          raw.samples.where((s) => retained.contains(s.kind)).toList(),
          raw.batches,
        );
        final result = replay(trace, Ablation.allSensors);
        expect(result['uncertain_steps'], 0);
        expect(result['accepted_steps'], 12);
        expect(result['genuine_retained_steps'], 12);
        expect(result['genuine_credited_m'], closeTo(8.4, 1e-12));
      }
    },
  );
}
