import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_cell.dart';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';

final origin = DateTime.utc(2026);
DateTime at(int us) => origin.add(Duration(microseconds: us));

({MotionCoverageSnapshot snap, AdaptiveDistanceLedger ledger}) scenario({
  int? negativeTick,
  int? skippedTick,
  int? restartTick,
  int? unsupportedEdge,
  int? discontinuousEdge,
  int? mismatchEdge,
  int? duplicateOrdinalTick,
  int? stoppedTick,
  int? stoppedCapture,
  bool admit = true,
}) {
  final a = WorkoutMotionAccounting();
  final ledger = AdaptiveDistanceLedger(activityType: 'walking');
  ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
  a.changeLane('gps', at(0), elapsedActiveUs: 0);
  a.observeStepSource(StepSensorSource.iosCoreMotion);
  a.observeGpsTimerEvent(
    at(0),
    elapsedActiveUs: 0,
    generation: 1,
    ordinal: 0,
    positive: false,
    running: true,
  );
  a.recordGpsAnchor(
    at(250000),
    at(250000),
    elapsedActiveUs: 250000,
    canSupportMotion: true,
    energyClockRunning: true,
  );
  for (var i = 1; i <= 4; i++) {
    final tick = i * 1020000;
    if (negativeTick != i) {
      a.addGpsMovementTick(at(tick), elapsedActiveUs: tick);
    }
    a.observeGpsTimerEvent(
      at(tick),
      elapsedActiveUs: tick,
      generation: restartTick != null && i >= restartTick ? 2 : 1,
      ordinal: duplicateOrdinalTick == i
          ? i - 1
          : i + (skippedTick != null && i >= skippedTick ? 1 : 0),
      positive: negativeTick != i,
      running: stoppedTick != i,
    );
    if (i <= 3) {
      final end = i * 1000000 + 250000;
      final supported = unsupportedEdge != i;
      final continuous = discontinuousEdge != i;
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: end - 1000000,
          endUs: end,
          meters: 1,
          receivedAtUs: end,
          supported: supported,
          continuousCapture: continuous,
        ),
        isTrue,
      );
      a.recordGpsAnchor(
        at(end),
        at(end),
        elapsedActiveUs: end,
        distanceMeters: 1,
        canSupportMotion: true,
        energyClockRunning: stoppedCapture != i,
      );
      if (admit) {
        a.recordAdmittedGpsEnergyEdge(
          start: at(end - 1000000 + (mismatchEdge == i ? 1 : 0)),
          end: at(end),
          receivedAt: at(end),
          elapsedActiveUs: end,
          meters: 1,
          ledgerGeneration: ledger.generation,
          supported: supported,
          continuousCapture: continuous,
          active: true,
        );
      }
    }
  }
  return (
    snap: a.buildSnapshot(elapsedActiveUs: 4080000, manualPausedUs: 0),
    ledger: ledger,
  );
}

