import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/cap_alstm_iod_classifier.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/cap_alstm_model.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';

import 'ciod_dataset_adapter.dart';

const _indoor = IndoorOutdoorState.indoor;
const _outdoor = IndoorOutdoorState.outdoor;
const _ciodHash =
    '46da63af4ee24190f7db0524a1ae3b8d685a11078548c8ece4489b1a751abfe1';
const _externalHeader =
    'recording,cluster,scenario,label,second,daytime,light,mag,acc,'
    'gps_accuracy,gps_speed,pressure,pressure_delta_10s';

class BinaryIodScores {
  // Actual indoor/outdoor rows, predicted indoor/outdoor/other columns.
  final _counts = List<int>.filled(6, 0);

  void record(IndoorOutdoorState truth, IndoorOutdoorState prediction) {
    final row = switch (truth) {
      _indoor => 0,
      _outdoor => 3,
      _ => throw ArgumentError.value(truth, 'truth', 'Expected a binary label'),
    };
    final column = switch (prediction) {
      _indoor => 0,
      _outdoor => 1,
      _ => 2,
    };
    _counts[row + column]++;
  }

  void add(BinaryIodScores other) {
    for (var i = 0; i < _counts.length; i++) {
      _counts[i] += other._counts[i];
    }
  }

  double? _ratio(int numerator, int denominator) =>
      denominator == 0 ? null : numerator / denominator;

  int get _indoorTotal => _counts[0] + _counts[1] + _counts[2];
  int get _outdoorTotal => _counts[3] + _counts[4] + _counts[5];
  int get total => _indoorTotal + _outdoorTotal;

  double? get macroF1 {
    if (_indoorTotal == 0 || _outdoorTotal == 0) return null;
    final indoorF1 = 2 * _counts[0] / (_indoorTotal + _counts[0] + _counts[3]);
    final outdoorF1 =
        2 * _counts[4] / (_outdoorTotal + _counts[1] + _counts[4]);
    return (indoorF1 + outdoorF1) / 2;
  }

  Map<String, Object?> toJson() => {
    'samples': total,
    'indoor_support': _indoorTotal,
    'outdoor_support': _outdoorTotal,
    'coverage': _ratio(total - _counts[2] - _counts[5], total),
    'accuracy': _ratio(_counts[0] + _counts[4], total),
    'macro_f1': macroF1,
    'indoor_recall': _ratio(_counts[0], _indoorTotal),
    'outdoor_recall': _ratio(_counts[4], _outdoorTotal),
    'indoor_precision': _ratio(_counts[0], _counts[0] + _counts[3]),
    'outdoor_precision': _ratio(_counts[4], _counts[1] + _counts[4]),
    'predicted_columns': ['indoor', 'outdoor', 'abstained_or_transition'],
    'confusion': {
      'indoor': _counts.sublist(0, 3),
      'outdoor': _counts.sublist(3),
    },
  };
}

typedef _Epoch = ({
  String recording,
  String cluster,
  String scenario,
  IndoorOutdoorState truth,
  IodSensorSnapshot snapshot,
});

Future<Map<String, Object?>> evaluatePublicIod(
  String dataset,
  File source,
) async {
  final digest = (await sha256.bind(source.openRead()).single).toString();
  final epochs = dataset == 'ciod'
      ? await _readCiod(source, digest)
      : await _readExternal(source);
  final platforms = dataset == 'advio'
      ? ['ios', 'ios_without_gps_barometer']
      : ['android', 'ios'];
  final reports = await Future.wait([
    for (final platform in platforms)
      Isolate.run(() => _comparePlatform(platform, epochs)),
  ]);
  return {
    'dataset': dataset,
    'input_sha256': digest,
    'samples': epochs.length,
    'recordings': epochs.map((e) => e.recording).toSet().length,
    'clusters': epochs.map((e) => e.cluster).toSet().length,
    'platforms': {
      for (var i = 0; i < platforms.length; i++) platforms[i]: reports[i],
    },
  };
}

