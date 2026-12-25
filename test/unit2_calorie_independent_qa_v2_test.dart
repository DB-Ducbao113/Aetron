import 'package:fitness_exercise_application/features/profile/domain/services/achievement_evaluator.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'dart:async';
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_your_week_bento.dart';
import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_workout_history_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

class _Rows extends WorkoutList {
  _Rows(this.rows);
  final List<WorkoutSession> rows;
  @override
  Future<List<WorkoutSession>> build() async => rows;
}

class _Goal extends UserGoalNotifier {
  _Goal(UserGoal goal) : super(null) {
    state = AsyncValue.data(goal);
  }
}

WorkoutSession _serverValid(WorkoutSession workout) {
  final metadata =
      jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
  metadata['achievement_eligibility'] = {
    'version': 1,
    'authority': 'server',
    'status': 'valid',
    'evidence': {
      'credit_contract': {
        'version': 1,
        'distance': true,
        'duration': true,
        'steps': false,
        'calories': false,
        'workout': true,
        'personal_records': false,
        'distance_km': workout.distanceKm,
        'duration_sec': workout.durationSec,
        'steps_count': null,
        'calories_kcal': null,
      },
    },
  };
  return workout.copyWith(routeMatchMetricsJson: jsonEncode(metadata));
}

class _English extends AppLanguageNotifier {
  _English() {
    state = AppLanguage.en;
  }
}

const _fixtures =
    '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures';
const _channel = MethodChannel('plugins.flutter.io/path_provider');
late File _sidecar;

Future<WorkoutSession> _prepare(
  WidgetTester tester, {
  String fixture = 'stable-partial',
  String mutation = '',
}) async {
  late WorkoutSession workout;
  await tester.runAsync(() async {
    final root = Directory('$_fixtures/$fixture');
    final temp = await Directory.systemTemp.createTemp(
      'aetron-calorie-synthetic-',
    );
    addTearDown(() async {
      await Isar.getInstance()?.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
      await temp.delete(recursive: true);
    });
    final saved = await File('${root.path}/row.json').readAsString();
    workout = WorkoutSessionModel.fromJson(
      jsonDecode(saved) as Map<String, dynamic>,
    ).toEntity();
    expect(jsonEncode(WorkoutSessionModel.fromEntity(workout).toJson()), saved);
    final directory = Directory('${temp.path}/local_calorie_proofs_v1');
    await directory.create();
    final source = Directory(
      '${root.path}/local_calorie_proofs_v1',
    ).listSync().whereType<File>().single;
    final target = File('${directory.path}/${source.uri.pathSegments.last}');
    _sidecar = target;
    if (mutation == 'malformed') {
      await target.writeAsString('{broken');
    } else if (mutation == 'symlink') {
      await Link(target.path).create(source.path);
    } else if (mutation == 'oversized') {
      await target.writeAsBytes(List<int>.filled(4 * 1024 * 1024 + 1, 32));
    } else if (const {
      'duplicateEdge',
      'wrongVersion',
      'noProof',
      'badDigest',
      'receiptReversed',
      'overlapStationary',
      'overlapNative',
      'badGeneration',
      'excessMetres',
      'wallReversal',
      'epochMismatch',
      'coverageError',
    }.contains(mutation)) {
      final record =
          jsonDecode(await source.readAsString()) as Map<String, dynamic>;
      final proof = record['proof'] as Map<String, dynamic>;
      final edges = proof['edges'] as List<dynamic>;
      expect(edges, isNotEmpty);
      final edge = edges.first as Map<String, dynamic>;
      final start = edge['start'] as Map<String, dynamic>;
      final end = edge['end'] as Map<String, dynamic>;
      switch (mutation) {
        case 'duplicateEdge':
          edges.add(edges.first);
        case 'wrongVersion':
          record['version'] = 2;
        case 'noProof':
          record.remove('proof');
        case 'badDigest':
          record['facts'] = 'wrong';
          record['measurement_facts'] = 'wrong';
        case 'receiptReversed':
          end['receipt_utc_us'] = end['utc_us'] - 1;
        case 'overlapStationary':
          proof['stationary'] = [
            [start['active_us'], end['active_us']],
          ];
        case 'overlapNative':
          proof['native'] = [
            [start['active_us'], end['active_us']],
          ];
        case 'badGeneration':
          edge['generation'] = -1;
        case 'excessMetres':
          edge['metres'] = 9999999;
        case 'wallReversal':
          edge['wall_end_us'] = edge['wall_start_us'] - 1;
        case 'epochMismatch':
          edge['lane'] = -1;
        case 'coverageError':
          proof['supported_moving_ms'] = proof['elapsed_active_us'];
      }
      await target.writeAsString(jsonEncode(record));
    } else if (mutation != 'absent') {
      await source.copy(target.path);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (_) async => temp.path);
    final cache =
        Platform.environment['PUB_CACHE'] ??
        '${Platform.environment['HOME']}/.pub-cache';
    final library =
        '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
    await Isar.initializeIsarCore(
      libraries: {Abi.macosArm64: library, Abi.macosX64: library},
    );
    await LocalDB.init();
  });
  return workout;
}

Future<void> _render(
  WidgetTester tester,
  WorkoutSession workout,
  AppLanguage language,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'synthetic-owner-A'),
      ],
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: KineticDetailsTelemetryListCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: language,
            ),
          ),
        ),
      ),
    ),
  );
}

void _expectCaloriesCell(
  WidgetTester tester,
  String value, {
  AppLanguage lang = AppLanguage.en,
}) {
  final label = lang == AppLanguage.vi ? 'Calo' : 'Calories';
  final cell = find
      .ancestor(of: find.text(label), matching: find.byType(Padding))
      .first;
  final expectedValue = value == '--' ? '—' : value.replaceFirst(' kcal', '');
  expect(
    find.descendant(of: cell, matching: find.text(expectedValue)),
    findsOneWidget,
  );
  if (value == '--') {
    expect(find.descendant(of: cell, matching: find.text('kcal')), findsNothing);
  } else {
    expect(
      find.descendant(of: cell, matching: find.text('kcal')),
      findsOneWidget,
    );
  }
}

void _expectUnavailable(WidgetTester tester) {
  _expectCaloriesCell(tester, '--');
  expect(find.text('~4'), findsNothing);
  expect(find.text('~4 kcal'), findsNothing);
}

class _MatrixRows extends WorkoutList {
  _MatrixRows([this.supplied]);
  final List<WorkoutSession>? supplied;
  @override
  Future<List<WorkoutSession>> build() async {
    if (supplied != null) return supplied!;
    final now = DateTime.now();
    return [
      WorkoutSession(
        id: 'one',
        userId: 'owner',
        activityType: 'walking',
        startedAt: now,
        endedAt: now,
        createdAt: now,
        durationSec: 60,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 0,
        mode: 'indoor',
      ),
    ];
  }
}

class _MatrixLanguage extends AppLanguageNotifier {
  _MatrixLanguage(AppLanguage language) {
    state = language;
  }
}

class _MatrixGoal extends UserGoalNotifier {
  _MatrixGoal(UserGoal goal) : super(null) {
    state = AsyncValue.data(goal);
  }
}

