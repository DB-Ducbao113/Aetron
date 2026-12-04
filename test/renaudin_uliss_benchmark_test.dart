import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart'
    show computeStrideLength;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/benchmark/uliss_replay.dart';

// ULISS dataset V2.1, DOI 10.57745/ZCBIIB. The handheld IMU is independent
// of the time/length labels produced by the foot-mounted reference.
void main() {
  final root = Platform.environment['AETRON_ULISS_DATA'];
  test(
    'Renaudin cadence and Aetron indoor step length against ULISS stride labels',
    () {
      final accelerations = <String, File>{};
      final references = <String, File>{};
      for (final file in Directory(
        root!,
      ).listSync(recursive: true).whereType<File>()) {
        final name = file.uri.pathSegments.last;
        final session = RegExp(
          r'TEST[_ ]?0[1-6]',
          caseSensitive: false,
        ).firstMatch(file.path)?.group(0);
        if (session == null) continue;
        if (name == 'acceleration.csv') accelerations[session] = file;
        if (name == 'stride_instants.csv') references[session] = file;
      }
      expect(accelerations, hasLength(6));
      expect(references.keys.toSet(), accelerations.keys.toSet());
      final sessions = <Map<String, Object>>[];
      final pooled = _Errors();
      for (final session in accelerations.keys.toList()..sort()) {
        final number = int.parse(session[session.length - 1]);
        final heightCm = number <= 3 ? 166.0 : 180.0;
        final errors = _replay(
          accelerations[session]!,
          references[session]!,
          heightCm,
          pooled,
        );
        expect(errors.count, greaterThan(30), reason: session);
        sessions.add({'session': session, ...errors.toJson()});
      }
      expect(pooled.count, greaterThan(500));
      stdout.writeln(
        jsonEncode({
          'dataset': 'ULISS DOI 10.57745/ZCBIIB V2.1',
          'sessions': sessions,
          'pooled': pooled.toJson(),
        }),
      );
    },
    skip: root == null
        ? 'Set AETRON_ULISS_DATA to the extracted author archive'
        : false,
    tags: 'external-data',
  );
}

_Errors _replay(File sensor, File truth, double heightCm, _Errors pooled) {
  final samples = readUlissAcceleration(sensor);
  final reference = readUlissNumericRows(truth).toList();
  final errors = _Errors();
  final cadence = UlissCadenceReplay();
  final fallback = computeStrideLength(
    activityType: 'Walking',
    heightCm: heightCm,
    gender: 'male',
  );
  var next = 0;
  var previousTruthUs = 0;
  for (final row in reference) {
    final timeUs = (row[1] * 1000000)
        .round(); // CSV: index, stride_time, length.
    final strideSeconds = (timeUs - previousTruthUs) / 1000000;
    previousTruthUs = timeUs;
    while (next < samples.length && samples[next].$1 <= timeUs) {
      cadence.add(samples[next++]);
    }
    if (next < _spectralSamples ||
        timeUs - samples.first.$1 < 6000000 ||
        timeUs > samples.last.$1 ||
        strideSeconds <= 0 ||
        row[2] <= 0) {
      continue;
    }
    final lastTimeUs = samples[next - 1].$1;
    final appSpm = cadence.cadenceSpm;
    final spectralStart = samples[next - _spectralSamples].$1;
    final samplingHz =
        (_spectralSamples - 1) * 1000000 / (lastTimeUs - spectralStart);
    if (samplingHz < 195 || samplingHz > 205 || timeUs - lastTimeUs > 100000) {
      errors.skippedImuGap++;
      pooled.skippedImuGap++;
      continue;
    }
    final spectralSpm = _spectralSpm(samples, next, samplingHz);
    double? length(int spm) => ResearchWalkingStepLength.estimateMeters(
      activityType: 'Walking',
      heightCm: heightCm,
      cadenceSpm: spm,
    );
    final appLength = length(appSpm);
    final spectralLength = length(spectralSpm);
    for (final summary in [errors, pooled]) {
      summary.add(
        truthSpm: 120 / strideSeconds,
        truthStep: row[2] / 2,
        appSpm: appSpm,
        spectralSpm: spectralSpm,
        fixedStep: fallback,
        appStep: appLength,
        spectralStep: spectralLength,
      );
    }
  }
  return errors;
}

const _spectralSamples = 512; // Same 2.56 s window as the 100 Hz SLED replay.
final _basis = [
  for (var bin = 1; bin <= 7; bin++)
    List.generate(_spectralSamples, (i) {
      final angle = 2 * math.pi * i * bin / _spectralSamples;
      return (math.cos(angle), math.sin(angle));
    }),
];

int _spectralSpm(List<UlissAcceleration> samples, int end, double samplingHz) {
  var best = -1.0;
  var strongestHz = 0.0;
  for (var j = 0; j < _basis.length; j++) {
    final hz = (j + 1) * samplingHz / _spectralSamples;
    if (hz > 3) break;
    final basis = _basis[j];
    var xr = 0.0, yr = 0.0, zr = 0.0;
    var xi = 0.0, yi = 0.0, zi = 0.0;
    for (var i = 0; i < _spectralSamples; i++) {
      final (_, x, y, z) = samples[end - _spectralSamples + i];
      final (c, s) = basis[i];
      xr += x * c;
      yr += y * c;
      zr += z * c;
      xi += x * s;
      yi += y * s;
      zi += z * s;
    }
    final power = xr * xr + yr * yr + zr * zr + xi * xi + yi * yi + zi * zi;
    if (power > best) {
      best = power;
      strongestHz = hz;
    }
  }
  // Eq. 11. Frequency below 1.4 Hz represents two steps per stride.
  return (strongestHz * (strongestHz < 1.4 ? 120 : 60)).round();
}

class _Errors {
  var count = 0;
  var skippedImuGap = 0;
  var appCovered = 0;
  var spectralCovered = 0;
  var appCadenceError = 0.0, spectralCadenceError = 0.0;
  var fixedStepError = 0.0, appStepError = 0.0, spectralStepError = 0.0;

  void add({
    required double truthSpm,
    required double truthStep,
    required int appSpm,
    required int spectralSpm,
    required double fixedStep,
    required double? appStep,
    required double? spectralStep,
  }) {
    count++;
    if (appStep != null) appCovered++;
    if (spectralStep != null) spectralCovered++;
    appCadenceError += (appSpm - truthSpm).abs();
    spectralCadenceError += (spectralSpm - truthSpm).abs();
    fixedStepError += (fixedStep - truthStep).abs();
    appStepError += ((appStep ?? fixedStep) - truthStep).abs();
    spectralStepError += ((spectralStep ?? fixedStep) - truthStep).abs();
  }

  Map<String, Object> toJson() => {
    'stride_labels': count,
    'skipped_imu_gap': skippedImuGap,
    'cadence_app_mae_spm': appCadenceError / count,
    'cadence_spectral_mae_spm': spectralCadenceError / count,
    'step_fallback_mae_cm': 100 * fixedStepError / count,
    'step_app_mae_cm': 100 * appStepError / count,
    'step_spectral_mae_cm': 100 * spectralStepError / count,
    'app_adaptive_coverage_pct': 100 * appCovered / count,
    'spectral_adaptive_coverage_pct': 100 * spectralCovered / count,
  };
}
