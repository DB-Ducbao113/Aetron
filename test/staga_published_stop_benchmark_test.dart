import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:fitness_exercise_application/features/workout/domain/services/dbscan/gps_dbscan_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/stop_detection/imm_stop_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/stop_detection/stop_detector_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/stop_detection/zheng_stay_point_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

part 'staga_fixed_causal_replay.dart';

typedef StagaRow = ({DateTime ts, LatLng pt, bool isStopGt});

const _dist = Distance(roundResult: false);

Map<String, double> _score(List<StagaRow> rows, List<bool> preds) {
  int tp = 0, fp = 0, tn = 0, fn = 0;
  int falseStops = 0;
  int stopBoutsWithTripSamples = 0;
  var countedTripOverlap = false;
  for (int i = 0; i < rows.length; i++) {
    final gt = rows[i].isStopGt;
    final pr = preds[i];
    if (!pr) countedTripOverlap = false;
    if (gt && pr) tp++;
    if (!gt && pr) {
      fp++;
      if (i == 0 || !preds[i - 1]) falseStops++;
      if (!countedTripOverlap) {
        stopBoutsWithTripSamples++;
        countedTripOverlap = true;
      }
    }
    if (!gt && !pr) tn++;
    if (gt && !pr) fn++;
  }
  final prec = tp / (tp + fp == 0 ? 1 : tp + fp);
  final rec = tp / (tp + fn == 0 ? 1 : tp + fn);
  final f1 = (prec + rec) == 0 ? 0.0 : 2 * prec * rec / (prec + rec);
  final totalHours = rows.last.ts.difference(rows.first.ts).inSeconds / 3600.0;
  return {
    'n': rows.length.toDouble(),
    'accuracy': (tp + tn) / rows.length,
    'precision': prec,
    'recall': rec,
    'f1': f1,
    'false_stop_samples': fp.toDouble(),
    'false_stop_events': falseStops.toDouble(),
    'stop_bouts_with_trip_samples': stopBoutsWithTripSamples.toDouble(),
    'false_stops_per_hour': totalHours > 0 ? falseStops / totalHours : 0.0,
  };
}

// Within each complete reference run, find the first matching predicted
// transition. Runs that were already predicted before onset are not credited.
Map<String, Object?> _transitionTiming(List<StagaRow> rows, List<bool> preds) {
  final stops = <double>[];
  final resumes = <double>[];
  var stopCount = 0;
  var resumeCount = 0;
  for (var start = 1; start < rows.length;) {
    final target = rows[start].isStopGt;
    if (target == rows[start - 1].isStopGt) {
      start++;
      continue;
    }
    var end = start + 1;
    while (end < rows.length && rows[end].isStopGt == target) {
      end++;
    }
    if (end == rows.length) break;
    if (target) {
      stopCount++;
    } else {
      resumeCount++;
    }
    for (var i = start; i < end; i++) {
      if (preds[i] == target && preds[i - 1] != target) {
        final seconds =
            rows[i].ts.difference(rows[start].ts).inMilliseconds / 1000.0;
        (target ? stops : resumes).add(seconds);
        break;
      }
    }
    start = end;
  }
  Map<String, Object?> summarize(List<double> delays, int total) {
    delays.sort();
    final mid = delays.length ~/ 2;
    return {
      'reference_transitions': total,
      'matched_transitions': delays.length,
      'median_delay_seconds': delays.isEmpty
          ? null
          : (delays[mid] + delays[(delays.length - 1) ~/ 2]) / 2,
    };
  }

  return {
    'stop': summarize(stops, stopCount),
    'resume': summarize(resumes, resumeCount),
  };
}

List<bool> _runDetector(StopDetector det, List<StagaRow> rows) {
  det.reset();
  final out = <bool>[];
  for (final r in rows) {
    final u = det.update(point: r.pt, timestamp: r.ts, accuracyMeters: 10.0);
    out.add(u.isStopped);
  }
  return out;
}

List<bool> _runLegacySpeedGate(
  List<StagaRow> rows, {
  double speedThreshMs = 0.5,
}) {
  final out = <bool>[];
  for (int i = 0; i < rows.length; i++) {
    if (i == 0) {
      out.add(false);
      continue;
    }
    final dt = rows[i].ts.difference(rows[i - 1].ts).inMilliseconds / 1000.0;
    if (dt <= 0) {
      out.add(out.last);
      continue;
    }
    final d = _dist.as(LengthUnit.Meter, rows[i - 1].pt, rows[i].pt);
    out.add((d / dt) < speedThreshMs);
  }
  return out;
}

