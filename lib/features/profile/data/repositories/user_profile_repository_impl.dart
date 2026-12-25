import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/raw_session_custody_store.dart';

class ProfileCustodyException implements Exception {
  const ProfileCustodyException(this.reason);
  final String reason;
  @override
  String toString() => 'Profile custody: $reason';
}

class UserProfileRepositoryImpl implements UserProfileRepository {
  UserProfileRepositoryImpl(
    this._localDataSource,
    this._remoteDataSource, {
    required DataViewSampler sampler,
    required OwnerDomainLane lane,
  }) : _sampler = sampler,
       _lane = lane;
  final UserProfileLocalDataSource _localDataSource;
  final UserProfileRemoteDataSource _remoteDataSource;
  final DataViewSampler _sampler;
  final OwnerDomainLane _lane;
  final Map<String, (DataView, UserProfile)> _cache = {};
  final Set<String> _pendingRefreshWrites = {};

  DataView _view(String owner) =>
      _sampler.sample(owner) ??
      (throw const ProfileCustodyException('unavailable view'));
  void _check(OperationStamp op, String owner, {String? entityOwner}) {
    if (!_lane.accepts(op, owner, entityOwner: entityOwner)) {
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
        !_sampler.accepts(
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
    final ok = await _lane.reconcile(op, () async {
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
    _check(op, owner);
    var cached = _cached(op.view);
    try {
      await _reconcile(op);
      if (cached == null) {
        final local = await _lane.readEligible(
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
          .timeout(const Duration(seconds: 8));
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
      final outcome = await _lane.admitWrite(op, () async {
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
      if (error.reason == 'storage quarantine' && _lane.accepts(op, owner)) {
        return const ProfileReadResult(
          profile: null,
          fetch: FetchOutcome.unavailable,
          persistence: PersistOutcome.quarantined,
        );
      }
      rethrow;
    } catch (_) {
      _check(op, owner);
      return ProfileReadResult(
        profile: cached,
        fetch: FetchOutcome.error,
        persistence: PersistOutcome.notApplicable,
      );
    }
  }

  @override
  Future<UserProfile?> fetchRemote(String userId) async {
    final op = _lane.beginRead(_view(userId), RefreshDomain.profile);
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

  @override
  Future<UserProfile?> getLocal(String userId) async {
    final view = _view(userId);
    final cached = _cached(view);
    if (cached != null) return cached;
    final op = _lane.beginRead(view, RefreshDomain.profile);
    await _reconcile(op);
    final model = await _lane.readEligible(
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

  @override
  Future<UserProfile?> getProfile(String userId) async =>
      await getLocal(userId) ?? await fetchRemote(userId);

  Future<void> _mutation(
    UserProfile profile,
    Future<void> Function(UserProfileModel) local,
    Future<void> Function(UserProfileModel)? remote,
  ) async {
    final owner = profile.userId;
    final op = _lane.beginMutation(_view(owner), RefreshDomain.profile);
    final model = UserProfileModel.fromEntity(profile);
    final outcome = await _lane.admitWrite(op, () async {
      try {
        await local(model);
        return PersistOutcome.committed;
      } catch (_) {
        return PersistOutcome.unknown;
      }
    });
    _lane.finishMutation(op, outcome);
    _check(op, owner, entityOwner: profile.userId);
    if (outcome != PersistOutcome.committed) {
      throw const ProfileCustodyException('storage commit failed');
    }
    _cache[owner] = (op.view, profile);
    if (remote != null) {
      await remote(model);
      _check(op, owner, entityOwner: profile.userId);
    }
  }

  @override
  Future<void> cacheLocal(UserProfile profile) =>
      _mutation(profile, _localDataSource.insertProfile, null);
  @override
  Future<void> createProfile(UserProfile profile) => _mutation(
    profile,
    _localDataSource.insertProfile,
    _remoteDataSource.createProfile,
  );
  @override
  Future<void> updateProfile(UserProfile profile) => _mutation(
    profile,
    _localDataSource.updateProfile,
    _remoteDataSource.updateProfile,
  );
  @override
  Future<void> saveRemote(UserProfile profile) async {
    final op = _lane.beginMutation(
      _view(profile.userId),
      RefreshDomain.profile,
    );
    await _remoteDataSource.updateProfile(UserProfileModel.fromEntity(profile));
    _check(op, profile.userId, entityOwner: profile.userId);
  }

  @override
  Future<bool> hasProfile(String userId) async {
    final view = _view(userId);
    final op = _lane.beginRead(view, RefreshDomain.profile);
    await _reconcile(op);
    final model = await _lane.readEligible(
      op,
      () => _localDataSource.readDurableProfile(userId),
    );
    _check(op, userId, entityOwner: model?.userId);
    if (_quarantined(userId)) {
      throw const ProfileCustodyException('ambiguous local profile');
    }
    if (model != null) return true;
    // Preserve network errors for error/retry routing.
    final remote = await _remoteDataSource
        .getProfile(userId)
        .timeout(const Duration(seconds: 4));
    _check(op, userId, entityOwner: remote?.userId);
    if (remote == null) return false;
    final outcome = await _lane.admitWrite(op, () async {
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
    final view = _view(userId);
    final lane = _lane;
    final sharedLane = lane is SharedOwnerDomainLane ? lane : null;
    if (sharedLane != null && sharedLane.hasActiveOwnerDelete(userId)) {
      // Surface pre-avatar owner mismatches promptly without touching the
      // active attempt's fence, generation, or operation stamp.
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

      final cleared = await LocalDB.clearAllForUser(userId);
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
}
