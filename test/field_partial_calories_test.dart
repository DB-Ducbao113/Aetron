import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_cell.dart';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'dart:convert';

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  final start = DateTime.utc(2026, 12, 12, 8);

  WorkoutMotionAccounting sampledGps({required bool missingLaterTicks}) {
    final accounting = WorkoutMotionAccounting();
    accounting.changeLane('gps', start, elapsedActiveUs: 0);
    accounting.observeStepSource(StepSensorSource.iosCoreMotion);
    accounting.recordGpsAnchor(
      start,
      start,
      elapsedActiveUs: 0,
      canSupportMotion: true,
    );
    for (var second = 1; second <= 40; second++) {
      final when = start.add(Duration(seconds: second));
      final us = second * Duration.microsecondsPerSecond;
      if (!missingLaterTicks || second <= 30) {
        accounting.addGpsMovementTick(when, elapsedActiveUs: us);
      }
      accounting.recordGpsAnchor(
        when,
        when,
        elapsedActiveUs: us,
        distanceMeters: 1.0,
        canSupportMotion: true,
      );
    }
    return accounting;
  }

  test(
    'GPS metre/km roundoff cannot invalidate physically identical distances',
    () {
      final snap = sampledGps(
        missingLaterTicks: false,
      ).buildSnapshot(elapsedActiveUs: 45000000, manualPausedUs: 0);
      expect(snap.matchesGpsDistanceKm(40 / 1000), isTrue);
      expect(snap.matchesGpsDistanceKm((40 + 2e-10) / 1000), isTrue);
      expect(snap.matchesGpsDistanceKm(41 / 1000), isFalse);
      expect(snap.matchesGpsDistanceKm(double.nan), isFalse);
    },
  );

  test('partial GPS support claims whole covered edges only', () {
    final snap = sampledGps(
      missingLaterTicks: true,
    ).buildSnapshot(elapsedActiveUs: 45000000, manualPausedUs: 0);
    expect(snap.ownedGpsDistanceMeters, isNull);
    expect(snap.matchesGpsDistanceKm(40 / 1000), isFalse);
    expect(snap.partialGpsEnergySupport?.distanceMeters, 30);
    expect(snap.partialGpsEnergySupport?.movingMs, 30000);
    expect(snap.partition().supportedMovingMs, 30000);
  });

  testWidgets(
    'finalizer stores partial MET calories with traceable subset provenance',
    (tester) async {
      final snap = sampledGps(
        missingLaterTicks: true,
      ).buildSnapshot(elapsedActiveUs: 45000000, manualPausedUs: 0);
      final profile = UserProfile(
        id: 'profile',
        userId: 'local_user',
        weightKg: 74,
        heightCm: 170,
        gender: 'male',
        createdAt: start,
        updatedAt: start,
      );
      final state = WorkoutSessionState(
        status: RecordingState.stopping,
        sessionId: '8f019fd8-b4ca-49fe-a018-66e9ac03c7fa',
        activityType: 'walking',
        trackingMode: 'outdoor',
        recordingSource: 'gps',
        startedAt: start,
        durationSeconds: 45,
        distanceMeters: 40,
        gpsDistanceMeters: 40,
        stepCount: 50,
      );
      WorkoutSessionFinalization finalize(UserProfile? inputProfile) =>
          const WorkoutSessionFinalizer().finalize(
            state: state,
            userId: 'local_user',
            finishedAt: start.add(const Duration(seconds: 45)),
            caloriesBurned: 0,
            fallbackStrideLengthMeters: 0.7,
            trackingEngine: const WorkoutTrackingEngine(),
            rawGpsPositions: [
              Position(
                longitude: 106.7,
                latitude: 10.7,
                timestamp: start,
                accuracy: 5,
                altitude: 0,
                altitudeAccuracy: 5,
                heading: 0,
                headingAccuracy: 5,
                speed: 1,
                speedAccuracy: 0.5,
              ),
            ],
            filteredRouteSegments: const [],
            userProfile: inputProfile,
            motionCoverage: snap,
            motionValidation: const {
              'accepted_steps': 50,
              'rejected_steps': 10,
              'uncertain_steps': 0,
            },
          );
      final saved = finalize(profile);
      final audit =
          jsonDecode(saved.session.routeMatchMetricsJson)
              as Map<String, dynamic>;
      final coverage = extractMeasurementCoverage(audit);
      expect(coverage.isValid, isTrue, reason: '${coverage.errors}');
      expect(
        coverage.coverage!.distanceTimeAlignment,
        DistanceTimeAlignment.unalignedPartialOrAggregate,
      );
      expect(
        coverage.coverage!.metricAvailability.calories,
        MetricAvailabilityStatus.partialEstimate,
      );
      expect(saved.caloriesBurned, greaterThan(0));
      expect(saved.session.caloriesKcal, saved.caloriesBurned.toDouble());
      expect(audit['calorie_scope'], 'supported_gps_edges_only');
      expect(audit['calorie_supported_gps_distance_m'], 30);
      expect(audit['calorie_supported_gps_moving_ms'], 30000);
      // The same persisted model feeds History and Details.
      final restored = WorkoutSessionModel.fromJson(
        WorkoutSessionModel.fromEntity(saved.session).toJson(),
      ).toEntity();
      expect(restored.displayCaloriesKcal, saved.session.caloriesKcal);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: KineticDetailsTelemetryListCard(
                workout: restored,
                useMetricUnits: true,
                currentLang: AppLanguage.vi,
              ),
            ),
          ),
        ),
      );
      final label = restored.caloriesKcal.round() == 0
          ? '<1'
          : '~${restored.caloriesKcal.round()}';
      final calories = find.byWidgetPredicate(
        (widget) =>
            widget is KineticTelemetryMetricCell && widget.label == 'Calo',
      );
      expect(
        find.descendant(of: calories, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: calories, matching: find.text('kcal')),
        findsOneWidget,
      );
      expect(find.text('Chỉ phần GPS đủ dữ liệu'), findsOneWidget);
      final noWeight = finalize(null).session;
      expect(noWeight.displayCaloriesKcal, isNull);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: KineticDetailsTelemetryListCard(
                workout: noWeight,
                useMetricUnits: true,
                currentLang: AppLanguage.vi,
              ),
            ),
          ),
        ),
      );
      expect(
        find.descendant(of: calories, matching: find.text('—')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: calories, matching: find.text('kcal')),
        findsNothing,
      );
      final oldUnavailable = noWeight.copyWith(caloriesKcal: 0);
      final oldRestored = WorkoutSessionModel.fromJson(
        WorkoutSessionModel.fromEntity(oldUnavailable).toJson(),
      ).toEntity();
      expect(oldRestored.displayCaloriesKcal, isNull);
      expect(oldRestored.caloriesKcal, 0);

      expect(
        ScientificResultMetadata.observedSensorSteps(
          saved.session.routeMatchMetricsJson,
        ),
        60,
      );
    },
  );

  test('missing GPS tick corroboration cannot invent calories', () {
    final accounting = WorkoutMotionAccounting();
    accounting.changeLane('gps', start, elapsedActiveUs: 0);
    accounting.recordGpsAnchor(start, start, elapsedActiveUs: 0);
    accounting.recordGpsAnchor(
      start.add(const Duration(seconds: 1)),
      start.add(const Duration(seconds: 1)),
      elapsedActiveUs: 1000000,
      distanceMeters: 2,
      canSupportMotion: true,
    );
    final snap = accounting.buildSnapshot(
      elapsedActiveUs: 1000000,
      manualPausedUs: 0,
    );
    expect(snap.partialGpsEnergySupport, isNull);
  });

  test('mixed GPS and step-based moving time cannot claim GPS-only energy', () {
    final accounting = sampledGps(missingLaterTicks: true);
    final switchedAt = start.add(const Duration(seconds: 40));
    accounting.changeLane(
      'step_fallback',
      switchedAt,
      elapsedActiveUs: 40000000,
    );
    accounting.observeStepSource(StepSensorSource.forestOak);
    accounting.addOakInterval(
      (start: switchedAt, end: switchedAt.add(const Duration(seconds: 3))),
      switchedAt.add(const Duration(seconds: 4)),
      elapsedActiveUs: 44000000,
    );
    final snap = accounting.buildSnapshot(
      elapsedActiveUs: 45000000,
      manualPausedUs: 0,
    );
    expect(
      snap.movingIntervalsBySource.keys,
      contains(MovingSupportSource.oakEstimatedPositiveIntervals),
    );
    expect(snap.partialGpsEnergySupport, isNull);
  });

  test('bad motion validation never claims sensor observed steps', () {
    expect(ScientificResultMetadata.observedSensorSteps('{}'), isNull);
    expect(
      ScientificResultMetadata.observedSensorSteps(
        '{"motion_validation":{"accepted_steps":84,"rejected_steps":-17,"uncertain_steps":0}}',
      ),
      isNull,
    );
  });
}
