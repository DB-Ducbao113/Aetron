// Measured development packet adapter; the existing Dart calibrator owns fitting.
// Execute using the documented Flutter test runner, not the bare Dart VM:
// the existing domain interval types use Flutter foundation annotations.
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/android_step_distance_calibration.dart';

typedef _Row = Map<String, dynamic>;

Never _invalid(String field) =>
    throw FormatException('Invalid Android calibration field: $field');
String _text(Object? value, String field) =>
    value is String && value.trim().isNotEmpty ? value : _invalid(field);
double _number(Object? value, String field) =>
    value is num && value.isFinite && value >= 0
    ? value.toDouble()
    : _invalid(field);
int _count(Object? value, String field) {
  final n = _number(value, field);
  return n == n.truncateToDouble() && n <= 9007199254740991
      ? n.toInt()
      : _invalid(field);
}

_Row _object(Object? value, String field) =>
    value is Map<String, dynamic> ? value : _invalid(field);
DateTime _utc(Object? value, String field) {
  final text = _text(value, field);
  final t = DateTime.tryParse(text);
  final iso = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]00:00)$',
  );
  return t != null &&
          t.isUtc &&
          iso.hasMatch(text) &&
          t.toIso8601String().substring(0, 19) == text.substring(0, 19)
      ? t
      : _invalid(field);
}

