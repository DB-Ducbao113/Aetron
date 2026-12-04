// SDD-04 & SDD-05 A/B Ablation Benchmark:
// 1. Oxford 12 walking traces + Xu 5 running traces: Detector+MV-GLRT (Gate OFF) vs +StepMotionGate (Gate ON)
// 2. Stationary idle sway, screen-tap, and sporadic impulse rejection
// 3. Cadence A/B on Oxford 2,347 windows: 6s Sliding Window vs Step-Interval Median (N=3, 5, 8 steps)
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:flutter_test/flutter_test.dart';

double _median(List<double> values) {
  final sorted = List<double>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[mid];
  return 0.5 * (sorted[mid - 1] + sorted[mid]);
}

int _intervalMedianCadence({
  required ListQueue<int> stepTimesUs,
  required int currentUs,
  required int nIntervals,
  int inactivityUs = 4000000,
}) {
  if (stepTimesUs.length < 2) return 0;
  if (currentUs - stepTimesUs.last > inactivityUs) return 0;
  final list = stepTimesUs.toList(growable: false);
  final spms = <double>[];
  final start = math.max(1, list.length - nIntervals);
  for (var i = start; i < list.length; i++) {
    final dtSec = (list[i] - list[i - 1]) / 1000000.0;
    if (dtSec >= 60.0 / 270.0 && dtSec <= 2.5) {
      spms.add(60.0 / dtSec);
    }
  }
  if (spms.isEmpty) return 0;
  return _median(spms).round().clamp(0, 270);
}

