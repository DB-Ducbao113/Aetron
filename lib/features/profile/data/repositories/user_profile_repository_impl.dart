import 'dart:async';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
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
import 'package:fitness_exercise_application/features/workout/data/local/raw_session_custody_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileCustodyException implements Exception {
  const ProfileCustodyException(this.reason);
  final String reason;
  @override
  String toString() => 'Profile custody: $reason';
}

class UserProfileRepositoryImpl implements UserProfileRepository {
  final UserProfileLocalDataSource _localDataSource;
  final UserProfileRemoteDataSource _remoteDataSource;
  final PendingWorkoutSyncStore _pendingSyncStore;
  final Future<bool> Function(String) _clearWorkouts;
  final NotificationStateStore _notifications;
  final DataViewSampler? _sampler;
  final OwnerDomainLane? _lane;
  final Map<String, (DataView, UserProfile)> _cache = {};
  final Set<String> _pendingRefreshWrites = {};
  static final _fetchedEpochs = Expando<int>();
  static final _cleanupQueues = KeyedAsyncSerialQueue<String>();
  late final Future<void> _startupCleanup;

  UserProfileRepositoryImpl(
    this._localDataSource,
    this._remoteDataSource, {
    PendingWorkoutSyncStore? pendingSyncStore,
    Future<bool> Function(String)? clearWorkouts,
    NotificationStateStore? notificationStateStore,
    DataViewSampler? sampler,
    OwnerDomainLane? lane,
  }) : _pendingSyncStore =
           pendingSyncStore ?? PendingWorkoutSyncStore(DatabaseHelper.instance),
       _clearWorkouts = clearWorkouts ?? LocalDB.clearAllForUser,
       _notifications = notificationStateStore ?? NotificationStateStore(),
       _sampler = sampler,
       _lane = lane {
    // Local receipts survive sign-out; no authenticated UI action is required.
    _startupCleanup = retryPendingCleanups().catchError((Object _) {
      // Each failed owner retains its receipt for the next initialization.
    });
  }

  bool get _hasCustody => _sampler != null && _lane != null;

  DataView _view(String owner) =>
      _sampler!.sample(owner) ??
      (throw const ProfileCustodyException('unavailable view'));

  void _check(OperationStamp op, String owner, {String? entityOwner}) {
    if (!_lane!.accepts(op, owner, entityOwner: entityOwner)) {
      throw const ProfileCustodyException('stale or foreign profile');
    }
  }

  UserProfile? _cached(DataView view) {
    if (_quarantined(view.ownerId) &&
        !_pendingRefreshWrites.contains(view.ownerId)) {
      return null;
    }
    final entry = _cache[view.ownerId];
    if (entry == null ||
        !_sampler!.accepts(
          entry.$1,
          view.ownerId,
          entityOwner: entry.$2.userId,
        )) {
      return null;
    }
    return entry.$2;
  }

  bool _quarantined(String owner) =>
      _lane is SharedOwnerDomainLane &&
      (_lane).isQuarantined(owner, RefreshDomain.profile);

  Future<void> _reconcile(OperationStamp op) async {
    if (!_quarantined(op.view.ownerId)) return;
    final ok = await _lane!.reconcile(op, () async {
      final durable = await _localDataSource.readDurableProfile(
        op.view.ownerId,
      );
      return durable == null || durable.userId == op.view.ownerId;
    });
    if (!ok) throw const ProfileCustodyException('storage quarantine');
    _cache.remove(op.view.ownerId);
  }

