import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';

class UserProfileLocalDataSource {
  final DatabaseHelper _dbHelper;
  static final Map<String, UserProfileModel> _webMemoryCache = {};

  final Database? _databaseOverride;

  UserProfileLocalDataSource(this._dbHelper, {Database? database})
    : _databaseOverride = database;

  static final Map<String, int> _writeVersions = {};
  static final Map<String, int> _lifecycleEpochs = {};
  static final Set<String> _deletedUsers = {};
  static final Set<String> _deletingUsers = {};

  int lifecycleEpoch(String userId) => _lifecycleEpochs[userId] ?? 0;
  bool isDeleted(String userId) => _deletedUsers.contains(userId);
  bool isDeletionFenced(String userId) =>
      isDeleted(userId) || _deletingUsers.contains(userId);
  bool isCurrentLifecycle(String userId, int epoch) =>
      !isDeletionFenced(userId) && lifecycleEpoch(userId) == epoch;

  int beginDeletion(String userId) {
    if (!isDeletionFenced(userId)) {
      _lifecycleEpochs[userId] = lifecycleEpoch(userId) + 1;
      _deletingUsers.add(userId);
    }
    LocalDB.beginOwnerDeletion(userId);
    _pendingWrites.remove(userId);
    return lifecycleEpoch(userId);
  }

  void commitDeletion(String userId) {
    beginDeletion(userId);
    _deletingUsers.remove(userId);
    _deletedUsers.add(userId);
    LocalDB.commitOwnerDeletion(userId);
  }

  void cancelDeletion(String userId, int epoch, int workoutEpoch) {
    if (lifecycleEpoch(userId) != epoch || isDeleted(userId)) return;
    _deletingUsers.remove(userId);
    LocalDB.cancelOwnerDeletion(userId, workoutEpoch);
  }

  void beginVerifiedLifecycle(String userId) {
    _lifecycleEpochs[userId] = lifecycleEpoch(userId) + 1;
    _deletedUsers.remove(userId);
    _deletingUsers.remove(userId);
    LocalDB.beginVerifiedOwnerLifecycle(userId);
  }

  static final KeyedAsyncSerialQueue<String> _writeQueues =
      KeyedAsyncSerialQueue<String>();
  final Map<String, _ProfileWrites> _pendingWrites = {};

  Future<T> _serialize<T>(String userId, Future<T> Function() write) =>
      _writeQueues.run(userId, write);

  Future<void> cacheProfile(UserProfileModel profile) =>
      cacheProfileForLifecycle(profile, lifecycleEpoch(profile.userId));

  Future<void> cacheProfileForLifecycle(UserProfileModel profile, int epoch) =>
      _serialize(profile.userId, () async {
        if (!isCurrentLifecycle(profile.userId, epoch)) return;
        await insertProfile(profile);
        _writeVersions[profile.userId] =
            (_writeVersions[profile.userId] ?? 0) + 1;
      });

  Future<ProfileWrite> writeOptimistically(
    UserProfileModel profile, {
    required bool create,
  }) {
    final userId = profile.userId;
    final epoch = lifecycleEpoch(userId);
    return _serialize(userId, () async {
      void requireLifecycle() {
        if (!isCurrentLifecycle(userId, epoch)) {
          throw StateError('Profile lifecycle has ended');
        }
      }

      requireLifecycle();
      var writes = _pendingWrites[userId];
      if (writes == null) {
        final rollback = await captureProfileRollback(userId);
        requireLifecycle();
        writes = _ProfileWrites(rollback, _writeVersions[userId] ?? 0, epoch);
        _pendingWrites[userId] = writes;
      } else {
        await _captureNewerCache(userId, writes);
        requireLifecycle();
      }
      if (create) {
        await insertProfile(profile);
      } else {
        await updateProfile(profile);
      }
      requireLifecycle();
      // Also version writes from overridden adapters used by alternate stores.
      final token = (_writeVersions[userId] ?? 0) + 1;
      _writeVersions[userId] = token;
      writes.pending[token] = await captureProfileRollback(userId);
      writes.visibleOrder = token;
      writes.writeVersion = token;
      final state = writes;
      return ProfileWrite(
        commit: () => _settleWrite(userId, state, token, committed: true),
        rollback: () => _settleWrite(userId, state, token, committed: false),
      );
    });
  }

