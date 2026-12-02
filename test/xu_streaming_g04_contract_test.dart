import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/benchmark/xu_fixed_table_stream.dart';

void main() {
  final enabled = Platform.environment['AETRON_XU_STREAMING_G04'] == 'true';
  const tick = XuFixedTableStream.periodUs;

  test(
    'paired seed-42 stationary control reports counts and demands zero fixed emissions',
    () {
      final random = math.Random(42);
      final candidate = XuFixedTableStream();
      final stock = XuRunningStepDetector.legacyReplay();
      var baseline = 0, fixed = 0;
      for (var i = 0; i < 3000; i++) {
        final u1 = random.nextDouble().clamp(1e-7, 1.0);
        final u2 = random.nextDouble();
        final z =
            9.80665 +
            .05 * math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
        baseline += stock.addSample(i * tick, 0, 0, z).length;
        fixed += candidate.addSample(i * tick, 0, 0, z).length;
      }
      stdout.writeln('Stationary control counts: stock=$baseline fixed=$fixed');
      expect(fixed, 0);
    },
    skip: !enabled,
  );

  test(
    'duplicate, reset, gap and terminal frontier preserve capture order',
    () {
      final candidate = XuFixedTableStream();
      final fresh = XuFixedTableStream();
      final events = <int>[];
      final delivered = <int>{};
      const samples = 400;
      for (var i = 0; i < samples; i++) {
        final time = i * tick;
        final z = 9.80665 + 3.2 * math.sin(4 * math.pi * time / 1000000);
        final next = candidate.addSample(time, 0, 0, z);
        for (final capture in next) {
          expect(capture, lessThanOrEqualTo(time));
          expect(delivered.add(capture), isTrue);
          if (events.isNotEmpty) expect(capture, greaterThan(events.last));
          events.add(capture);
        }
        expect(candidate.addSample(time, 0, 0, z), isEmpty);
        expect(candidate.addSample(time - 1, 0, 0, z), isEmpty);
      }
      expect(events, isNotEmpty);
      // Existing policy has no terminal drain. Silence cannot publish a step.
      // Reset and a new capture epoch must match a fresh instance exactly.
      candidate.reset();
      const restart = samples * tick + 1000000;
      for (var i = 0; i < samples; i++) {
        final time = restart + i * tick;
        final z = 9.80665 + 3.2 * math.sin(4 * math.pi * i * tick / 1000000);
        expect(
          candidate.addSample(time, 0, 0, z),
          fresh.addSample(time, 0, 0, z),
        );
      }
      expect(
        candidate.addSample(restart + (samples + 100) * tick, 0, 0, 10),
        isEmpty,
      );
      expect(
        candidate.addSample(restart + (samples + 101) * tick, 0, 0, double.nan),
        isEmpty,
      );
    },
    skip: !enabled,
  );
}
