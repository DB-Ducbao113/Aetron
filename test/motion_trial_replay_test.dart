import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/dev/motion_trial_replay.dart';
import 'helpers/motion_audit/replay.dart';
import 'motion_gate_refinement_test.dart' show evaluationPolicy;

Map<String, dynamic> header() => {
  'schema': 'aetron_motion_trial_v1',
  'trial_id': 'software_control',
  'started_at_us': originUs,
  'activity': 'walking',
  'experimental_policy': evaluationPolicy().toJson(),
};

Map<String, dynamic> native(
  int capture,
  int receipt,
  int total,
  double? meters,
  int? distanceStart,
) => {
  'type': 'native_update',
  'receipt_us': originUs + receipt,
  'capture_us': originUs + capture,
  'timestamp_us': originUs + capture,
  'source': 'iosCoreMotion',
  'active_steps': total,
  'total_steps': total,
  'delta_steps': 0,
  'cadence_spm': 120,
  'average_cadence_spm': 120,
  'cadence_available': true,
  'paused': false,
  'distance_delta_m': meters,
  'distance_start_us': distanceStart == null ? null : originUs + distanceStart,
};

void main() {
  test('developer replay matches existing audit accounting for 17 traces', () {
    for (final trace in syntheticTraces()) {
      final h = header()..['activity'] = trace.activity;
      final runner = MotionTrialReplay(h);
      runner.add(native(0, 0, 0, null, null));
      var sample = 0, count = 0, previous = 0;
      Map<String, Object?>? output;
      for (final batch in trace.batches) {
        while (sample < trace.samples.length &&
            trace.samples[sample].us <= batch.receiptUs) {
          final s = trace.samples[sample++];
          runner.add({
            'type': 'imu',
            'receipt_us': originUs + s.us,
            'capture_us': originUs + s.us,
            'kind': s.kind.name,
            'x': s.x,
            'y': s.y,
            'z': s.z,
          });
        }
        count += batch.steps;
        output = runner.add(
          native(
            batch.captureUs,
            batch.receiptUs,
            count,
            batch.meters,
            previous,
          ),
        );
        previous = batch.captureUs;
      }
      output = runner.add({
        'type': 'stop',
        'receipt_us': originUs + trace.batches.last.receiptUs,
      });
      // This tool deliberately records GPS as context rather than fabricating
      // full-interval stationary/movement evidence from a single fix.
      if (trace.stationaryGps) continue;
      for (final name in ['native_only', 'production', 'refined']) {
        final expected = replay(
          trace,
          name == 'native_only' ? Ablation.nativeOnly : Ablation.allSensors,
          experimentalPolicy: name == 'refined' ? evaluationPolicy() : null,
        );
        final actual = output[name] as Map;
        for (final key in [
          'accepted_steps',
          'rejected_steps',
          'uncertain_steps',
        ]) {
          expect(
            actual[key],
            expected[key],
            reason: '${trace.name}/$name/$key',
          );
        }
        expect(
          actual['authoritative_credited_m'],
          closeTo(expected['total_credited_m'] as double, 1e-12),
          reason: '${trace.name}/$name/distance',
        );
      }
    }
  });

  test(
    'labels and raw context cannot affect policy input or missing evidence',
    () {
      final a = MotionTrialReplay(header()), b = MotionTrialReplay(header());
      for (final runner in [a, b]) {
        runner.add(native(0, 0, 0, null, null));
      }
      a.add({
        'type': 'annotation',
        'receipt_us': originUs + 1000000,
        'manual_cumulative_steps': 999,
        'independent_from_policy': true,
      });
      a.add({
        'type': 'gps',
        'receipt_us': originUs + 1000000,
        'speed_m_s': 100,
      });
      final event = native(7000000, 9000000, 12, 8.4, 0);
      final before = jsonEncode(event);
      final first = a.add(event), second = b.add(event);
      expect(first, second);
      expect(jsonEncode(event), before);
      expect((first['refined'] as Map)['accepted_steps'], 0);
      expect((first['refined'] as Map)['authoritative_credited_m'], 0);
      expect((first['refined'] as Map)['uncertain_steps'], 12);
      final production = first['production'] as Map;
      // Owner 2026-12-15: production trusts native counts without IMU.
      expect(production['accepted_steps'], 12);
      expect(production['uncertain_steps'], 0);
      expect(production['authoritative_credited_m'], 8.4);
      final stopped = a.add({
        'type': 'stop',
        'receipt_us': originUs + 10000000,
      });
      expect((stopped['production'] as Map)['authoritative_credited_m'], 8.4);
    },
  );

  final path = Platform.environment['AETRON_MOTION_TRIAL_INPUT'];
  if (path != null) {
    test(
      'replay recorded JSONL in original receipt order through all policies',
      () async {
        MotionTrialReplay? runner;
        int? lastSequence;
        var sawStop = false, inputs = 0, annotations = 0;
        final outputPath = Platform.environment['AETRON_MOTION_TRIAL_OUTPUT'];
        final output = outputPath == null ? null : File(outputPath).openWrite();
        try {
          await for (final line
              in File(path)
                  .openRead()
                  .transform(utf8.decoder)
                  .transform(const LineSplitter())) {
            if (line.trim().isEmpty) continue;
            final event = jsonDecode(line) as Map<String, dynamic>;
            if (event['type'] == 'policy_output') continue;
            final seq = event['seq'] as int;
            expect(
              seq,
              (lastSequence ?? -1) + 1,
              reason: 'Missing/reordered observation',
            );
            lastSequence = seq;
            if (event['type'] == 'header') {
              expect(runner, isNull);
              expect(event['schema'], 'aetron_motion_trial_v1');
              runner = MotionTrialReplay(event);
              output?.writeln(jsonEncode(event));
              continue;
            }
            expect(runner, isNotNull);
            if (event['type'] == 'annotation') annotations++;
            if (event['type'] == 'stop') sawStop = true;
            inputs++;
            final result = runner!.add(event);
            if (['native_update', 'tick', 'stop'].contains(event['type'])) {
              output?.writeln(
                jsonEncode({'input_seq': seq, 'policies': result}),
              );
            }
          }
          expect(runner, isNotNull);
          expect(
            sawStop,
            isTrue,
            reason: 'Trial is incomplete: no stop marker',
          );
          // Missing manual counts remain explicit; never infer reference labels.
          output?.writeln(
            jsonEncode({'inputs': inputs, 'manual_annotations': annotations}),
          );
        } finally {
          await output?.flush();
          await output?.close();
        }
      },
    );
  }
}