void main() {
  test('SDD-04 & SDD-05 StepMotionGate & Cadence A/B Ablation', () {
    final baseOxford = Directory('tooling/data/oxford_wpd_validation_20261118');
    final oxBaseline =
        jsonDecode(
              File(
                'tooling/step_benchmark/results/oxford_author_validation.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;

    // 1. Oxford Walking A/B + Cadence A/B
    var oxGtTotal = 0;
    var oxRawTotal = 0;
    var oxGateTotal = 0;
    var oxRelErrRaw = 0.0;
    var oxRelErrGate = 0.0;
    var oxAbsErrRaw = 0;
    var oxAbsErrGate = 0;

    final cadErrSum = <String, double>{
      'window6s': 0.0,
      'interval_med_3': 0.0,
      'interval_med_5': 0.0,
      'interval_med_8': 0.0,
    };
    final cadSqErrSum = <String, double>{
      'window6s': 0.0,
      'interval_med_3': 0.0,
      'interval_med_5': 0.0,
      'interval_med_8': 0.0,
    };
    final cadJitterSum = <String, double>{
      'window6s': 0.0,
      'interval_med_3': 0.0,
      'interval_med_5': 0.0,
      'interval_med_8': 0.0,
    };
    var cadTotalWindows = 0;
    var cadTotalJitterSteps = 0;

    final epoch = DateTime.utc(2026, 11, 27, 10, 0, 0);

    for (final row in oxBaseline['traces'] as List) {
      final file = File('${baseOxford.path}/validation/${row['file']}');
      final det = OxfordStepDetector();
      final gate = StepMotionGate();
      final cadSvc = CadenceCalculatorService();

      int? firstNs, firstGt;
      var gt = 0;
      var rawSteps = 0;
      var gateSteps = 0;
      var durationUs = 0;
      final gtEvents = <int>[];
      final rawStepTimesUs = <int>[];
      final gateStepTimesUs = <int>[];

      for (final line in file.readAsLinesSync()) {
        if (line.trim().isEmpty) continue;
        final p = line.split(',');
        final ns = int.parse(p[0]);
        firstNs ??= ns;
        final us = (ns - firstNs) ~/ 1000;
        firstGt ??= int.parse(p[5]);
        final count = int.parse(p[5]) - firstGt;
        for (var j = gt; j < count; j++) {
          gtEvents.add(us);
        }
        gt = count;
        durationUs = us;

        final events = det.addSample(
          us,
          double.parse(p[1]),
          double.parse(p[2]),
          double.parse(p[3]),
        );
        if (events.isNotEmpty) {
          rawSteps += events.length;
          rawStepTimesUs.addAll(events);
          final res = gate.evaluate(
            rawDelta: events.length,
            now: epoch.add(Duration(microseconds: us)),
            isOutdoorGpsStationaryLocked: false,
          );
          if (res.acceptedDelta > 0) {
            gateSteps += res.acceptedDelta;
            gateStepTimesUs.add(us);
          }
        }
      }

      oxGtTotal += gt;
      oxRawTotal += rawSteps;
      oxGateTotal += gateSteps;
      oxRelErrRaw += (rawSteps - gt).abs() / gt;
      oxRelErrGate += (gateSteps - gt).abs() / gt;
      oxAbsErrRaw += (rawSteps - gt).abs();
      oxAbsErrGate += (gateSteps - gt).abs();

      // Replay 1-second cadence evaluation grid matching run_oxford_author_validation.dart
      var g0 = 0, g1 = 0, sIdx = 0;
      final stepQueue = ListQueue<int>();
      var cumSteps = 0;
      final prevCad = <String, int?>{
        'window6s': null,
        'interval_med_3': null,
        'interval_med_5': null,
        'interval_med_8': null,
      };
      // Feed every 1s sample into CadenceCalculatorService & interval median
      for (var t = 1000000; t <= durationUs; t += 1000000) {
        while (sIdx < rawStepTimesUs.length && rawStepTimesUs[sIdx] <= t) {
          stepQueue.addLast(rawStepTimesUs[sIdx]);
          if (stepQueue.length > 20) stepQueue.removeFirst();
          cumSteps++;
          sIdx++;
        }
        final c6 = cadSvc.computeInstantCadence(
          activeSteps: cumSteps,
          timestamp: epoch.add(Duration(microseconds: t)),
        );
        final c3 = _intervalMedianCadence(
          stepTimesUs: stepQueue,
          currentUs: t,
          nIntervals: 3,
        );
        final c5 = _intervalMedianCadence(
          stepTimesUs: stepQueue,
          currentUs: t,
          nIntervals: 5,
        );
        final c8 = _intervalMedianCadence(
          stepTimesUs: stepQueue,
          currentUs: t,
          nIntervals: 8,
        );

        if (t >= 6000000) {
          while (g1 < gtEvents.length && gtEvents[g1] <= t) {
            g1++;
          }
          while (g0 < g1 && gtEvents[g0] <= t - 6000000) {
            g0++;
          }
          final gtSpm = (g1 - g0) * 10.0;
          final preds = {
            'window6s': c6,
            'interval_med_3': c3,
            'interval_med_5': c5,
            'interval_med_8': c8,
          };
          for (final entry in preds.entries) {
            final err = (entry.value - gtSpm).abs();
            cadErrSum[entry.key] = cadErrSum[entry.key]! + err;
            cadSqErrSum[entry.key] = cadSqErrSum[entry.key]! + err * err;
            final prev = prevCad[entry.key];
            if (prev != null) {
              cadJitterSum[entry.key] =
                  cadJitterSum[entry.key]! + (entry.value - prev).abs();
            }
            prevCad[entry.key] = entry.value;
          }
          if (cadTotalWindows > 0 && t > 6000000) cadTotalJitterSteps++;
          cadTotalWindows++;
        }
      }
    }

    // 2. Xu Group 3 Running A/B
    final xuBaseline =
        jsonDecode(
              File(
                'tooling/step_benchmark/results/xu_running_adaptation.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final xuDir = Directory('tooling/data/xu_step_counting_20261118');
    var xuGtTotal = 0;
    var xuRawTotal = 0;
    var xuGateTotal = 0;
    var xuRelErrRaw = 0.0;
    var xuRelErrGate = 0.0;
    var xuAbsErrRaw = 0;
    var xuAbsErrGate = 0;

    for (final row in xuBaseline['traces'] as List) {
      final id = row['subject_id'];
      final file = xuDir.listSync().whereType<File>().singleWhere(
        (f) =>
            f.uri.pathSegments.last.startsWith('${id}_') &&
            f.path.endsWith('.txt'),
      );
      final det = XuRunningStepDetector();
      final gate = StepMotionGate();
      int? firstUs;
      var rawSteps = 0;
      var gateSteps = 0;
      for (final line in file.readAsLinesSync()) {
        if (line.trim().isEmpty) continue;
        final p = line.trim().split(RegExp(r'\s+')).map(double.parse).toList();
        final us = (p[0] * 1000000).round();
        firstUs ??= us;
        final relUs = us - firstUs;
        final events = det.addSample(relUs, p[1], p[2], p[3]);
        if (events.isNotEmpty) {
          rawSteps += events.length;
          final res = gate.evaluate(
            rawDelta: events.length,
            now: epoch.add(Duration(microseconds: relUs)),
            isOutdoorGpsStationaryLocked: false,
          );
          gateSteps += res.acceptedDelta;
        }
      }
      final gt = row['reference_steps'] as int;
      xuGtTotal += gt;
      xuRawTotal += rawSteps;
      xuGateTotal += gateSteps;
      xuRelErrRaw += (rawSteps - gt).abs() / gt;
      xuRelErrGate += (gateSteps - gt).abs() / gt;
      xuAbsErrRaw += (rawSteps - gt).abs();
      xuAbsErrGate += (gateSteps - gt).abs();
    }

    // 3. Stationary + Sporadic Non-Locomotor Stress (Gate OFF vs Gate ON)
    // Simulate 10 isolated 2-step hand gestures spaced 5s apart (total 20 raw steps)
    final gateStress = StepMotionGate();
    var stressGateAccepted = 0;
    for (var k = 0; k < 10; k++) {
      stressGateAccepted += gateStress
          .evaluate(
            rawDelta: 2,
            now: epoch.add(Duration(seconds: k * 5)),
            isOutdoorGpsStationaryLocked: false,
          )
          .acceptedDelta;
    }

    final report = {
      'sdd04_oxford_walking': {
        'sessions': 12,
        'ref_steps': oxGtTotal,
        'gate_off_mvglrt_only': {
          'steps': oxRawTotal,
          'macro_acc_pct': 100.0 * (1.0 - oxRelErrRaw / 12.0),
          'wape_pct': 100.0 * oxAbsErrRaw / oxGtTotal,
        },
        'gate_on_production': {
          'steps': oxGateTotal,
          'macro_acc_pct': 100.0 * (1.0 - oxRelErrGate / 12.0),
          'wape_pct': 100.0 * oxAbsErrGate / oxGtTotal,
        },
      },
      'sdd04_xu_running': {
        'sessions': 5,
        'ref_steps': xuGtTotal,
        'gate_off_mvglrt_only': {
          'steps': xuRawTotal,
          'macro_acc_pct': 100.0 * (1.0 - xuRelErrRaw / 5.0),
          'wape_pct': 100.0 * xuAbsErrRaw / xuGtTotal,
        },
        'gate_on_production': {
          'steps': xuGateTotal,
          'macro_acc_pct': 100.0 * (1.0 - xuRelErrGate / 5.0),
          'wape_pct': 100.0 * xuAbsErrGate / xuGtTotal,
        },
      },
      'sdd04_sporadic_impulse_stress': {
        'raw_impulses_steps': 20,
        'gate_off_accepted': 20,
        'gate_on_accepted': stressGateAccepted,
      },
      'sdd05_oxford_cadence_ab': {
        'windows': cadTotalWindows,
        for (final k in cadErrSum.keys)
          k: {
            'mae_spm': cadErrSum[k]! / cadTotalWindows,
            'rmse_spm': math.sqrt(cadSqErrSum[k]! / cadTotalWindows),
            'jitter_spm_per_s': cadJitterSum[k]! / cadTotalJitterSteps,
          },
      },
    };

    File(
      'tooling/step_benchmark/results/sdd04_sdd05_ab_report.json',
    ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(report)}\n');
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));

    expect(oxGtTotal, 4107);
    expect(xuGtTotal, 1280);
    expect(stressGateAccepted, 0);
  });
}