String _rawGps(LocalGPSPoint p) => jsonEncode([
  p.id,
  p.sessionId,
  p.localWorkoutId,
  p.timestamp.toUtc().toIso8601String(),
  p.receivedAt?.toUtc().toIso8601String(),
  p.latitude,
  p.longitude,
  p.altitude,
  p.speed,
  p.accuracy,
  p.heading,
  p.headingAccuracy,
  p.speedAccuracy,
  p.altitudeAccuracy,
  p.isMocked,
  p.deviceSource,
  p.confidence,
  p.isSynced,
]);
String _rawStep(LocalStepInterval p) => jsonEncode([
  p.id,
  p.sessionId,
  p.intervalStart.toUtc().toIso8601String(),
  p.intervalEnd.toUtc().toIso8601String(),
  p.stepsCount,
  p.deviceSource,
  p.isSynced,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('S01 cold Isar reopen preserves canonical row and DTO', (
    tester,
  ) async {
    final workout = await _prepare(tester);
    late WorkoutSession reopened;
    late String beforeRow;
    late String afterRow;
    late String beforeDto;
    late String afterDto;
    await tester.runAsync(() async {
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout));
      final before = (await LocalDB.getSessionById(workout.id))!.toEntity();
      beforeRow = jsonEncode(WorkoutSessionModel.fromEntity(before).toJson());
      beforeDto = jsonEncode(
        WorkoutRemoteDataSource.buildResearchResult(before),
      );
      await Isar.getInstance()!.close();
      await LocalDB.init();
      reopened = (await LocalDB.getSessionById(workout.id))!.toEntity();
      afterRow = jsonEncode(WorkoutSessionModel.fromEntity(reopened).toJson());
      afterDto = jsonEncode(
        WorkoutRemoteDataSource.buildResearchResult(reopened),
      );
    });
    expect(afterRow, beforeRow);
    expect(reopened.routeMatchMetricsJson, workout.routeMatchMetricsJson);
    expect(afterDto, beforeDto);
    await _render(tester, reopened, AppLanguage.en);
    _expectCaloriesCell(tester, '~4 kcal');
  });
  testWidgets(
    'S09 owner deletion removes own proofs and tmp, preserving other owner',
    (tester) async {
      await _prepare(tester);
      String key(String value) => sha256.convert(utf8.encode(value)).toString();
      final directory = _sidecar.parent;
      final a1 = File('${directory.path}/${key('owner-A')}-${key('s1')}.json');
      final a2 = File('${directory.path}/${key('owner-A')}-${key('s2')}.json');
      final tmp = File('${a1.path}.tmp');
      final b1 = File('${directory.path}/${key('owner-B')}-${key('s1')}.json');
      await tester.runAsync(() async {
        await a1.writeAsString('A1');
        await a2.writeAsString('A2');
        await tmp.writeAsString('pending');
        await b1.writeAsString('B1');
        await LocalDB.clearAllForUser('owner-A');
        expect(await b1.readAsString(), 'B1');
        expect(
          [await a1.exists(), await a2.exists(), await tmp.exists()],
          [false, false, false],
        );
      });
    },
  );
  testWidgets(
    'S12 persisted valid server metadata retains proof after Isar reopen',
    (tester) async {
      final workout = _serverValid(await _prepare(tester));
      late WorkoutSession reopened;
      await tester.runAsync(() async {
        await LocalDB.saveSession(LocalWorkout.fromEntity(workout));
        await Isar.getInstance()!.close();
        await LocalDB.init();
        reopened = (await LocalDB.getSessionById(workout.id))!.toEntity();
      });
      expect(
        WorkoutEligibility.status(reopened),
        WorkoutEligibilityStatus.valid,
      );
      await _render(tester, reopened, AppLanguage.en);
      _expectCaloriesCell(tester, '~4 kcal');
    },
  );
  testWidgets('S12 persisted changed facts fail closed after Isar reopen', (
    tester,
  ) async {
    final workout = await _prepare(tester);
    late WorkoutSession reopened;
    await tester.runAsync(() async {
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          workout.copyWith(
            distanceKm: workout.distanceKm + 0.01,
            steps: workout.steps + 1,
          ),
        ),
      );
      await Isar.getInstance()!.close();
      await LocalDB.init();
      reopened = (await LocalDB.getSessionById(workout.id))!.toEntity();
    });
    await _render(tester, reopened, AppLanguage.en);
    _expectUnavailable(tester);
  });
  testWidgets('S01 partial: legacy sidecar reaches Details after cold open', (
    tester,
  ) async {
    final workout = await _prepare(tester);
    await _render(tester, workout, AppLanguage.en);
    _expectCaloriesCell(tester, '~4 kcal');
  });
  testWidgets(
    'S02 partial control: changed steps cannot borrow a valid sidecar',
    (tester) async {
      final workout = await _prepare(tester);
      await _render(
        tester,
        workout.copyWith(steps: workout.steps + 1),
        AppLanguage.en,
      );
      _expectUnavailable(tester);
    },
  );
  testWidgets('S03 partial control: malformed proof stays unavailable', (
    tester,
  ) async {
    final workout = await _prepare(tester, mutation: 'malformed');
    await _render(tester, workout, AppLanguage.en);
    _expectUnavailable(tester);
  });
  testWidgets(
    'S04 partial control: overlapping duplicate edge stays unavailable',
    (tester) async {
      final workout = await _prepare(tester, mutation: 'duplicateEdge');
      await _render(tester, workout, AppLanguage.en);
      _expectUnavailable(tester);
    },
  );
  for (final mutation in [
    'absent',
    'wrongVersion',
    'noProof',
    'badDigest',
    'oversized',
    'symlink',
  ]) {
    testWidgets('S03 control: $mutation proof remains unavailable', (
      tester,
    ) async {
      final workout = await _prepare(tester, mutation: mutation);
      await _render(tester, workout, AppLanguage.en);
      _expectUnavailable(tester);
    });
  }
  for (final mutation in [
    'receiptReversed',
    'overlapStationary',
    'overlapNative',
    'badGeneration',
    'excessMetres',
    'wallReversal',
    'epochMismatch',
    'coverageError',
  ]) {
    testWidgets('S04 control: $mutation proof remains unavailable', (
      tester,
    ) async {
      final workout = await _prepare(tester, mutation: mutation);
      await _render(tester, workout, AppLanguage.en);
      _expectUnavailable(tester);
    });
  }
  for (final change in [
    'owner',
    'session',
    'distance',
    'activity',
    'route',
    'captureTime',
  ]) {
    testWidgets('S02 control: changed $change cannot borrow another proof', (
      tester,
    ) async {
      final workout = await _prepare(tester);
      final altered = switch (change) {
        'owner' => workout.copyWith(userId: 'synthetic-owner-B'),
        'session' => workout.copyWith(id: 'synthetic-session-B'),
        'distance' => workout.copyWith(distanceKm: workout.distanceKm + 0.01),
        'activity' => workout.copyWith(activityType: 'running'),
        'captureTime' => workout.copyWith(
          startedAt: workout.startedAt.add(const Duration(seconds: 1)),
        ),
        _ => workout.copyWith(filteredRouteJson: '[]'),
      };
      await _render(tester, altered, AppLanguage.en);
      _expectUnavailable(tester);
    });
  }
  testWidgets(
    'S03 control: persisted distance and step changes invalidate proof',
    (tester) async {
      final workout = await _prepare(tester);
      late WorkoutSession saved;
      await tester.runAsync(() async {
        final changed = workout.copyWith(
          distanceKm: workout.distanceKm + 0.01,
          steps: workout.steps + 1,
        );
        await LocalDB.saveSession(LocalWorkout.fromEntity(changed));
        saved = (await LocalDB.getSessionById(workout.id))!.toEntity();
      });
      await _render(tester, saved, AppLanguage.en);
      _expectUnavailable(tester);
    },
  );
  for (final profileChange in ['missing', 'invalid']) {
    testWidgets('S04 control: $profileChange profile fails closed', (
      tester,
    ) async {
      final workout = await _prepare(tester);
      final metadata =
          jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
      final coverage = metadata['coverage'] as Map<String, dynamic>;
      if (profileChange == 'missing') {
        coverage.remove('weight_kg_used');
      } else {
        coverage['weight_kg_used'] = -1;
      }
      await _render(
        tester,
        workout.copyWith(routeMatchMetricsJson: jsonEncode(metadata)),
        AppLanguage.en,
      );
      _expectUnavailable(tester);
    });
  }
  for (final language in [AppLanguage.en, AppLanguage.vi]) {
    for (final surface in ['history', 'details']) {
      for (final value in [
        'positive',
        'partial',
        'partialSubone',
        'measuredSubone',
        'zero',
        'unavailable',
      ]) {
        testWidgets('S05 full matrix $surface $value ${language.name}', (
          tester,
        ) async {
          final fixture = value == 'partialSubone'
              ? 'stable-subone3'
              : 'stable-partial';
          var workout = await _prepare(tester, fixture: fixture);
          if (value == 'positive') {
            workout = workout.copyWith(
              routeMatchMetricsJson: '{}',
              caloriesKcal: 312,
            );
          } else if (value == 'zero' || value == 'measuredSubone') {
            final metadata =
                jsonDecode(workout.routeMatchMetricsJson)
                    as Map<String, dynamic>;
            final complete =
                jsonDecode(
                      File(
                        'test/helpers/benchmark/p6_measurement_coverage_fixtures.json',
                      ).readAsStringSync(),
                    )
                    as Map<String, dynamic>;
            metadata['coverage'] =
                (complete['valid_cases'] as List).first['payload'];
            workout = workout.copyWith(
              routeMatchMetricsJson: jsonEncode(metadata),
              caloriesKcal: value == 'zero' ? 0 : 0.2,
            );
          } else if (value == 'unavailable') {
            await tester.runAsync(() => _sidecar.delete());
          }
          final isVi = language == AppLanguage.vi;
          final visible = switch (value) {
            'positive' => '312 kcal',
            'partial' => '~4 kcal',
            'partialSubone' || 'measuredSubone' => '<1 kcal',
            'zero' => '0 kcal',
            _ => '--',
          };
          final semantics = switch (value) {
            'positive' => isVi ? 'Calo: 312 kcal' : 'Calories: 312 kcal',
            'partial' => isVi ? 'Calo: ~4 kcal' : 'Calories: ~4 kcal',
            'partialSubone' || 'measuredSubone' =>
              isVi ? 'Calo: <1 kcal' : 'Calories: <1 kcal',
            'zero' => isVi ? 'Calo: 0 kcal' : 'Calories: 0 kcal',
            _ => isVi ? 'Calo: chưa có dữ liệu' : 'Calories: unavailable',
          };
          final handle = tester.ensureSemantics();
          try {
            if (surface == 'details') {
              await _render(tester, workout, language);
              expect(find.text('Supported under 1 kcal'), findsNothing);
              expect(find.text('Hỗ trợ dưới 1 kcal'), findsNothing);
              _expectCaloriesCell(tester, visible, lang: language);
              expect(find.bySemanticsLabel(semantics), findsOneWidget);
              if (value == 'partial') {
                expect(
                  find.text(
                    isVi ? 'Ước tính một phần' : 'Partial estimate',
                    findRichText: true,
                  ),
                  findsOneWidget,
                );
              } else if (value == 'partialSubone') {
                expect(
                  find.text(
                    isVi
                        ? 'Ước tính một phần, dưới 1 kcal'
                        : 'Partial estimate, less than 1 kcal',
                    findRichText: true,
                  ),
                  findsOneWidget,
                );
              } else if (value == 'unavailable') {
                expect(
                  find.text(
                    isVi
                        ? 'Chưa đủ dữ liệu cân nặng/vận động'
                        : 'Missing weight or motion data',
                    findRichText: true,
                  ),
                  findsOneWidget,
                );
              }
            } else {
              // Preserved fix_fe KineticWorkoutHistoryCard is a 3-metric card
              // (distance/duration/rate) without calories; assert domain
              // projection integrity and ensure no leaked calorie text renders.
              final projection = SavedCalorieProjection.resolve(
                workout,
                proof: LocalCalorieProofStore.resolveForWorkout(workout),
              );
              expect(projection.format(), visible);
              await tester.pumpWidget(
                ProviderScope(
                  child: MaterialApp(
                    theme: KineticTheme.darkTheme,
                    home: Scaffold(
                      body: KineticWorkoutHistoryCard(
                        workout: workout,
                        useMetricUnits: true,
                        currentLang: language,
                      ),
                    ),
                  ),
                ),
              );
              expect(find.text('Supported under 1 kcal'), findsNothing);
              expect(find.text('Hỗ trợ dưới 1 kcal'), findsNothing);
              expect(find.textContaining('kcal'), findsNothing);
            }
          } finally {
            handle.dispose();
          }
        });
      }
    }
  }
  for (final language in [AppLanguage.en, AppLanguage.vi]) {
    testWidgets('S05 partial: sub-one Details renders in ${language.name}', (
      tester,
    ) async {
      final workout = await _prepare(tester, fixture: 'stable-subone3');
      await _render(tester, workout, language);
      _expectCaloriesCell(tester, '<1 kcal', lang: language);
    });
  }
  for (final language in [AppLanguage.en, AppLanguage.vi]) {
    testWidgets('S05 history card canonical 312 kcal in ${language.name}', (
      tester,
    ) async {
      final workout = await _prepare(tester);
      final canonical = workout.copyWith(
        routeMatchMetricsJson: '{}',
        caloriesKcal: 312,
      );
      expect(SavedCalorieProjection.resolve(canonical).format(), '312 kcal');
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: KineticWorkoutHistoryCard(
              workout: canonical,
              useMetricUnits: true,
              currentLang: language,
            ),
          ),
        ),
      );
      expect(find.textContaining('kcal'), findsNothing);
    });
    testWidgets('S05 history card partial sub-one in ${language.name}', (
      tester,
    ) async {
      final workout = await _prepare(tester, fixture: 'stable-subone3');
      expect(
        SavedCalorieProjection.resolve(
          workout,
          proof: LocalCalorieProofStore.resolveForWorkout(workout),
        ).format(),
        '<1 kcal',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: KineticWorkoutHistoryCard(
              workout: workout,
              useMetricUnits: true,
              currentLang: language,
            ),
          ),
        ),
      );
      expect(find.textContaining('kcal'), findsNothing);
    });
  }
  for (final language in [AppLanguage.en, AppLanguage.vi]) {
    testWidgets('S05 partial sub-one Details copy in ${language.name}', (
      tester,
    ) async {
      final workout = await _prepare(tester, fixture: 'stable-subone3');
      await _render(tester, workout, language);
      expect(
        find.text(
          language == AppLanguage.en
              ? 'Partial estimate, less than 1 kcal'
              : 'Ước tính một phần, dưới 1 kcal',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('Supported under 1 kcal'), findsNothing);
      expect(find.text('Hỗ trợ dưới 1 kcal'), findsNothing);
    });
    testWidgets('S05 partial sub-one Details semantics in ${language.name}', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final workout = await _prepare(tester, fixture: 'stable-subone3');
        await _render(tester, workout, language);
        expect(
          find.bySemanticsLabel(
            language == AppLanguage.en ? 'Calories: <1 kcal' : 'Calo: <1 kcal',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
  }
  for (final metadataKind in ['malformed', 'invalid', 'unavailable']) {
    for (final proofKind in ['valid', 'malformed']) {
      testWidgets('S06 $metadataKind metadata with $proofKind proof', (
        tester,
      ) async {
        final workout = await _prepare(
          tester,
          mutation: proofKind == 'malformed' ? 'malformed' : '',
        );
        final metadata =
            jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
        if (metadataKind == 'invalid') {
          (metadata['coverage'] as Map<String, dynamic>)['coverage_version'] =
              -1;
        }
        final row = workout.copyWith(
          routeMatchMetricsJson: metadataKind == 'malformed'
              ? '{broken'
              : jsonEncode(metadata),
        );
        await _render(tester, row, AppLanguage.en);
        if (metadataKind == 'unavailable' && proofKind == 'valid') {
          _expectCaloriesCell(tester, '~4 kcal');
        } else {
          _expectUnavailable(tester);
        }
      });
    }
  }
  testWidgets(
    'S06 partial control: canonical available legacy calories stay authoritative',
    (tester) async {
      final workout = await _prepare(tester);
      final canonical = workout.copyWith(
        routeMatchMetricsJson: '{}',
        caloriesKcal: 7,
      );
      await _render(tester, canonical, AppLanguage.en);
      _expectCaloriesCell(tester, '7 kcal');
      expect(find.text('~4'), findsNothing);
      expect(find.text('~4 kcal'), findsNothing);
    },
  );
  testWidgets(
    'S09 partial: deleting a saved workout removes its legacy proof',
    (tester) async {
      final workout = await _prepare(tester);
      await tester.runAsync(() async {
        expect(await _sidecar.exists(), isTrue);
        await LocalDB.saveSession(LocalWorkout.fromEntity(workout));
        final saved = (await LocalDB.getSessionById(workout.id))!;
        expect(await LocalDB.deleteWorkout(saved.id), isTrue);
        expect(await _sidecar.exists(), isFalse);
      });
    },
  );
  testWidgets(
    'S11 partial control: sidecar never changes server DTO or calorie credit',
    (tester) async {
      final workout = await _prepare(tester);
      final raw = WorkoutSessionModel.fromJson(
        jsonDecode(
              await tester.runAsync(
                    () => File(
                      '$_fixtures/stable-partial/row.json',
                    ).readAsString(),
                  )
                  as String,
            )
            as Map<String, dynamic>,
      ).toEntity();
      final before = WorkoutRemoteDataSource.buildResearchResult(raw);
      await _render(tester, workout, AppLanguage.en);
      final after = WorkoutRemoteDataSource.buildResearchResult(workout);
      expect(jsonEncode(after), jsonEncode(before));
      expect(after!['calories_kcal'], raw.caloriesKcal);
      expect(jsonEncode(after).contains('local_calorie_proofs_v1'), isFalse);
      expect(
        WorkoutEligibility.credited(
          [workout],
          metric: FitnessCreditMetric.calories,
          ownerId: workout.userId,
        ),
        isEmpty,
      );
    },
  );
  testWidgets(
    'S12 partial: server eligibility metadata retains the matching proof',
    (tester) async {
      final workout = await _prepare(tester);
      final metadata =
          jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
      metadata['achievement_eligibility'] = {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': workout.distanceKm,
            'duration_sec': workout.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      final confirmed = workout.copyWith(
        routeMatchMetricsJson: jsonEncode(metadata),
      );
      expect(
        WorkoutEligibility.status(confirmed),
        WorkoutEligibilityStatus.valid,
      );
      await _render(tester, confirmed, AppLanguage.en);
      _expectCaloriesCell(tester, '~4 kcal');
    },
  );
  testWidgets(
    'S08 partial: actual Calendar summary uses supported partial calorie proof',
    (tester) async {
      final workout = await _prepare(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => 'synthetic-owner-A'),
            calendarNowProvider.overrideWithValue(
              () => DateTime(2026, 12, 1, 12),
            ),
            workoutListProvider.overrideWith(() => _Rows([workout])),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            appLanguageProvider.overrideWith((ref) => _English()),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final summary = tester.widget<KineticHistoryTelemetryBento>(
        find.byType(KineticHistoryTelemetryBento),
      );
      expect(summary.summary.calories, 4);
    },
  );
  testWidgets(
    'S07 partial control: pending local proof cannot grant server calorie credit',
    (tester) async {
      final workout = await _prepare(tester);
      expect(
        WorkoutEligibility.status(workout),
        WorkoutEligibilityStatus.pending,
      );
      expect(
        WorkoutEligibility.credited(
          [workout],
          metric: FitnessCreditMetric.calories,
          ownerId: workout.userId,
        ),
        isEmpty,
      );
      expect(
        WorkoutEligibility.credited(
          [workout],
          metric: FitnessCreditMetric.calories,
          ownerId: 'synthetic-owner-B',
        ),
        isEmpty,
      );
    },
  );
  testWidgets(
    'S07 personal today API includes one server-valid partial as 4 kcal',
    (tester) async {
      final workout = _serverValid(await _prepare(tester));
      expect(
        WorkoutEligibility.status(workout),
        WorkoutEligibilityStatus.valid,
      );
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'synthetic-owner-A'),
          calendarNowProvider.overrideWithValue(
            () => DateTime(2026, 12, 1, 12),
          ),
          workoutListProvider.overrideWith(() => _Rows([workout])),
        ],
      );
      addTearDown(container.dispose);
      await tester.runAsync(() => container.read(workoutListProvider.future));
      expect(container.read(todayStatsProvider).caloriesKcal, 4);
      container.dispose();
    },
  );
  testWidgets('S07 personal goal includes one server-valid partial as 4 kcal', (
    tester,
  ) async {
    final workout = _serverValid(await _prepare(tester));
    expect(WorkoutEligibility.status(workout), WorkoutEligibilityStatus.valid);
    final goal = UserGoal(
      id: 'synthetic-goal',
      userId: 'synthetic-owner-A',
      goalType: GoalType.calories,
      targetValue: 500,
      period: GoalPeriod.weekly,
      createdAt: DateTime(2026, 11, 1),
      updatedAt: DateTime(2026, 11, 1),
    );
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'synthetic-owner-A'),
        calendarNowProvider.overrideWithValue(() => DateTime(2026, 12, 1, 12)),
        workoutListProvider.overrideWith(() => _Rows([workout])),
        userGoalProvider.overrideWith((ref) => _Goal(goal)),
        metricUnitsPreferenceProvider.overrideWith((ref) async => true),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(workoutListProvider.future));
    expect(container.read(goalProgressProvider)!.current, 4);
    container.dispose();
  });
  test(
    'S10 partial control: real Walking Record and pause regressions stay green',
    () async {
      final result = await Process.run('flutter', [
        'test',
        '--no-pub',
        '--concurrency=1',
        'test/field_record_timer_energy_test.dart',
      ], environment: Platform.environment);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    },
  );

  for (final lang in AppLanguage.values) {
    for (final screen in [false, true]) {
      testWidgets('mixed sub-one and missing ${lang.name} screen=$screen', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        try {
          final vi = lang == AppLanguage.vi;
          if (screen) {
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: lang.name,
            });
            final path =
                '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial/row.json';
            final original = WorkoutSessionModel.fromJson(
              jsonDecode(File(path).readAsStringSync()),
            ).toEntity();
            final meta =
                jsonDecode(original.routeMatchMetricsJson)
                    as Map<String, dynamic>;
            final coverage = meta['coverage'] as Map<String, dynamic>;
            (coverage['metric_availability']
                    as Map<String, dynamic>)['calories'] =
                'partial_estimate';
            coverage['energy_basis'] = 'gross_compendium_2024_1kcal_per_kg_h';
            coverage['met_code_used'] = '17152';
            coverage['met_value_used'] = 2.8;
            final now = DateTime.now();
            final available = original.copyWith(
              id: 'sub-one',
              startedAt: now,
              endedAt: now.add(const Duration(seconds: 61)),
              caloriesKcal: 0.239,
              routeMatchMetricsJson: jsonEncode(meta),
            );
            final missing = available.copyWith(
              id: 'missing',
              routeMatchMetricsJson: '{bad',
            );
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  appLanguageProvider.overrideWith(
                    (ref) => _MatrixLanguage(lang),
                  ),
                  appConnectionProvider.overrideWith(
                    (ref) => Stream.value(true),
                  ),
                  metricUnitsPreferenceProvider.overrideWith(
                    (ref) async => true,
                  ),
                  workoutListProvider.overrideWith(
                    () => _MatrixRows([available, missing]),
                  ),
                ],
                child: MaterialApp(
                  theme: KineticTheme.darkTheme,
                  home: const CalendarScreen(),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
          } else {
            await tester.pumpWidget(
              MaterialApp(
                theme: KineticTheme.darkTheme,
                home: Scaffold(
                  body: KineticHistoryTelemetryBento(
                    currentLang: lang,
                    useMetricUnits: true,
                    summary: const HistorySummaryData(
                      workouts: 2,
                      distanceKm: 1,
                      durationSec: 60,
                      calories: 0,
                      caloriesEstimated: true,
                      missingCalorieWorkouts: 1,
                      subOneCalorieWorkouts: 1,
                      singleWorkoutLessThanOne: true,
                      steps: 0,
                    ),
                  ),
                ),
              ),
            );
          }
          expect(find.text('<1 kcal'), findsWidgets);
          expect(
            find.text(
              vi
                  ? 'Tổng một phần · 1 chưa có dữ liệu · gồm 1 buổi <1 kcal'
                  : 'Partial total · 1 unavailable · includes 1 workout <1 kcal',
            ),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(
              vi
                  ? 'Tổng calo: dưới 1 kilocalo. Tổng một phần, 1 chưa có dữ liệu, gồm 1 buổi dưới 1 kilocalo'
                  : 'Total calories: less than 1 kilocalorie. Partial total, 1 unavailable, includes 1 workout less than 1 kilocalorie',
            ),
            findsOneWidget,
          );
        } finally {
          handle.dispose();
        }
      });
    }
  }
  for (final lang in AppLanguage.values) {
    testWidgets('mixed history subtotal ${lang.name}', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: KineticHistoryTelemetryBento(
                currentLang: lang,
                useMetricUnits: true,
                summary: const HistorySummaryData(
                  workouts: 2,
                  distanceKm: 1,
                  durationSec: 60,
                  calories: 4,
                  caloriesEstimated: true,
                  missingCalorieWorkouts: 1,
                  steps: 0,
                ),
              ),
            ),
          ),
        );
        expect(find.text('4 kcal'), findsOneWidget);
        expect(
          find.text(
            lang == AppLanguage.vi
                ? 'Tổng một phần · 1 chưa có dữ liệu'
                : 'Partial total · 1 unavailable',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            lang == AppLanguage.vi
                ? 'Tổng calo: 4 kilocalo. Tổng một phần, 1 chưa có dữ liệu'
                : 'Total calories: 4 kilocalories. Partial total, 1 unavailable',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
    testWidgets('multi sub-one is rounded subtotal ${lang.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: KineticHistoryTelemetryBento(
              currentLang: lang,
              useMetricUnits: true,
              summary: const HistorySummaryData(
                workouts: 2,
                distanceKm: 1,
                durationSec: 60,
                calories: 0,
                caloriesEstimated: true,
                subOneCalorieWorkouts: 2,
                steps: 0,
              ),
            ),
          ),
        ),
      );
      expect(find.text('0 kcal'), findsOneWidget);
      expect(find.text('<1 kcal'), findsNothing);
      expect(
        find.text(
          lang == AppLanguage.vi
              ? 'Tổng một phần · gồm 2 buổi <1 kcal'
              : 'Partial total · includes 2 workouts <1 kcal',
        ),
        findsOneWidget,
      );
    });
  }
  testWidgets('one English workout', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: KineticHistoryTelemetryBento(
            currentLang: AppLanguage.en,
            useMetricUnits: true,
            summary: const HistorySummaryData(
              workouts: 1,
              distanceKm: 1,
              durationSec: 60,
              calories: 0,
              caloriesEstimated: true,
              subOneCalorieWorkouts: 1,
              steps: 0,
            ),
          ),
        ),
      ),
    );
    expect(find.text('1 workout'), findsOneWidget);
    expect(
      find.text('Partial total · includes 1 workout <1 kcal'),
      findsOneWidget,
    );
  });
  testWidgets('Vietnamese weekly header wraps at 320 and 200 percent', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 1000),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: KineticYourWeekBento(
                weeklyDistanceKm: 0,
                workoutCount: 2,
                targetDistanceKm: 30,
                dateRangeText: 'Tuần này',
                isVi: true,
                goalUnit: 'kcal',
                goalCurrent: 8,
                goalTarget: 500,
                includesPartialEstimates: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Gồm ước tính một phần'), findsOneWidget);
  });
  for (final lang in AppLanguage.values) {
    testWidgets('HomeScreen sums two rounded partial workouts ${lang.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: lang.name});
      final path =
          '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial/row.json';
      final row =
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
      final original = WorkoutSessionModel.fromJson(row).toEntity();
      final meta =
          jsonDecode(original.routeMatchMetricsJson) as Map<String, dynamic>;
      final coverage = meta['coverage'] as Map<String, dynamic>;
      (coverage['metric_availability'] as Map<String, dynamic>)['calories'] =
          'partial_estimate';
      coverage['energy_basis'] = 'gross_compendium_2024_1kcal_per_kg_h';
      coverage['met_code_used'] = '17152';
      coverage['met_value_used'] = 2.8;
      meta['achievement_eligibility'] = {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': original.distanceKm,
            'duration_sec': original.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      final now = DateTime(2026, 12, 1, 12);
      final first = original.copyWith(
        id: 'first',
        startedAt: now,
        endedAt: now.add(const Duration(seconds: 61)),
        caloriesKcal: 3.5853,
        routeMatchMetricsJson: jsonEncode(meta),
      );
      final second = first.copyWith(id: 'second');
      final goal = UserGoal(
        id: 'goal',
        userId: first.userId,
        goalType: GoalType.calories,
        targetValue: 500,
        period: GoalPeriod.weekly,
        createdAt: now,
        updatedAt: now,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarNowProvider.overrideWithValue(() => now),
            currentUserIdProvider.overrideWithValue(first.userId),
            appLanguageProvider.overrideWith((ref) => _MatrixLanguage(lang)),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutListProvider.overrideWith(
              () => _MatrixRows([first, second]),
            ),
            recoverableInterruptedSessionProvider.overrideWith(
              (ref) async => null,
            ),
            userGoalProvider.overrideWith((ref) => _MatrixGoal(goal)),
            currentAvatarDisplayProvider.overrideWithValue(
              const AvatarDisplayState(),
            ),
            streakProvider.overrideWithValue(
              const StreakData(currentStreak: 1, longestStreak: 1),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const HomeScreen(showMapTiles: false),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      final bento = tester.widget<KineticYourWeekBento>(
        find.byType(KineticYourWeekBento),
      );
      expect(bento.goalCurrent, 8);
      expect(bento.includesPartialEstimates, isTrue);
      expect(
        find.textContaining(
          lang == AppLanguage.vi
              ? 'Gồm ước tính một phần'
              : 'Includes partial estimates',
        ),
        findsOneWidget,
      );
    });
  }
  for (final lang in AppLanguage.values) {
    testWidgets('CalendarScreen mixed supported and unavailable ${lang.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: lang.name});
      final now = DateTime.now();
      final available = WorkoutSession(
        id: 'available',
        userId: 'owner',
        activityType: 'walking',
        startedAt: now,
        endedAt: now,
        createdAt: now,
        durationSec: 60,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 4,
        mode: 'indoor',
      );
      final missing = available.copyWith(
        id: 'missing',
        routeMatchMetricsJson: '{bad',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith((ref) => _MatrixLanguage(lang)),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutListProvider.overrideWith(
              () => _MatrixRows([available, missing]),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final bento = tester.widget<KineticHistoryTelemetryBento>(
        find.byType(KineticHistoryTelemetryBento),
      );
      expect(bento.summary.calories, 4);
      expect(bento.summary.missingCalorieWorkouts, 1);
      expect(
        find.text(
          lang == AppLanguage.vi
              ? 'Tổng một phần · 1 chưa có dữ liệu'
              : 'Partial total · 1 unavailable',
        ),
        findsOneWidget,
      );
    });
  }
  for (final lang in AppLanguage.values) {
    for (final kind in ['unavailable', 'single', 'multi']) {
      testWidgets('analytics $kind ${lang.name}', (tester) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: lang.name,
        });
        final handle = tester.ensureSemantics();
        try {
          final progress = kind == 'unavailable'
              ? const GoalProgress(
                  current: 0,
                  target: 500,
                  unit: 'kcal',
                  available: false,
                )
              : GoalProgress(
                  current: 0,
                  target: 500,
                  unit: 'kcal',
                  includesPartialEstimates: true,
                  singleWorkoutLessThanOne: kind == 'single',
                  subOneCalorieWorkouts: kind == 'single' ? 1 : 2,
                );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appLanguageProvider.overrideWith(
                  (ref) => _MatrixLanguage(lang),
                ),
                appConnectionProvider.overrideWith((ref) => Stream.value(true)),
                metricUnitsPreferenceProvider.overrideWith((ref) async => true),
                goalProgressProvider.overrideWithValue(progress),
                workoutListProvider.overrideWith(() => _MatrixRows()),
              ],
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                home: const StatsScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          final value = kind == 'unavailable'
              ? '— / 500 kcal'
              : kind == 'single'
              ? '<1 / 500 kcal'
              : '0 / 500 kcal';
          expect(find.text(value), findsOneWidget);
          final qualifier = progress.calorieQualifier(
            isVi: lang == AppLanguage.vi,
          )!;
          expect(find.text(qualifier), findsOneWidget);
          expect(
            find.bySemanticsLabel(
              progress.calorieSemantics(
                isVi: lang == AppLanguage.vi,
                heading: AppTranslations.get('goal_progress', lang),
              ),
            ),
            findsOneWidget,
          );
          if (kind == 'unavailable') expect(find.text('—'), findsNWidgets(2));
        } finally {
          handle.dispose();
        }
      });
    }
  }
  test('goal sub-one and unavailable labels', () {
    const single = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      singleWorkoutLessThanOne: true,
      includesPartialEstimates: true,
    );
    const multi = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      subOneCalorieWorkouts: 2,
      includesPartialEstimates: true,
    );
    const missing = GoalProgress(
      current: 0,
      target: 500,
      unit: 'kcal',
      available: false,
    );
    expect(single.currentLabel, '<1');
    expect(multi.currentLabel, '0');
    expect(
      multi.calorieQualifier(isVi: false),
      'Includes partial estimates & 2 workouts <1 kcal',
    );
    expect(missing.calorieQualifier(isVi: true), 'Chưa có dữ liệu calo');
  });

  test('synthetic fixtures resolve and changed steps fail closed', () async {
    for (final name in ['stable-partial', 'stable-subone3']) {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/$name',
      );
      final workout = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      await LocalCalorieProofStore.bootstrap(root);
      final proof = LocalCalorieProofStore.resolveForWorkout(workout);
      expect(proof, isNotNull, reason: name);
      expect(proof!.kcal, name == 'stable-partial' ? 4 : 0);
      expect(
        proof.unroundedKcal,
        closeTo(name == 'stable-partial' ? 3.5853 : 0.23902, 0.0001),
      );
      expect(proof.lessThanOne, name == 'stable-subone3');
      final metadata =
          jsonDecode(workout.routeMatchMetricsJson) as Map<String, dynamic>;
      metadata['achievement_eligibility'] = {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': workout.distanceKm,
            'duration_sec': workout.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      final updated = workout.copyWith(
        routeMatchMetricsJson: jsonEncode(metadata),
      );
      await LocalCalorieProofStore.bootstrap(root);
      expect(
        LocalCalorieProofStore.resolveForWorkout(updated),
        isNotNull,
        reason: 'server update $name',
      );
      expect(
        LocalCalorieProofStore.resolveForWorkout(
          workout.copyWith(steps: workout.steps + 1),
        ),
        isNull,
      );
    }
  });
  for (final mutation in [
    'wrongVersion',
    'noProof',
    'badDigest',
    'receiptReversed',
    'overlapStationary',
    'overlapNative',
    'badGeneration',
    'excessMetres',
    'wallReversal',
    'epochMismatch',
    'coverageError',
    'duplicateEdge',
    'malformed',
    'symlink',
    'oversized',
  ]) {
    test('direct proof rejects $mutation', () async {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final workout = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      final temp = await Directory.systemTemp.createTemp('calorie-proof-test-');
      addTearDown(() async {
        LocalCalorieProofStore.clear();
        await temp.delete(recursive: true);
      });
      final dir = await Directory(
        '${temp.path}/local_calorie_proofs_v1',
      ).create();
      final source = Directory(
        '${root.path}/local_calorie_proofs_v1',
      ).listSync().whereType<File>().single;
      final target = File('${dir.path}/${source.uri.pathSegments.last}');
      final record =
          jsonDecode(await source.readAsString()) as Map<String, dynamic>;
      final proof = record['proof'] as Map<String, dynamic>;
      final edges = proof['edges'] as List;
      final edge = edges.first as Map;
      final start = edge['start'] as Map;
      final end = edge['end'] as Map;
      switch (mutation) {
        case 'wrongVersion':
          record['version'] = 2;
        case 'noProof':
          record.remove('proof');
        case 'badDigest':
          record['facts'] = 'wrong';
          record['measurement_facts'] = 'wrong';
        case 'receiptReversed':
          end['receipt_utc_us'] = end['utc_us'] - 1;
        case 'overlapStationary':
          proof['stationary'] = [
            [start['active_us'], end['active_us']],
          ];
        case 'overlapNative':
          proof['native'] = [
            [start['active_us'], end['active_us']],
          ];
        case 'badGeneration':
          edge['generation'] = -1;
        case 'excessMetres':
          edge['metres'] = 9999999;
        case 'wallReversal':
          edge['wall_end_us'] = edge['wall_start_us'] - 1;
        case 'epochMismatch':
          edge['lane'] = -1;
        case 'coverageError':
          proof['supported_moving_ms'] = proof['elapsed_active_us'];
        case 'duplicateEdge':
          edges.add(edges.first);
      }
      if (mutation == 'symlink') {
        await Link(target.path).create(source.path);
      } else if (mutation == 'oversized') {
        await target.writeAsBytes(List<int>.filled(4 * 1024 * 1024 + 1, 32));
      } else {
        await target.writeAsString(
          mutation == 'malformed' ? '{broken' : jsonEncode(record),
        );
      }
      await LocalCalorieProofStore.bootstrap(temp);
      expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
    });
  }
  test(
    'cached proof fails closed on external deletion and replacement',
    () async {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final workout = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      final source = Directory(
        '${root.path}/local_calorie_proofs_v1',
      ).listSync().whereType<File>().single;
      final temp = await Directory.systemTemp.createTemp('proof-freshness-');
      addTearDown(() async {
        LocalCalorieProofStore.clear();
        await temp.delete(recursive: true);
      });
      final dir = await Directory(
        '${temp.path}/local_calorie_proofs_v1',
      ).create();
      final path = '${dir.path}/${source.uri.pathSegments.last}';
      for (final mutation in ['delete', 'tamper', 'symlink', 'oversized']) {
        await source.copy(path);
        await LocalCalorieProofStore.bootstrap(temp);
        final first = LocalCalorieProofStore.resolveForWorkout(workout);
        expect(first, isNotNull);
        expect(
          identical(first, LocalCalorieProofStore.resolveForWorkout(workout)),
          isTrue,
        );
        if (mutation == 'delete' || mutation == 'symlink') {
          await File(path).delete();
          if (mutation == 'symlink') await Link(path).create(source.path);
        } else if (mutation == 'tamper') {
          await File(path).writeAsString('{broken');
        } else {
          await File(path).writeAsBytes(List.filled(4 * 1024 * 1024 + 1, 32));
        }
        expect(
          LocalCalorieProofStore.resolveForWorkout(workout),
          isNull,
          reason: mutation,
        );
        final entity = FileSystemEntity.typeSync(path, followLinks: false);
        if (entity == FileSystemEntityType.link) await Link(path).delete();
        if (entity == FileSystemEntityType.file) await File(path).delete();
      }
    },
  );
  test(
    'external whitespace fails closed; authorized save and bootstrap work',
    () async {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final workout = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      final source = Directory(
        '${root.path}/local_calorie_proofs_v1',
      ).listSync().whereType<File>().single;
      final record =
          jsonDecode(await source.readAsString()) as Map<String, dynamic>;
      final temp = await Directory.systemTemp.createTemp('proof-whitespace-');
      addTearDown(() async {
        LocalCalorieProofStore.clear();
        await temp.delete(recursive: true);
      });
      final dir = await Directory(
        '${temp.path}/local_calorie_proofs_v1',
      ).create();
      final file = await source.copy(
        '${dir.path}/${source.uri.pathSegments.last}',
      );
      await LocalCalorieProofStore.bootstrap(temp);
      final first = LocalCalorieProofStore.resolveForWorkout(workout);
      expect(first, isNotNull);
      expect(
        identical(first, LocalCalorieProofStore.resolveForWorkout(workout)),
        isTrue,
      );
      await file.writeAsString(' ', mode: FileMode.append);
      expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
      expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
      final lifecycle = await LocalCalorieProofStore.beginSessionLifecycle(
        ownerId: workout.userId,
        sessionId: workout.id,
      );
      await LocalCalorieProofStore.saveProof(
        workout,
        Map<String, Object?>.from(record['proof'] as Map),
        lifecycle: lifecycle,
      );
      expect(LocalCalorieProofStore.resolveForWorkout(workout), isNotNull);
      await LocalCalorieProofStore.bootstrap(temp);
      expect(LocalCalorieProofStore.resolveForWorkout(workout), isNotNull);
    },
  );
  test('save after delete must not recreate proof', () async {
    final root = Directory(
      '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
    );
    final workout = WorkoutSessionModel.fromJson(
      jsonDecode(await File('${root.path}/row.json').readAsString()),
    ).toEntity();
    final source = Directory(
      '${root.path}/local_calorie_proofs_v1',
    ).listSync().whereType<File>().single;
    final record =
        jsonDecode(await source.readAsString()) as Map<String, dynamic>;
    final temp = await Directory.systemTemp.createTemp('calorie-proof-delete-');
    addTearDown(() async {
      LocalCalorieProofStore.clear();
      await temp.delete(recursive: true);
    });
    final dir = await Directory(
      '${temp.path}/local_calorie_proofs_v1',
    ).create();
    await source.copy('${dir.path}/${source.uri.pathSegments.last}');
    await LocalCalorieProofStore.bootstrap(temp);
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNotNull);
    await LocalCalorieProofStore.removeSession(
      ownerId: workout.userId,
      sessionId: workout.id,
    );
    await LocalCalorieProofStore.saveProof(
      workout,
      Map<String, Object?>.from(record['proof'] as Map),
    );
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
    expect(dir.listSync(), isEmpty);
  });
  test('deletion fences racing saves and preserves another owner', () async {
    final root = Directory(
      '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
    );
    final workout = WorkoutSessionModel.fromJson(
      jsonDecode(await File('${root.path}/row.json').readAsString()),
    ).toEntity();
    final source = Directory(
      '${root.path}/local_calorie_proofs_v1',
    ).listSync().whereType<File>().single;
    final record =
        jsonDecode(await source.readAsString()) as Map<String, dynamic>;
    final proof = Map<String, Object?>.from(record['proof'] as Map);
    final temp = await Directory.systemTemp.createTemp('calorie-race-');
    addTearDown(() async {
      LocalCalorieProofStore.beforeProofRename = null;
      LocalCalorieProofStore.clear();
      await temp.delete(recursive: true);
    });
    final dir = await Directory(
      '${temp.path}/local_calorie_proofs_v1',
    ).create();
    final hashB = sha256.convert(utf8.encode(jsonEncode('owner-B'))).toString();
    final other = File('${dir.path}/$hashB-${'a' * 64}.json');
    await other.writeAsString('owner B unchanged');
    final original = await other.readAsBytes();
    await LocalCalorieProofStore.bootstrap(temp);
    final initialToken = await LocalCalorieProofStore.beginSessionLifecycle(
      ownerId: workout.userId,
      sessionId: workout.id,
    );
    final tempWritten = Completer<void>();
    final resumeWrite = Completer<void>();
    LocalCalorieProofStore.beforeProofRename = () async {
      tempWritten.complete();
      await resumeWrite.future;
    };
    final write = LocalCalorieProofStore.saveProof(
      workout,
      proof,
      lifecycle: initialToken,
    );
    await tempWritten.future;
    expect(dir.listSync().where((e) => e.path.endsWith('.tmp')), hasLength(1));
    final deletion = LocalCalorieProofStore.removeSession(
      ownerId: workout.userId,
      sessionId: workout.id,
    );
    resumeWrite.complete();
    await Future.wait([write, deletion]);
    LocalCalorieProofStore.beforeProofRename = null;
    await LocalCalorieProofStore.saveProof(workout, proof);
    expect(dir.listSync().map((e) => e.path), [other.path]);
    expect(await other.readAsBytes(), original);
    final token = await LocalCalorieProofStore.beginSessionLifecycle(
      ownerId: workout.userId,
      sessionId: workout.id,
    );
    await LocalCalorieProofStore.saveProof(workout, proof, lifecycle: token);
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNotNull);
    final ownerWrite = LocalCalorieProofStore.saveProof(
      workout,
      proof,
      lifecycle: token,
    );
    final ownerDelete = LocalCalorieProofStore.removeOwner(workout.userId);
    await Future.wait([ownerWrite, ownerDelete]);
    await LocalCalorieProofStore.saveProof(workout, proof, lifecycle: token);
    expect(dir.listSync().map((e) => e.path), [other.path]);
    expect(await other.readAsBytes(), original);
    await LocalCalorieProofStore.beginOwnerLifecycle(workout.userId);
    final newToken = await LocalCalorieProofStore.beginSessionLifecycle(
      ownerId: workout.userId,
      sessionId: workout.id,
    );
    await LocalCalorieProofStore.saveProof(workout, proof);
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
    await LocalCalorieProofStore.saveProof(workout, proof, lifecycle: newToken);
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNotNull);
  });
  test('file count quota rejects 1025 validly named files', () async {
    final root = Directory(
      '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
    );
    final workout = WorkoutSessionModel.fromJson(
      jsonDecode(await File('${root.path}/row.json').readAsString()),
    ).toEntity();
    final source = Directory(
      '${root.path}/local_calorie_proofs_v1',
    ).listSync().whereType<File>().single;
    final temp = await Directory.systemTemp.createTemp('calorie-quota-');
    addTearDown(() async {
      LocalCalorieProofStore.clear();
      await temp.delete(recursive: true);
    });
    final dir = await Directory(
      '${temp.path}/local_calorie_proofs_v1',
    ).create();
    await source.copy('${dir.path}/${source.uri.pathSegments.last}');
    for (var i = 0; i < 1024; i++) {
      await File(
        '${dir.path}/${i.toRadixString(16).padLeft(64, '0')}-${'f' * 64}.json',
      ).writeAsString('{}');
    }
    await LocalCalorieProofStore.bootstrap(temp);
    expect(LocalCalorieProofStore.resolveForWorkout(workout), isNull);
  });
  test(
    'history summary preserves rounded totals and fractional signals',
    () async {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final w = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      const partial = SavedCalorieDisplay(
        roundedKcal: 4,
        isPartial: true,
        lessThanOne: false,
        available: true,
        state: SavedCalorieDisplayState.partialPositive,
      );
      const sub = SavedCalorieDisplay(
        roundedKcal: 0,
        isPartial: true,
        lessThanOne: true,
        available: true,
        state: SavedCalorieDisplayState.partialSubOne,
      );
      const zero = SavedCalorieDisplay(
        roundedKcal: 0,
        isPartial: false,
        lessThanOne: false,
        available: true,
        state: SavedCalorieDisplayState.availableTrueZero,
      );
      for (final n in [1, 2, 5]) {
        final h = HistoryCaloriesSummary.summarize(
          List.filled(n, w),
          resolveDisplay: (_) => sub,
        );
        expect(h.totalKcal, 0);
        expect(h.subOneCalorieWorkouts, n);
        expect(h.singleWorkoutLessThanOne, n == 1);
      }
      expect(
        HistoryCaloriesSummary.summarize([
          w,
          w,
        ], resolveDisplay: (_) => partial).totalKcal,
        8,
      );
      final unavailableResult = HistoryCaloriesSummary.summarize([
        w,
        w,
      ], resolveDisplay: (_) => const SavedCalorieDisplay.unavailable());
      expect(unavailableResult.totalKcal, isNull);
      expect(unavailableResult.missingCalorieWorkouts, 2);
      final mixSub = HistoryCaloriesSummary.summarize([
        w,
        w.copyWith(id: 'sub'),
      ], resolveDisplay: (x) => x.id == 'sub' ? sub : partial);
      expect(mixSub.totalKcal, 4);
      expect(mixSub.subOneCalorieWorkouts, 1);
      expect(mixSub.singleWorkoutLessThanOne, false);
      final zeroResult = HistoryCaloriesSummary.summarize([
        w,
      ], resolveDisplay: (_) => zero);
      expect(zeroResult.totalKcal, 0);
      expect(zeroResult.caloriesEstimated, false);
      final mixed = HistoryCaloriesSummary.summarize(
        [w, w.copyWith(id: 'unavailable')],
        resolveDisplay: (x) => x.id == 'unavailable'
            ? const SavedCalorieDisplay.unavailable()
            : partial,
      );
      expect(mixed.totalKcal, 4);
      expect(mixed.missingCalorieWorkouts, 1);
      expect(mixed.caloriesEstimated, true);
    },
  );
  test(
    'cold Isar reopen keeps metadata-updated proof and rejects changed facts',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final w = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      final source = Directory(
        '${root.path}/local_calorie_proofs_v1',
      ).listSync().whereType<File>().single;
      final temp = await Directory.systemTemp.createTemp('calorie-isar-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => temp.path);
      addTearDown(() async {
        await Isar.getInstance()?.close();
        LocalCalorieProofStore.clear();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        await temp.delete(recursive: true);
      });
      final dir = await Directory(
        '${temp.path}/local_calorie_proofs_v1',
      ).create();
      await source.copy('${dir.path}/${source.uri.pathSegments.last}');
      final cache =
          Platform.environment['PUB_CACHE'] ??
          '${Platform.environment['HOME']}/.pub-cache';
      final lib =
          '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
      await Isar.initializeIsarCore(
        libraries: {Abi.macosArm64: lib, Abi.macosX64: lib},
      );
      await LocalDB.init();
      final metadata =
          jsonDecode(w.routeMatchMetricsJson) as Map<String, dynamic>;
      metadata['achievement_eligibility'] = {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': w.distanceKm,
            'duration_sec': w.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          w.copyWith(routeMatchMetricsJson: jsonEncode(metadata)),
        ),
      );
      await Isar.getInstance()!.close();
      await LocalDB.init();
      final restored = (await LocalDB.getSessionById(w.id))!.toEntity();
      expect(LocalCalorieProofStore.resolveForWorkout(restored), isNotNull);
      expect(
        LocalCalorieProofStore.resolveForWorkout(
          restored.copyWith(steps: restored.steps + 1),
        ),
        isNull,
      );
      expect(
        LocalCalorieProofStore.resolveForWorkout(
          restored.copyWith(distanceKm: restored.distanceKm + 0.001),
        ),
        isNull,
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(restored.copyWith(steps: restored.steps + 1)),
      );
      await Isar.getInstance()!.close();
      await LocalDB.init();
      final changedSteps = (await LocalDB.getSessionById(w.id))!.toEntity();
      expect(LocalCalorieProofStore.resolveForWorkout(changedSteps), isNull);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          restored.copyWith(distanceKm: restored.distanceKm + 0.001),
        ),
      );
      await Isar.getInstance()!.close();
      await LocalDB.init();
      final changedDistance = (await LocalDB.getSessionById(w.id))!.toEntity();
      expect(LocalCalorieProofStore.resolveForWorkout(changedDistance), isNull);
      final filename = source.uri.pathSegments.last;
      final key = filename.substring(0, filename.length - 5);
      final stray = File('${dir.path}/$key.test.tmp');
      await stray.writeAsString('temporary');
      final saved = (await LocalDB.getSessionById(w.id))!;
      expect(await LocalDB.deleteWorkout(saved.id), isTrue);
      expect(await stray.exists(), false);
      expect(await File('${dir.path}/$filename').exists(), false);
      final token = await LocalCalorieProofStore.beginSessionLifecycle(
        ownerId: w.userId,
        sessionId: w.id,
      );
      final record =
          jsonDecode(await source.readAsString()) as Map<String, dynamic>;
      await LocalCalorieProofStore.saveProof(
        restored,
        Map<String, Object?>.from(record['proof'] as Map),
        lifecycle: token,
      );
      expect(await File('${dir.path}/$filename').exists(), true);
      await LocalDB.saveSession(LocalWorkout.fromEntity(restored));
      await stray.writeAsString('temporary');
      expect(await LocalDB.clearAllForUser(w.userId), isTrue);
      expect(await stray.exists(), false);
      expect(await File('${dir.path}/$filename').exists(), false);
    },
  );
  test('unknown support source remains malformed', () async {
    final root = Directory(
      '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
    );
    final w = WorkoutSessionModel.fromJson(
      jsonDecode(await File('${root.path}/row.json').readAsString()),
    ).toEntity();
    final metadata =
        jsonDecode(w.routeMatchMetricsJson) as Map<String, dynamic>;
    (metadata['coverage'] as Map)['moving_support_sources'] = [
      'unknown_future_source',
    ];
    final bad = w.copyWith(routeMatchMetricsJson: jsonEncode(metadata));
    expect(bad.measurementCoverage.isMalformed, isTrue);
    await LocalCalorieProofStore.bootstrap(root);
    expect(LocalCalorieProofStore.resolveForWorkout(bad), isNull);
  });
  test(
    'personal summary enforces identity, validity, date and duplicates',
    () async {
      final root = Directory(
        '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
      );
      final original = WorkoutSessionModel.fromJson(
        jsonDecode(await File('${root.path}/row.json').readAsString()),
      ).toEntity();
      final metadata =
          jsonDecode(original.routeMatchMetricsJson) as Map<String, dynamic>;
      metadata['achievement_eligibility'] = {
        'version': 1,
        'authority': 'server',
        'status': 'valid',
        'evidence': {
          'credit_contract': {
            'version': 1,
            'distance': true,
            'duration': true,
            'steps': false,
            'calories': false,
            'workout': true,
            'personal_records': false,
            'distance_km': original.distanceKm,
            'duration_sec': original.durationSec,
            'steps_count': null,
            'calories_kcal': null,
          },
        },
      };
      final w = original.copyWith(routeMatchMetricsJson: jsonEncode(metadata));
      const partial = SavedCalorieDisplay(
        roundedKcal: 4,
        isPartial: true,
        lessThanOne: false,
        available: true,
        state: SavedCalorieDisplayState.partialPositive,
      );
      const sub = SavedCalorieDisplay(
        roundedKcal: 0,
        isPartial: true,
        lessThanOne: true,
        available: true,
        state: SavedCalorieDisplayState.partialSubOne,
      );
      PersonalCalorieSummary summary(
        List<WorkoutSession> rows, {
        String? owner,
      }) => PersonalCalories.summarize(
        rows,
        ownerId: owner ?? w.userId,
        startLocalDate: DateTime(2026, 12, 1),
        endLocalDate: DateTime(2026, 12, 1),
        resolveDisplay: (x) => x.id.startsWith('sub') ? sub : partial,
      );
      for (final n in [1, 2, 5]) {
        final result = summary(
          List.generate(n, (i) => w.copyWith(id: 'sub$i')),
        );
        expect(result.totalKcal, 0);
        expect(result.subOneCalorieWorkouts, n);
        expect(result.singleWorkoutLessThanOne, n == 1);
      }
      expect(summary([w, w.copyWith(id: 'another')]).totalKcal, 8);
      final twoCanonical = PersonalCalories.summarize(
        [w, w.copyWith(id: 'another')],
        ownerId: w.userId,
        startLocalDate: DateTime(2026, 12, 1),
        endLocalDate: DateTime(2026, 12, 1),
        resolveDisplay: (_) => const SavedCalorieDisplay(
          roundedKcal: 10,
          isPartial: false,
          lessThanOne: false,
          available: true,
          state: SavedCalorieDisplayState.availablePositive,
        ),
      );
      expect(twoCanonical.totalKcal, 20);
      expect(twoCanonical.includesPartialEstimates, false);
      expect(summary([w]).includesPartialEstimates, true);
      expect(summary([w, original.copyWith(id: 'pending')]).totalKcal, 4);
      expect(summary([w, w.copyWith(id: 'sub0')]).totalKcal, 4);
      final allUnavailable = PersonalCalories.summarize(
        [w, w.copyWith(id: 'other')],
        ownerId: w.userId,
        startLocalDate: DateTime(2026, 12, 1),
        endLocalDate: DateTime(2026, 12, 1),
        resolveDisplay: (_) => const SavedCalorieDisplay.unavailable(),
      );
      expect(allUnavailable.available, false);
      expect(allUnavailable.totalKcal, 0);
      expect(allUnavailable.missingCalorieWorkouts, 2);
      final trueZero = PersonalCalories.summarize(
        [w],
        ownerId: w.userId,
        startLocalDate: DateTime(2026, 12, 1),
        endLocalDate: DateTime(2026, 12, 1),
        resolveDisplay: (_) => const SavedCalorieDisplay(
          roundedKcal: 0,
          isPartial: false,
          lessThanOne: false,
          available: true,
          state: SavedCalorieDisplayState.availableTrueZero,
        ),
      );
      expect(trueZero.available, true);
      expect(trueZero.totalKcal, 0);
      expect(trueZero.includesPartialEstimates, false);
      expect(summary([w, w]).totalKcal, 4);
      for (final changed in [
        w.copyWith(caloriesKcal: w.caloriesKcal + 1),
        w.copyWith(startedAt: DateTime.utc(2026, 12, 2)),
        w.copyWith(distanceKm: w.distanceKm + 1),
        w.copyWith(activityType: 'cycling'),
      ]) {
        expect(summary([w, changed]).available, false);
        expect(summary([changed, w]).available, false);
      }
      expect(
        summary([w, w.copyWith(routeMatchMetricsJson: '{}')]).available,
        false,
      );
      expect(summary([w], owner: '').available, false);
      expect(summary([w.copyWith(userId: 'other')]).available, false);
      expect(
        summary([w.copyWith(startedAt: DateTime.utc(2026, 12, 2))]).available,
        false,
      );
      expect(summary([original]).available, false);
      for (final status in ['pending', 'invalid', 'unverified']) {
        final altered =
            jsonDecode(w.routeMatchMetricsJson) as Map<String, dynamic>;
        (altered['achievement_eligibility'] as Map)['status'] = status;
        expect(
          summary([
            w.copyWith(routeMatchMetricsJson: jsonEncode(altered)),
          ]).available,
          false,
          reason: status,
        );
      }
    },
  );
  test('canonical calorie takes priority over supplied sidecar', () async {
    final root = Directory(
      '/Users/baobungbu/Aetron/tasks/2026-12-24-device-build-code-clean-main/preservation-maker/fixtures/stable-partial',
    );
    final w = WorkoutSessionModel.fromJson(
      jsonDecode(await File('${root.path}/row.json').readAsString()),
    ).toEntity();
    await LocalCalorieProofStore.bootstrap(root);
    final proof = LocalCalorieProofStore.resolveForWorkout(w)!;
    final canonical = w.copyWith(routeMatchMetricsJson: '{}', caloriesKcal: 7);
    final display = SavedCalorieProjection.resolve(canonical, proof: proof);
    expect(display.roundedKcal, 7);
    expect(display.isPartial, false);
  });

  testWidgets(
    'S01 raw GPS, step, canonical row and DTO survive cold reopen and rendering',
    (tester) async {
      final w = await _prepare(tester);
      late WorkoutSession reopened;
      late List<String> before;
      Future<List<String>> snapshot() async {
        final row = (await LocalDB.getSessionById(w.id))!.toEntity();
        final gps = await LocalDB.getPointsForSession(w.id);
        final steps = await LocalDB.getStepIntervalsForSession(w.id);
        expect(gps.length, 1);
        expect(steps.length, 1);
        return [
          jsonEncode(WorkoutSessionModel.fromEntity(row).toJson()),
          row.routeMatchMetricsJson,
          jsonEncode(WorkoutRemoteDataSource.buildResearchResult(row)),
          _rawGps(gps.single),
          _rawStep(steps.single),
        ];
      }

      await tester.runAsync(() async {
        await LocalDB.saveSession(LocalWorkout.fromEntity(w));
        final p = LocalGPSPoint()
          ..sessionId = w.id
          ..timestamp = DateTime.utc(2026, 12, 1, 8)
          ..receivedAt = DateTime.utc(2026, 12, 1, 8, 0, 1)
          ..latitude = 10.1
          ..longitude = 106.2
          ..accuracy = 3
          ..confidence = 'high'
          ..deviceSource = 'synthetic';
        final s = LocalStepInterval()
          ..sessionId = w.id
          ..intervalStart = DateTime.utc(2026, 12, 1, 8)
          ..intervalEnd = DateTime.utc(2026, 12, 1, 8, 0, 5)
          ..stepsCount = 8
          ..deviceSource = 'synthetic';
        await LocalDB.saveRawGpsPoint(p, ownerId: w.userId);
        await LocalDB.saveRawStepInterval(s, ownerId: w.userId);
        before = await snapshot();
        await Isar.getInstance()!.close();
        await LocalDB.init();
        reopened = (await LocalDB.getSessionById(w.id))!.toEntity();
        expect(await snapshot(), before);
      });
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    KineticWorkoutHistoryCard(
                      workout: reopened,
                      useMetricUnits: true,
                      currentLang: AppLanguage.en,
                    ),
                    const KineticHistoryTelemetryBento(
                      summary: HistorySummaryData(
                        workouts: 1,
                        distanceKm: 0,
                        durationSec: 0,
                        calories: null,
                        steps: 0,
                      ),
                      useMetricUnits: true,
                      currentLang: AppLanguage.en,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async => expect(await snapshot(), before));
    },
  );
  testWidgets(
    'S11 server calorie credit, achievement and personal record exclude sidecar',
    (tester) async {
      final w = _serverValid(await _prepare(tester));
      expect(WorkoutEligibility.status(w), WorkoutEligibilityStatus.valid);
      expect(
        WorkoutEligibility.credited(
          [w],
          metric: FitnessCreditMetric.calories,
          ownerId: w.userId,
        ),
        isEmpty,
      );
      final badges = AchievementEvaluator.evaluateAchievements(
        workouts: [w],
        currentStreak: 0,
        longestStreak: 0,
        totalDistanceKm: 0,
      );
      expect(
        badges.firstWhere((b) => b.id == 'calorie_reactor').isUnlocked,
        isFalse,
      );
      expect(
        DetailedPersonalRecords.fromWorkouts([w]).maxCalories.isUnlocked,
        isFalse,
      );
    },
  );
  for (final variant in ['partial', 'pending', 'wrongOwner', 'future']) {
    testWidgets('S07 today and goal provider $variant', (tester) async {
      final source = await _prepare(tester);
      var w = _serverValid(source);
      if (variant == 'pending') w = source;
      if (variant == 'wrongOwner') w = w.copyWith(userId: 'synthetic-owner-B');
      if (variant == 'future') {
        w = w.copyWith(startedAt: DateTime(2026, 12, 2, 8));
      }
      final goal = UserGoal(
        id: 'synthetic-goal',
        userId: 'synthetic-owner-A',
        goalType: GoalType.calories,
        targetValue: 500,
        period: GoalPeriod.weekly,
        createdAt: DateTime(2026, 11, 1),
        updatedAt: DateTime(2026, 11, 1),
      );
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'synthetic-owner-A'),
          calendarNowProvider.overrideWithValue(
            () => DateTime(2026, 12, 1, 12),
          ),
          workoutListProvider.overrideWith(() => _Rows([w])),
          userGoalProvider.overrideWith((ref) => _Goal(goal)),
          metricUnitsPreferenceProvider.overrideWith((ref) async => true),
        ],
      );
      addTearDown(c.dispose);
      await tester.runAsync(() => c.read(workoutListProvider.future));
      final expected = variant == 'partial' ? 4 : 0;
      expect(c.read(todayStatsProvider).caloriesKcal, expected);
      expect(c.read(goalProgressProvider)!.current, expected);
      c.dispose();
    });
  }
}
