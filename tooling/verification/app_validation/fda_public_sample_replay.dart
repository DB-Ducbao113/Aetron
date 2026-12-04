// Label-blind, finite-segment host replay using the pinned stock Oak detector.
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';

Map<String, Object> replay(Map<String, dynamic> input) {
  if (input.length != 2 ||
      input['id'] is! String ||
      input['samples'] is! List) {
    throw const FormatException('Expected only id and acceleration samples');
  }
  final detector = ForestOakStepDetector();
  int? previous;
  for (final row in input['samples'] as List) {
    final [int capture, num x, num y, num z] = row as List;
    if ((previous == null && capture != 0) ||
        (previous != null &&
            (capture <= previous || capture - previous > 20000)) ||
        capture >= 10000000 ||
        !x.isFinite ||
        !y.isFinite ||
        !z.isFinite) {
      throw const FormatException('Invalid finite-pass observation');
    }
    previous = capture;
    if (detector.addSample(capture, x.toDouble(), y.toDouble(), z.toDouble()) !=
        0) {
      throw const FormatException('Unexpected live count during finite pass');
    }
  }
  final end = previous;
  if (end == null || end <= 2900000 || end % 1000000 <= 900000) {
    throw const FormatException(
      'Capture must bracket the final Oak grid point',
    );
  }
  return {
    'id': input['id'] as String,
    'observed_end_us': end,
    'steps': detector.finishBout(),
  };
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage: fda_public_sample_replay.dart OBSERVATIONS OUTPUT');
    exitCode = 64;
    return;
  }
  final output = File(args.last).openWrite();
  final ids = <Object>{};
  try {
    await for (final line in File(
      args.first,
    ).openRead().transform(utf8.decoder).transform(const LineSplitter())) {
      final result = replay(jsonDecode(line) as Map<String, dynamic>);
      if (!ids.add(result['id']!)) {
        throw const FormatException('Duplicate finite-pass id');
      }
      output.writeln(jsonEncode(result));
    }
  } finally {
    await output.close();
  }
}