/// A complete, preregistered packet may produce a development-only profile.
/// This adapter neither stores nor activates a runtime calibration.
Map<String, dynamic> fitAndroidCalibrationPacket(Map<String, dynamic> packet) {
  if (packet['schema_version'] != 1 ||
      packet['role'] != 'development_calibration') {
    _invalid('schema_version/role');
  }
  final revision = _text(packet['protocol_id'], 'protocol_id');
  final registration = _utc(packet['registered_at_utc'], 'registered_at_utc');
  final gait = switch (packet['gait']) {
    'walking' => AndroidStepGait.walking,
    'running' => AndroidStepGait.running,
    _ => _invalid('gait'),
  };
  final device = _text(packet['device_key'], 'device_key');
  final person = _text(packet['participant_key'], 'participant_key');
  final placement = _text(packet['placement_key'], 'placement_key');
  final acceptance = _object(packet['acceptance'], 'acceptance');
  final policy = AndroidStepCalibrationAcceptance(
    maxNativeCountRelativeError: _number(
      acceptance['max_native_count_relative_error'],
      'max_native_count_relative_error',
    ),
    maxValidationDistanceRelativeError: _number(
      acceptance['max_validation_distance_relative_error'],
      'max_validation_distance_relative_error',
    ),
  );
  if (!policy.isValid) _invalid('acceptance');
  final source = packet['trials'];
  if (source is! List || source.length > 100000) _invalid('trials');
  final development = <AndroidStepCalibrationTrial>[];
  final validation = <AndroidStepCalibrationTrial>[];
  final ranges = <({DateTime start, DateTime end})>[];
  final rows = <_Row>[];
  for (final value in source) {
    final row = _object(value, 'trial');
    final split = _text(row['split'], 'split');
    if (!['development', 'validation'].contains(split)) {
      _invalid('split');
    }
    final start = _utc(row['started_at_utc'], 'started_at_utc');
    final end = _utc(row['ended_at_utc'], 'ended_at_utc');
    if (!end.isAfter(start) || !start.isAfter(registration)) {
      _invalid('trial time or preregistration');
    }
    ranges.add((start: start, end: end));
    final counterStart = _count(
      row['android_counter_start'],
      'android_counter_start',
    );
    final counterEnd = _count(
      row['android_counter_end'],
      'android_counter_end',
    );
    if (counterEnd < counterStart) {
      _invalid('counter reset during measured trial');
    }
    final trial = AndroidStepCalibrationTrial(
      trialId: _text(row['trial_id'], 'trial_id'),
      groupId: _text(row['group_id'], 'group_id'),
      evidenceId: _text(row['evidence_id'], 'evidence_id'),
      deviceKey: device,
      participantKey: person,
      placementKey: placement,
      gait: gait,
      distanceReference: switch (row['distance_reference']) {
        'measuring_wheel' => AndroidDistanceReference.measuringWheel,
        'independently_surveyed_track' =>
          AndroidDistanceReference.independentlySurveyedTrack,
        _ => _invalid('distance_reference'),
      },
      stepReference: switch (row['step_reference']) {
        'manual_count' => AndroidStepCountReference.manualCount,
        'independently_reviewed_video' =>
          AndroidStepCountReference.independentlyReviewedVideo,
        _ => _invalid('step_reference'),
      },
      referenceDistanceMeters: _number(
        row['reference_distance_m'],
        'reference_distance_m',
      ),
      referenceSteps: _count(row['reference_steps'], 'reference_steps'),
      androidCounterSteps: counterEnd - counterStart,
    );
    if (!trial.isWellFormed) _invalid('measured distance/reference steps');
    (split == 'development' ? development : validation).add(trial);
    rows.add({
      'trial_id': trial.trialId,
      'group_id': trial.groupId,
      'split': split,
      'reference_distance_m': trial.referenceDistanceMeters,
      'reference_steps': trial.referenceSteps,
      'android_steps': trial.androidCounterSteps,
      'native_count_relative_error':
          (trial.androidCounterSteps - trial.referenceSteps).abs() /
          trial.referenceSteps,
    });
  }
  ranges.sort((a, b) => a.start.compareTo(b.start));
  for (var i = 1; i < ranges.length; i++) {
    if (ranges[i].start.isBefore(ranges[i - 1].end)) {
      _invalid('overlapping trial time');
    }
  }
  final summedSteps = development.fold<double>(
    0,
    (n, t) => n + t.androidCounterSteps,
  );
  if (summedSteps > 9007199254740991) _invalid('aggregate native steps');
  final fit = AndroidStepLengthDevelopmentCalibrator.fit(
    evidenceRevision: revision,
    gait: gait,
    deviceKey: device,
    participantKey: person,
    placementKey: placement,
    development: development,
    validation: validation,
    preregisteredAcceptance: policy,
  );
  final totalSteps = development.fold<int>(
    0,
    (n, t) => n + t.androidCounterSteps,
  );
  final totalMeters = development.fold<double>(
    0,
    (n, t) => n + t.referenceDistanceMeters,
  );
  final candidate = totalSteps > 0 ? totalMeters / totalSteps : null;
  if (candidate != null && !candidate.isFinite) {
    _invalid('sum of measured distances');
  }
  for (final row in rows) {
    final reference = row['reference_distance_m'] as double;
    final estimate = candidate == null
        ? null
        : (row['android_steps'] as int) * candidate;
    if (estimate != null && !estimate.isFinite) {
      _invalid('candidate distance overflow');
    }
    row['candidate_distance_m'] = estimate;
    row['candidate_distance_error_m'] = estimate == null
        ? null
        : estimate - reference;
  }
  double? average(Iterable<double> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
  _Row metrics(String split) {
    final selected = rows.where((r) => r['split'] == split).toList();
    final supported = selected
        .where((r) => r['candidate_distance_error_m'] != null)
        .toList();
    return {
      'trials': selected.length,
      'native_step_mape_percent': average(
        selected.map((r) => (r['native_count_relative_error'] as double) * 100),
      ),
      'distance_mae_m': average(
        supported.map((r) => (r['candidate_distance_error_m'] as double).abs()),
      ),
      'distance_bias_m': average(
        supported.map((r) => r['candidate_distance_error_m'] as double),
      ),
      'distance_mape_percent': average(
        supported.map(
          (r) =>
              (r['candidate_distance_error_m'] as double).abs() /
              (r['reference_distance_m'] as double) *
              100,
        ),
      ),
    };
  }

  return {
    'schema_version': 1,
    'scope': 'personal_android_development_calibration_not_independent_test',
    'protocol_id': revision,
    'gait': gait.name,
    'device_key': device,
    'participant_key': person,
    'placement_key': placement,
    'calibration_status': fit.status,
    'eligible_development_profile': fit.isEligible,
    'runtime_enabled': false,
    'candidate_metres_per_step': candidate,
    'verified_development_metres_per_step': fit.calibration?.metersPerStep,
    'development_metrics': metrics('development'),
    'validation_metrics': metrics('validation'),
    'trials': rows,
    'limitations': [
      'metadata and algebra validation do not authenticate source evidence',
      'personal gait/device/placement scope only; never Walking-to-Running transfer',
      'no runtime profile activation or physical accuracy acceptance',
    ],
  };
}