Future<List<_Epoch>> _readCiod(File file, String digest) async {
  if (digest != _ciodHash) throw const FormatException('CIOD SHA-256 mismatch');
  final samples = await CiodDatasetAdapter.parseCsvFile(
    file: file,
    targetSessionIndices: {for (var i = 72; i <= 84; i++) i},
    maxSamplesPerSession: 0,
  );
  if (samples.length != 201731 ||
      samples.map((s) => s.sessionId).toSet().length != 13 ||
      samples.any(
        (s) => s.groundTruth != _indoor && s.groundTruth != _outdoor,
      )) {
    throw const FormatException('Unexpected CIOD holdout partition');
  }
  return [
    for (final s in samples)
      (
        recording: s.sessionId,
        cluster: s.sessionId,
        scenario: 'all',
        truth: s.groundTruth,
        snapshot: s.snapshot,
      ),
  ];
}

Future<List<_Epoch>> _readExternal(File file) async {
  final lines = await file.readAsLines();
  if (lines.isEmpty || lines.first != _externalHeader) {
    throw const FormatException('Expected the public IOD epoch CSV header');
  }
  final epochs = <_Epoch>[];
  final seenRecordings = <String>{};
  for (final line in lines.skip(1)) {
    final fields = line.split(',');
    if (fields.length != 13) throw FormatException('Invalid epoch row: $line');
    final [
      recording,
      cluster,
      scenario,
      label,
      second,
      daytime,
      light,
      mag,
      acc,
      gpsAccuracy,
      gpsSpeed,
      pressure,
      pressureDelta,
    ] = fields;
    final truth = switch (label) {
      'indoor' => _indoor,
      'outdoor' => _outdoor,
      _ => throw FormatException('Invalid environment label: $label'),
    };
    if (daytime != '1' && daytime != '0') {
      throw FormatException('Invalid daytime value: $daytime');
    }
    final previous = epochs.lastOrNull;
    if (previous?.recording != recording && !seenRecordings.add(recording)) {
      throw FormatException('Discontiguous recording: $recording');
    }
    final s = IodSensorSnapshot(
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        int.parse(second) * 1000,
        isUtc: true,
      ),
      hasLightSensor: light.isNotEmpty,
      ambientLux: _sensor(light),
      hasImuData: true,
      magneticMagnitudeMean: _sensor(mag),
      accelMagnitudeMean: _sensor(acc),
      hasGpsFix: gpsAccuracy.isNotEmpty,
      horizontalAccuracy: _sensor(gpsAccuracy),
      speed: _sensor(gpsSpeed),
      hasBarometer: pressure.isNotEmpty,
      pressureHpa: _sensor(pressure),
      pressureDelta10sHpa: _sensor(pressureDelta),
      isNightTime: daytime == '0',
    );
    if (previous?.recording == recording &&
        (!s.timestamp.isAfter(previous!.snapshot.timestamp) ||
            previous.cluster != cluster ||
            previous.scenario != scenario)) {
      throw FormatException(
        'Invalid recording chronology or metadata: $recording',
      );
    }
    epochs.add((
      recording: recording,
      cluster: cluster,
      scenario: scenario,
      truth: truth,
      snapshot: s,
    ));
  }
  if (!epochs.any((e) => e.truth == _indoor) ||
      !epochs.any((e) => e.truth == _outdoor)) {
    throw const FormatException('External benchmark must contain both labels');
  }
  return epochs;
}

double? _sensor(String value) {
  if (value.isEmpty) return null;
  final number = double.parse(value);
  if (!number.isFinite) throw FormatException('Invalid sensor value: $value');
  return number;
}