  Future<void> _captureNewerCache(String userId, _ProfileWrites writes) async {
    final version = _writeVersions[userId] ?? 0;
    if (version == writes.writeVersion) return;
    // A GET/cache write supersedes every older optimistic edit.
    writes.confirmed = await captureProfileRollback(userId);
    writes.confirmedOrder = version;
    writes.visibleOrder = version;
    writes.writeVersion = version;
  }

  Future<void> _settleWrite(
    String userId,
    _ProfileWrites writes,
    int token, {
    required bool committed,
  }) => _serialize(userId, () async {
    if (!isCurrentLifecycle(userId, writes.epoch) ||
        !identical(_pendingWrites[userId], writes) ||
        !writes.pending.containsKey(token)) {
      return;
    }
    await _captureNewerCache(userId, writes);
    if (!isCurrentLifecycle(userId, writes.epoch) ||
        !identical(_pendingWrites[userId], writes)) {
      return;
    }
    final snapshot = writes.pending.remove(token)!;
    if (committed && token > writes.confirmedOrder) {
      writes.confirmed = snapshot;
      writes.confirmedOrder = token;
    }
    var visibleOrder = writes.confirmedOrder;
    var restore = writes.confirmed;
    for (final entry in writes.pending.entries) {
      if (entry.key > visibleOrder) {
        visibleOrder = entry.key;
        restore = entry.value;
      }
    }
    if (visibleOrder != writes.visibleOrder) {
      await restore();
      _writeVersions[userId] = (_writeVersions[userId] ?? 0) + 1;
      writes.writeVersion = _writeVersions[userId]!;
      writes.visibleOrder = visibleOrder;
    }
    if (writes.pending.isEmpty) _pendingWrites.remove(userId);
  });

