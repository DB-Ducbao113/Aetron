import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Observer-supplied reference metadata. Never used as measurement input.
class FieldTrialSetup {
  final String? trialId;
  final String? routeId;
  final double? referenceMeters;
  final int? referenceSteps;
  final String? notes;
  final String? scenario;

  const FieldTrialSetup({
    this.trialId,
    this.routeId,
    this.referenceMeters,
    this.referenceSteps,
    this.notes,
    this.scenario,
  });

  Map<String, Object?> toJson() => {
    'trial_id': trialId,
    'route_id': routeId,
    'reference_m': referenceMeters,
    'reference_steps': referenceSteps,
    'notes': notes,
    'scenario': scenario,
  };
}

Future<Directory> fieldTrialDirectory() async => Directory(
  p.join(
    (await getApplicationDocumentsDirectory()).path,
    FieldBenchmarkConfig.directoryName,
    'evaluation',
  ),
).create(recursive: true);

bool isFieldWorkoutId(String id) => RegExp(
  r'^[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$',
).hasMatch(id);

/// Append-only, per-workout observer and authoritative Record transition log.
/// A write failure never changes the workout's measurement or save outcome.
/// A failed or interrupted journal cannot acquire a successful terminal marker.
class FieldTrialJournal {
  final String workoutId;
  final DateTime startedAt;
  final Future<Directory> Function() _directory;
  Future<void> _tail = Future.value();
  String? _lastState;
  Object? failure;
  bool _sealed = false;

  FieldTrialJournal({
    required this.workoutId,
    required String ownerId,
    required String activity,
    required this.startedAt,
    required FieldTrialSetup setup,
    Future<Directory> Function() directory = fieldTrialDirectory,
  }) : _directory = directory {
    if (!isFieldWorkoutId(workoutId)) {
      throw ArgumentError('Invalid workout ID');
    }
    _enqueue({
      'type': 'trial',
      'version': 1,
      'workout_id': workoutId,
      'owner_id': ownerId,
      'activity_type': activity.toLowerCase(),
      'started_at': startedAt.toUtc().toIso8601String(),
      'source_revision': kGitRevision,
      'source_fingerprint': kSourceFingerprint,
      'platform': Platform.operatingSystem,
      'os_version': Platform.operatingSystemVersion,
      'simulated_test_build': const bool.fromEnvironment(
        'AETRON_FIELD_SIMULATED',
      ),
      'reference_provenance': 'observer_entered',
      ...setup.toJson(),
    }, first: true);
  }

  Map<String, Object> _time(DateTime at) => {
    'timestamp': at.toUtc().toIso8601String(),
    'elapsed_us': at.difference(startedAt).inMicroseconds,
  };

  void markGroundTruth(String environment, DateTime at) {
    if (_sealed) return;
    _enqueue({
      'type': 'ground_truth',
      ..._time(at),
      'environment': environment,
    });
  }

  void recordIodOutcome({required int samples, required bool writeFailed}) {
    if (_sealed) return;
    _enqueue({
      'type': 'iod_outcome',
      'expected_samples': samples,
      'write_failed': writeFailed,
    });
  }

  void observe({
    required DateTime at,
    required String status,
    required String environment,
    required String source,
  }) {
    if (_sealed) return;
    final key = '$status/$environment/$source';
    if (key == _lastState) return;
    _lastState = key;
    _enqueue({
      'type': 'state',
      ..._time(at),
      'status': status,
      'environment': environment,
      'source': source,
    });
  }

  Future<void> finish({required DateTime at}) async {
    if (!_sealed) {
      _sealed = true;
      await _tail;
      if (failure == null) {
        _enqueue({'type': 'finalized', ..._time(at)});
      }
    }
    await _tail;
  }

  void _enqueue(Map<String, Object?> row, {bool first = false}) {
    _tail = _tail.then((_) async {
      if (failure != null) return;
      try {
        final dir = await _directory();
        final file = File(p.join(dir.path, '$workoutId.jsonl'));
        if (first) await file.create(exclusive: true);
        await file.writeAsString(
          '${jsonEncode(row)}\n',
          mode: FileMode.append,
          flush: true,
        );
      } catch (error) {
        failure = error;
      }
    });
  }
}