  @override
  Future<ProfileReadResult> refreshProfile(OperationStamp op) async {
    final owner = op.view.ownerId;
    if (!_hasCustody) {
      await _startupCleanup;
      final profile = await getProfile(owner);
      return ProfileReadResult(
        profile: profile,
        fetch: profile == null ? FetchOutcome.empty : FetchOutcome.success,
        persistence: PersistOutcome.notApplicable,
      );
    }
    _check(op, owner);
    var cached = _cached(op.view);
    try {
      await _reconcile(op);
      if (cached == null) {
        final local = await _lane!.readEligible(
          op,
          () => _localDataSource.getProfile(owner),
        );
        _check(op, owner, entityOwner: local?.userId);
        if (_quarantined(owner)) {
          throw const ProfileCustodyException('storage quarantine');
        }
        if (local != null) {
          cached = local.toEntity();
          _cache[owner] = (op.view, cached);
        }
      }
      final remote = await _remoteDataSource
          .getProfile(owner)
          .timeout(_remoteProfileTimeout);
      _check(op, owner, entityOwner: remote?.userId);
      if (remote == null) {
        return ProfileReadResult(
          profile: cached,
          fetch: FetchOutcome.empty,
          persistence: PersistOutcome.notApplicable,
        );
      }
      if (remote.userId != owner) {
        throw const ProfileCustodyException('foreign profile');
      }
      final outcome = await _lane!.admitWrite(op, () async {
        _pendingRefreshWrites.add(owner);
        try {
          await _localDataSource.insertProfile(remote);
          return PersistOutcome.committed;
        } catch (_) {
          return PersistOutcome.unknown;
        } finally {
          _pendingRefreshWrites.remove(owner);
        }
      });
      _check(op, owner, entityOwner: remote.userId);
      if (outcome != PersistOutcome.committed) {
        return ProfileReadResult(
          profile: cached,
          fetch: FetchOutcome.success,
          persistence: outcome,
        );
      }
      final result = remote.toEntity();
      _cache[owner] = (op.view, result);
      return ProfileReadResult(
        profile: result,
        fetch: FetchOutcome.success,
        persistence: outcome,
      );
    } on ProfileCustodyException catch (error) {
      if (error.reason == 'storage quarantine' && _lane!.accepts(op, owner)) {
        return const ProfileReadResult(
          profile: null,
          fetch: FetchOutcome.unavailable,
          persistence: PersistOutcome.quarantined,
        );
      }
      rethrow;
    } catch (error) {
      await _handleError(error, owner);
      _check(op, owner);
      return ProfileReadResult(
        profile: cached,
        fetch: FetchOutcome.error,
        persistence: PersistOutcome.notApplicable,
      );
    }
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
    if (_hasCustody) {
      final op = _lane!.beginRead(_view(userId), RefreshDomain.profile);
      final result = await refreshProfile(op);
      if (result.fetch == FetchOutcome.error) {
        throw const ProfileCustodyException('remote fetch failed');
      }
      if (result.persistence != PersistOutcome.notApplicable &&
          result.persistence != PersistOutcome.committed) {
        throw const ProfileCustodyException('storage commit failed');
      }
      return result.fetch == FetchOutcome.empty ? null : result.profile;
    }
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
      final op = _hasCustody
          ? _lane!.beginMutation(_view(profile.userId), RefreshDomain.profile)
          : null;
      await _remoteDataSource.updateProfile(
        UserProfileModel.fromEntity(profile),
      );
      if (op != null) _check(op, profile.userId, entityOwner: profile.userId);
    } catch (error) {
      await _handleError(error, profile.userId);
      rethrow;
    }
  }

  @override
  Future<void> cacheLocal(UserProfile profile) async {
    await _startupCleanup;
    if (_hasCustody) {
      final owner = profile.userId;
      final lane = _lane!;
      final op = lane.beginMutation(_view(owner), RefreshDomain.profile);
      final model = UserProfileModel.fromEntity(profile);
      final outcome = await lane.admitWrite(op, () async {
        try {
          await _localDataSource.insertProfile(model);
          return PersistOutcome.committed;
        } catch (_) {
          return PersistOutcome.unknown;
        }
      });
      lane.finishMutation(op, outcome);
      _check(op, owner, entityOwner: profile.userId);
      if (outcome != PersistOutcome.committed) {
        throw const ProfileCustodyException('storage commit failed');
      }
      _cache[owner] = (op.view, profile);
      return;
    }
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
    if (_hasCustody) {
      final lane = _lane!;
      final view = _view(userId);
      final cached = _cached(view);
      if (cached != null) return cached;
      final op = lane.beginRead(view, RefreshDomain.profile);
      await _reconcile(op);
      final model = await lane.readEligible(
        op,
        () => _localDataSource.getProfile(userId),
      );
      _check(op, userId, entityOwner: model?.userId);
      if (_quarantined(userId)) {
        throw const ProfileCustodyException('storage quarantine');
      }
      if (model == null) return null;
      final profile = model.toEntity();
      _cache[userId] = (view, profile);
      return profile;
    }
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
    if (_hasCustody) {
      return await getLocal(userId) ?? await fetchRemote(userId);
    }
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
    if (_hasCustody) {
      final lane = _lane!;
      final owner = profile.userId;
      final op = lane.beginMutation(_view(owner), RefreshDomain.profile);
      final model = UserProfileModel.fromEntity(profile);
      final outcome = await lane.admitWrite(op, () async {
        try {
          if (create) {
            await _localDataSource.insertProfile(model);
          } else {
            await _localDataSource.updateProfile(model);
          }
          return PersistOutcome.committed;
        } catch (_) {
          return PersistOutcome.unknown;
        }
      });
      lane.finishMutation(op, outcome);
      _check(op, owner, entityOwner: profile.userId);
      if (outcome != PersistOutcome.committed) {
        throw const ProfileCustodyException('storage commit failed');
      }
      _cache[owner] = (op.view, profile);
      try {
        if (create) {
          await _remoteDataSource.createProfile(model);
        } else {
          await _remoteDataSource.updateProfile(model);
        }
        _check(op, owner, entityOwner: profile.userId);
      } catch (error) {
        await _handleError(error, profile.userId);
        rethrow;
      }
      return;
    }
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
    if (_hasCustody) {
      final lane = _lane!;
      final view = _view(userId);
      final op = lane.beginRead(view, RefreshDomain.profile);
      await _reconcile(op);
      final model = await lane.readEligible(
        op,
        () => _localDataSource.readDurableProfile(userId),
      );
      _check(op, userId, entityOwner: model?.userId);
      if (_quarantined(userId)) {
        throw const ProfileCustodyException('ambiguous local profile');
      }
      if (model != null) return true;
      final remote = await _remoteDataSource
          .getProfile(userId)
          .timeout(const Duration(seconds: 4));
      _check(op, userId, entityOwner: remote?.userId);
      if (remote == null) return false;
      final outcome = await lane.admitWrite(op, () async {
        try {
          await _localDataSource.insertProfile(remote);
          return PersistOutcome.committed;
        } catch (_) {
          return PersistOutcome.unknown;
        }
      });
      _check(op, userId, entityOwner: remote.userId);
      if (outcome != PersistOutcome.committed) {
        throw const ProfileCustodyException('storage commit failed');
      }
      _cache[userId] = (view, remote.toEntity());
      return true;
    }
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

  Future<void> _persistDeleteFence(
    String userId,
    String reason, {
    DeleteFenceToken? token,
  }) async {
    try {
      await LocalDB.quarantineDeleteFence(userId, reason: reason, token: token);
    } catch (_) {
      // Preserve the original failure when persisting the retryable receipt fails.
    }
  }

  Future<void> _abortRawFenceSafely(DeleteFenceToken? token) async {
    if (token == null) return;
    try {
      await LocalDB.abortPreSideEffectDeleteFence(token);
    } catch (_) {
      // Preserve the original pre-delete error; a leftover durable fence fails closed.
    }
  }

  @override
  Future<void> deleteAccount(String userId) async {
    if (!_hasCustody) {
      return _cleanupQueues.run(userId, () => _deleteAccountLegacy(userId));
    }
    final view = _view(userId);
    final lane = _lane!;
    final sharedLane = lane is SharedOwnerDomainLane ? lane : null;
    if (sharedLane != null && sharedLane.hasActiveOwnerDelete(userId)) {
      _remoteDataSource.assertPreDeleteSession(userId);
      throw const ProfileCustodyException(
        'account deletion already in progress',
      );
    }

    final laneToken = sharedLane?.beginOwnerDelete(userId);
    DeleteFenceToken? rawToken;
    var remotePhaseEntered = false;
    var completed = false;
    try {
      rawToken = await LocalDB.beginDurableDeleteFence(userId);
      final op = sharedLane != null
          ? sharedLane.beginOwnerDeleteMutation(view, RefreshDomain.profile)
          : lane.beginMutation(view, RefreshDomain.profile);
      await _remoteDataSource.deleteAllUserData(userId);
      remotePhaseEntered = true;
      _check(op, userId);

      final outcome = await lane.admitWrite(op, () async {
        try {
          await _localDataSource.deleteProfile(userId);
          return PersistOutcome.committed;
        } catch (_) {
          return PersistOutcome.unknown;
        }
      });
      lane.finishMutation(op, outcome);
      _check(op, userId);
      if (outcome != PersistOutcome.committed) {
        sharedLane?.quarantineOwnerDelete(userId, token: laneToken);
        await _persistDeleteFence(
          userId,
          'local_profile_delete_failed',
          token: rawToken,
        );
        throw const ProfileCustodyException('storage delete failed');
      }
      _cache.remove(userId);

      final cleared = await _clearWorkouts(userId);
      if (!cleared) {
        sharedLane?.quarantineOwnerDelete(userId, token: laneToken);
        await _persistDeleteFence(
          userId,
          'local_raw_delete_failed',
          token: rawToken,
        );
        throw const ProfileCustodyException('raw storage delete failed');
      }
      _check(op, userId);

      try {
        await LocalDB.completeDeleteFence(userId, token: rawToken);
      } catch (_) {
        sharedLane?.quarantineOwnerDelete(userId, token: laneToken);
        await _persistDeleteFence(
          userId,
          'delete_receipt_cleanup_failed',
          token: rawToken,
        );
        throw const ProfileCustodyException('delete receipt cleanup failed');
      }
      completed = true;
      sharedLane?.completeOwnerDelete(userId, token: laneToken);
      await _remoteDataSource.signOutIfCurrentUser(userId);
    } on PreDeleteOwnerMismatchError {
      if (!remotePhaseEntered) {
        if (laneToken != null) {
          sharedLane!.abortPreSideEffectOwnerDelete(laneToken);
        }
        await _abortRawFenceSafely(rawToken);
      } else {
        sharedLane?.quarantineOwnerDelete(userId, token: laneToken);
        await _persistDeleteFence(
          userId,
          'local_cleanup_failed',
          token: rawToken,
        );
      }
      rethrow;
    } catch (_) {
      if (!completed && rawToken == null && !remotePhaseEntered) {
        if (laneToken != null) {
          sharedLane!.abortPreSideEffectOwnerDelete(laneToken);
        }
      } else if (!completed) {
        sharedLane?.quarantineOwnerDelete(userId, token: laneToken);
        await _persistDeleteFence(
          userId,
          remotePhaseEntered
              ? 'local_cleanup_failed'
              : 'remote_delete_uncertain',
          token: rawToken,
        );
      }
      rethrow;
    }
  }

  Future<void> _deleteAccountLegacy(String userId) async {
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
