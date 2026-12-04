import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_step_length_fallback.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:flutter_test/flutter_test.dart';

// The candidates live only in this research test. Each returns null when its
// required inputs are unavailable rather than imputing a population value.
const _strideTimeMale = [
  (0.500, 2.170),
  (0.649, 2.060),
  (0.664, 2.015),
  (0.678, 1.960),
  (0.687, 1.880),
  (0.694, 1.740),
  (0.698, 1.590),
  (0.706, 1.490),
  (0.713, 1.410),
  (0.720, 1.330),
  (0.748, 1.260),
  (0.800, 1.080),
  (double.infinity, 0.830),
];

const _strideTimeFemale = [
  (0.500, 2.170),
  (0.578, 2.080),
  (0.607, 1.920),
  (0.667, 1.720),
  (0.704, 1.500),
  (0.720, 1.400),
  (0.735, 1.260),
  (0.800, 1.110),
  (double.infinity, 0.826),
];

bool _positive(double? value) => value != null && value.isFinite && value > 0;

double? _sexCoefficient(String? sex, double male, double female) =>
    switch (sex) {
      'male' => male,
      'female' => female,
      _ => null,
    };

// Tian et al., 10.1109/JSEN.2015.2510364 §III.D Eq. (9).
double? _tianStep(
  double? heightM,
  double? stepPeriodS,
  String? sex, {
  bool initialStepFromRest = false,
}) {
  // Tian §III.D uses the height-only Eq. (2) for the initial step.
  if (initialStepFromRest && stepPeriodS == null) {
    return _pratamaStep(heightM, sex);
  }
  final k = _sexCoefficient(sex, 0.3139, 0.2975);
  if (k == null || !_positive(heightM) || !_positive(stepPeriodS)) return null;
  return k * heightM! * math.sqrt(1 / stepPeriodS!);
}

// Pratama et al., 10.1109/ICSEngT.2012.6339316 §II.D Eq. (3).
double? _pratamaStep(double? heightM, String? sex) {
  final k = _sexCoefficient(sex, 0.415, 0.413);
  if (k == null || !_positive(heightM)) return null;
  return k * heightM!;
}

// Zrenner et al., 10.3390/s18124194 Table 3 and Eqs. (4)–(5).
// This returns a two-step stride. It does not segment phone IMU data.
double? _zrennerStride(double? heightM, double? stridePeriodS, String? sex) {
  final table = switch (sex) {
    'male' => _strideTimeMale,
    'female' => _strideTimeFemale,
    _ => null,
  };
  if (table == null || !_positive(heightM) || !_positive(stridePeriodS)) {
    return null;
  }
  final (_, relativeLength) = table.firstWhere(
    (row) => stridePeriodS! <= row.$1,
  );
  return heightM! * relativeLength;
}

// Malisoux et al., 10.1177/23259671231204629 Table 5, with speed in km/h.
double? _malisouxStep(double? ageYears, double? heightM, double? speedKmh) {
  if (!_positive(ageYears) || !_positive(heightM) || !_positive(speedKmh)) {
    return null;
  }
  return -0.255 - 0.001 * ageYears! + 0.279 * heightM! + 0.083 * speedKmh!;
}

