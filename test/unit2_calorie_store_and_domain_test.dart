import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:ffi';
import 'package:isar/isar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';

void main() {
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
      await LocalCalorieProofStore.saveProof(
        workout,
        Map<String, Object?>.from(record['proof'] as Map),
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
}
