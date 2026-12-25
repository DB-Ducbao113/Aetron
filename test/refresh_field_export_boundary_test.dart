import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_export.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/field_trial_export_button.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

const id = '11111111-1111-1111-1111-111111111111';
const owner = 'owner-a';
Session session(String user) => Session(
  accessToken: 'test',
  tokenType: 'bearer',
  user: User(
    id: user,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'test',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);
WorkoutSession workout({String user = owner}) => WorkoutSession(
  id: id,
  userId: user,
  activityType: 'cycling',
  startedAt: DateTime.utc(2026),
  endedAt: DateTime.utc(2026, 1, 1, 0, 1),
  createdAt: DateTime.utc(2026),
  durationSec: 60,
  movingTimeSec: 60,
  distanceKm: 1,
  steps: 0,
  avgSpeedKmh: 1,
  caloriesKcal: 1,
  mode: 'outdoor',
);

class Repo extends Fake implements WorkoutRepository {
  FieldMetadataResult result = FieldMetadataResult(
    FieldMetadataState.eligible,
    value: EligibleFieldMetadata(session: workout(), isSynced: true),
  );
  Completer<FieldMetadataResult>? gate;
  int calls = 0;
  @override
  Future<FieldMetadataResult> readEligibleFieldMetadata({
    required OperationStamp stamp,
    required String featureOwner,
    required String workoutId,
  }) {
    calls++;
    return gate?.future ?? Future.value(result);
  }
}

class Remote extends Fake implements WorkoutRemoteDataSource {
  Completer<Map<String, dynamic>?>? gate;
  final started = Completer<void>();
  @override
  Future<Map<String, dynamic>?> getFieldEvidence(
    String workoutId,
    String ownerId,
  ) {
    if (!started.isCompleted) started.complete();
    return gate?.future ?? Future.value(null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!kFieldBenchmarkMode) {
    test('benchmark-disabled export fails before accessing metadata', () async {
      final sampler = LiveDataViewSampler(() => session(owner), () => owner);
      final lane = SharedOwnerDomainLane(sampler);
      var metadataCalls = 0;
      await expectLater(
        exportFieldTrial(
          workoutId: id,
          ownerId: owner,
          stamp: lane.beginRead(sampler.sample(owner)!, RefreshDomain.workouts),
          readMetadata:
              ({
                required stamp,
                required featureOwner,
                required workoutId,
              }) async {
                metadataCalls++;
                return const FieldMetadataResult(
                  FieldMetadataState.unavailable,
                );
              },
          isEligible: (stamp, {required featureOwner, required workoutId}) =>
              true,
          fetchRemote: () async => null,
        ),
        throwsA(isA<FieldExportException>()),
      );
      expect(metadataCalls, 0);
    });
  }

  group(
    'benchmark-enabled export',
    () {
      late Directory temp;
      late Repo repo;
      late Session current;
      late String currentOwner;
      late LiveDataViewSampler sampler;
      late SharedOwnerDomainLane lane;
      late File archive;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      setUpAll(() async {
        temp = await Directory.systemTemp.createTemp('field-export-custody-');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (_) async => temp.path);
        final cache =
            Platform.environment['PUB_CACHE'] ??
            '${Platform.environment['HOME']}/.pub-cache';
        final library =
            '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
        await Isar.initializeIsarCore(
          libraries: {Abi.macosArm64: library, Abi.macosX64: library},
        );
        await LocalDB.init();
        final dir = await fieldTrialDirectory();
        await File(p.join(dir.path, '$id.jsonl')).writeAsString(
          '${jsonEncode({'type': 'trial', 'workout_id': id, 'owner_id': owner})}\n${jsonEncode({'type': 'finalized'})}\n',
        );
        archive = File(p.join(dir.parent.path, 'client-results', '$id.json'));
        await archive.parent.create(recursive: true);
        await archive.writeAsString(
          jsonEncode({
            'workout_id': id,
            'user_id': owner,
            'sentinel': 'untouched',
          }),
        );
      });
      setUp(() {
        repo = Repo();
        current = session(owner);
        currentOwner = owner;
        sampler = LiveDataViewSampler(() => current, () => currentOwner);
        lane = SharedOwnerDomainLane(sampler);
      });
      tearDownAll(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        await temp.delete(recursive: true);
      });
      OperationStamp begin() =>
          lane.beginRead(sampler.sample(owner)!, RefreshDomain.workouts);
      bool permit(
        OperationStamp op, {
        required String featureOwner,
        required String workoutId,
      }) =>
          lane.accepts(op, featureOwner, entityOwner: featureOwner) &&
          !lane.isQuarantined(featureOwner, RefreshDomain.workouts) &&
          !LocalDB.isRecordingActive(workoutId);
      Future<File> run(
        OperationStamp op, {
        Future<Map<String, dynamic>?> Function()? remote,
        FieldExportPermit? eligible,
      }) => exportFieldTrial(
        workoutId: id,
        ownerId: owner,
        stamp: op,
        readMetadata: repo.readEligibleFieldMetadata,
        isEligible: eligible ?? permit,
        fetchRemote: remote ?? () async => null,
      );

      test(
        'offline finalized export preserves sync metadata and archive',
        () async {
          final file = await run(begin());
          final value = jsonDecode(await file.readAsString()) as Map;
          expect(value['local_workout_synced'], true);
          expect(value['local_workout']['owner_id'], owner);
          expect(value['remote_status'], 'unavailable_or_not_uploaded');
          expect(
            jsonDecode(await archive.readAsString())['sentinel'],
            'untouched',
          );
        },
      );
      test('unavailable and foreign metadata fail closed', () async {
        for (final value in [
          const FieldMetadataResult(FieldMetadataState.unavailable),
          const FieldMetadataResult(FieldMetadataState.invalidated),
          FieldMetadataResult(
            FieldMetadataState.eligible,
            value: EligibleFieldMetadata(
              session: workout(user: 'foreign'),
              isSynced: false,
            ),
          ),
        ]) {
          repo.result = value;
          await expectLater(run(begin()), throwsA(isA<FieldExportException>()));
        }
        expect(
          jsonDecode(await archive.readAsString())['sentinel'],
          'untouched',
        );
      });
      test(
        'mutation during remote and metadata wait invalidates custody',
        () async {
          final metadata = Completer<FieldMetadataResult>();
          repo.gate = metadata;
          final pending = run(begin());
          lane.beginMutation(sampler.sample(owner)!, RefreshDomain.workouts);
          metadata.complete(repo.result);
          await expectLater(pending, throwsA(isA<FieldExportException>()));
          repo.gate = null;
          final remote = Completer<Map<String, dynamic>?>();
          final started = Completer<void>();
          final pendingRemote = run(
            begin(),
            remote: () {
              started.complete();
              return remote.future;
            },
          );
          await started.future;
          lane.beginMutation(sampler.sample(owner)!, RefreshDomain.workouts);
          remote.complete(null);
          await expectLater(
            pendingRemote,
            throwsA(isA<FieldExportException>()),
          );
        },
      );
      test(
        'invalidated after staged write cleans temporary file and keeps archive',
        () async {
          final dir = await fieldTrialDirectory();
          bool stagePermit(
            OperationStamp op, {
            required String featureOwner,
            required String workoutId,
          }) {
            final exports = Directory(p.join(dir.path, 'exports'));
            final wrote =
                exports.existsSync() &&
                exports.listSync().whereType<Directory>().any(
                  (d) =>
                      d.path.contains('.pending-') && d.listSync().isNotEmpty,
                );
            return !wrote &&
                permit(op, featureOwner: featureOwner, workoutId: workoutId);
          }

          await expectLater(
            run(begin(), eligible: stagePermit),
            throwsA(isA<FieldExportException>()),
          );
          final exports = Directory(p.join(dir.path, 'exports'));
          expect(
            exports.listSync().whereType<Directory>().where(
              (d) => d.path.contains('.pending-'),
            ),
            isEmpty,
          );
          expect(
            jsonDecode(await archive.readAsString())['sentinel'],
            'untouched',
          );
        },
      );
      test('remote timeout preserves local evidence', () async {
        final file = await run(
          begin(),
          remote: () => Completer<Map<String, dynamic>?>().future,
        );
        final value = jsonDecode(await file.readAsString()) as Map;
        expect(value['remote_status'], 'unavailable_or_not_uploaded');
        expect(value['local_workout_synced'], true);
      });
      test('invalidation after rename removes only the new export', () async {
        final dir = await fieldTrialDirectory();
        final exports = Directory(p.join(dir.path, 'exports'));
        await exports.create(recursive: true);
        final previous = File(p.join(exports.path, 'prior-export.json'));
        await previous.writeAsString('prior');
        final original = exports.listSync().map((e) => e.path).toSet();
        bool afterRename(
          OperationStamp op, {
          required String featureOwner,
          required String workoutId,
        }) {
          final newFile = exports.listSync().whereType<File>().any(
            (file) => !original.contains(file.path),
          );
          return !newFile &&
              permit(op, featureOwner: featureOwner, workoutId: workoutId);
        }

        await expectLater(
          run(begin(), eligible: afterRename),
          throwsA(isA<FieldExportException>()),
        );
        expect(await previous.readAsString(), 'prior');
        expect(exports.listSync().map((e) => e.path).toSet(), original);
        expect(
          jsonDecode(await archive.readAsString())['sentinel'],
          'untouched',
        );
      });
      testWidgets('dialog owner change does not read or share', (tester) async {
        var shares = 0;
        final remote = Remote();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWith((ref) => currentOwner),
              refreshDataViewSamplerProvider.overrideWithValue(sampler),
              refreshOwnerDomainLaneProvider.overrideWithValue(lane),
              workoutRepositoryProvider.overrideWith((ref) => repo),
              workoutRemoteDataSourceProvider.overrideWith((ref) => remote),
              fieldExportShareProvider.overrideWithValue((path, origin) async {
                shares++;
              }),
            ],
            child: const MaterialApp(
              home: Scaffold(body: FieldTrialExportButton(workoutId: id)),
            ),
          ),
        );
        await tester.tap(find.text('Export field results'));
        await tester.pumpAndSettle();
        current = session('other');
        currentOwner = 'other';
        await tester.tap(find.text('Export JSON'));
        await tester.pumpAndSettle();
        expect(repo.calls, 0);
        expect(shares, 0);
        expect(find.byType(SnackBar), findsNothing);
      });
      testWidgets('invalidated metadata suppresses stale error UI', (
        tester,
      ) async {
        repo.result = const FieldMetadataResult(FieldMetadataState.invalidated);
        var shares = 0;
        final remote = Remote();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWith((ref) => owner),
              refreshDataViewSamplerProvider.overrideWithValue(sampler),
              refreshOwnerDomainLaneProvider.overrideWithValue(lane),
              workoutRepositoryProvider.overrideWith((ref) => repo),
              workoutRemoteDataSourceProvider.overrideWith((ref) => remote),
              fieldExportShareProvider.overrideWithValue((path, origin) async {
                shares++;
              }),
            ],
            child: const MaterialApp(
              home: Scaffold(body: FieldTrialExportButton(workoutId: id)),
            ),
          ),
        );
        await tester.tap(find.text('Export field results'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('Export JSON'));
          for (var i = 0; i < 100; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 10));
            if (repo.calls > 0 &&
                find.text('Export field results').evaluate().isNotEmpty) {
              break;
            }
          }
        });
        expect(repo.calls, 1);
        expect(shares, 0);
        expect(remote.started.isCompleted, false);
        expect(find.byType(SnackBar), findsNothing);
      });
      for (final invalidate in [false, true]) {
        testWidgets(
          invalidate
              ? 'mutation during remote suppresses stale share and UI'
              : 'eligible offline button exports and shares once',
          (tester) async {
            var shares = 0;
            final remote = Remote();
            if (invalidate) remote.gate = Completer<Map<String, dynamic>?>();
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  currentUserIdProvider.overrideWith((ref) => owner),
                  refreshDataViewSamplerProvider.overrideWithValue(sampler),
                  refreshOwnerDomainLaneProvider.overrideWithValue(lane),
                  workoutRepositoryProvider.overrideWith((ref) => repo),
                  workoutRemoteDataSourceProvider.overrideWith((ref) => remote),
                  fieldExportShareProvider.overrideWithValue((
                    path,
                    origin,
                  ) async {
                    shares++;
                  }),
                ],
                child: const MaterialApp(
                  home: Scaffold(body: FieldTrialExportButton(workoutId: id)),
                ),
              ),
            );
            await tester.tap(find.text('Export field results'));
            await tester.pumpAndSettle();
            await tester.runAsync(() async {
              await tester.tap(find.text('Export JSON'));
              await tester.pumpAndSettle();
              for (var i = 0; i < 200 && !remote.started.isCompleted; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
                await tester.pump(const Duration(milliseconds: 10));
              }
              expect(
                remote.started.isCompleted,
                isTrue,
                reason:
                    'metadata calls: ${repo.calls}; snackbars: ${find.byType(SnackBar).evaluate().length}',
              );
              if (invalidate) {
                lane.beginMutation(
                  sampler.sample(owner)!,
                  RefreshDomain.workouts,
                );
                remote.gate!.complete(null);
              }
              for (var i = 0; i < 100; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
                await tester.pump();
                if (find.text('Export field results').evaluate().isNotEmpty) {
                  break;
                }
              }
            });
            await tester.pump();
            expect(shares, invalidate ? 0 : 1);
            expect(find.byType(SnackBar), findsNothing);
          },
        );
      }
      test('active and quarantined lanes do not reach metadata', () async {
        LocalDB.registerRecording(id);
        await expectLater(run(begin()), throwsA(isA<FieldExportException>()));
        LocalDB.unregisterRecording(id);
        final mutation = lane.beginMutation(
          sampler.sample(owner)!,
          RefreshDomain.workouts,
        );
        lane.finishMutation(mutation, PersistOutcome.unknown);
        await expectLater(run(begin()), throwsA(isA<FieldExportException>()));
        expect(repo.calls, 0);
        expect(
          jsonDecode(await archive.readAsString())['sentinel'],
          'untouched',
        );
      });
    },
    skip: !kFieldBenchmarkMode
        ? 'requires --dart-define=FLOWFIT_FIELD_BENCHMARK=true'
        : false,
  );
}