// Li et al. (GIS 2008), Fig. 2, as cited by Zheng et al. (WWW 2009),
// with the latter's published 200 m and 20 min thresholds (Section 5.1.3).
// Score each epoch inside the reported arrival-to-departure interval.
List<bool> _runPublishedStayPointScan(List<StagaRow> rows) {
  const dwell = Duration(minutes: 20);
  const radiusMeters = 200.0;
  final labels = List.filled(rows.length, false);
  for (var start = 0; start < rows.length - 1;) {
    var end = start + 1;
    while (end < rows.length &&
        _dist.as(LengthUnit.Meter, rows[start].pt, rows[end].pt) <=
            radiusMeters) {
      end++;
    }
    // Fig. 2 uses the first radius exit, even if the elapsed time is short.
    final qualifies =
        end < rows.length && rows[end].ts.difference(rows[start].ts) > dwell;
    if (qualifies) labels.fillRange(start, end + 1, true);
    start = qualifies ? end : start + 1;
  }
  return labels;
}

List<bool> _runAetronBatchPreprocessing(List<StagaRow> rows) {
  final result = BatchTrajectoryPreprocessor(limits: KinematicLimits.walking())
      .process([
        for (final (i, row) in rows.indexed)
          TrajectoryRawSample(
            index: i,
            timestamp: row.ts,
            point: row.pt,
            accuracyMeters: 10,
          ),
      ]);
  final labels = List.filled(rows.length, false);
  for (final stay in result.segments.where((segment) => segment.isStay)) {
    for (final point in stay.points) {
      labels[point.rawSample.index] = true;
    }
  }
  return labels;
}

List<bool> _runSequentialDwell(List<StagaRow> rows) {
  final points = <TimedGpsPoint>[];
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    final previous = i == 0 ? null : rows[i - 1];
    final dt = previous == null
        ? 0.0
        : row.ts.difference(previous.ts).inMilliseconds / 1000.0;
    final speed = previous == null || dt <= 0
        ? 0.0
        : _dist.as(LengthUnit.Meter, previous.pt, row.pt) / dt;
    points.add(TimedGpsPoint(point: row.pt, timestamp: row.ts, speedMs: speed));
  }
  final labels = List.filled(rows.length, false);
  for (final cluster in const GpsDbscanService().findDwellClusters(points)) {
    labels.fillRange(cluster.startIndex, cluster.endIndex + 1, true);
  }
  return labels;
}

