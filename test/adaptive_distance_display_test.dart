import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeasurementCoverage _coverage(MetricAvailabilityStatus distance) {
  return MeasurementCoverage(
    elapsedActiveMs: 60000,
    manualPausedMs: 0,
    supportedMovingMs: 0,
    confirmedStationaryMs: 0,
    unknownActiveMs: 60000,
    coverageCompleteness: CoverageCompleteness.unavailable,
    movingAvailability: MovingAvailability.unavailable,
    movingSupportSources: const [MovingSupportSource.none],
    stationaryEvidenceBasis: StationaryEvidenceBasis.none,
    clockBasis: const CoverageClockBasis(
      captureClockMapping: CaptureClockMapping.unavailable,
      wallClockReversalObserved: false,
    ),
    distanceTimeAlignment: DistanceTimeAlignment.notApplicable,
    metricAvailability: CoverageMetricAvailability(
      distance: distance,
      avgSpeed: MetricAvailabilityStatus.unavailable,
      avgPace: MetricAvailabilityStatus.unavailable,
      movingSpeed: MetricAvailabilityStatus.unavailable,
      movingPace: MetricAvailabilityStatus.unavailable,
      cadence: MetricAvailabilityStatus.unavailable,
      calories: MetricAvailabilityStatus.unavailable,
      maxSpeed: MetricAvailabilityStatus.unavailable,
    ),
    weightKgUsed: null,
    weightProvenance: WeightProvenance.unavailable,
    energyBasis: EnergyBasis.unavailable,
    metCodeUsed: null,
    metValueUsed: null,
  );
}

void main() {
  WorkoutSession session({required String metricsJson}) {
    final started = DateTime.utc(2026, 12, 5, 9);
    return WorkoutSession(
      id: 'distance-availability-ui',
      userId: 'synthetic-test-only',
      activityType: 'walking',
      startedAt: started,
      endedAt: started.add(const Duration(minutes: 1)),
      durationSec: 60,
      distanceKm: 5,
      steps: 100,
      avgSpeedKmh: 1,
      caloriesKcal: 15,
      mode: 'outdoor',
      createdAt: started,
      routeMatchMetricsJson: metricsJson,
    );
  }

  Widget wrap(Widget child) => MaterialApp(
    theme: KineticTheme.darkTheme,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  Widget hero({
    MetricAvailabilityStatus? distanceAvailability,
    bool isCoverageMalformed = false,
    double distanceKm = 5,
  }) {
    return MaterialApp(
      theme: KineticTheme.darkTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: KineticSummaryHeroDistance(
            distanceKm: distanceKm,
            activityType: 'walking',
            useMetricUnits: true,
            currentLang: AppLanguage.en,
            distanceAvailability: distanceAvailability,
            isCoverageMalformed: isCoverageMalformed,
          ),
        ),
      ),
    );
  }

  testWidgets(
    'unavailable and not-applicable distance never display zero or stored metres',
    (tester) async {
      for (final status in [
        MetricAvailabilityStatus.unavailable,
        MetricAvailabilityStatus.notApplicable,
      ]) {
        await tester.pumpWidget(
          hero(distanceAvailability: status, distanceKm: 0),
        );
        expect(find.text('--'), findsOneWidget);
        expect(find.text('0.00'), findsNothing);
        expect(find.text('KM'), findsNothing);
        expect(find.text('Session saved'), findsOneWidget);
        await tester.pumpWidget(
          hero(distanceAvailability: status, distanceKm: 5),
        );
        expect(find.text('--'), findsOneWidget);
        expect(find.text('5.00'), findsNothing);
      }
    },
  );

  testWidgets(
    'malformed coverage fails closed; partial and legacy distance remain visible',
    (tester) async {
      await tester.pumpWidget(hero(isCoverageMalformed: true));
      expect(find.text('--'), findsOneWidget);
      expect(find.text('KM'), findsNothing);

      await tester.pumpWidget(
        hero(distanceAvailability: MetricAvailabilityStatus.partialEstimate),
      );
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('5.00'), findsOneWidget);

      await tester.pumpWidget(hero());
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('5.00'), findsOneWidget);
    },
  );

  test(
    'share caption preserves unavailable markers without inventing distance',
    () {
      String caption({MeasurementCoverage? coverage, bool malformed = false}) =>
          WorkoutShareCardSheet.buildShareCaption(
            activityType: 'walking',
            distanceKm: 5,
            durationSeconds: 60,
            avgSpeedKmh: 4,
            calories: 30,
            coverage: coverage,
            isCoverageMalformed: malformed,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          );
      final unavailable = caption(
        coverage: _coverage(MetricAvailabilityStatus.unavailable),
      );
      expect(unavailable, contains('Distance unavailable'));
      expect(unavailable, isNot(contains('5.00')));
      final malformed = caption(malformed: true);
      expect(malformed, contains('Distance unavailable'));
      expect(malformed, isNot(contains('5.00')));
      final historical = caption();
      expect(historical, contains('5.00'));
    },
  );

  test(
    'canonical display gate preserves confirmed zero and legacy but rejects false claims',
    () {
      expect(
        WorkoutFormatters.canDisplayDistance(
          distanceKm: 0,
          distanceAvailability: MetricAvailabilityStatus.available,
        ),
        isTrue,
      );
      expect(
        WorkoutFormatters.canDisplayDistance(distanceKm: 5),
        isTrue,
        reason: 'historical rows retain their raw scalar',
      );
      for (final value in [0.0, 5.0]) {
        expect(
          WorkoutFormatters.canDisplayDistance(
            distanceKm: value,
            distanceAvailability: MetricAvailabilityStatus.unavailable,
          ),
          isFalse,
        );
      }
      expect(
        WorkoutFormatters.canDisplayDistance(
          distanceKm: 5,
          isCoverageMalformed: true,
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'saved history and details show unavailable, not the stored scalar',
    (tester) async {
      final record = session(
        metricsJson: jsonEncode({
          'coverage': _coverage(MetricAvailabilityStatus.unavailable).toJson(),
        }),
      );
      expect(record.measurementCoverage.isValid, isTrue);

      await tester.pumpWidget(
        wrap(
          KineticWorkoutHistoryCard(
            workout: record,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      );
      expect(find.text('--'), findsWidgets);
      expect(find.text('5.00'), findsNothing);

      await tester.pumpWidget(
        wrap(
          KineticDetailsTelemetryListCard(
            workout: record,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      );
      expect(find.text('5.00 km'), findsNothing);
      expect(find.text('--'), findsWidgets);
    },
  );
}
