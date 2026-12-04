@Tags(['external-data'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/iod/public_iod_replay.dart';

void main() {
  test(
    'Public IOD metrics include warm-up abstentions in recall and accuracy',
    () {
      final scores = BinaryIodScores();
      scores.record(IndoorOutdoorState.indoor, IndoorOutdoorState.indoor);
      scores.record(IndoorOutdoorState.indoor, IndoorOutdoorState.unknown);
      scores.record(IndoorOutdoorState.outdoor, IndoorOutdoorState.outdoor);
      scores.record(IndoorOutdoorState.outdoor, IndoorOutdoorState.indoor);

      expect(scores.toJson(), containsPair('coverage', 0.75));
      expect(scores.toJson(), containsPair('accuracy', 0.5));
      expect(scores.toJson(), containsPair('indoor_recall', 0.5));
      expect(scores.toJson(), containsPair('outdoor_recall', 0.5));
      expect(scores.macroF1, closeTo(7 / 12, 1e-12));
    },
  );

  final datasets = <String, String?>{
    'ciod': Platform.environment['AETRON_CIOD_CSV'],
    'har_pmd': Platform.environment['AETRON_HAR_PMD_EPOCHS'],
    'advio': Platform.environment['AETRON_ADVIO_EPOCHS'],
  };

  for (final entry in datasets.entries) {
    test(
      'Public IOD replay on ${entry.key}',
      () async {
        final source = File(entry.value!);
        final report = await evaluatePublicIod(entry.key, source);
        final output = Directory(
          Platform.environment['AETRON_IOD_REPORT_DIR'] ??
              'tooling/benchmark/results/iod_public_replay',
        );
        await output.create(recursive: true);
        final temp = await output.createTemp('.iod-');
        try {
          final tempFile = File('${temp.path}/${entry.key}.json');
          await tempFile.writeAsString(
            '${const JsonEncoder.withIndent('  ').convert(report)}\n',
            flush: true,
          );
          final reportFile = await tempFile.rename(
            '${output.path}/${entry.key}.json',
          );
          stdout.writeln('IOD benchmark report: ${reportFile.path}');
        } finally {
          await temp.delete(recursive: true);
        }
      },
      skip: entry.value == null ? 'See the public IOD replay protocol.' : false,
      timeout: const Timeout(Duration(minutes: 30)),
    );
  }
}
