import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';

class UserProfileLocalDataSource {
  final DatabaseHelper _dbHelper;
  static final Map<String, UserProfileModel> _webMemoryCache = {};

  final Database? _databaseOverride;

  UserProfileLocalDataSource(this._dbHelper, {Database? database})
    : _databaseOverride = database;

  final Map<String, int> _writeVersions = {};
  final Map<String, Future<void>> _writeQueues = {};
  final Map<String, _ProfileWrites> _pendingWrites = {};

  Future<T> _serialize<T>(String userId, Future<T> Function() write) {
    final result = (_writeQueues[userId] ?? Future<void>.value()).then(
      (_) => write(),
    );
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _writeQueues[userId] = tail;
    unawaited(
      tail.then((_) {
        if (identical(_writeQueues[userId], tail)) _writeQueues.remove(userId);
      }),
    );
    return result;
  }

  Future<void> cacheProfile(UserProfileModel profile) =>
      _serialize(profile.userId, () async {
        await insertProfile(profile);
        _writeVersions[profile.userId] =
            (_writeVersions[profile.userId] ?? 0) + 1;
      });

  Future<ProfileWrite> writeOptimistically(
    UserProfileModel profile, {
    required bool create,
  }) => _serialize(profile.userId, () async {
    final userId = profile.userId;
    var writes = _pendingWrites[userId];
    if (writes == null) {
      writes = _ProfileWrites(
        await captureProfileRollback(userId),
        _writeVersions[userId] ?? 0,
      );
      _pendingWrites[userId] = writes;
    } else {
      await _captureNewerCache(userId, writes);
    }
    if (create) {
      await insertProfile(profile);
    } else {
      await updateProfile(profile);
    }
    // Also version writes from overridden adapters used by alternate stores.
    final token = (_writeVersions[profile.userId] ?? 0) + 1;
    _writeVersions[profile.userId] = token;
    writes.pending[token] = await captureProfileRollback(userId);
    writes.visibleOrder = token;
    writes.writeVersion = token;
    final state = writes;
    return ProfileWrite(
      commit: () => _settleWrite(userId, state, token, committed: true),
      rollback: () => _settleWrite(userId, state, token, committed: false),
    );
  });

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
    if (!writes.pending.containsKey(token)) return;
    await _captureNewerCache(userId, writes);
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

  Future<UserProfileModel?> getProfile(String userId) async {
    if (kIsWeb) {
      return _webMemoryCache[userId];
    }

    try {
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
        dateOfBirth: _parseDate(map['date_of_birth']),
        legacyAge: (map['age'] as num?)?.toInt() ?? 0,
        gender: map['gender'] as String,
        avatarUrl: map['avatar_url'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
    } catch (e) {
      debugPrint('[UserProfileLocalDataSource] getProfile local error: $e');
      return _webMemoryCache[userId];
    }
  }

  Future<void> insertProfile(UserProfileModel profile) async {
    _writeVersions[profile.userId] = (_writeVersions[profile.userId] ?? 0) + 1;
    _webMemoryCache[profile.userId] = profile;

    if (kIsWeb) return;

    try {
      final db = _databaseOverride ?? await _dbHelper.database;
      await db.insert('user_profile', {
        'id': profile.id,
        'user_id': profile.userId,
        'weight_kg': profile.weightKg,
        'height_cm': profile.heightCm,
        'height_m': profile.heightCm / 100.0,
        'date_of_birth': _serializeDate(profile.dateOfBirth),
        'age': _resolveAge(profile),
        'gender': profile.gender,
        'avatar_url': profile.avatarUrl,
        'created_at': profile.createdAt.toIso8601String(),
        'updated_at': profile.updatedAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('[UserProfileLocalDataSource] insertProfile local error: $e');
    }
  }

  Future<void> updateProfile(UserProfileModel profile) async {
    _writeVersions[profile.userId] = (_writeVersions[profile.userId] ?? 0) + 1;
    _webMemoryCache[profile.userId] = profile;

    if (kIsWeb) return;

    try {
      final db = _databaseOverride ?? await _dbHelper.database;
      final updated = await db.update(
        'user_profile',
        {
          'weight_kg': profile.weightKg,
          'height_cm': profile.heightCm,
          'height_m': profile.heightCm / 100.0,
          'date_of_birth': _serializeDate(profile.dateOfBirth),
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
      }
    } catch (e) {
      debugPrint('[UserProfileLocalDataSource] updateProfile local error: $e');
    }
  }

  Future<bool> hasProfile(String userId) async {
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

  Future<void> deleteProfile(String userId) async {
    _writeVersions[userId] = (_writeVersions[userId] ?? 0) + 1;
    _webMemoryCache.remove(userId);
    if (kIsWeb) return;

    try {
      final db = _databaseOverride ?? await _dbHelper.database;
      await db.delete(
        'user_profile',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    } catch (_) {}
  }
}

class ProfileWrite {
  const ProfileWrite({required this.commit, required this.rollback});

  final Future<void> Function() commit;
  final Future<void> Function() rollback;
}

class _ProfileWrites {
  _ProfileWrites(this.confirmed, this.confirmedOrder)
    : visibleOrder = confirmedOrder,
      writeVersion = confirmedOrder;

  Future<void> Function() confirmed;
  int confirmedOrder;
  int visibleOrder;
  int writeVersion;
  final Map<int, Future<void> Function()> pending = {};
}

DateTime? _parseDate(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

String? _serializeDate(DateTime? value) {
  if (value == null) return null;
  return value.toIso8601String().split('T').first;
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
