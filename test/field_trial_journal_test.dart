import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'field trial preserves initial state, changes, references and stop',
    () async {
      final dir = await Directory.systemTemp.createTemp('field_trial_test');
      addTearDown(() => dir.delete(recursive: true));
      const id = '00000000-0000-4000-8000-000000000001';
      final start = DateTime.utc(2026, 12, 8, 1);
      final journal = FieldTrialJournal(
        workoutId: id,
        ownerId: 'test-owner',
        activity: 'Walking',
        startedAt: start,
        setup: const FieldTrialSetup(
          trialId: 'MW01',
          routeId: 'C',
          referenceMeters: 250,
        ),
        directory: () async => dir,
      );
      journal.observe(
        at: start,
        status: 'active',
        environment: 'indoor',
        source: 'step_fallback',
      );
      journal.observe(
        at: start.add(const Duration(seconds: 1)),
        status: 'active',
        environment: 'indoor',
        source: 'step_fallback',
      );
      journal.observe(
        at: start.add(const Duration(seconds: 3)),
        status: 'active',
        environment: 'outdoor',
        source: 'step_fallback',
      );
      journal.observe(
        at: start.add(const Duration(seconds: 4)),
        status: 'active',
        environment: 'outdoor',
        source: 'gps',
      );
      await journal.finish(at: start.add(const Duration(seconds: 5)));
      final rows = (await File(
        '${dir.path}/$id.jsonl',
      ).readAsLines()).map((line) => jsonDecode(line) as Map).toList();
      expect(rows.map((row) => row['type']), [
        'trial',
        'state',
        'state',
        'state',
        'finalized',
      ]);
      expect(rows[0]['reference_m'], 250);
      expect(rows[2]['source'], 'step_fallback');
      expect(rows[3]['source'], 'gps');
      expect(rows[3]['elapsed_us'], 4000000);
      expect(journal.failure, isNull);
    },
  );

  test('storage failures cannot produce a complete trial', () async {
    final journal = FieldTrialJournal(
      workoutId: '00000000-0000-4000-8000-000000000002',
      ownerId: 'test-owner',
      activity: 'Walking',
      startedAt: DateTime.utc(2026),
      setup: const FieldTrialSetup(),
      directory: () async => throw const FileSystemException('unavailable'),
    );
    await journal.finish(at: DateTime.utc(2026));
    expect(journal.failure, isNotNull);
  });
}