void main() {
  test(
    'published Tian and Pratama equations match independent unit vectors',
    () {
      expect(_tianStep(1.75, 0.50, 'male'), closeTo(0.776862865151, 1e-12));
      expect(_tianStep(1.75, 0.50, 'female'), closeTo(0.736274935910, 1e-12));
      expect(_tianStep(1.75, 0.625, 'male'), closeTo(0.694847270269, 1e-12));
      expect(_tianStep(1.75, 0.625, 'female'), closeTo(0.658544322730, 1e-12));
      expect(_pratamaStep(1.75, 'male'), closeTo(0.72625, 1e-12));
      expect(_pratamaStep(1.75, 'female'), closeTo(0.72275, 1e-12));
    },
  );

  test('Zrenner preserves Table 3 bin boundaries and two-step units', () {
    expect(_zrennerStride(1.75, 160 / 200, 'male'), closeTo(1.89000, 1e-12));
    expect(_zrennerStride(1.75, 161 / 200, 'male'), closeTo(1.45250, 1e-12));
    expect(_zrennerStride(1.75, 160 / 200, 'female'), closeTo(1.94250, 1e-12));
    expect(_zrennerStride(1.75, 161 / 200, 'female'), closeTo(1.44550, 1e-12));
    expect(_zrennerStride(1, 0.748, 'male'), 1.260);
    expect(_zrennerStride(1, 0.735, 'female'), 1.260);
    expect(_zrennerStride(1, 0.500, 'male'), 2.170);
    expect(_zrennerStride(1, 0.500, 'female'), 2.170);
  });

  test('Malisoux velocity coefficient uses km/h, not m/s', () {
    expect(_malisouxStep(29, 1.75, 10), closeTo(1.03425, 1e-12));
    expect(_malisouxStep(29, 1.75, 11), closeTo(1.11725, 1e-12));
  });

  test(
    'candidate unavailable is separate from the existing fallback estimates',
    () {
      expect(_tianStep(null, 0.5, 'male'), isNull);
      expect(_tianStep(1.75, null, 'male'), isNull);
      expect(
        _tianStep(1.75, null, 'male', initialStepFromRest: true),
        closeTo(0.72625, 1e-12),
      );
      expect(_tianStep(null, null, 'male', initialStepFromRest: true), isNull);
      expect(_tianStep(1.75, 0.5, null), isNull);
      expect(_pratamaStep(null, 'male'), isNull);
      expect(_pratamaStep(1.75, null), isNull);
      expect(_pratamaStep(1.75, 'male'), isNotNull);
      expect(_zrennerStride(1.75, null, 'male'), isNull);
      expect(_zrennerStride(null, 0.8, 'male'), isNull);
      expect(_malisouxStep(29, 1.75, null), isNull);
      expect(_malisouxStep(29, null, 10), isNull);
      expect(_malisouxStep(29, 1.75, 10), isNotNull);
      expect(
        ResearchStepLengthFallback.estimateMeters(
          activityType: 'walking',
          heightCm: null,
        ),
        ResearchStepLengthFallback.walkingMeanStepMeters,
      );
      expect(
        ResearchStepLengthFallback.estimateMeters(
          activityType: 'running',
          heightCm: null,
        ),
        ResearchStepLengthFallback.runningMeanStepMeters,
      );
    },
  );

  final input = Platform.environment['AETRON_WP11_INPUT'];
  test(
    'fixed step length equations versus Aetron on Walking and Running sessions',
    () {
      final data =
          jsonDecode(File(input!).readAsStringSync()) as Map<String, dynamic>;
      final receipt = <String, Object>{};
      for (final (mode, expectedTrials) in [
        ('walking', 114),
        ('running', 84),
      ]) {
        final walking = mode == 'walking';
        final rows = data[mode] as List;
        expect(rows, hasLength(expectedTrials));
        final panels = <String, _Panel>{};
        final missing = {
          'no_cadence': _Panel(),
          'no_height': _Panel(),
          'neither': _Panel(),
        };
        final paceByPerson = <String>{};

        for (final item in rows) {
          final row = item as Map<String, dynamic>;
          final heightM = (row['height_m'] as num).toDouble();
          final stepFrequency = (row['step_frequency_hz'] as num).toDouble();
          final truth = (row['reference_mean_step_m'] as num).toDouble();
          final sex = row['group_sex'] as String;
          final pace = row['group'] as String;
          final hand = row['placement'] == 'hand';
          final inTianHeight = heightM >= 1.56 && heightM <= 1.83;
          expect(_positive(truth), isTrue);
          expect(_positive(stepFrequency), isTrue);
          if (walking) {
            expect(
              ResearchWalkingStepLength.estimateHeightPriorMeters(
                heightMeters: heightM,
                profileGroup: sex,
              ),
              _pratamaStep(heightM, sex),
            );
          }

          Map<String, double?> estimates(double? h, double? f) {
            final cadence = f == null ? null : (60 * f).round();
            final heightCm = h == null ? null : h * 100;
            final adaptive = walking
                ? ResearchWalkingStepLength.estimateMeters(
                    activityType: mode,
                    heightCm: heightCm,
                    cadenceSpm: cadence,
                  )
                : ResearchRunningStepLength.estimateMeters(
                    activityType: mode,
                    heightCm: heightCm,
                    cadenceSpm: cadence,
                  );
            final stride = walking
                ? null
                : _zrennerStride(h, f == null ? null : 2 / f, sex);
            return {
              'aetron_adaptive': adaptive,
              'aetron_current_with_fallback':
                  adaptive ??
                  ResearchStepLengthFallback.estimateMeters(
                    activityType: mode,
                    heightCm: heightCm,
                  ),
              if (walking) 'tian': _tianStep(h, f == null ? null : 1 / f, sex),
              if (walking) 'pratama': _pratamaStep(h, sex),
              if (!walking)
                'zrenner_stride_pair_mean': stride == null ? null : stride / 2,
              if (!walking)
                'malisoux_with_lab_speed': _malisouxStep(
                  (row['age_years'] as num).toDouble(),
                  h,
                  (row['belt_speed_kmh'] as num).toDouble(),
                ),
            };
          }

          final available = estimates(heightM, stepFrequency);
          paceByPerson.add(row['subject'] as String);
          for (final label in [
            'all',
            'pace / $pace',
            if (hand) 'hand',
            if (hand && inTianHeight) 'hand_and_tian_height_range',
            if (available['aetron_adaptive'] != null) 'aetron_adaptive_support',
          ]) {
            panels.putIfAbsent(label, _Panel.new).add(truth, available);
          }
          missing['no_cadence']!.add(truth, estimates(heightM, null));
          missing['no_height']!.add(truth, estimates(null, stepFrequency));
          missing['neither']!.add(truth, estimates(null, null));
        }
        receipt[mode] = {
          'subjects': paceByPerson.length,
          'complete_input_panels': panels.map(
            (k, v) => MapEntry(k, v.summary()),
          ),
          'missing_input_panels': missing.map(
            (k, v) => MapEntry(k, v.summary()),
          ),
        };
      }
      final output = Platform.environment['AETRON_WP11_RESULT'];
      if (output != null) {
        final result = const JsonEncoder.withIndent('  ').convert(receipt);
        File(output).writeAsStringSync('$result\n');
      }
    },
    tags: 'external-data',
    skip: input == null
        ? 'Requires AETRON_WP11_INPUT from fixed preparation'
        : false,
  );
}

class _Panel {
  var _offered = 0;
  final _errors = <String, List<double>>{};

  void add(double reference, Map<String, double?> estimates) {
    _offered++;
    for (final entry in estimates.entries) {
      final errors = _errors.putIfAbsent(entry.key, () => []);
      final value = entry.value;
      if (value != null) errors.add(100 * (value - reference));
    }
  }

  Map<String, Object> summary() => {
    'offered': _offered,
    'methods': _errors.map((name, errors) {
      final n = errors.length;
      final hasOutput = n > 0;
      return MapEntry(name, {
        'scored': n,
        'unavailable': _offered - n,
        'mae_cm': hasOutput
            ? errors.fold(0.0, (a, b) => a + b.abs()) / n
            : null,
        'rmse_cm': hasOutput
            ? math.sqrt(errors.fold(0.0, (a, b) => a + b * b) / n)
            : null,
        'bias_cm': hasOutput ? errors.reduce((a, b) => a + b) / n : null,
      });
    }),
  };
}
