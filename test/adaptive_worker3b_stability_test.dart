import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

final origin = DateTime.utc(2026);
DateTime at(int us) => origin.add(Duration(microseconds: us));
final profile = UserProfile(
  id: 'p',
  userId: 'u',
  weightKg: 74,
  heightCm: 170,
  gender: 'male',
  createdAt: origin,
  updatedAt: origin,
);

MotionCoverageSnapshot mixedCoverage({
  bool overlap = false,
  bool partialNative = false,
}) {
  const gps = MicrosecondInterval(startUs: 0, endUs: 10000000);
  final native = MicrosecondInterval(
    startUs: overlap ? 9000000 : 10000000,
    endUs: 20000000,
  );
  return MotionCoverageSnapshot(
    elapsedActiveUs: 30000000,
    manualPausedUs: 0,
    movingIntervalsUs: [gps, native],
    stationaryIntervalsUs: [],
    movingIntervalsBySource: {
      MovingSupportSource.gpsAcceptedEdgeTicks: [gps],
      MovingSupportSource.nativePedometerGait: [native],
    },
    wallClockReversalObserved: false,
    hasUnsupportedAggregateSteps: false,
    ownedGpsDistanceMeters: 10,
    partialGpsEnergySupport: (distanceMeters: 10, movingMs: 10000),
    nativeStepDistanceMeters: 10,
    nativeStepEnergySupport: (
      distanceMeters: partialNative ? 5 : 10,
      movingMs: partialNative ? 5000 : 10000,
    ),
  );
}

RecordEnergyResolution energy(
  MotionCoverageSnapshot coverage, {
  String activity = 'walking',
}) => resolveRecordEnergy(
  profile: profile,
  activityType: activity,
  distanceMeters: 20,
  durationSec: 30,
  movingDurationSec: 20,
  coverage: coverage,
  hasDistanceLedger: true,
  weightProvenance: WeightProvenance.userProfile,
  stepDistanceMeters: 10,
  gpsDistanceMeters: 10,
);

void exportWorkout(WorkoutSessionFinalization result, String name) {
  final output = Platform.environment['WORKER3B_QA_DIR'];
  if (output == null) return;
  final saved = WorkoutSessionModel.fromJson(
    WorkoutSessionModel.fromEntity(result.session).toJson(),
  ).toEntity();
  final claim = WorkoutRemoteDataSource.buildResearchResult(saved)!;
  File('$output/$name.json').writeAsStringSync(
    jsonEncode({
      'id': saved.id,
      'user_id': saved.userId,
      'activity_type': saved.activityType.toLowerCase(),
      'mode': saved.mode,
      'started_at': saved.startedAt.toIso8601String(),
      'ended_at': saved.endedAt.toIso8601String(),
      'duration_sec': saved.durationSec,
      'moving_time_sec': saved.movingTimeSec,
      'distance_km': saved.distanceKm,
      'avg_speed_kmh': saved.avgSpeedKmh,
      'steps': saved.steps,
      'calories_kcal': saved.caloriesKcal,
      'client_research_result_json': claim,
    }),
  );
}