void main() {
  test(
    'jitter selects chronological whole admitted edges within unchanged partition',
    () {
      final snap = scenario().snap;
      expect(snap.partialGpsEnergySupport, isNull);
      expect(snap.partition().supportedMovingMs, 2940);
      expect(snap.partition().unknownActiveMs, 1140);
      expect(snap.movingIntervalsBySource.keys, [
        MovingSupportSource.gpsAcceptedEdgeTicks,
      ]);
      expect(snap.captureGpsEnergySupport?.distanceMeters, 2);
      expect(snap.captureGpsEnergySupport?.movingMs, 2000);
      expect(snap.captureGpsEnergySupport?.captureDurationUs, 2000000);
      expect(snap.captureGpsEnergySupport?.selectedEdgeCount, 2);
    },
  );
  test(
    'negative callback, ordinal gap and restart disqualify affected edges',
    () {
      expect(
        scenario(
          negativeTick: 2,
        ).snap.captureGpsEnergySupport?.selectedEdgeCount,
        1,
      );
      expect(
        scenario(
          skippedTick: 2,
        ).snap.captureGpsEnergySupport?.selectedEdgeCount,
        1,
      );
      expect(
        scenario(
          restartTick: 2,
        ).snap.captureGpsEnergySupport?.selectedEdgeCount,
        1,
      );
    },
  );
  test(
    'unsupported, discontinuous and anchor-mismatched offers are never selected',
    () {
      for (final result in [
        scenario(unsupportedEdge: 1),
        scenario(discontinuousEdge: 1),
        scenario(mismatchEdge: 1),
      ]) {
        expect(result.snap.captureGpsEnergySupport?.selectedEdgeCount, 2);
        expect(result.snap.captureGpsEnergySupport?.distanceMeters, 2);
      }
      expect(scenario(admit: false).snap.captureGpsEnergySupport, isNull);
      expect(
        scenario(duplicateOrdinalTick: 2).snap.captureGpsEnergySupport,
        isNull,
      );
      expect(scenario(stoppedTick: 2).snap.captureGpsEnergySupport, isNull);
      expect(
        scenario(
          stoppedCapture: 1,
        ).snap.captureGpsEnergySupport?.selectedEdgeCount,
        1,
      );
    },
  );
  testWidgets(
    'adaptive finalizer discloses selected capture evidence; no ledger stays unavailable',
    (tester) async {
      final data = scenario();
      final profile = UserProfile(
        id: 'p',
        userId: 'u',
        weightKg: 74,
        heightCm: 170,
        gender: 'male',
        createdAt: origin,
        updatedAt: origin,
      );
      final state = WorkoutSessionState(
        status: RecordingState.stopping,
        sessionId: '8f019fd8-b4ca-49fe-a018-66e9ac03c7fa',
        activityType: 'walking',
        trackingMode: 'outdoor',
        recordingSource: 'gps',
        startedAt: origin,
        durationSeconds: 4,
        distanceMeters: 3,
        gpsDistanceMeters: 3,
      );
      WorkoutSessionFinalization finalize(
        AdaptiveDistanceLedger? ledger, {
        UserProfile? suppliedProfile,
        WeightProvenance? provenance,
      }) => const WorkoutSessionFinalizer().finalize(
        state: state,
        userId: 'u',
        finishedAt: at(4080000),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: .7,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: const [],
        filteredRouteSegments: const [],
        userProfile: suppliedProfile ?? profile,
        weightProvenance: provenance,
        motionCoverage: data.snap,
        distanceLedger: ledger,
      );
      final adaptive = finalize(data.ledger).session;
      final audit =
          jsonDecode(adaptive.routeMatchMetricsJson) as Map<String, dynamic>;
      expect(
        extractMeasurementCoverage(audit).coverage!.metricAvailability.calories,
        MetricAvailabilityStatus.partialEstimate,
      );
      expect(
        audit['calorie_scope'],
        'accepted_capture_edges_under_tick_budget_v1',
      );
      final invalidAudit =
          jsonDecode(jsonEncode(audit)) as Map<String, dynamic>;
      invalidAudit.remove('calorie_evidence');
      final invalid = adaptive.copyWith(
        routeMatchMetricsJson: jsonEncode(invalidAudit),
      );
      expect(invalid.displayCaloriesKcal, isNull);
      expect(
        invalid.measurementCoverage.coverage!.metricAvailability.distance,
        adaptive.measurementCoverage.coverage!.metricAvailability.distance,
      );
      expect(invalid.distanceKm, adaptive.distanceKm);
      expect(invalid.steps, adaptive.steps);
      expect(adaptive.displayCaloriesKcal, isNotNull);
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (a) => a.remove('calorie_scope'),
        (a) => a['calorie_scope'] = 'supported_gps_edges_only',
        (a) => a['calorie_evidence']['version'] = 2,
        (a) => a['calorie_evidence']['basis'] = 'bad',
        (a) => a['calorie_evidence']['selection'] = 'bad',
        (a) => a['calorie_evidence']['capture_duration_us'] = 999,
        (a) => a['calorie_evidence']['capture_duration_us'] = 2940001,
        (a) => a['calorie_evidence']['selected_edge_count'] = 0,
        (a) => a['calorie_supported_gps_moving_ms'] = 1999,
        (a) => a['calorie_supported_gps_distance_m'] = 4,
        (a) => a['step_distance_m'] = 1,
        (a) => a['adaptive_tracking']['calories_available'] = false,
      ]) {
        final damaged = jsonDecode(jsonEncode(audit)) as Map<String, dynamic>;
        mutate(damaged);
        final session = adaptive.copyWith(
          routeMatchMetricsJson: jsonEncode(damaged),
        );
        expect(session.displayCaloriesKcal, isNull, reason: damaged.toString());
        expect(session.displayDistanceKm, adaptive.displayDistanceKm);
        expect(
          session.measurementCoverage.coverage!.metricAvailability.distance,
          adaptive.measurementCoverage.coverage!.metricAvailability.distance,
        );
      }
      final legacyAudit = jsonDecode(jsonEncode(audit)) as Map<String, dynamic>;
      legacyAudit.remove('calorie_scope');
      legacyAudit.remove('calorie_evidence');
      expect(
        adaptive
            .copyWith(routeMatchMetricsJson: jsonEncode(legacyAudit))
            .displayCaloriesKcal,
        isNotNull,
      );

      expect(audit['calorie_supported_gps_distance_m'], 2);
      expect(audit['calorie_supported_gps_moving_ms'], 2000);
      expect(audit['calorie_evidence']['capture_duration_us'], 2000000);
      expect(audit['calorie_evidence']['selected_edge_count'], 2);
      final archive = WorkoutRemoteDataSource.buildResearchResult(adaptive)!;
      expect(archive['audit']['calorie_evidence'], audit['calorie_evidence']);
      final roundTrip =
          jsonDecode(
                ScientificResultMetadata.fromRemote({
                  'client_research_result_json': archive,
                  'route_match_metrics_json': <String, dynamic>{},
                }),
              )
              as Map<String, dynamic>;
      expect(
        roundTrip['client_research_summary']['audit']['calorie_evidence'],
        audit['calorie_evidence'],
      );
      final badArchive =
          jsonDecode(jsonEncode(archive)) as Map<String, dynamic>;
      (badArchive['audit'] as Map).remove('calorie_evidence');
      final remoteBad = adaptive.copyWith(
        routeMatchMetricsJson: ScientificResultMetadata.fromRemote({
          'client_research_result_json': badArchive,
          'route_match_metrics_json': <String, dynamic>{},
        }),
      );
      expect(remoteBad.displayCaloriesKcal, isNull);
      expect(remoteBad.displayDistanceKm, adaptive.displayDistanceKm);
      expect(remoteBad.steps, adaptive.steps);
      Widget card(workout) => MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: KineticDetailsTelemetryListCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: AppLanguage.vi,
            ),
          ),
        ),
      );
      await tester.pumpWidget(card(adaptive));
      final calories = find.byWidgetPredicate(
        (widget) =>
            widget is KineticTelemetryMetricCell && widget.label == 'Calo',
      );
      expect(
        find.descendant(of: calories, matching: find.text('<1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: calories, matching: find.text('kcal')),
        findsOneWidget,
      );
      expect(find.text('Chỉ phần GPS đủ dữ liệu'), findsOneWidget);
      await tester.pumpWidget(card(remoteBad));
      expect(
        find.descendant(of: calories, matching: find.text('<1')),
        findsNothing,
      );
      expect(
        find.descendant(of: calories, matching: find.text('—')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: calories, matching: find.text('kcal')),
        findsNothing,
      );
      await tester.tap(find.text('Chi tiết ghi nhận'));
      await tester.pumpAndSettle();
      expect(find.text('0.00 km'), findsOneWidget);

      final preserved = jsonDecode(remoteBad.routeMatchMetricsJson);
      expect(
        preserved['client_research_summary']['audit']['calorie_scope'],
        'accepted_capture_edges_under_tick_budget_v1',
      );
      final fallbackProfile = UserProfile(
        id: 'p',
        userId: 'u',
        weightKg: 60,
        heightCm: 170,
        gender: 'male',
        createdAt: origin,
        updatedAt: origin,
      );
      final fallback = finalize(
        data.ledger,
        suppliedProfile: fallbackProfile,
        provenance: WeightProvenance.defaultFallback60kg,
      ).session;
      final fallbackAudit =
          jsonDecode(fallback.routeMatchMetricsJson) as Map<String, dynamic>;
      expect(fallbackAudit['calorie_evidence'], isNull);
      expect(
        extractMeasurementCoverage(
          fallbackAudit,
        ).coverage!.metricAvailability.calories,
        MetricAvailabilityStatus.unavailable,
      );
      final legacy = finalize(null).session;
      final oldAudit =
          jsonDecode(legacy.routeMatchMetricsJson) as Map<String, dynamic>;
      expect(oldAudit['calorie_evidence'], isNull);
      expect(
        extractMeasurementCoverage(
          oldAudit,
        ).coverage!.metricAvailability.calories,
        MetricAvailabilityStatus.unavailable,
      );
    },
  );
}
