import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

const _fixturePath = 'test/helpers/benchmark/wp15_g04_met_energy_fixtures.json';
const _expectedFixtureSha256 =
    '07380519948cfea200a76726bb136a4f4ad64434ea663c3742f05da8001ebf8a';

double _decodeTaggedNumeric(Object? raw) {
  if (raw is num) return raw.toDouble();
  if (raw is String) {
    return switch (raw) {
      '__NAN__' => double.nan,
      '__POS_INF__' => double.infinity,
      '__NEG_INF__' => double.negativeInfinity,
      _ => double.parse(raw),
    };
  }
  throw ArgumentError('Unsupported numeric token: $raw');
}

UserProfile _makeProfile({required double weightKg, required String gender}) {
  final epoch = DateTime.utc(2026, 1, 1);
  return UserProfile(
    id: 'wp15-g04-profile',
    userId: 'wp15-g04-user',
    weightKg: weightKg,
    heightCm: 175.0,
    gender: gender,
    createdAt: epoch,
    updatedAt: epoch,
  );
}

void main() {
  final rawBytes = File(_fixturePath).readAsBytesSync();
  final actualSha256 = sha256.convert(rawBytes).toString();
  final fixture = jsonDecode(utf8.decode(rawBytes)) as Map<String, dynamic>;
  final kmPerMile = (fixture['km_per_mile'] as num).toDouble();

  test('matches the published Running speed ranges and leaves gaps open', () {
    for (final (minimum, maximum, code, met) in [
      (4.0, 4.2, '12028', 6.5),
      (4.3, 4.8, '12029', 7.8),
      (5.0, 5.2, '12030', 8.5),
      (5.5, 5.8, '12045', 9.0),
      (6.0, 6.3, '12050', 9.3),
      (9.3, 9.6, '12115', 14.8),
    ]) {
      for (final mph in [minimum, maximum]) {
        expect(
          UserProfile.publishedRunningMetForSpeed(mph * kmPerMile),
          (code: code, met: met),
        );
      }
    }
    for (final mph in [0, 3.5, 4.25, 4.9, 5.3, 6.7, 9.7, double.infinity]) {
      expect(UserProfile.publishedRunningMetForSpeed(mph * kmPerMile), isNull);
    }
  });

  test('EC-P6-01 computes a matched Cycling estimate using exact milliseconds', () {
    final profile = _makeProfile(weightKg: 100, gender: 'male');
    final exact = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
      profile: profile,
      activityType: 'Cycling',
      distanceMeters: 14.439392,
      durationSec: 1,
      movingDurationSec: 1,
      elapsedActiveMs: 1900,
      supportedMovingMs: 1900,
    );
    expect(exact.speedKmh, closeTo(27.358848, 1e-9));
    expect(exact.metCode, '01050');
    expect(exact.unroundedKcal, closeTo(0.6333333333333333, 1e-9));
    expect(exact.kcal, 1);

    final missingSupport = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
      profile: profile,
      activityType: 'Cycling',
      distanceMeters: 14.439392,
      durationSec: 1,
      movingDurationSec: 1,
      elapsedActiveMs: 1900,
    );
    expect(missingSupport.kcal, 0);
    expect(missingSupport.metCode, isNull);
  });

  group('WP-15 G04 T15-MET-TABLE (Independent Dart Verification)', () {
    test('shared fixture SHA-256 matches pinned digest', () {
      expect(actualSha256, equals(_expectedFixtureSha256));
    });

    test('all 38 published rows / 35 unique 2024 Compendium codes match exactly', () {
      final rows = (fixture['published_rows'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final expectedCounts =
          fixture['expected_counts'] as Map<String, dynamic>;
      expect(rows.length, equals(expectedCounts['published_rows']));

      final uniqueByMode = <String, Set<String>>{
        'walking': <String>{},
        'running': <String>{},
        'cycling': <String>{},
      };

      for (final row in rows) {
        final activity = row['activity'] as String;
        final mph = (row['mph'] as num).toDouble();
        final expectedCode = row['expected_code'] as String;
        final expectedMet = (row['expected_met'] as num).toDouble();

        final result = UserProfile.compendiumDistanceMet(
          activityType: activity,
          speedKmh: mph * kmPerMile,
        );
        expect(
          result,
          isNotNull,
          reason: 'Missing MET entry for $activity at $mph mph',
        );
        expect(
          result!.code,
          equals(expectedCode),
          reason: 'Code mismatch for $activity at $mph mph',
        );
        expect(
          result.met,
          equals(expectedMet),
          reason: 'MET mismatch for $activity at $mph mph',
        );
        uniqueByMode[activity]!.add(result.code);
      }

      expect(uniqueByMode['walking']!.length, expectedCounts['walking_codes']);
      expect(uniqueByMode['running']!.length, expectedCounts['running_codes']);
      expect(uniqueByMode['cycling']!.length, expectedCounts['cycling_codes']);
      final allUnique = {
        ...uniqueByMode['walking']!,
        ...uniqueByMode['running']!,
        ...uniqueByMode['cycling']!,
      };
      expect(allUnique.length, equals(expectedCounts['unique_codes']));
    });

    test(
      'exact midpoint boundaries (threshold +- 1e-6, exact threshold, Cycling <= 20.0)',
      () {
        final boundaries = (fixture['midpoint_boundaries'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(boundaries.length, equals(87));

        for (final row in boundaries) {
          final activity = row['activity'] as String;
          final mph = (row['mph'] as num).toDouble();
          final expectedCode = row['expected_code'] as String;
          final expectedMet = (row['expected_met'] as num).toDouble();

          final result = UserProfile.compendiumDistanceMet(
            activityType: activity,
            speedKmh: mph * kmPerMile,
          );
          expect(
            result,
            isNotNull,
            reason: 'Boundary failed for $activity @ $mph mph (${row['position']})',
          );
          expect(
            result!.code,
            equals(expectedCode),
            reason:
                'Boundary code mismatch for $activity @ $mph mph (${row['position']} of ${row['threshold_mph']})',
          );
          expect(
            result.met,
            equals(expectedMet),
            reason:
                'Boundary MET mismatch for $activity @ $mph mph (${row['position']} of ${row['threshold_mph']})',
          );
        }

        // Explicit IEEE-754 cycling closed upper-bound check: <= 20.0 mph -> 01050, > 20.0 -> 01060
        expect(
          UserProfile.compendiumDistanceMet(
            activityType: 'cycling',
            speedKmh: 19.999999 * kmPerMile,
          ),
          equals((code: '01050', met: 12.0)),
        );
        expect(
          UserProfile.compendiumDistanceMet(
            activityType: 'cycling',
            speedKmh: 20.0 * kmPerMile,
          ),
          equals((code: '01050', met: 12.0)),
        );
        expect(
          UserProfile.compendiumDistanceMet(
            activityType: 'cycling',
            speedKmh: 20.000001 * kmPerMile,
          ),
          equals((code: '01060', met: 16.8)),
        );
      },
    );

    test('extreme speed clamping matches independent reference across all modes', () {
      final cases = (fixture['extreme_clamping'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      for (final row in cases) {
        final activity = row['activity'] as String;
        final mph = (row['mph'] as num).toDouble();
        final result = UserProfile.compendiumDistanceMet(
          activityType: activity,
          speedKmh: mph * kmPerMile,
        );
        expect(result?.code, equals(row['expected_code']));
        expect(result?.met, equals((row['expected_met'] as num).toDouble()));
      }
    });

    test('activity case variants and unsupported activities behave identically', () {
      final cases = (fixture['case_variants'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      for (final row in cases) {
        final activity = row['activity'] as String;
        final mph = (row['mph'] as num).toDouble();
        final result = UserProfile.compendiumDistanceMet(
          activityType: activity,
          speedKmh: mph * kmPerMile,
        );
        if (row['expected_code'] == null) {
          expect(result, isNull, reason: '$activity should not be in distance MET table');
        } else {
          expect(result?.code, equals(row['expected_code']));
          expect(result?.met, equals((row['expected_met'] as num).toDouble()));
        }
      }
    });

    test('invalid speeds decoded from tagged strings map to general/self-selected codes', () {
      final cases = (fixture['invalid_speeds'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      for (final row in cases) {
        final activity = row['activity'] as String;
        final speedKmh = _decodeTaggedNumeric(row['speed_kmh_token']);
        final result = UserProfile.compendiumDistanceMet(
          activityType: activity,
          speedKmh: speedKmh,
        );
        expect(
          result?.code,
          equals(row['expected_code']),
          reason: '$activity invalid speed token ${row['speed_kmh_token']}',
        );
        expect(
          result?.met,
          equals((row['expected_met'] as num).toDouble()),
          reason: '$activity invalid speed token ${row['speed_kmh_token']}',
        );
      }
    });

    test(
      '9,000-point monotonicity sweep (0.01..30.00 mph) is non-decreasing and matches canonical cross-language SHA-256',
      () {
        final grid = fixture['monotonicity_grid'] as Map<String, dynamic>;
        final modes = (grid['modes'] as List<dynamic>).cast<String>();
        final start = grid['start_hundredths'] as int;
        final end = grid['end_hundredths'] as int;
        final expectedGridSha = grid['canonical_table_sha256'] as String;

        final lines = <String>[];
        for (final mode in modes) {
          var prevMet = 0.0;
          for (var h = start; h <= end; h++) {
            final mph = h / 100.0;
            final entry = UserProfile.compendiumDistanceMet(
              activityType: mode,
              speedKmh: mph * kmPerMile,
            );
            expect(entry, isNotNull);
            expect(
              entry!.met,
              greaterThanOrEqualTo(prevMet),
              reason: 'Monotonicity violation for $mode at $mph mph: ${entry.met} < $prevMet',
            );
            prevMet = entry.met;
            lines.add('$mode:$h:${entry.code}:${entry.met.toStringAsFixed(1)}');
          }
        }

        expect(lines.length, equals(9000));
        final actualGridSha = sha256.convert(utf8.encode(lines.join('\n'))).toString();
        expect(actualGridSha, equals(expectedGridSha));
      },
    );
  });

  group('WP-15 G04 T15-ENERGY-FORMULA (Independent Dart Verification)', () {
    test(
      'unrounded kcal <= 1e-9 tolerance, exact integer rounding, zero gender sensitivity, zero-distance/moving policy',
      () {
        final cases = (fixture['energy_formula_cases'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(cases.length, greaterThanOrEqualTo(20));

        for (final row in cases) {
          final id = row['id'] as String;
          final activity = row['activity'] as String;
          final weightKg = _decodeTaggedNumeric(row['weight_kg']);
          final distanceM = (row['distance_m'] as num).toDouble();
          final elapsedSec = row['elapsed_sec'] as int;
          final movingSec = row['moving_sec'] as int?;
          final gender = row['gender'] as String;
          final expectedUnrounded =
              (row['expected_unrounded_kcal'] as num).toDouble();
          final expectedRounded = row['expected_rounded_kcal'] as int;

          final activeSec = movingSec ?? elapsedSec;
          final distKm = WorkoutMetricsCalculator.distanceMetersToKm(distanceM);
          final avgMovingSpeedKmh = WorkoutMetricsCalculator.computeAverageSpeedKmh(
            distanceKm: distKm,
            durationSec: activeSec,
          );

          final profile = _makeProfile(weightKg: weightKg, gender: gender);
          final unrounded = profile.calculateCalories(
            activityType: activity,
            distanceKm: distKm,
            speedKmh: avgMovingSpeedKmh,
            durationSec: elapsedSec,
            movingDurationSec: movingSec,
          );
          final rounded = WorkoutMetricsCalculator.computeCaloriesKcal(
            profile: profile,
            activityType: activity,
            distanceMeters: distanceM,
            durationSec: elapsedSec,
            movingDurationSec: movingSec,
          );

          expect(
            unrounded,
            closeTo(expectedUnrounded, 1e-9),
            reason: '$id unrounded kcal mismatch',
          );
          expect(
            rounded,
            equals(expectedRounded),
            reason: '$id integer rounded kcal mismatch',
          );

          // Verify zero gender sensitivity across male and female profiles.
          final otherGender = gender == 'male' ? 'female' : 'male';
          final otherProfile = _makeProfile(
            weightKg: weightKg,
            gender: otherGender,
          );
          final otherUnrounded = otherProfile.calculateCalories(
            activityType: activity,
            distanceKm: distKm,
            speedKmh: avgMovingSpeedKmh,
            durationSec: elapsedSec,
            movingDurationSec: movingSec,
          );
          expect(
            otherUnrounded,
            equals(unrounded),
            reason: '$id must exhibit zero gender sensitivity',
          );
        }
      },
    );
  });
}