void main() {
  for (final activity in ['walking', 'running']) {
    test(
      '$activity indoor strong GPS flicker never steals available motion',
      () {
        final arbiter = AdaptiveSourceArbiter(activityType: activity);
        for (var second = 0; second < 81; second++) {
          arbiter.observeGps(
            capturedAt: at(second * 1000000),
            receivedAt: at(second * 1000000),
            valid: second % 6 != 0,
            strong: second % 6 != 0,
          );
          expect(
            arbiter.resolve(
              now: at(second * 1000000),
              environment: MeasurementEnvironment.indoor,
              motionAvailable: true,
              active: true,
            ),
            DistanceSource.motion,
            reason: 'second $second',
          );
        }
      },
    );
  }
  test(
    'late motion removes empty intervening GPS epoch without changing capture or metres',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(
        atUs: 1196,
        gpsAvailable: true,
        motionAvailable: false,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 1000000,
          endUs: 2000000,
          meters: 1,
          receivedAtUs: 2000000,
        ),
        true,
      );
      ledger.updateSources(
        atUs: 26468293,
        gpsAvailable: false,
        motionAvailable: true,
      );
      ledger.updateSources(
        atUs: 26947279,
        gpsAvailable: true,
        motionAvailable: false,
      );
      ledger.updateSources(
        atUs: 30000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 26947279,
          endUs: 31000000,
          meters: 4,
          receivedAtUs: 32000000,
        ),
        true,
      );
      final snapshot = ledger.snapshot(
        sessionId: 'zero',
        endUs: 33000000,
        elapsedActiveMs: 33000,
        steps: 6,
        caloriesKcal: 0,
      );
      expect(ledger.generation, 4); // Capture generations remain stable.
      final epochs = (snapshot['epochs'] as List).cast<Map>();
      for (final e in epochs) {
        expect(e['end_us'] as int, greaterThan(e['start_us'] as int));
      }
      for (var i = 1; i < epochs.length; i++) {
        expect(epochs[i]['start_us'], epochs[i - 1]['end_us']);
      }
      final intervals = (snapshot['intervals'] as List).cast<Map>();
      for (final interval in intervals) {
        final epoch = epochs[interval['epoch'] as int];
        expect(interval['source'], epoch['source']);
        expect(interval['start_us'], greaterThanOrEqualTo(epoch['start_us']));
        expect(interval['end_us'], lessThanOrEqualTo(epoch['end_us']));
      }
      expect(intervals.last['start_us'], 26947279);
      expect(intervals.last['received_at_us'], 32000000);
      expect(ledger.distanceMeters, 5);
      final result = const WorkoutSessionFinalizer().finalize(
        state: WorkoutSessionState(
          status: RecordingState.stopping,
          sessionId: '00000000-0000-4000-8000-00000000003b',
          activityType: 'walking',
          trackingMode: 'indoor',
          startedAt: origin,
          distanceMeters: 5,
          gpsDistanceMeters: 1,
          stepDistanceMeters: 4,
          stepCount: 6,
          durationSeconds: 33,
          elapsedActiveMs: 33000,
        ),
        userId: 'u',
        finishedAt: at(33000000),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: .7,
        trackingEngine: WorkoutTrackingEngine(),
        rawGpsPositions: [],
        filteredRouteSegments: [],
        distanceLedger: ledger,
        motionCoverage: WorkoutMotionAccounting().buildSnapshot(
          elapsedActiveUs: 33000000,
          manualPausedUs: 0,
        ),
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      );
      exportWorkout(result, 'anchored');
    },
  );
  test('GPS custody after a compacted epoch uses the exported index', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 1, gpsAvailable: true, motionAvailable: false);
    ledger.updateSources(
      atUs: 1000000,
      gpsAvailable: false,
      motionAvailable: true,
    );
    ledger.updateSources(
      atUs: 2000000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    ledger.updateSources(
      atUs: 3000000,
      gpsAvailable: false,
      motionAvailable: true,
    );
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 2000000,
        endUs: 4000000,
        meters: 2,
        receivedAtUs: 4000000,
      ),
      true,
    );
    ledger.updateSources(
      atUs: 5000000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 5000000,
        endUs: 6000000,
        meters: 1,
        receivedAtUs: 6000000,
      ),
      true,
    );
    final snapshot = ledger.snapshot(
      sessionId: 'later-gps',
      endUs: 7000000,
      elapsedActiveMs: 7000,
      steps: 3,
      caloriesKcal: 0,
    );
    final epochs = (snapshot['epochs'] as List).cast<Map>();
    final interval = (snapshot['intervals'] as List).last as Map;
    final edge =
        ((snapshot['eligibility_gps_edges'] as Map)['edges'] as List).single
            as Map;
    expect(ledger.generation, 5);
    expect(interval['epoch'], 4);
    expect(edge['epoch'], interval['epoch']);
    expect(epochs[edge['epoch'] as int]['source'], 'gps');
    expect(ledger.distanceMeters, 3);
  });
  test(
    'disjoint GPS and native energy uses both owned distances once and survives save',
    () {
      final coverage = mixedCoverage();
      final live = energy(coverage);
      expect(live.available, true);
      expect(
        live.calculation.unroundedKcal,
        closeTo(2.8 * 74 * 20000 / 3600000, 1e-12),
      );
      expect(live.partial, true);
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      for (var second = 1; second <= 10; second++) {
        expect(
          ledger.credit(
            DistanceSource.gps,
            startUs: (second - 1) * 1000000,
            endUs: second * 1000000,
            meters: 1,
            receivedAtUs: second * 1000000,
          ),
          true,
        );
      }
      ledger.updateSources(
        atUs: 10000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 10000000,
          endUs: 20000000,
          meters: 10,
          receivedAtUs: 20000000,
        ),
        true,
      );
      final result = const WorkoutSessionFinalizer().finalize(
        state: WorkoutSessionState(
          status: RecordingState.stopping,
          sessionId: '00000000-0000-4000-8000-00000000003c',
          activityType: 'walking',
          trackingMode: 'indoor',
          startedAt: origin,
          distanceMeters: 20,
          gpsDistanceMeters: 10,
          stepDistanceMeters: 10,
          stepCount: 15,
          durationSeconds: 30,
          elapsedActiveMs: 30000,
        ),
        userId: 'u',
        finishedAt: at(30000000),
        caloriesBurned: live.calculation.kcal,
        fallbackStrideLengthMeters: .7,
        trackingEngine: WorkoutTrackingEngine(),
        rawGpsPositions: [],
        filteredRouteSegments: [],
        userProfile: profile,
        weightProvenance: WeightProvenance.userProfile,
        distanceLedger: ledger,
        motionCoverage: coverage,
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      );
      expect(result.caloriesAvailable, true);
      expect(result.caloriesBurned, live.calculation.kcal);
      final audit = jsonDecode(result.session.routeMatchMetricsJson) as Map;
      expect(parseMeasurementCoverage(audit['coverage']).isValid, true);
      exportWorkout(result, 'mixed');
    },
  );
  test(
    'partial mixed energy survives canonical serialization with both disclosures',
    () {
      final coverage = mixedCoverage(partialNative: true);
      final live = energy(coverage);
      expect(live.available, true);
      expect(
        live.calculation.unroundedKcal,
        closeTo(2.8 * 74 * 15000 / 3600000, 1e-12),
      );
      expect(live.partial, true);
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      for (var second = 1; second <= 10; second++) {
        expect(
          ledger.credit(
            DistanceSource.gps,
            startUs: (second - 1) * 1000000,
            endUs: second * 1000000,
            meters: 1,
            receivedAtUs: second * 1000000,
          ),
          true,
        );
      }
      ledger.updateSources(
        atUs: 10000000,
        gpsAvailable: false,
        motionAvailable: true,
      );
      expect(
        ledger.credit(
          DistanceSource.motion,
          startUs: 10000000,
          endUs: 20000000,
          meters: 10,
          receivedAtUs: 20000000,
        ),
        true,
      );
      final result = const WorkoutSessionFinalizer().finalize(
        state: WorkoutSessionState(
          status: RecordingState.stopping,
          sessionId: '00000000-0000-4000-8000-00000000003c',
          activityType: 'walking',
          trackingMode: 'indoor',
          startedAt: origin,
          distanceMeters: 20,
          gpsDistanceMeters: 10,
          stepDistanceMeters: 10,
          stepCount: 15,
          durationSeconds: 30,
          elapsedActiveMs: 30000,
        ),
        userId: 'u',
        finishedAt: at(30000000),
        caloriesBurned: live.calculation.kcal,
        fallbackStrideLengthMeters: .7,
        trackingEngine: WorkoutTrackingEngine(),
        rawGpsPositions: [],
        filteredRouteSegments: [],
        userProfile: profile,
        weightProvenance: WeightProvenance.userProfile,
        distanceLedger: ledger,
        motionCoverage: coverage,
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      );
      expect(result.caloriesAvailable, true);
      expect(result.caloriesBurned, live.calculation.kcal);
      final audit = jsonDecode(result.session.routeMatchMetricsJson) as Map;
      expect(parseMeasurementCoverage(audit['coverage']).isValid, true);
      exportWorkout(result, 'mixed-partial');
    },
  );
  test('overlapping GPS and native evidence cannot be charged twice', () {
    expect(energy(mixedCoverage(overlap: true)).available, false);
  });
  test('cycling cannot charge native distance in mixed evidence', () {
    expect(energy(mixedCoverage(), activity: 'cycling').available, false);
  });
  test(
    'real accounting separates distance custody from overlapping gait corroboration',
    () {
      final accounting = WorkoutMotionAccounting()
        ..changeLane('gps', at(0), elapsedActiveUs: 0)
        ..recordGpsAnchor(at(0), at(0), elapsedActiveUs: 0);
      for (var second = 1; second <= 10; second++) {
        final us = second * 1000000;
        accounting.addGpsMovementTick(at(us), elapsedActiveUs: us);
        accounting.recordGpsAnchor(
          at(us),
          at(us),
          elapsedActiveUs: us,
          distanceMeters: 1,
          canSupportMotion: true,
        );
      }
      accounting.recordAcceptedNativeMotionInterval(
        start: at(0),
        end: at(10000000),
        receivedAt: at(10000000),
        elapsedActiveUs: 10000000,
        source: StepSensorSource.iosCoreMotion,
      );
      accounting.changeLane(
        'step_fallback',
        at(10000000),
        elapsedActiveUs: 10000000,
      );
      accounting.recordAcceptedNativeMotionInterval(
        start: at(10000000),
        end: at(20000000),
        receivedAt: at(20000000),
        elapsedActiveUs: 20000000,
        source: StepSensorSource.iosCoreMotion,
      );
      accounting.recordAdmittedNativeDistance(
        start: at(10000000),
        end: at(20000000),
        receivedAt: at(20000000),
        elapsedActiveUs: 20000000,
        meters: 10,
      );
      final coverage = accounting.buildSnapshot(
        elapsedActiveUs: 30000000,
        manualPausedUs: 0,
      );
      expect(coverage.partialGpsEnergySupport, (
        distanceMeters: 10.0,
        movingMs: 10000,
      ));
      expect(coverage.nativeStepEnergySupport, (
        distanceMeters: 10.0,
        movingMs: 10000,
      ));
      expect(coverage.nativeStepSupportedMovingMs, 20000);
      final result = energy(coverage);
      expect(result.available, true);
      expect(
        result.calculation.unroundedKcal,
        closeTo(2.8 * 74 * 20000 / 3600000, 1e-12),
      );
    },
  );
  test(
    'mixed with unsupported metres retains disjoint GPS and native subsets',
    () {
      final result = energy(mixedCoverage(partialNative: true));
      expect(result.available, true);
      expect(result.partial, true);
      expect(result.selectedNative, (distanceMeters: 5.0, movingMs: 5000));
      expect(result.selectedGps, (distanceMeters: 10.0, movingMs: 10000));
      expect(
        result.alignment,
        DistanceTimeAlignment.unalignedPartialOrAggregate,
      );
      expect(
        result.calculation.unroundedKcal,
        closeTo(2.8 * 74 * 15000 / 3600000, 1e-12),
      );
    },
  );
  test('indoor pedestrian without motion retains strong GPS fallback', () {
    final arbiter = AdaptiveSourceArbiter(activityType: 'walking');
    arbiter.observeGps(
      capturedAt: origin,
      receivedAt: origin,
      valid: true,
      strong: true,
    );
    expect(
      arbiter.resolve(
        now: origin,
        environment: MeasurementEnvironment.indoor,
        motionAvailable: false,
        active: true,
      ),
      DistanceSource.gps,
    );
    expect(
      arbiter.resolve(
        now: at(5000000),
        environment: MeasurementEnvironment.indoor,
        motionAvailable: true,
        active: true,
      ),
      DistanceSource.motion,
    );
  });
}
