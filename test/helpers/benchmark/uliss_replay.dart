import 'dart:io';

import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';

typedef UlissAcceleration = (int, double, double, double);

final _columns = RegExp(r'[,;\s]+');

Iterable<List<double>> readUlissNumericRows(File file) sync* {
  for (final line in file.readAsLinesSync()) {
    final fields = line.trim().split(_columns);
    if (double.tryParse(fields.first) == null) continue;
    final row = fields.map(double.parse).toList();
    if (row.any((value) => !value.isFinite)) {
      throw FormatException('Non-finite value in ${file.path}');
    }
    yield row;
  }
}

List<UlissAcceleration> readUlissAcceleration(File file) => [
  for (final row in readUlissNumericRows(file))
    ((row[0] * 1000000 + row[1] / 1000).round(), row[2], row[3], row[4]),
];

/// Replays the raw Walking detector and cadence components, with the usual
/// one-second sensor heartbeat and no GPS stationary lock.
class UlissCadenceReplay {
  final _detector = OxfordStepDetector();
  final _gate = StepMotionGate();
  final _cadence = CadenceCalculatorService();
  var _lastTimeUs = 0;
  var _lastEmissionUs = 0;
  var _accepted = 0;
  var cadenceSpm = 0;

  void add(UlissAcceleration sample) {
    final (timeUs, x, y, z) = sample;
    if (timeUs <= _lastTimeUs) return;
    _lastTimeUs = timeUs;
    final events = _detector.addSample(timeUs, x, y, z);
    if (events.isEmpty && timeUs - _lastEmissionUs < 1000000) return;
    _lastEmissionUs = timeUs;
    final now = DateTime.fromMicrosecondsSinceEpoch(timeUs, isUtc: true);
    _accepted += _gate
        .evaluate(
          rawDelta: events.length,
          now: now,
          isOutdoorGpsStationaryLocked: false,
        )
        .acceptedDelta;
    cadenceSpm = _cadence.computeInstantCadence(
      activeSteps: _accepted,
      timestamp: now,
    );
  }
}
