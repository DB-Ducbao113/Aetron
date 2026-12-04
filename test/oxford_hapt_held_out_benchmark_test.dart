import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:flutter_test/flutter_test.dart';

final _spaces = RegExp(r'\s+');
const _sampleRate = 50;
const _gravity = 9.80665;

void main() {
  final root = Platform.environment['AETRON_HAPT_DATA'];
  test(
    'Oxford step variants on HAPT held-out stationary activities',
    () {
      final users = File(
        '$root/Test/subject_id_test.txt',
      ).readAsStringSync().trim().split(_spaces).map(int.parse).toSet();
      final labelsByExperiment =
          <int, List<({int activity, int first, int last})>>{};
      for (final line in File('$root/RawData/labels.txt').readAsLinesSync()) {
        if (line.trim().isEmpty) continue;
        final [experiment, user, activity, first, last] = line
            .trim()
            .split(_spaces)
            .map(int.parse)
            .toList();
        if (!users.contains(user)) continue;
        (labelsByExperiment[experiment] ??= []).add((
          activity: activity,
          first: first,
          last: last,
        ));
      }

      final score = {
        for (final activity in ['walking', 'sitting', 'standing', 'lying'])
          activity: {'samples': 0, 'aetron_default_steps': 0, 'salvi_steps': 0},
      };
      var traces = 0;
      for (final file in Directory(
        '$root/RawData',
      ).listSync().whereType<File>()) {
        final match = RegExp(
          r'^acc_exp(\d+)_user(\d+)\.txt$',
        ).firstMatch(file.uri.pathSegments.last);
        if (match == null || !users.contains(int.parse(match[2]!))) continue;
        final rows = file.readAsLinesSync();
        final activities = List<int>.filled(rows.length, 0);
        for (final label in labelsByExperiment[int.parse(match[1]!)]!) {
          activities.fillRange(label.first - 1, label.last, label.activity);
        }
        final walking = OxfordStepDetector();
        final reference = OxfordReferenceStepDetector();
        final appGate = StepMotionGate();
        final referenceGate = StepMotionGate();
        final origin = DateTime.utc(2026);
        var appLastEmissionUs = -1000000;
        var referenceLastEmissionUs = -1000000;
        for (var i = 0; i < rows.length; i++) {
          final [x, y, z] = rows[i]
              .trim()
              .split(_spaces)
              .map((value) => double.parse(value) * _gravity)
              .toList();
          final tUs = i * (1000000 ~/ _sampleRate);
          final time = origin.add(Duration(microseconds: tUs));
          final appCandidates = walking.addSample(tUs, x, y, z).length;
          final referenceCandidates = reference.addSample(tUs * 1000, x, y, z);
          var appSteps = 0;
          var referenceSteps = 0;
          if (appCandidates > 0 || tUs - appLastEmissionUs >= 1000000) {
            appLastEmissionUs = tUs;
            appSteps = appGate
                .evaluate(
                  rawDelta: appCandidates,
                  now: time,
                  isOutdoorGpsStationaryLocked: false,
                )
                .acceptedDelta;
          }
          if (referenceCandidates > 0 ||
              tUs - referenceLastEmissionUs >= 1000000) {
            referenceLastEmissionUs = tUs;
            referenceSteps = referenceGate
                .evaluate(
                  rawDelta: referenceCandidates,
                  now: time,
                  isOutdoorGpsStationaryLocked: false,
                )
                .acceptedDelta;
          }

          // Use labels only to count emissions after both causal pipelines run.
          final activity = switch (activities[i]) {
            >= 1 && <= 3 => 'walking',
            4 => 'sitting',
            5 => 'standing',
            6 => 'lying',
            _ => null,
          };
          final row = score[activity];
          if (row == null) continue;
          row.update('samples', (samples) => samples + 1);
          row.update('aetron_default_steps', (steps) => steps + appSteps);
          row.update('salvi_steps', (steps) => steps + referenceSteps);
        }
        traces++;
      }
      expect(users.length, 9);
      expect(traces, 19);
      expect(score['standing']!['samples'], isPositive);
      stdout.writeln(
        jsonEncode({'users': users.length, 'traces': traces, 'scores': score}),
      );
    },
    skip: root == null,
    tags: 'external-data',
  );
}
