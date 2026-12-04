import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  final path = Platform.environment['AETRON_OAK_FIXTURE'];
  test(
    'Replay the app detector and author reference on identical recordings',
    () async {
      final results = <Map<String, Object>>[];
      await for (final line in File(
        path!,
      ).openRead().transform(utf8.decoder).transform(const LineSplitter())) {
        final row = jsonDecode(line) as Map<String, dynamic>;
        final detector = ForestOakStepDetector();
        final oxford = OxfordReferenceStepDetector();
        final raw = StreamController<AccelerometerEvent>(sync: true);
        final fallback = MockStepSensorAdapter();
        final adapter = ResearchWalkingStepSensorAdapter(
          fallback: fallback,
          rawStream: () => raw.stream,
        );
        StepSensorSample? finalSample;
        final subscription = adapter.sampleStream.listen(
          (sample) => finalSample = sample,
        );
        final startup = adapter.startStream();
        await Future<void>.delayed(Duration.zero);
        final origin = DateTime.utc(2026);
        var steps = 0;
        var oxfordSteps = 0;
        for (final sample in row['samples'] as List) {
          final values = (sample as List).cast<num>();
          final time = values[0].toInt();
          final x = values[1].toDouble();
          final y = values[2].toDouble();
          final z = values[3].toDouble();
          steps += detector.addSample(time, x, y, z);
          oxfordSteps += oxford.addSample(time * 1000, x, y, z);
          raw.add(
            AccelerometerEvent(
              x,
              y,
              z,
              origin.add(Duration(microseconds: time)),
            ),
          );
        }
        await startup;
        steps += detector.finishBout();
        adapter.flushWalkingBout();
        final sensorSteps = finalSample!.rawSteps;
        final usedFallback = fallback.isStreaming;
        await adapter.stopStream();
        await subscription.cancel();
        await raw.close();
        adapter.dispose();
        fallback.dispose();
        results.add({
          'dataset': row['dataset'] as String,
          'name': row['name'] as String,
          'truth': row['truth'] as int,
          'author': row['author'] as int,
          'aetron': steps,
          'adapter': sensorSteps,
          'oxford': oxfordSteps,
          'fallback': usedFallback,
        });
        expect(
          (steps - (row['author'] as int)).abs(),
          lessThanOrEqualTo(1),
          reason: row['name'] as String,
        );
      }
      final output = Platform.environment['AETRON_OAK_RESULT'];
      if (output != null) File(output).writeAsStringSync(jsonEncode(results));
      expect(results.where((row) => row['dataset'] == 'shake'), hasLength(290));
      expect(results.where((row) => row['dataset'] == 'oxford'), hasLength(12));
      expect(
        results.where((row) => row['dataset'] == 'cambridge'),
        hasLength(117),
      );
      final pedeval = results.where((row) => row['dataset'] == 'pedeval');
      if (pedeval.isNotEmpty) expect(pedeval, hasLength(90));
      expect(results.every((row) => row['fallback'] == false), isTrue);
    },
    skip: path == null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