  Future<Future<void> Function()> captureProfileRollback(String userId) async {
    final epoch = lifecycleEpoch(userId);
    final previous = await getProfile(userId);
    final memory = _webMemoryCache[userId];
    Database? database;
    List<Map<String, Object?>>? rows;
    if (!kIsWeb) {
      try {
        database = _databaseOverride ?? await _dbHelper.database;
        rows = await database.query(
          'user_profile',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
      } catch (_) {}
    }
    return () async {
      if (!isCurrentLifecycle(userId, epoch)) return;
      // Preserve the original SQLite row, including legacy columns and timestamps.
      final db = database;
      final snapshot = rows;
      if (db != null && snapshot != null) {
        await db.transaction((txn) async {
          await txn.delete(
            'user_profile',
            where: 'user_id = ?',
            whereArgs: [userId],
          );
          for (final row in snapshot) {
            await txn.insert('user_profile', row);
          }
        });
      } else if (previous == null) {
        await deleteProfile(userId);
      } else {
        await insertProfile(previous);
      }
      if (memory == null) {
        _webMemoryCache.remove(userId);
      } else {
        _webMemoryCache[userId] = memory;
      }
    };
  }

  /// Reads physical storage without a memory fallback for custody checks.
  Future<UserProfileModel?> readDurableProfile(String userId) async {
    if (kIsWeb) {
      throw UnsupportedError('Physical profile storage is unavailable on web');
    }
    final db = _databaseOverride ?? await _dbHelper.database;
    final results = await db.query(
      'user_profile',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    if (results.isEmpty) return null;

    final map = results.first;
    final rawHeightCm = map['height_cm'];
    final rawHeightM = map['height_m'];
    return UserProfileModel(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      weightKg: (map['weight_kg'] as num).toDouble(),
      heightCm: rawHeightCm != null
          ? (rawHeightCm as num).toDouble()
          : ((rawHeightM as num?)?.toDouble() ?? 0) * 100.0,
      dateOfBirth: DateTimeHelper.tryParseIsoDate(map['date_of_birth']),
      legacyAge: (map['age'] as num?)?.toInt() ?? 0,
      gender: map['gender'] as String,
      avatarUrl: map['avatar_url'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Future<UserProfileModel?> getProfile(String userId) async {
    if (isDeletionFenced(userId)) return null;
    if (kIsWeb) {
      return _webMemoryCache[userId];
    }

    try {
      return await readDurableProfile(userId);
    } catch (e) {
      debugPrint('[UserProfileLocalDataSource] getProfile local error: $e');
      return _webMemoryCache[userId];
    }
  }

  Future<void> insertProfile(UserProfileModel profile) async {
    if (isDeletionFenced(profile.userId)) return;
    _writeVersions[profile.userId] = (_writeVersions[profile.userId] ?? 0) + 1;
    if (kIsWeb) {
      _webMemoryCache[profile.userId] = profile;
      return;
    }

    final db = _databaseOverride ?? await _dbHelper.database;
    await db.insert('user_profile', {
      'id': profile.id,
      'user_id': profile.userId,
      'weight_kg': profile.weightKg,
      'height_cm': profile.heightCm,
      'height_m': profile.heightCm / 100.0,
      'date_of_birth': DateTimeHelper.toIsoDateOnly(profile.dateOfBirth),
      'age': _resolveAge(profile),
      'gender': profile.gender,
      'avatar_url': profile.avatarUrl,
      'created_at': profile.createdAt.toIso8601String(),
      'updated_at': profile.updatedAt.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _webMemoryCache[profile.userId] = profile;
  }

  Future<void> updateProfile(UserProfileModel profile) async {
    if (isDeletionFenced(profile.userId)) return;
    _writeVersions[profile.userId] = (_writeVersions[profile.userId] ?? 0) + 1;
    if (kIsWeb) {
      _webMemoryCache[profile.userId] = profile;
      return;
    }

    final db = _databaseOverride ?? await _dbHelper.database;
    final updated = await db.update(
      'user_profile',
      {
        'weight_kg': profile.weightKg,
        'height_cm': profile.heightCm,
        'height_m': profile.heightCm / 100.0,
        'date_of_birth': DateTimeHelper.toIsoDateOnly(profile.dateOfBirth),
        'age': _resolveAge(profile),
        'gender': profile.gender,
        'avatar_url': profile.avatarUrl,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'user_id = ?',
      whereArgs: [profile.userId],
    );
    if (updated == 0) {
      await insertProfile(profile);
    } else {
      _webMemoryCache[profile.userId] = profile;
    }
  }

  Future<bool> hasProfile(String userId) async {
    if (isDeletionFenced(userId)) return false;
    if (kIsWeb) {
      return _webMemoryCache.containsKey(userId);
    }

    try {
      final db = _databaseOverride ?? await _dbHelper.database;
      final results = await db.query(
        'user_profile',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      return results.isNotEmpty;
    } catch (e) {
      return _webMemoryCache.containsKey(userId);
    }
  }

  Future<void> deleteProfile(String userId) => _serialize(userId, () async {
    _writeVersions[userId] = (_writeVersions[userId] ?? 0) + 1;
    if (kIsWeb) {
      _webMemoryCache.remove(userId);
      return;
    }
    final db = _databaseOverride ?? await _dbHelper.database;
    await db.delete('user_profile', where: 'user_id = ?', whereArgs: [userId]);
    _webMemoryCache.remove(userId);
  });
}

class ProfileWrite {
  const ProfileWrite({required this.commit, required this.rollback});

  final Future<void> Function() commit;
  final Future<void> Function() rollback;
}

class _ProfileWrites {
  _ProfileWrites(this.confirmed, this.confirmedOrder, this.epoch)
    : visibleOrder = confirmedOrder,
      writeVersion = confirmedOrder;

  Future<void> Function() confirmed;
  final int epoch;
  int confirmedOrder;
  int visibleOrder;
  int writeVersion;
  final Map<int, Future<void> Function()> pending = {};
}

int _resolveAge(UserProfileModel profile) {
  if (profile.legacyAge > 0) return profile.legacyAge;
  if (profile.dateOfBirth != null) {
    final now = DateTime.now();
    int calculated = now.year - profile.dateOfBirth!.year;
    if (now.month < profile.dateOfBirth!.month ||
        (now.month == profile.dateOfBirth!.month &&
            now.day < profile.dateOfBirth!.day)) {
      calculated--;
    }
    return calculated > 0 ? calculated : 20;
  }
  return 20;
}
