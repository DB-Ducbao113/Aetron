import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'helpers/native_isar_library.dart';

void main() {
  test('iPhone epoch boundary survives finalization and remote custody', () {
    final origin = DateTime.utc(2026, 12, 14);
    final ledger = AdaptiveDistanceLedger(activityType: 'walking')
      ..environment = MeasurementEnvironment.indoor;
    const controls = [
      (911, DistanceSource.gps),
      (2002049, DistanceSource.unavailable),
      (5367179, DistanceSource.motion),
      (8274287, DistanceSource.gps),
      (13698861, DistanceSource.motion),
      (20285369, DistanceSource.gps),
      (25698563, DistanceSource.motion),
      (26291364, DistanceSource.gps),
      (31701155, DistanceSource.motion),
      (43763122, DistanceSource.gps),
      (48820999, DistanceSource.motion),
      (51445898, DistanceSource.unavailable),
    ];
    for (final (atUs, source) in controls) {
      ledger.updateSources(
        atUs: atUs,
        gpsAvailable: source == DistanceSource.gps,
        motionAvailable: source == DistanceSource.motion,
      );
      if (atUs == 5367179) {
        expect(
          ledger.credit(
            DistanceSource.motion,
            startUs: 5352972,
            endUs: 7908972,
            meters: 0,
            receivedAtUs: 7914888,
          ),
          isTrue,
        );
      }
    }
    // Retain the archived rejection counter; individual rejected packets are
    // absent from the sanitized export and are not reconstructed here.
    ledger.rejectedIntervals = 4;
    final frozen = WorkoutSessionState(
      status: RecordingState.stopping,
      sessionId: '9e6d1fb0-7ca9-42cc-83f2-3904ccc7b2f5',
      startedAt: origin,
      activityType: 'Walking',
      trackingMode: 'indoor',
      durationSeconds: 51,
      elapsedActiveMs: 51446,
      movingTimeSeconds: 0,
      distanceMeters: ledger.distanceMeters,
      stepCount: 14,
    );
    final finalized = const WorkoutSessionFinalizer().finalize(
      state: frozen,
      userId: 'synthetic-owner',
      finishedAt: origin.add(const Duration(microseconds: 51446174)),
      caloriesBurned: 0,
      fallbackStrideLengthMeters: .7,
      trackingEngine: WorkoutTrackingEngine(),
      rawGpsPositions: const [],
      filteredRouteSegments: const [],
      enableTrajectoryPreprocessing: false,
      enableTrajectoryReconstruction: false,
      distanceLedger: ledger,
      motionCoverage: WorkoutMotionAccounting().buildSnapshot(
        elapsedActiveUs: 51446174,
        manualPausedUs: 0,
      ),
    );
    final restored = WorkoutSessionModel.fromJson(
      WorkoutSessionModel.fromEntity(finalized.session).toJson(),
    ).toEntity();
    final claim = WorkoutRemoteDataSource.buildResearchResult(restored)!;
    final snapshot = (claim['audit'] as Map)['adaptive_tracking'] as Map;
    final intervals = snapshot['intervals'] as List;
    final epochs = snapshot['epochs'] as List;
    final interval = intervals.single as Map;
    final target =
        Platform.environment['AETRON_INDOOR_CANONICAL_FIXTURE_OUTPUT'];
    if (target != null) {
      File(target).writeAsStringSync(jsonEncode(snapshot));
    }
    expect(interval['start_us'], 5352972);
    expect((epochs[3] as Map)['start_us'], interval['start_us']);
    expect((epochs[2] as Map)['end_us'], interval['start_us']);
    expect(interval['end_us'], 7908972);
    expect(interval['received_at_us'], 7914888);
    expect(interval['epoch'], 3);
    expect(interval['end_us'], lessThanOrEqualTo((epochs[3] as Map)['end_us']));
    expect(snapshot['measured_ms'], 2556);
    expect(snapshot['supported_ms'], 2556);
    expect(claim['steps'], frozen.stepCount);
    expect(claim['distance_km'], 0);
    expect(claim['moving_time_sec'], 0);
    expect(claim['calories_kcal'], 0);
    expect(restored.steps, frozen.stepCount);
    expect(restored.distanceKm, 0);
  });

  test('Dart finalizer and remote archive preserve the exclusive ledger', () {
    final cases = <Map<String, dynamic>>[];
    final origin = DateTime.utc(2026, 12, 5);
    for (final mode in ['Walking', 'Running', 'Cycling']) {
      final ledger = AdaptiveDistanceLedger(activityType: mode);
      final accounting = WorkoutMotionAccounting()
        ..changeLane('gps', origin, elapsedActiveUs: 0)
        ..recordGpsAnchor(origin, origin, elapsedActiveUs: 0);
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      for (var second = 1; second <= 300; second++) {
        final at = origin.add(Duration(seconds: second));
        expect(
          ledger.credit(
            DistanceSource.gps,
            startUs: (second - 1) * 1000000,
            endUs: second * 1000000,
            meters: 2,
            receivedAtUs: second * 1000000,
          ),
          isTrue,
        );
        accounting.recordGpsAnchor(
          at,
          at,
          elapsedActiveUs: second * 1000000,
          distanceMeters: 2,
          canSupportMotion: true,
        );
      }
      if (mode == 'Running') {
        ledger.updateSources(
          atUs: 300000000,
          gpsAvailable: false,
          motionAvailable: true,
        );
        ledger.credit(
          DistanceSource.motion,
          startUs: 300000000,
          endUs: 310000000,
          meters: 20,
          receivedAtUs: 310000000,
        );
      }
      final seconds = mode == 'Running' ? 310 : 300;
      final sessionId =
          '11111111-1111-4111-8111-${mode == 'Walking'
              ? '111111111111'
              : mode == 'Running'
              ? '222222222222'
              : '333333333333'}';
      final frozen = WorkoutSessionState(
        status: RecordingState.stopping,
        sessionId: sessionId,
        startedAt: origin,
        activityType: mode,
        trackingMode: 'outdoor',
        durationSeconds: seconds,
        elapsedActiveMs: seconds * 1000,
        movingTimeSeconds: 300,
        distanceMeters: ledger.distanceMeters,
        gpsDistanceMeters: 600,
        stepDistanceMeters: mode == 'Running' ? 20 : 0,
        stepCount: mode == 'Cycling' ? 0 : 600,
      );
      final finalized = const WorkoutSessionFinalizer().finalize(
        state: frozen,
        userId: 'synthetic-owner',
        finishedAt: origin.add(Duration(seconds: seconds)),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: .7,
        trackingEngine: WorkoutTrackingEngine(),
        rawGpsPositions: const [],
        filteredRouteSegments: const [],
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
        distanceLedger: ledger,
        motionCoverage: accounting.buildSnapshot(
          elapsedActiveUs: seconds * 1000000,
          manualPausedUs: 0,
        ),
        userProfile: UserProfile(
          id: 'synthetic-profile',
          userId: 'synthetic-owner',
          weightKg: 70,
          heightCm: 170,
          legacyAge: 0,
          gender: 'male',
          createdAt: origin,
          updatedAt: origin,
        ),
      );
      final session = finalized.session;
      final claim = WorkoutRemoteDataSource.buildResearchResult(session)!;
      final snapshot = (claim['audit'] as Map)['adaptive_tracking'] as Map;
      final edgeArchive = snapshot['eligibility_gps_edges'] as Map;
      expect(edgeArchive['complete'], isTrue);
      expect((edgeArchive['edges'] as List).length, 300);
      expect(claim['distance_km'], ledger.distanceMeters / 1000);
      expect(snapshot['distance_km'], claim['distance_km']);
      expect(snapshot['calories_kcal'], claim['calories_kcal']);
      expect(snapshot['avg_speed_kmh'], claim['avg_speed_kmh']);
      final restored = WorkoutSessionModel.fromJson(
        WorkoutSessionModel.fromEntity(session).toJson(),
      ).toEntity();
      expect(restored.distanceKm, session.distanceKm);
      expect(restored.routeMatchMetricsJson, session.routeMatchMetricsJson);
      cases.add({
        'workout': {
          ...WorkoutSessionModel.fromEntity(session).toJson(),
          'client_research_result_json': claim,
        },
        'expected_snapshot': snapshot,
      });
    }
    final target = Platform.environment['AETRON_CANONICAL_FIXTURE_OUTPUT'];
    if (target != null) {
      File(target).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(cases)}\n',
      );
    }
  });
  test('canonical archive survives actual isolated Isar storage', () async {
    await initializeBundledIsar();
    final directory = await Directory.systemTemp.createTemp(
      'aetron-canonical-isar-',
    );
    final isar = await Isar.open(
      [LocalWorkoutSchema],
      directory: directory.path,
      name: 'adaptive_canonical',
    );
    try {
      final cases =
          jsonDecode(
                File(
                  'test/fixtures/adaptive_canonical_dart.json',
                ).readAsStringSync(),
              )
              as List;
      for (final entry in cases) {
        final session = WorkoutSessionModel.fromJson(
          Map<String, dynamic>.from(entry['workout'] as Map),
        ).toEntity();
        final local = LocalWorkout()
          ..sessionId = session.id
          ..userId = session.userId
          ..activityType = session.activityType
          ..startedAt = session.startedAt
          ..endedAt = session.endedAt
          ..createdAt = session.createdAt
          ..durationSec = session.durationSec
          ..movingTimeSec = session.movingTimeSec
          ..distanceKm = session.distanceKm
          ..avgSpeedKmh = session.avgSpeedKmh
          ..caloriesKcal = session.caloriesKcal
          ..steps = session.steps
          ..mode = session.mode
          ..routeMatchMetricsJson = session.routeMatchMetricsJson;
        await isar.writeTxn(() => isar.localWorkouts.put(local));
        final restored = (await isar.localWorkouts.get(local.id))!.toEntity();
        expect(restored.distanceKm, session.distanceKm);
        expect(restored.avgSpeedKmh, session.avgSpeedKmh);
        expect(restored.caloriesKcal, session.caloriesKcal);
        expect(
          WorkoutRemoteDataSource.buildResearchResult(restored)!['audit'],
          WorkoutRemoteDataSource.buildResearchResult(session)!['audit'],
        );
      }
    } finally {
      await isar.close();
      await directory.delete(recursive: true);
    }
  }, skip: !supportsBundledIsar ? 'No bundled host Isar library' : false);
}
