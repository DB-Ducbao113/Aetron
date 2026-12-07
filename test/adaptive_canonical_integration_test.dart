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
