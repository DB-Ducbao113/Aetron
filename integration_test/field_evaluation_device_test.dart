import 'dart:convert';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_prediction.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_record_entry.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_export.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/field_trial_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uuid/uuid.dart';

// Isolated simulator harness. No app authentication is bypassed: app.main,
// production routing, network and real accounts are not invoked.
// The UI, journal, IOD storage, Isar and exporter are the production classes.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('synthetic field UI, durable evidence and offline export', (
    tester,
  ) async {
    expect(kFieldBenchmarkMode, isTrue);
    expect(const bool.fromEnvironment('AETRON_FIELD_SIMULATED'), isTrue);
    final id = const Uuid().v4();
    final owner = const Uuid().v4();
    final start = DateTime.now().toUtc();
    FieldTrialSetup? setup;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                setup = await showDialog<FieldTrialSetup>(
                  context: context,
                  builder: (_) =>
                      const FieldTrialSetupDialog(activity: 'Walking'),
                );
              },
              child: const Text('Open field setup'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open field setup'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(FieldTrialSetupDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'SIM-EXPORT-01');
    await tester.enterText(fields.at(1), 'synthetic');
    await tester.enterText(fields.at(2), '100');
    await tester.enterText(fields.at(3), '0');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start trial'));
    await tester.tap(find.text('Start trial'));
    await tester.pumpAndSettle();
    expect(setup?.referenceMeters, 100);
    expect(setup?.trialId, 'SIM-EXPORT-01');
    final journal = FieldTrialJournal(
      workoutId: id,
      ownerId: owner,
      activity: 'Walking',
      startedAt: start,
      setup: setup!,
    );
    journal.observe(
      at: start,
      status: 'active',
      environment: 'indoor',
      source: 'step_fallback',
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: FieldTrialControls(
                environment: 'indoor',
                source: 'step_fallback',
                lastMarker: null,
                enabled: true,
                onIndoor: () => journal.markGroundTruth(
                  'indoor',
                  start.add(const Duration(seconds: 1)),
                ),
                onOutdoor: () => journal.markGroundTruth(
                  'outdoor',
                  start.add(const Duration(seconds: 5)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mark indoor'));
    await tester.pump();
    await tester.tap(find.text('Mark outdoor'));
    await tester.pump();
    journal.observe(
      at: start.add(const Duration(seconds: 7)),
      status: 'active',
      environment: 'outdoor',
      source: 'step_fallback',
    );
    journal.observe(
      at: start.add(const Duration(seconds: 8)),
      status: 'active',
      environment: 'outdoor',
      source: 'gps',
    );
    final storage = IodExperimentStorage();
    final sampleTime = start.add(const Duration(seconds: 6));
    await storage.appendRecord(
      IodRecordEntry(
        sessionId: id,
        epochIndex: 0,
        timestamp: sampleTime,
        predictionAt: sampleTime.add(const Duration(milliseconds: 200)),
        snapshot: IodSensorSnapshot(timestamp: sampleTime),
        prediction: IodPrediction.unknown(reason: 'explicit_synthetic_fixture'),
        groundTruth: GroundTruthEnvironment.outdoor,
      ),
    );
    await storage.appendGroundTruthEvent(
      id,
      GroundTruthEvent(
        timestamp: start.add(const Duration(seconds: 5)),
        environment: GroundTruthEnvironment.outdoor,
      ),
    );
    journal.recordIodOutcome(samples: 1, writeFailed: false);
    await LocalDB.init();
    await LocalDB.saveRawGpsPoint(
      LocalGPSPoint()
        ..sessionId = id
        ..timestamp = start.add(const Duration(seconds: 8))
        ..receivedAt = start.add(const Duration(seconds: 8))
        ..latitude = 0
        ..longitude = 0
        ..isMocked = true
        ..confidence = 'high'
        ..deviceSource = 'synthetic_test',
    );
    await LocalDB.saveRawStepInterval(
      LocalStepInterval()
        ..sessionId = id
        ..intervalStart = start
        ..intervalEnd = start.add(const Duration(seconds: 5))
        ..stepsCount = 6
        ..deviceSource = 'synthetic_test',
    );
    final end = start.add(const Duration(seconds: 10));
    await LocalDB.saveSession(
      LocalWorkout.fromEntity(
        WorkoutSession(
          id: id,
          userId: owner,
          activityType: 'Walking',
          startedAt: start,
          endedAt: end,
          durationSec: 10,
          movingTimeSec: 8,
          distanceKm: .012,
          steps: 6,
          avgSpeedKmh: 5.4,
          caloriesKcal: 0,
          mode: 'outdoor',
          createdAt: start,
          routeMatchMetricsJson: '{"scientific_result_version":1}',
        ),
      ),
    );
    await journal.finish(at: end);
    expect(journal.failure, isNull);
    final exported = await exportFieldTrial(
      workoutId: id,
      ownerId: owner,
      stamp: OperationStamp(
        DataView(
          owner,
          Session(
            accessToken: 'synthetic',
            tokenType: 'bearer',
            user: User(
              id: owner,
              appMetadata: const {},
              userMetadata: const {},
              aud: 'test',
              createdAt: '2026-01-01T00:00:00Z',
            ),
          ),
          0,
          0,
        ),
        null,
        RefreshDomain.workouts,
        0,
        0,
      ),
      readMetadata:
          ({required stamp, required featureOwner, required workoutId}) async {
            final local = await LocalDB.getSessionById(workoutId);
            if (local == null ||
                local.userId != featureOwner ||
                LocalDB.isRecordingCheckpoint(local) ||
                LocalDB.isRecordingActive(workoutId)) {
              return const FieldMetadataResult(FieldMetadataState.unavailable);
            }
            return FieldMetadataResult(
              FieldMetadataState.eligible,
              value: EligibleFieldMetadata(
                session: local.toEntity(),
                isSynced: local.isSynced,
              ),
            );
          },
      isEligible: (stamp, {required featureOwner, required workoutId}) => true,
      fetchRemote: () async => throw StateError('synthetic offline'),
      referenceStepsAfter: 7,
    );
    final result = jsonDecode(await exported.readAsString()) as Map;
    expect(result['local_evidence_status'], 'journal_and_archive_present');
    expect(result['trial']['simulated_test_build'], isTrue);
    expect(result['reference_steps_after'], 7);
    expect(result['journal'].last['type'], 'finalized');
    expect(
      (result['journal'] as List)
          .where((e) => e['type'] == 'ground_truth')
          .map((e) => e['environment']),
      ['indoor', 'outdoor'],
    );
    expect(result['iod_samples'].length, 1);
    expect(
      result['iod_ground_truth_events'].single['timestamp'],
      start.add(const Duration(seconds: 5)).toIso8601String(),
    );
    expect(result['raw_gps'].single['is_mocked'], isTrue);
    expect(result['raw_steps'].single['steps_count'], 6);
    expect(result['remote_status'], 'unavailable_or_not_uploaded');
    expect(result['remote_workout'], isNull);
    expect(
      result['original_client']['client_research_result_json']['distance_km'],
      .012,
    );
    await expectLater(
      exportFieldTrial(
        workoutId: id,
        ownerId: owner,
        stamp: OperationStamp(
          DataView(
            owner,
            Session(
              accessToken: 'synthetic',
              tokenType: 'bearer',
              user: User(
                id: owner,
                appMetadata: const {},
                userMetadata: const {},
                aud: 'test',
                createdAt: '2026-01-01T00:00:00Z',
              ),
            ),
            0,
            0,
          ),
          null,
          RefreshDomain.workouts,
          0,
          0,
        ),
        readMetadata:
            ({
              required stamp,
              required featureOwner,
              required workoutId,
            }) async {
              final local = await LocalDB.getSessionById(workoutId);
              if (local == null ||
                  local.userId != featureOwner ||
                  LocalDB.isRecordingCheckpoint(local) ||
                  LocalDB.isRecordingActive(workoutId)) {
                return const FieldMetadataResult(
                  FieldMetadataState.unavailable,
                );
              }
              return FieldMetadataResult(
                FieldMetadataState.eligible,
                value: EligibleFieldMetadata(
                  session: local.toEntity(),
                  isSynced: local.isSynced,
                ),
              );
            },
        isEligible: (stamp, {required featureOwner, required workoutId}) =>
            false,
        fetchRemote: () async => null,
      ),
      throwsStateError,
    );
    final remoteExport = await exportFieldTrial(
      workoutId: id,
      ownerId: owner,
      stamp: OperationStamp(
        DataView(
          owner,
          Session(
            accessToken: 'synthetic',
            tokenType: 'bearer',
            user: User(
              id: owner,
              appMetadata: const {},
              userMetadata: const {},
              aud: 'test',
              createdAt: '2026-01-01T00:00:00Z',
            ),
          ),
          0,
          0,
        ),
        null,
        RefreshDomain.workouts,
        0,
        0,
      ),
      readMetadata:
          ({required stamp, required featureOwner, required workoutId}) async {
            final local = await LocalDB.getSessionById(workoutId);
            if (local == null ||
                local.userId != featureOwner ||
                LocalDB.isRecordingCheckpoint(local) ||
                LocalDB.isRecordingActive(workoutId)) {
              return const FieldMetadataResult(FieldMetadataState.unavailable);
            }
            return FieldMetadataResult(
              FieldMetadataState.eligible,
              value: EligibleFieldMetadata(
                session: local.toEntity(),
                isSynced: local.isSynced,
              ),
            );
          },
      isEligible: (stamp, {required featureOwner, required workoutId}) => true,
      fetchRemote: () async => {
        'id': id,
        'user_id': owner,
        'processing_status': 'synthetic_fixture',
      },
    );
    final remoteResult = jsonDecode(await remoteExport.readAsString()) as Map;
    expect(remoteResult['remote_status'], 'observed_at_export');
    expect(
      remoteResult['remote_workout']['processing_status'],
      'synthetic_fixture',
    );
    binding.reportData = {
      'scope':
          'synthetic simulator field UI/Isar/journal/export harness; no real auth/backend',
      'export_path': exported.path,
      'workout_id': id,
      'ground_truth_events': 2,
      'raw_gps_rows': 1,
      'raw_step_rows': 1,
      'account_guard': 'pass',
      'offline_export': 'pass',
    };
    debugPrint('AETRON_FIELD_SIMULATOR_EVIDENCE_PASS');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