Future<Map<String, Object?>> _comparePlatform(
  String platform,
  List<_Epoch> epochs,
) async {
  final android = platform == 'android';
  final checkpoint = android
      ? 'cap_alstm_4ch_mobile_w12_wbce'
      : 'cap_alstm_3ch_ios_lightfree_w12_wbce';
  final weightsDir =
      Platform.environment['AETRON_IOD_WEIGHTS_DIR'] ?? 'assets/models/iod';
  final bytes = await File('$weightsDir/$checkpoint.json').readAsBytes();
  final model = CapAlstmModel.fromJson(
    jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
  );
  final expectedFeatures = [if (android) 'Light', 'Mag', 'Acc', 'Daytime'];
  if (model.features.join(',') != expectedFeatures.join(',')) {
    throw FormatException('Unexpected input features for $checkpoint');
  }
  final runtime = IodCompositeClassifier.liveMobile();
  final candidate = IodCompositeClassifier.capAlstm(
    classifier: CapAlstmIodClassifier(model: model, modelVersion: checkpoint),
  );
  final runtimeTotal = BinaryIodScores();
  final candidateTotal = BinaryIodScores();
  final byCluster = <String, (BinaryIodScores, BinaryIodScores)>{};
  final byScenario = <String, (BinaryIodScores, BinaryIodScores)>{};
  final branches = <String, int>{};
  final includeContext = platform != 'ios_without_gps_barometer';
  var gpsEpochs = 0;
  var pressureEpochs = 0;
  String? recording;

  for (final e in epochs) {
    if (recording != e.recording) {
      runtime.reset();
      candidate.reset();
      recording = e.recording;
    }
    final input = _platformInput(
      e.snapshot,
      android: android,
      includeContext: includeContext,
    );
    if (input.hasGpsFix) gpsEpochs++;
    if (input.hasBarometer) pressureEpochs++;
    final live = runtime.predict(input);
    final trial = candidate.predict(input);
    if (!live.isObservationalOnly || !trial.isObservationalOnly) {
      throw StateError('Expected observational IOD outputs');
    }
    branches.update(live.modelVersion, (n) => n + 1, ifAbsent: () => 1);
    runtimeTotal.record(e.truth, live.state);
    candidateTotal.record(e.truth, trial.state);
    for (final (map, key) in [
      (byCluster, e.cluster),
      (byScenario, e.scenario),
    ]) {
      final (runtimeGroup, candidateGroup) = map.putIfAbsent(
        key,
        () => (BinaryIodScores(), BinaryIodScores()),
      );
      runtimeGroup.record(e.truth, live.state);
      candidateGroup.record(e.truth, trial.state);
    }
  }
  return {
    'runtime_model_versions': branches,
    'candidate_checkpoint': checkpoint,
    'candidate_sha256': sha256.convert(bytes).toString(),
    'features': expectedFeatures,
    'runtime_gps_epochs': gpsEpochs,
    'runtime_pressure_epochs': pressureEpochs,
    'runtime': runtimeTotal.toJson(),
    'candidate': candidateTotal.toJson(),
    'delta_macro_f1': candidateTotal.macroF1! - runtimeTotal.macroF1!,
    'paired_cluster_bootstrap': _pairedBootstrap(byCluster.values.toList()),
    'by_scenario': {
      for (final entry in byScenario.entries)
        entry.key: {
          'runtime': entry.value.$1.toJson(),
          'candidate': entry.value.$2.toJson(),
        },
    },
  };
}

IodSensorSnapshot _platformInput(
  IodSensorSnapshot s, {
  required bool android,
  required bool includeContext,
}) => IodSensorSnapshot(
  timestamp: s.timestamp,
  hasLightSensor: android && s.hasLightSensor,
  ambientLux: android ? s.ambientLux : null,
  hasImuData: s.hasImuData,
  magneticMagnitudeMean: s.magneticMagnitudeMean,
  accelMagnitudeMean: s.accelMagnitudeMean,
  isNightTime: s.isNightTime,
  hasGpsFix: includeContext && s.hasGpsFix,
  horizontalAccuracy: includeContext ? s.horizontalAccuracy : null,
  speed: includeContext ? s.speed : null,
  hasBarometer: includeContext && s.hasBarometer,
  pressureHpa: includeContext ? s.pressureHpa : null,
  pressureDelta10sHpa: includeContext ? s.pressureDelta10sHpa : null,
);

Map<String, Object?> _pairedBootstrap(
  List<(BinaryIodScores, BinaryIodScores)> clusters,
) {
  final random = Random(20261128);
  final deltas = <double>[];
  const resamples = 2000;
  for (var i = 0; i < resamples; i++) {
    final baseline = BinaryIodScores();
    final candidate = BinaryIodScores();
    for (var j = 0; j < clusters.length; j++) {
      final pair = clusters[random.nextInt(clusters.length)];
      baseline.add(pair.$1);
      candidate.add(pair.$2);
    }
    final a = baseline.macroF1;
    final b = candidate.macroF1;
    if (a != null && b != null) deltas.add(b - a);
  }
  deltas.sort();
  return {
    'requested_resamples': resamples,
    'usable_resamples': deltas.length,
    'delta_macro_f1_95ci': deltas.isEmpty
        ? null
        : [
            deltas[((deltas.length - 1) * .025).floor()],
            deltas[((deltas.length - 1) * .975).ceil()],
          ],
  };
}
