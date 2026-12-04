// Label-blind host replay of the selected Forest Oak detector.
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';

const _boutUs = 10000000;
const _lastGridSampleUs = 9900000;

Map<String, Object?> replay(Map<String, dynamic> observation) {
  if (observation.length != 2 ||
      observation['id'] is! String ||
      observation['samples'] is! List) {
    throw const FormatException('Expected only id and observation samples');
  }
  final detector = ForestOakStepDetector();
  final bouts = <Map<String, Object>>[];
  Map<String, Object>? pending;
  int? previous;
  var start = 0;
  for (final row in observation['samples'] as List) {
    final [int capture, num x, num y, num z] = row as List;
    if (capture < 0 ||
        (previous != null && capture <= previous) ||
        !x.isFinite ||
        !y.isFinite ||
        !z.isFinite) {
      throw const FormatException('Invalid capture time or acceleration');
    }
    if (previous == null || capture - previous > OxfordStepDetector.maxGapUs) {
      detector.reset();
      pending = null;
      start = capture;
    }
    previous = capture;
    final steps = detector.addSample(
      capture,
      x.toDouble(),
      y.toDouble(),
      z.toDouble(),
    );
    if (pending == null && capture > start + _lastGridSampleUs) {
      pending = {
        'start_us': start,
        'end_us': start + _boutUs,
        'steps': steps,
        'moving_seconds': [
          for (final interval in detector.movingIntervals) interval.startUs,
        ],
        'estimate_capture_us': capture,
      };
    }
    if (pending != null && capture >= start + _boutUs) {
      bouts.add(pending);
      pending = null;
      start += _boutUs;
    }
  }
  return {'id': observation['id'], 'bouts': bouts};
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Usage: independent_oak_replay.dart OBSERVATIONS OUTPUT');
    exitCode = 64;
    return;
  }
  final output = File(args.last).openWrite();
  final ids = <String>{};
  try {
    await for (final line in File(
      args.first,
    ).openRead().transform(utf8.decoder).transform(const LineSplitter())) {
      final result = replay(jsonDecode(line) as Map<String, dynamic>);
      if (!ids.add(result['id']! as String)) {
        throw const FormatException('Duplicate observation id');
      }
      output.writeln(jsonEncode(result));
    }
  } finally {
    await output.close();
  }
}
