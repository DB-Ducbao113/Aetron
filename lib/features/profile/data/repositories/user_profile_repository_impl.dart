import 'dart:async';
import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';

import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserProfileRepositoryImpl implements UserProfileRepository {
  final UserProfileLocalDataSource _localDataSource;
  final UserProfileRemoteDataSource _remoteDataSource;
  final PendingWorkoutSyncStore _pendingSyncStore;
  final Future<bool> Function(String) _clearWorkouts;
  final NotificationStateStore _notifications;
  static final _fetchedEpochs = Expando<int>();
  static final _cleanupQueues = KeyedAsyncSerialQueue<String>();
  late final Future<void> _startupCleanup;

  UserProfileRepositoryImpl(
    this._localDataSource,
    this._remoteDataSource, {
    PendingWorkoutSyncStore? pendingSyncStore,
    Future<bool> Function(String)? clearWorkouts,
    NotificationStateStore? notificationStateStore,
  }) : _pendingSyncStore =
           pendingSyncStore ?? PendingWorkoutSyncStore(DatabaseHelper.instance),
       _clearWorkouts = clearWorkouts ?? LocalDB.clearAllForUser,
       _notifications = notificationStateStore ?? NotificationStateStore() {
    // Local receipts survive sign-out; no authenticated UI action is required.
    _startupCleanup = retryPendingCleanups().catchError((Object _) {
      // Each failed owner retains its receipt for the next initialization.
    });
  }

  static const _remoteProfileTimeout = Duration(seconds: 8);
  static String _cleanupKey(String id) =>
      'account_cleanup.pending.${Uri.encodeComponent(id)}';

  Future<void> retryPendingCleanups() async {
    final prefs = await SharedPreferences.getInstance();
    const prefix = 'account_cleanup.pending.';
    final owners = prefs
        .getKeys()
        .where((key) => key.startsWith(prefix) && prefs.getBool(key) == true)
        .map((key) => Uri.decodeComponent(key.substring(prefix.length)))
        .where((owner) => owner.trim().isNotEmpty)
        .toList();
    final failures = <String, Object>{};
    for (final owner in owners) {
      try {
        await _cleanupQueues.run(owner, () async {
          if (prefs.getBool(_cleanupKey(owner)) == true) {
            await _clearDeletedUserLocal(owner);
          }
        });
      } catch (error) {
        failures[owner] = error;
      }
    }
    if (failures.isNotEmpty) throw AccountCleanupException(failures);
  }

  Future<void> _handleError(Object error, String userId) => _remoteDataSource
      .handleSessionError(error, userId, onDeleted: clearDeletedUserLocal);

  @override
  Future<UserProfile?> fetchRemote(String userId) async {
    await _startupCleanup;
    final epoch = _localDataSource.lifecycleEpoch(userId);
    try {
      final remote = await _remoteDataSource
          .getProfile(userId)
          .timeout(_remoteProfileTimeout);
      if (!_localDataSource.isCurrentLifecycle(userId, epoch)) return null;
      if (remote == null) {
        await _remoteDataSource.verifyActiveSession(
          userId,
          onDeleted: clearDeletedUserLocal,
        );
        return null;
      }
      final entity = remote.toEntity();
      _fetchedEpochs[entity] = epoch;
      return entity;
    } catch (error) {
      await _handleError(error, userId);
      rethrow;
    }
  }

  @override
  Future<void> saveRemote(UserProfile profile) async {
    try {
      await _remoteDataSource.updateProfile(
        UserProfileModel.fromEntity(profile),
      );
    } catch (error) {
      await _handleError(error, profile.userId);
      rethrow;
    }
  }

  @override
  Future<void> cacheLocal(UserProfile profile) async {
    await _startupCleanup;
    final epoch =
        _fetchedEpochs[profile] ??
        _localDataSource.lifecycleEpoch(profile.userId);
    if (!_localDataSource.isCurrentLifecycle(profile.userId, epoch)) return;
    await _localDataSource.cacheProfileForLifecycle(
      UserProfileModel.fromEntity(profile),
      epoch,
    );
  }

  @override
  Future<UserProfile?> getLocal(String userId) async {
    await _startupCleanup;
    final epoch = _localDataSource.lifecycleEpoch(userId);
    final local = await _localDataSource.getProfile(userId);
    return _localDataSource.isCurrentLifecycle(userId, epoch)
        ? local?.toEntity()
        : null;
  }

  Future<void> _refreshInBackground(String userId) async {
    try {
      final remote = await fetchRemote(userId);
      if (remote != null) await cacheLocal(remote);
    } catch (_) {
      // fetchRemote already terminalizes revoked sessions via the auth stream.
    }
  }

  @override
  Future<UserProfile?> getProfile(String userId) async {
    final local = await getLocal(userId);
    if (local != null) {
      unawaited(_refreshInBackground(userId));
      return local;
    }
    try {
      final remote = await fetchRemote(userId);
      if (remote != null) await cacheLocal(remote);
      return remote;
    } on SessionRevokedException {
      rethrow;
    } on AccountCleanupException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> createProfile(UserProfile profile) async {
    await _startupCleanup;
    if (_localDataSource.isDeleted(profile.userId)) {
      await _remoteDataSource.verifyActiveUser(profile.userId);
      _localDataSource.beginVerifiedLifecycle(profile.userId);
    }
    await _writeProfile(profile, create: true);
  }

  @override
  Future<void> updateProfile(UserProfile profile) =>
      _writeProfile(profile, create: false);

  Future<void> _writeProfile(
    UserProfile profile, {
    required bool create,
  }) async {
    await _startupCleanup;
    final model = UserProfileModel.fromEntity(profile);
    final write = await _localDataSource.writeOptimistically(
      model,
      create: create,
    );
    try {
      if (create) {
        await _remoteDataSource.createProfile(model);
      } else {
        await _remoteDataSource.updateProfile(model);
      }
    } catch (error) {
      await write.rollback();
      await _handleError(error, profile.userId);
      rethrow;
    }
    await write.commit();
  }

  @override
  Future<bool> hasProfile(String userId) async {
    await _startupCleanup;
    if (_localDataSource.isDeletionFenced(userId)) return false;
    if (await _localDataSource.hasProfile(userId)) {
      unawaited(_refreshInBackground(userId));
      return true;
    }
    final remote = await fetchRemote(
      userId,
    ).timeout(const Duration(seconds: 4));
    if (remote == null) return false;
    await cacheLocal(remote);
    return true;
  }

  /// Also used when a second device confirms the owner no longer exists.
  /// The journal allows retrying local cleanup without repeating a deleted RPC.
  Future<void> clearDeletedUserLocal(String userId) {
    _localDataSource.commitDeletion(userId);
    return _cleanupQueues.run(userId, () => _clearDeletedUserLocal(userId));
  }

  Future<void> _clearDeletedUserLocal(String userId) async {
    _localDataSource.commitDeletion(userId);
    final failures = <String, Object>{};
    Future<void> attempt(String store, Future<void> Function() action) async {
      try {
        await action();
      } catch (error) {
        failures[store] = error;
      }
    }

    await attempt('journal', () async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_cleanupKey(userId), true)) {
        throw StateError('Could not persist cleanup receipt');
      }
    });
    await attempt('profile', () => _localDataSource.deleteProfile(userId));
    await attempt('workouts', () async {
      if (!await _clearWorkouts(userId)) {
        throw StateError('Local workout cleanup incomplete');
      }
    });
    await attempt('pendingSync', () => _pendingSyncStore.clearForUser(userId));
    await attempt('notifications', () => _notifications.clearForUser(userId));
    if (failures.isEmpty) {
      await attempt('journal', () async {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.remove(_cleanupKey(userId))) {
          throw StateError('Could not settle cleanup receipt');
        }
      });
    }
    if (failures.isNotEmpty) throw AccountCleanupException(failures);
  }

  @override
  Future<void> deleteAccount(String userId) =>
      _cleanupQueues.run(userId, () => _deleteAccount(userId));

  Future<void> _deleteAccount(String userId) async {
    final epoch = _localDataSource.beginDeletion(userId);
    final workoutEpoch = LocalDB.beginOwnerDeletion(userId);
    late final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _localDataSource.cancelDeletion(userId, epoch, workoutEpoch);
      rethrow;
    }
    if (prefs.getBool(_cleanupKey(userId)) != true) {
      try {
        await _remoteDataSource.deleteAllUserData(userId);
      } catch (error) {
        // A timeout leaves the fence in place: the server outcome is unknown.
        if (UserProfileRemoteDataSource.isDefinitePreDeletionFailure(error)) {
          _localDataSource.cancelDeletion(userId, epoch, workoutEpoch);
        }
        await _remoteDataSource.handleSessionError(
          error,
          userId,
          onDeleted: _clearDeletedUserLocal,
        );
        rethrow;
      }
    }
    try {
      await _clearDeletedUserLocal(userId);
    } finally {
      await _remoteDataSource.signOutIfCurrentUser(userId);
    }
  }
}
