// Run with test-only sqflite_common_ffi in separate baseline and RC checkouts.
import 'dart:io';

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'persist and upgrade a profile and its pending SQLite operations',
    () async {
      const phase = String.fromEnvironment('AETRON_SQLITE_PROBE');
      expect(phase, isIn(['seed', 'verify', 'verify-v5']));
      final directory = Platform.environment['AETRON_SQLITE_DB']!;
      final file = File('$directory/fitness_app.db');
      expect(file.existsSync(), phase != 'seed');

      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
      await databaseFactoryFfi.setDatabasesPath(directory);
      final helper = DatabaseHelper.instance;
      final store = PendingWorkoutSyncStore(helper);
      final db = await helper.database;
      addTearDown(helper.close);
      expect(await db.getVersion(), 6);

      if (phase == 'seed') {
        await db.insert('user_profile', {
          'id': 'release-profile',
          'user_id': 'release-owner',
          'weight_kg': 70.0,
          'height_cm': 170.0,
          'gender': 'other',
          'created_at': '2026-12-01T00:00:00Z',
          'updated_at': '2026-12-01T00:00:00Z',
        });
        await store.enqueueDeleteSession(
          userId: 'release-owner',
          sessionId: 'release-workout',
        );
        await store.enqueueDeleteAll('release-other-owner');
        await store.recordFailure(
          (await store.listForUser('release-owner')).single,
          StateError('synthetic offline retry'),
        );
      }

      final profile = (await db.query('user_profile')).single;
      expect(profile['user_id'], 'release-owner');
      expect(profile['height_cm'], 170.0);
      final operations = await store.listForUser('release-owner');
      if (phase == 'verify-v5') {
        expect(operations, isEmpty);
        await store.enqueueDeleteAll('release-owner');
        expect(
          (await store.listForUser('release-owner')).single.type,
          PendingWorkoutSyncType.deleteAll,
        );
      } else {
        expect(operations.single.sessionId, 'release-workout');
        expect(operations.single.attemptCount, 1);
        expect(
          operations.single.nextAttemptAt.isAfter(operations.single.createdAt),
          isTrue,
        );
        expect(
          (await store.listForUser('release-other-owner')).single.type,
          PendingWorkoutSyncType.deleteAll,
        );
      }
    },
  );
}