void main() {
  final fixedCausalPath = Platform.environment['AETRON_STAGA_FIXED_CSV'];
  if (fixedCausalPath != null) {
    _registerFixedCausalReplay(fixedCausalPath);
    return;
  }

  test('Published stay scan requires an observed exit after 20 minutes', () {
    final t = DateTime.utc(2026);
    StagaRow row(int seconds, double latitude) => (
      ts: t.add(Duration(seconds: seconds)),
      pt: LatLng(latitude, 0),
      isStopGt: false,
    );
    final start = row(0, 0);
    final still = row(600, 0.00001);
    final atThreshold = row(1200, 0.003);
    final afterThreshold = row(1201, 0.003);
    expect(_runPublishedStayPointScan([start, still]), [false, false]);
    expect(_runPublishedStayPointScan([start, still, atThreshold]), [
      false,
      false,
      false,
    ]);
    expect(_runPublishedStayPointScan([start, still, afterThreshold]), [
      true,
      true,
      true,
    ]);
  });

  test('Published stay scan ends at the first radius exit', () {
    final start = DateTime.utc(2026);
    final rows = [
      for (final (seconds, latitude) in [(0, 0.0), (600, 0.003), (1201, 0.003)])
        (
          ts: start.add(Duration(seconds: seconds)),
          pt: LatLng(latitude, 0),
          isStopGt: false,
        ),
    ];
    expect(_runPublishedStayPointScan(rows), [false, false, false]);
  });

  final stagaPath = Platform.environment['AETRON_STAGA_CSV'];
  test(
    'Published and causal stop detection on held-out STAGA',
    () {
      final file = File(stagaPath!);
      final lines = file.readAsLinesSync();
      final rows = <StagaRow>[];
      // Cap to first 40,000 chronological rows (~20k Val, ~20k Test) for fast deterministic eval
      for (int i = 1; i < lines.length && rows.length < 40000; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;
        final p = line.split(',');
        if (p.length < 7) continue;
        final label = p[6].trim().toLowerCase();
        if (label != 'stop' && label != 'trip') continue;
        rows.add((
          ts: DateTime.parse(p[0].trim()).toUtc(),
          pt: LatLng(double.parse(p[4]), double.parse(p[3])),
          isStopGt: label == 'stop',
        ));
      }

      expect(rows, hasLength(40000));
      for (var i = 1; i < rows.length; i++) {
        if (rows[i].ts.isBefore(rows[i - 1].ts)) {
          fail('STAGA timestamps must be chronological at row $i');
        }
      }
      final split = rows.length ~/ 2;
      final valRows = rows.sublist(0, split);
      final testRows = rows.sublist(split);

      // 1. Tune Zheng (thetaD, thetaT) strictly on Validation
      double bestZhengD = 30.0;
      int bestZhengT = 60;
      double bestZhengValF1 = -1.0;
      for (final d in [15.0, 30.0, 50.0, 100.0]) {
        for (final t in [30, 60, 120, 300]) {
          final f1 = _score(
            valRows,
            _runDetector(
              ZhengStayPointDetector(
                thetaDMeters: d,
                thetaT: Duration(seconds: t),
              ),
              valRows,
            ),
          )['f1']!;
          if (f1 > bestZhengValF1) {
            bestZhengValF1 = f1;
            bestZhengD = d;
            bestZhengT = t;
          }
        }
      }

      // 2. Tune IMM (pStay, qMoving) strictly on Validation
      double bestImmP = 0.96;
      double bestImmQ = 1.2;
      double bestImmValF1 = -1.0;
      for (final pStay in [0.90, 0.96, 0.99]) {
        for (final qM in [0.5, 1.2, 2.5]) {
          final f1 = _score(
            valRows,
            _runDetector(
              ImmStopDetector(
                pStayStationary: pStay,
                pStayMoving: pStay,
                qMovingAccelStd: qM,
              ),
              valRows,
            ),
          )['f1']!;
          if (f1 > bestImmValF1) {
            bestImmValF1 = f1;
            bestImmP = pStay;
            bestImmQ = qM;
          }
        }
      }

      // 3. Frozen evaluation on Held-Out Test (second 50% chronological)
      final legacyPredictions = _runLegacySpeedGate(testRows);
      final testLegacy = _score(testRows, legacyPredictions);
      final testZhengCausalUrban = _score(
        testRows,
        _runDetector(
          ZhengStayPointDetector(
            thetaDMeters: 200.0,
            thetaT: const Duration(minutes: 20),
          ),
          testRows,
        ),
      );
      final zhengPredictions = _runDetector(
        ZhengStayPointDetector(
          thetaDMeters: bestZhengD,
          thetaT: Duration(seconds: bestZhengT),
        ),
        testRows,
      );
      final immPredictions = _runDetector(
        ImmStopDetector(
          pStayStationary: bestImmP,
          pStayMoving: bestImmP,
          qMovingAccelStd: bestImmQ,
        ),
        testRows,
      );

      final report = {
        'dataset':
            'STAGA (first 40,000 chronological GPS epochs, 50/50 temporal split)',
        'input_sha256': sha256.convert(file.readAsBytesSync()).toString(),
        'val_samples': valRows.length,
        'test_samples': testRows.length,
        'val_selected_zheng': {
          'thetaD_m': bestZhengD,
          'thetaT_s': bestZhengT,
          'val_f1': bestZhengValF1,
        },
        'val_selected_imm': {
          'p_stay': bestImmP,
          'q_moving': bestImmQ,
          'val_f1': bestImmValF1,
        },
        'held_out_test': {
          'legacy_speed_gate_0_5ms': testLegacy,
          'aetron_sequential_dwell_offline': _score(
            testRows,
            _runSequentialDwell(testRows),
          ),
          'zheng_2009_published_offline': _score(
            testRows,
            _runPublishedStayPointScan(testRows),
          ),
          'aetron_batch_p01_walking': _score(
            testRows,
            _runAetronBatchPreprocessing(testRows),
          ),
          'zheng_2009_causal_urban_config': testZhengCausalUrban,
          'zheng_2009_causal_val_tuned': _score(testRows, zhengPredictions),
          'imm_1988_causal_val_tuned': _score(testRows, immPredictions),
        },
        'causal_transition_timing': {
          'legacy_speed_gate_0_5ms': _transitionTiming(
            testRows,
            legacyPredictions,
          ),
          'zheng_2009_causal_val_tuned': _transitionTiming(
            testRows,
            zhengPredictions,
          ),
          'imm_1988_causal_val_tuned': _transitionTiming(
            testRows,
            immPredictions,
          ),
        },
      };

      final output = File(
        Platform.environment['AETRON_STAGA_REPORT'] ??
            'tooling/benchmark/results/staga_published_stop_benchmark.json',
      );
      output.parent.createSync(recursive: true);
      output.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(report),
      );
      stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
    },
    tags: ['external-data'],
    skip: stagaPath == null ? 'Set AETRON_STAGA_CSV to the STAGA CSV' : false,
  );
}
