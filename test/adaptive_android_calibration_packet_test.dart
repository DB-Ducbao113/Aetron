import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tooling/verification/adaptive_tracking/android_calibration_packet.dart';

// Synthetic verification only. No profile is installed by this test runner.
Map<String, dynamic> packet() => {
  'schema_version': 1,
  'role': 'development_calibration',
  'protocol_id': 'unit-only',
  'registered_at_utc': '2026-12-01T00:00:00Z',
  'gait': 'walking',
  'device_key': 'synthetic-android',
  'participant_key': 'synthetic-person',
  'placement_key': 'pocket',
  'acceptance': {
    'max_native_count_relative_error': 0.0,
    'max_validation_distance_relative_error': 0.05,
  },
  'trials': [
    for (final (id, split, meters, steps) in [
      ('a', 'development', 80.0, 100),
      ('b', 'validation', 64.0, 80),
    ])
      {
        'trial_id': id,
        'group_id': id,
        'evidence_id': 'unit-$id',
        'split': split,
        'started_at_utc': id == 'a'
            ? '2026-12-02T09:00:00Z'
            : '2026-12-03T09:00:00Z',
        'ended_at_utc': id == 'a'
            ? '2026-12-02T09:05:00Z'
            : '2026-12-03T09:05:00Z',
        'distance_reference': 'measuring_wheel',
        'step_reference': 'independently_reviewed_video',
        'reference_distance_m': meters,
        'reference_steps': steps,
        'android_counter_start': 1000,
        'android_counter_end': 1000 + steps,
      },
  ],
};

void main() {
  test(
    'packet runs the guarded Dart calibration and reports measured errors',
    () {
      final report = fitAndroidCalibrationPacket(packet());
      expect(
        report['calibration_status'],
        'development_calibrated_requires_physical_field_acceptance',
      );
      expect(report['candidate_metres_per_step'], .8);
      expect(report['runtime_enabled'], false);
      expect((report['validation_metrics'] as Map)['distance_mape_percent'], 0);
    },
  );
  test(
    'final-test role, missing registration and late registration reject fitting',
    () {
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (p) => p['role'] = 'independent_test',
        (p) => p['registered_at_utc'] = null,
        (p) => p['registered_at_utc'] = '2026-12-03T00:00:00Z',
        (p) => (p['trials'] as List).last['started_at_utc'] =
            '2026-12-02T09:00:00Z',
        (p) => p['acceptance'] = {
          'max_native_count_relative_error': null,
          'max_validation_distance_relative_error': .05,
        },
      ]) {
        final p = packet();
        mutate(p);
        expect(() => fitAndroidCalibrationPacket(p), throwsFormatException);
      }
    },
  );
  test(
    'Running packet and guarded profile use the same native-count ratio',
    () {
      final input = packet();
      input['gait'] = 'running';
      input['acceptance'] = {
        'max_native_count_relative_error': 0.1,
        'max_validation_distance_relative_error': 1e-12,
      };
      final trials = input['trials'] as List;
      trials.first['android_counter_end'] = 1110;
      trials.last['android_counter_end'] = 1088;
      final report = fitAndroidCalibrationPacket(input);
      expect(report['eligible_development_profile'], isTrue);
      expect(report['candidate_metres_per_step'], closeTo(80 / 110, 1e-12));
      expect(
        report['verified_development_metres_per_step'],
        closeTo(80 / 110, 1e-12),
      );
      expect(
        (report['validation_metrics'] as Map)['distance_mae_m'],
        closeTo(0, 1e-12),
      );
      expect(report['runtime_enabled'], false);
    },
  );
  test(
    'counter reset, fractional counts, unknown gait and negative duration reject',
    () {
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (p) => (p['trials'] as List).first['android_counter_end'] = 999,
        (p) => (p['trials'] as List).first['reference_steps'] = 100.5,
        (p) => p['gait'] = 'cycling',
        (p) => (p['trials'] as List).first['ended_at_utc'] =
            '2026-12-01T00:00:00Z',
        (p) => (p['trials'] as List).first['started_at_utc'] =
            '2026-11-32T09:00:00Z',
      ]) {
        final p = packet();
        mutate(p);
        expect(() => fitAndroidCalibrationPacket(p), throwsFormatException);
      }
    },
  );
  test(
    'overlapping development custody and distance failure stay uncalibrated',
    () {
      final overlap = packet();
      (overlap['trials'] as List).last['group_id'] = 'a';
      expect(
        fitAndroidCalibrationPacket(overlap)['calibration_status'],
        'development_validation_custody_overlap',
      );
      final bad = packet();
      (bad['trials'] as List).last['reference_distance_m'] = 100.0;
      final report = fitAndroidCalibrationPacket(bad);
      expect(
        report['calibration_status'],
        'measured_validation_distance_error_exceeded',
      );
      expect(report['eligible_development_profile'], false);
      expect(report['runtime_enabled'], false);
    },
  );
  test(
    'physical packet runner keeps blank template unavailable without measured input',
    () async {
      final input = Platform.environment['AETRON_ANDROID_CALIBRATION_INPUT'];
      if (input == null) {
        final blank =
            jsonDecode(
                  File(
                    'docs/research/android_calibration/packet_template.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        expect(() => fitAndroidCalibrationPacket(blank), throwsFormatException);
        return;
      }
      final output = Platform.environment['AETRON_ANDROID_CALIBRATION_OUTPUT'];
      if (output == null) {
        throw const FormatException(
          'AETRON_ANDROID_CALIBRATION_OUTPUT is required',
        );
      }
      final bytes = File(input).readAsBytesSync();
      final report = fitAndroidCalibrationPacket(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
      report['packet_sha256'] = sha256.convert(bytes).toString();
      await File(output).parent.create(recursive: true);
      await File(output).writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(report)}\n',
      );
    },
  );
}
