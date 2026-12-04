import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:flutter_test/flutter_test.dart';

const String _kFixturePath =
    'test/helpers/benchmark/p6_measurement_coverage_fixtures.json';
const String _kPinnedFixtureSha256 =
    '5149a78af6d3e23f217a58ac8da83afdf25853a6238180164db26c9eb3a2317e';

Object? _decodeTaggedFloats(Object? value) {
  if (value == '__NAN__') return double.nan;
  if (value == '__POS_INF__') return double.infinity;
  if (value == '__NEG_INF__') return double.negativeInfinity;
  if (value is List) {
    return [for (final item in value) _decodeTaggedFloats(item)];
  }
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key as String: _decodeTaggedFloats(entry.value),
    };
  }
  return value;
}

Map<String, Object?> _deepCopyMap(Map<String, Object?> source) {
  return <String, Object?>{
    for (final entry in source.entries)
      entry.key: entry.value is Map<String, Object?>
          ? _deepCopyMap(entry.value as Map<String, Object?>)
          : entry.value is List
          ? List<Object?>.from(entry.value as List)
          : entry.value,
  };
}

void main() {
  final fixtureBytes = File(_kFixturePath).readAsBytesSync();
  final fixtureMap =
      jsonDecode(utf8.decode(fixtureBytes)) as Map<String, dynamic>;

  final validById = <String, Map<String, Object?>>{};
  for (final raw in fixtureMap['valid_cases'] as List<dynamic>) {
    final entry = raw as Map<String, dynamic>;
    validById[entry['id'] as String] =
        _decodeTaggedFloats(entry['payload']) as Map<String, Object?>;
  }

  Object? materializeInvalidPayload(Map<String, dynamic> entry) {
    if (entry.containsKey('payload')) {
      return _decodeTaggedFloats(entry['payload']);
    }
    final baseId = entry['base_valid_id'] as String;
    final payload = _deepCopyMap(validById[baseId]!);
    final omit = entry['omit'] as List<dynamic>?;
    if (omit != null) {
      for (final key in omit) {
        payload.remove(key as String);
      }
    }
    final patch = entry['patch'] as Map<String, dynamic>?;
    if (patch != null) {
      for (final patchEntry in patch.entries) {
        payload[patchEntry.key] = _decodeTaggedFloats(patchEntry.value);
      }
    }
    return payload;
  }

  final invalidById = <String, Object?>{};
  for (final raw in fixtureMap['invalid_cases'] as List<dynamic>) {
    final entry = raw as Map<String, dynamic>;
    invalidById[entry['id'] as String] = materializeInvalidPayload(entry);
  }

  group('P6 shared measurement coverage fixture integrity', () {
    test('matches pinned SHA-256 digest', () {
      final digest = sha256.convert(fixtureBytes).toString();
      expect(digest, _kPinnedFixtureSha256);
    });
  });

  group('Shared fixture valid_cases parity', () {
    for (final raw in fixtureMap['valid_cases'] as List<dynamic>) {
      final entry = raw as Map<String, dynamic>;
      final id = entry['id'] as String;
      final expected = entry['expected'] as Map<String, dynamic>;
      test('accepts $id and matches enums, exact seconds, and projections', () {
        final payload = _decodeTaggedFloats(entry['payload']);
        final resolution = parseMeasurementCoverage(payload);
        expect(resolution.status, CoverageResolutionStatus.valid);
        expect(resolution.isValid, isTrue);
        expect(resolution.isClaimValidationAllowed, isTrue);
        expect(resolution.canUpgradeToVerified, isFalse);
        expect(resolution.errors, isEmpty);

        final coverage = resolution.coverage!;
        expect(coverage.coverageVersion, kMeasurementCoverageVersion);
        expect(
          coverage.supportedMovingMs +
              coverage.confirmedStationaryMs +
              coverage.unknownActiveMs,
          coverage.elapsedActiveMs,
        );
        expect(
          coverage.coverageCompleteness.wireValue,
          expected['coverage_completeness'],
        );
        expect(
          coverage.movingAvailability.wireValue,
          expected['moving_availability'],
        );
        expect(
          coverage.supportedMovingExactSec,
          closeTo((expected['exact_supported_moving_sec'] as num).toDouble(), 1e-12),
        );

        final floorExpected =
            expected['derived_floor_sec'] as Map<String, dynamic>;
        final floorProj = coverage.toDerivedSeconds(
          rule: DerivedSecondsRoundingRule.floor,
        );
        expect(floorProj.elapsedActiveSec, floorExpected['elapsed_active_sec']);
        expect(floorProj.manualPausedSec, floorExpected['manual_paused_sec']);
        expect(
          floorProj.supportedMovingSec,
          floorExpected['supported_moving_sec'],
        );
        expect(
          floorProj.confirmedStationarySec,
          floorExpected['confirmed_stationary_sec'],
        );
        expect(floorProj.unknownActiveSec, floorExpected['unknown_active_sec']);

        final roundExpected =
            expected['derived_round_sec'] as Map<String, dynamic>;
        final roundProj = coverage.toDerivedSeconds(
          rule: DerivedSecondsRoundingRule.round,
        );
        expect(roundProj.elapsedActiveSec, roundExpected['elapsed_active_sec']);
        expect(roundProj.manualPausedSec, roundExpected['manual_paused_sec']);
        expect(
          roundProj.supportedMovingSec,
          roundExpected['supported_moving_sec'],
        );
        expect(
          roundProj.confirmedStationarySec,
          roundExpected['confirmed_stationary_sec'],
        );
        expect(roundProj.unknownActiveSec, roundExpected['unknown_active_sec']);

        // Round-trip serialization preserves exact equality.
        final reparsed = parseMeasurementCoverage(coverage.toJson());
        expect(reparsed.isValid, isTrue);
        expect(reparsed.coverage, equals(coverage));
        expect(reparsed.coverage.hashCode, equals(coverage.hashCode));
      });
    }
  });

  group('Shared fixture invalid_cases fail-closed parity', () {
    for (final raw in fixtureMap['invalid_cases'] as List<dynamic>) {
      final entry = raw as Map<String, dynamic>;
      final id = entry['id'] as String;
      final expectedCodes = List<String>.from(
        entry['expected_error_codes'] as List<dynamic>,
      );
      test('rejects $id with exact error codes $expectedCodes', () {
        final payload = materializeInvalidPayload(entry);
        final resolution = parseMeasurementCoverage(payload);
        expect(resolution.status, CoverageResolutionStatus.malformed);
        expect(resolution.isMalformed, isTrue);
        expect(resolution.isClaimValidationAllowed, isFalse);
        expect(resolution.canUpgradeToVerified, isFalse);
        expect(resolution.coverage, isNull);
        expect(
          [for (final err in resolution.errors) err.code],
          equals(expectedCodes),
        );
      });
    }
  });

  group('Shared fixture container_cases (valid vs legacy_absent vs malformed)', () {
    for (final raw in fixtureMap['container_cases'] as List<dynamic>) {
      final entry = raw as Map<String, dynamic>;
      final id = entry['id'] as String;
      final expectedStatus = entry['expected_status'] as String;
      final expectedCodes = List<String>.from(
        entry['expected_error_codes'] as List<dynamic>,
      );

      test('resolves $id as $expectedStatus', () {
        Object? container = entry['container'];
        if (container is Map<String, dynamic>) {
          final materialized = Map<String, Object?>.from(container);
          if (materialized.containsKey('coverage_ref')) {
            final refId = materialized.remove('coverage_ref') as String;
            materialized['coverage'] = _deepCopyMap(validById[refId]!);
          }
          if (materialized.containsKey('coverage_invalid_ref')) {
            final refId =
                materialized.remove('coverage_invalid_ref') as String;
            materialized['coverage'] = invalidById[refId];
          }
          container = materialized;
        }

        final resolution = extractMeasurementCoverage(
          container,
          storedDurationSec: entry['stored_duration_sec'] as int?,
          storedMovingTimeSec: entry['stored_moving_time_sec'] as int?,
          activityType: entry['activity_type'] as String?,
        );
        expect(resolution.status.wireValue, expectedStatus);
        expect(resolution.canUpgradeToVerified, isFalse);
        expect(
          [for (final err in resolution.errors) err.code],
          equals(expectedCodes),
        );

        if (expectedStatus == 'legacy_absent') {
          final legacy = resolution.legacyView!;
          expect(
            legacy.coverageCompleteness,
            CoverageCompleteness.legacyUnspecified,
          );
          expect(
            legacy.movingAvailability,
            MovingAvailability.legacyUnspecified,
          );
          expect(legacy.storedDurationSec, entry['stored_duration_sec']);
          expect(legacy.storedMovingTimeSec, entry['stored_moving_time_sec']);
          expect(legacy.energyBasis, EnergyBasis.legacyUnspecified);
          expect(legacy.canUpgradeToVerified, isFalse);
          if (entry['activity_type'] == 'cycling') {
            expect(
              legacy.metricAvailability.cadence,
              MetricAvailabilityStatus.notApplicable,
            );
          } else {
            expect(
              legacy.metricAvailability.cadence,
              MetricAvailabilityStatus.legacyUnspecified,
            );
          }
        }
      });
    }
  });

  group('Shared fixture partition_builder_cases parity', () {
    List<MicrosecondInterval> decodeIntervals(List<dynamic> rawList) => [
      for (final pair in rawList)
        MicrosecondInterval(
          startUs: (pair as List<dynamic>)[0] as int,
          endUs: pair[1] as int,
        ),
    ];

    for (final raw in fixtureMap['partition_builder_cases'] as List<dynamic>) {
      final entry = raw as Map<String, dynamic>;
      final id = entry['id'] as String;
      final expected = entry['expected'] as Map<String, dynamic>;
      test('builds exact quantized ms partition for $id', () {
        final result =
            MeasurementCoveragePartitionBuilder.buildFromMicrosecondIntervals(
              activeIntervalsUs: decodeIntervals(
                entry['active_us'] as List<dynamic>,
              ),
              movingIntervalsUs: decodeIntervals(
                entry['moving_us'] as List<dynamic>,
              ),
              stationaryIntervalsUs: decodeIntervals(
                entry['stationary_us'] as List<dynamic>,
              ),
              manualPausedIntervalsUs: decodeIntervals(
                entry['manual_paused_us'] as List<dynamic>,
              ),
            );

        expect(result.elapsedActiveMs, expected['elapsed_active_ms']);
        expect(result.manualPausedMs, expected['manual_paused_ms']);
        expect(result.supportedMovingMs, expected['supported_moving_ms']);
        expect(
          result.confirmedStationaryMs,
          expected['confirmed_stationary_ms'],
        );
        expect(result.unknownActiveMs, expected['unknown_active_ms']);
        expect(
          result.supportedMovingMs +
              result.confirmedStationaryMs +
              result.unknownActiveMs,
          result.elapsedActiveMs,
        );
        expect(
          result.coverageCompleteness.wireValue,
          expected['coverage_completeness'],
        );
        expect(
          result.movingAvailability.wireValue,
          expected['moving_availability'],
        );
        expect(result.conflictingOverlapUs, expected['conflicting_overlap_us']);
      });
    }
  });

  group('Contract invariants and Dart helper semantics', () {
    test('derived seconds are non-additive while ms backing fields are exact', () {
      final resolution = parseMeasurementCoverage(
        validById['V07_partial_mixed_non_additive_derived_seconds'],
      );
      final coverage = resolution.coverage!;
      final floorProj = coverage.toDerivedSeconds(
        rule: DerivedSecondsRoundingRule.floor,
      );
      final roundProj = coverage.toDerivedSeconds(
        rule: DerivedSecondsRoundingRule.round,
      );

      // Floor sum 3 + 2 + 4 = 9 != 10; Round sum 4 + 3 + 5 = 12 != 11.
      expect(
        floorProj.supportedMovingSec +
            floorProj.confirmedStationarySec +
            floorProj.unknownActiveSec,
        isNot(equals(floorProj.elapsedActiveSec)),
      );
      expect(
        roundProj.supportedMovingSec +
            roundProj.confirmedStationarySec +
            roundProj.unknownActiveSec,
        isNot(equals(roundProj.elapsedActiveSec)),
      );
      // Exact ms partition ALWAYS sums identically.
      expect(
        coverage.supportedMovingMs +
            coverage.confirmedStationaryMs +
            coverage.unknownActiveMs,
        equals(coverage.elapsedActiveMs),
      );
    });

    test('exact ms/1000.0 avoids sub-second truncation distortion', () {
      final coverage = parseMeasurementCoverage(
        validById['V03_partial_oak_wall_reversal_walking'],
      ).coverage!;
      // Illustrative check of exact ms/1000.0 vs floored 1 s on 1900 ms support.
      expect(coverage.supportedMovingMs, 1900);
      expect(coverage.supportedMovingExactSec, closeTo(1.9, 1e-12));
      expect(
        coverage.toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor).supportedMovingSec,
        1,
      );
    });

    test('convenience builders match microsecond interval builder', () {
      final fromElapsed =
          MeasurementCoveragePartitionBuilder.buildFromElapsedMicros(
            elapsedActiveUs: 5000000,
            manualPausedUs: 2000000,
            movingIntervalsUs: const [
              MicrosecondInterval(startUs: 0, endUs: 1900000),
            ],
          );
      expect(fromElapsed.elapsedActiveMs, 5000);
      expect(fromElapsed.manualPausedMs, 2000);
      expect(fromElapsed.supportedMovingMs, 1900);
      expect(fromElapsed.unknownActiveMs, 3100);
      expect(fromElapsed.coverageCompleteness, CoverageCompleteness.partial);
      expect(fromElapsed.movingAvailability, MovingAvailability.partial);

      final fromMs =
          MeasurementCoveragePartitionBuilder.buildFromMillisecondIntervals(
            activeIntervalsMs: const [(startMs: 0, endMs: 10000)],
            stationaryIntervalsMs: const [(startMs: 0, endMs: 10000)],
          );
      expect(fromMs.elapsedActiveMs, 10000);
      expect(fromMs.confirmedStationaryMs, 10000);
      expect(fromMs.coverageCompleteness, CoverageCompleteness.confirmedZero);
      expect(fromMs.movingAvailability, MovingAvailability.confirmedZero);
    });

    test('movingSupportSources and resolution errors are unmodifiable', () {
      final valid = parseMeasurementCoverage(
        validById['V01_complete_positive_gps_walking'],
      );
      expect(
        () => valid.coverage!.movingSupportSources.add(MovingSupportSource.none),
        throwsUnsupportedError,
      );

      final malformed = parseMeasurementCoverage(null);
      expect(
        () => malformed.errors.add(
          const CoverageValidationError(
            code: CoverageErrorCode.unknownField,
            field: 'x',
            message: 'x',
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
