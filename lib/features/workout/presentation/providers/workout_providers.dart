import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart'
    hide AsyncSerialQueue;
import 'package:fitness_exercise_application/features/workout/domain/services/personal_calories.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/data/local/workout_evidence_window.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:uuid/uuid.dart';

import 'package:latlong2/latlong.dart';

part 'workout_providers.g.dart';

/// The requested mutation never began under its original authenticated owner.
class WorkoutMutationCancelled extends StateError {
  WorkoutMutationCancelled() : super('Workout account changed before deletion');
}

/// Workout List Provider
@riverpod
class WorkoutList extends _$WorkoutList {
  OperationStamp? _beginWorkoutMutation(String? owner) {
    if (owner == null) return null;
    try {
      final sampler = ref.read(refreshDataViewSamplerProvider);
      final view = sampler.sample(owner);
      if (view == null) return null;
      return ref
          .read(refreshOwnerDomainLaneProvider)
          .beginMutation(view, RefreshDomain.workouts);
    } catch (_) {
      return null;
    }
  }

  void _notifyWorkoutMutation(OperationStamp? stamp) {
    if (stamp != null) {
      ref.read(appRefreshCoordinatorProvider).afterMutation(stamp);
    }
  }

  /// Sessions finished on this device whose background remote save is still
  /// in flight, partitioned by owner so an account switch can never expose a
  /// previous user's optimistic data.
  final Map<String, List<WorkoutSession>> _pendingLocalSessionsByUser = {};
  bool _reconnectSyncInFlight = false;
  bool _disposed = false;
  bool _lifetimeBound = false;
  int _remoteRequestGeneration = 0;
  String? _observedOwnerId;
  int _ownerEpoch = 0;
  int _publishedOwnerEpoch = -1;
  final AsyncSerialQueue _cacheWriteQueue = AsyncSerialQueue();
  Timer? _foregroundRefreshTimer;
  int _scheduleGeneration = 0;
  int _verdictPollAttempts = 0;
  static const _maxVerdictPollAttempts = 60;

  void _bindLifetime() {
    if (_lifetimeBound) return;
    _lifetimeBound = true;
    _disposed = false;
    ref.onDispose(() {
      _lifetimeBound = false;
      _disposed = true;
      _cancelForegroundRefresh();
    });
  }

  void _cancelForegroundRefresh() {
    ++_scheduleGeneration;
    _foregroundRefreshTimer?.cancel();
    _foregroundRefreshTimer = null;
  }

  Future<void> _scheduleForegroundRefresh() async {
    if (_disposed) return;
    _cancelForegroundRefresh();
    final schedule = _scheduleGeneration;
    final owner = ref.read(currentUserIdProvider);
    final epoch = _ownerEpoch;
    if (owner == null || ref.read(appConnectionProvider).valueOrNull == false) {
      return;
    }
    final repository = ref.read(workoutRepositoryProvider);
    DateTime? deadline;
    try {
      if (repository is PendingSyncScheduleReader) {
        deadline = await (repository as PendingSyncScheduleReader)
            .nextPendingSyncAttempt(owner);
      }
    } catch (error) {
      debugPrint('[WorkoutList] Retry deadline unavailable: $error');
    }
    if (!_isOriginalOwnerSession(owner, epoch) ||
        schedule != _scheduleGeneration) {
      return;
    }
    final awaitingVerdict = (state.valueOrNull ?? const <WorkoutSession>[]).any(
      (session) =>
          session.userId == owner &&
          WorkoutRepository.hasUploadableMetrics(session) &&
          WorkoutEligibility.status(session) ==
              WorkoutEligibilityStatus.pending,
    );
    final pollVerdict =
        awaitingVerdict && _verdictPollAttempts < _maxVerdictPollAttempts;
    if (pollVerdict) {
      final pollInterval = _verdictPollAttempts < 10
          ? const Duration(milliseconds: 1500)
          : const Duration(seconds: 5);
      final pollAt = DateTime.now().add(pollInterval);
      if (deadline == null || pollAt.isBefore(deadline)) {
        deadline = pollAt;
      }
    }
    if (deadline == null) return;
    final delay = deadline.difference(DateTime.now());
    // Clamp overdue operations to avoid a tight retry loop during storage errors.
    _foregroundRefreshTimer = Timer(
      delay < const Duration(milliseconds: 100)
          ? const Duration(milliseconds: 100)
          : delay,
      () {
        if (!_isOriginalOwnerSession(owner, epoch) ||
            schedule != _scheduleGeneration ||
            ref.read(appConnectionProvider).valueOrNull == false) {
          return;
        }
        if (pollVerdict) _verdictPollAttempts++;
        unawaited(refresh());
      },
    );
  }

  // A→B→A is a new authentication lifecycle even though the final user ID
  // matches the first one. Token renewal for the same user leaves this epoch
  // unchanged, so queued local edits can still complete.
  void _observeOwner(String? userId) {
    if (_observedOwnerId == userId) return;
    _observedOwnerId = userId;
    ++_ownerEpoch;
    _verdictPollAttempts = 0;
    _cancelForegroundRefresh();
  }

  bool _isOriginalOwnerSession(String? ownerId, int ownerEpoch) =>
      !_disposed &&
      _ownerEpoch == ownerEpoch &&
      ref.read(currentUserIdProvider) == ownerId;

  /// Ignore obsolete remote responses, including responses from a previous
  /// owner or provider generation.
  bool _isLatestRemoteRequest(String userId, int generation) =>
      !_disposed &&
      generation == _remoteRequestGeneration &&
      ref.read(currentUserIdProvider) == userId;

  Future<T> _serializeCacheOperation<T>(Future<T> Function() operation) =>
      _cacheWriteQueue.run(operation);

  /// Serialized writes prevent an older, slow Isar replacement from completing
  /// after a fresh replacement and rolling the durable cache backward.
  Future<void> _replaceCacheIfCurrent(
    WorkoutRepository repository,
    String userId,
    List<WorkoutSession> sessions,
    int generation,
  ) async {
    await _serializeCacheOperation(() async {
      if (!_isLatestRemoteRequest(userId, generation)) return;
      await repository.replaceLocalCache(userId, sessions);
    });
  }

  @override
  Future<List<WorkoutSession>> build() async {
    _bindLifetime();
    final generation = ++_remoteRequestGeneration;
    if (kDebugBypassAuth) {
      return _generateDebugWorkouts();
    }
    final user = ref.watch(currentUserIdProvider);
    _observeOwner(user);
    if (_publishedOwnerEpoch != _ownerEpoch) {
      _publishedOwnerEpoch = _ownerEpoch;
      // Clear previous data during this provider's own build. Owner listeners
      // can run inside another provider's initialization and may not publish.
      state = const AsyncData<List<WorkoutSession>>([]);
      state = const AsyncLoading<List<WorkoutSession>>();
    }
    ref.listen<String?>(currentUserIdProvider, (previous, next) {
      _observeOwner(next);
    });
    if (user == null) return const [];

    ref.listen(appConnectionProvider, (previous, next) {
      if (next.valueOrNull == false) _cancelForegroundRefresh();
      if (previous?.valueOrNull == false && next.valueOrNull == true) {
        unawaited(_syncAfterReconnect());
      }
    });

    final repository = ref.read(workoutRepositoryProvider);

    // 1. Immediately load local cache so UI renders in 0ms without waiting for network
    final localSessions = await repository.getSessionsLocal(user);
    final initialSessions = _mergePendingLocalSessions(
      await _includePersistedPending(repository, user, localSessions),
      userId: user,
    );

    // 2. Trigger non-blocking background sync with Supabase Cloud
    if (!_isLatestRemoteRequest(user, generation)) return const [];
    unawaited(_backgroundSyncAndFetch(repository, user, generation));

    return initialSessions;
  }

  Future<void> _backgroundSyncAndFetch(
    WorkoutRepository repository,
    String user,
    int generation,
  ) async {
    try {
      await repository.syncPendingData();
      if (!_isLatestRemoteRequest(user, generation)) return;
      final remoteSessions = await repository.fetchSessionsRemote(user);
      if (!_isLatestRemoteRequest(user, generation)) return;
      if (remoteSessions.any((session) => session.userId != user)) {
        throw StateError('Remote workout owner mismatch');
      }
      if (!kIsWeb) {
        await _replaceCacheIfCurrent(
          repository,
          user,
          remoteSessions,
          generation,
        );
      }
      if (!_isLatestRemoteRequest(user, generation)) return;
      final updated = _mergePendingLocalSessions(
        await _includePersistedPending(repository, user, remoteSessions),
        userId: user,
      );
      if (_isLatestRemoteRequest(user, generation)) {
        state = AsyncData(updated);
      }
    } catch (e) {
      debugPrint('[WorkoutList] Background sync notice: $e');
    } finally {
      if (_isLatestRemoteRequest(user, generation)) {
        unawaited(_scheduleForegroundRefresh());
      }
    }
  }

  Future<void> _syncAfterReconnect() async {
    if (_reconnectSyncInFlight) return;
    final owner = ref.read(currentUserIdProvider);
    if (owner == null) return;
    final generation = _remoteRequestGeneration;
    _reconnectSyncInFlight = true;
    try {
      await ref.read(workoutRepositoryProvider).syncPendingData();
      if (_isLatestRemoteRequest(owner, generation)) ref.invalidateSelf();
    } catch (error) {
      debugPrint('[WorkoutList] reconnect sync failed: $error');
    } finally {
      _reconnectSyncInFlight = false;
    }
  }

  /// A successful cloud fetch can still omit workouts whose upload failed.
  /// Only pending finalized rows are added, not absent synced cloud history.
  Future<List<WorkoutSession>> _includePersistedPending(
    WorkoutRepository repository,
    String userId,
    List<WorkoutSession> remote,
  ) async {
    if (kIsWeb) return remote;
    final pending = await LocalDB.getUnsyncedWorkoutsForUser(userId);
    final pendingIds = pending
        .where((w) => !LocalDB.isRecordingCheckpoint(w))
        .map((w) => w.sessionId)
        .toSet();
    // A storage initialization failure cannot make the authoritative cloud
    // history disappear. Existing local pending snapshots remain uncredited;
    // this display fallback never acknowledges raw rows or clears custody.
    Set<String> rawPendingIds = {};
    var rawCustodyUnavailable = false;
    try {
      rawPendingIds = (await LocalDB.getSessionIdsWithUnsyncedRawTracking())
          .toSet();
    } on StateError {
      rawCustodyUnavailable = true;
    }
    if (!rawCustodyUnavailable && pendingIds.isEmpty && rawPendingIds.isEmpty) {
      return remote;
    }
    for (final session in remote.where((s) => rawPendingIds.contains(s.id))) {
      final window = WorkoutEvidenceWindow(session);
      final gps = await LocalDB.getUnsyncedGpsPointsForSession(session.id);
      final steps = await LocalDB.getUnsyncedStepIntervalsForSession(
        session.id,
      );
      if (!gps.any(window.includesGps) && !steps.any(window.includesSteps)) {
        rawPendingIds.remove(session.id);
      }
    }
    final merged = {for (final s in remote) s.id: s};
    for (final session in remote) {
      if (session.userId == userId &&
          (rawCustodyUnavailable || rawPendingIds.contains(session.id))) {
        merged[session.id] = WorkoutEligibility.ensurePending(session);
      }
    }
    if (pendingIds.isEmpty && rawPendingIds.isEmpty) {
      return merged.values.toList();
    }
    final local = await repository.getSessionsLocal(userId);
    for (final session in local) {
      if (session.userId == userId &&
          (pendingIds.contains(session.id) ||
              rawPendingIds.contains(session.id))) {
        merged[session.id] = WorkoutEligibility.reconcilePendingLocal(
          session,
          merged[session.id],
          rawEvidencePending:
              rawCustodyUnavailable || rawPendingIds.contains(session.id),
        );
      }
    }
    return merged.values.toList();
  }

  List<WorkoutSession> _generateDebugWorkouts() {
    final now = DateTime.now();
    // Smooth ~5.24 km running route loop around District 1, Ho Chi Minh City.
    final routeJson = jsonEncode([
      const [
        {'lat': 10.7731, 'lng': 106.7037},
        {'lat': 10.7746, 'lng': 106.7024},
        {'lat': 10.7760, 'lng': 106.7011},
        {'lat': 10.7745, 'lng': 106.6996},
        {'lat': 10.7726, 'lng': 106.6982},
        {'lat': 10.7712, 'lng': 106.6966},
        {'lat': 10.7706, 'lng': 106.6941},
        {'lat': 10.7724, 'lng': 106.6924},
        {'lat': 10.7748, 'lng': 106.6915},
        {'lat': 10.7769, 'lng': 106.6932},
        {'lat': 10.7785, 'lng': 106.6957},
        {'lat': 10.7798, 'lng': 106.6983},
        {'lat': 10.7791, 'lng': 106.7006},
        {'lat': 10.7774, 'lng': 106.7022},
        {'lat': 10.7755, 'lng': 106.7036},
        {'lat': 10.7736, 'lng': 106.7042},
      ],
    ]);

    return [
      WorkoutSession(
        id: 'debug-run-1',
        userId: 'debug-user',
        activityType: 'running',
        startedAt: now.subtract(const Duration(hours: 2)),
        endedAt: now.subtract(
          const Duration(hours: 1, minutes: 27, seconds: 14),
        ),
        durationSec: 1966,
        movingTimeSec: 1950,
        distanceKm: 5.24,
        steps: 6180,
        avgSpeedKmh: 9.595,
        caloriesKcal: 362.0,
        mode: 'outdoor',
        filteredRouteJson: routeJson,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 27)),
        gpsAnalysis: const WorkoutGpsAnalysis(
          validDistanceKm: 5.24,
          restDurationSec: 16,
        ),
      ),
      WorkoutSession(
        id: 'debug-walk-2',
        userId: 'debug-user',
        activityType: 'walking',
        startedAt: now.subtract(const Duration(days: 1, hours: 2)),
        endedAt: now.subtract(const Duration(days: 1, hours: 1, minutes: 20)),
        durationSec: 2400,
        movingTimeSec: 2350,
        distanceKm: 3.80,
        steps: 4620,
        avgSpeedKmh: 5.7,
        caloriesKcal: 215.0,
        mode: 'outdoor',
        createdAt: now.subtract(const Duration(days: 1, hours: 1)),
        gpsAnalysis: const WorkoutGpsAnalysis(
          validDistanceKm: 3.80,
          restDurationSec: 50,
        ),
      ),
      WorkoutSession(
        id: 'debug-cycle-3',
        userId: 'debug-user',
        activityType: 'cycling',
        startedAt: now.subtract(const Duration(days: 2, hours: 5)),
        endedAt: now.subtract(const Duration(days: 2, hours: 4)),
        durationSec: 3600,
        movingTimeSec: 3500,
        distanceKm: 18.5,
        steps: 0,
        avgSpeedKmh: 18.5,
        caloriesKcal: 480.0,
        mode: 'outdoor',
        createdAt: now.subtract(const Duration(days: 2, hours: 4)),
        gpsAnalysis: const WorkoutGpsAnalysis(
          validDistanceKm: 18.5,
          restDurationSec: 100,
        ),
      ),
      WorkoutSession(
        id: 'debug-run-4',
        userId: 'debug-user',
        activityType: 'running',
        startedAt: now.subtract(const Duration(days: 4, hours: 3)),
        endedAt: now.subtract(const Duration(days: 4, hours: 2, minutes: 15)),
        durationSec: 2700,
        movingTimeSec: 2650,
        distanceKm: 8.12,
        steps: 6200,
        avgSpeedKmh: 10.8,
        caloriesKcal: 560.0,
        mode: 'outdoor',
        createdAt: now.subtract(const Duration(days: 4, hours: 2)),
        gpsAnalysis: const WorkoutGpsAnalysis(
          validDistanceKm: 8.12,
          restDurationSec: 50,
        ),
      ),
    ];
  }

  /// Shows a just-finished session in the list immediately, without waiting
  /// for its background remote save (which can take tens of seconds; a plain
  /// refetch would race the save and leave the list stale on web).
  void insertLocalSession(WorkoutSession session) {
    _bindLifetime();
    final activeUserId = ref.read(currentUserIdProvider);
    if (activeUserId == null || session.userId != activeUserId) {
      debugPrint(
        '[WorkoutList] Ignored optimistic session ${session.id}: '
        'owner ${session.userId} does not match active user $activeUserId',
      );
      return;
    }

    final pending = _pendingLocalSessionsByUser.putIfAbsent(
      activeUserId,
      () => [],
    );
    if (pending.any((s) => s.id == session.id)) return;
    pending.insert(0, session);
    state = AsyncData<List<WorkoutSession>>(
      _mergePendingLocalSessions(
        state.valueOrNull ?? const [],
        userId: activeUserId,
      ),
    );
    _verdictPollAttempts = 0;
    unawaited(_scheduleForegroundRefresh());
  }

  List<WorkoutSession> _mergePendingLocalSessions(
    List<WorkoutSession> serverSessions, {
    required String userId,
  }) {
    // Enforce tenant isolation at the presentation boundary as defense in
    // depth, even if a repository implementation returns an unexpected row.
    final ownedServerSessions = serverSessions
        .where((session) => session.userId == userId)
        .toList(growable: false);
    final pending = _pendingLocalSessionsByUser.putIfAbsent(userId, () => []);

    // A server result only proves a pending session was saved when it carries
    // real metrics. Two different rows can share the session id:
    //   1. the `client_recording` shell inserted when the workout STARTED, and
    //   2. the finalized row written by the background `saveSession`.
    // `getSessionsByUser` hides (1), and also hides any zero-metric row, so the
    // refetch legitimately returns nothing for this id while the save is in
    // flight. Treating "the id is present" as confirmation (the previous
    // behaviour) both deleted the optimistic entry AND let an empty shell
    // shadow the real workout, making a persisted workout invisible in
    // History/Analytics.
    bool serverHasPersistedMetrics(String id) => ownedServerSessions.any(
      (s) =>
          s.id == id && (s.durationSec > 0 || s.distanceKm > 0 || s.steps > 0),
    );

    pending.removeWhere((pending) => serverHasPersistedMetrics(pending.id));

    // Server rows win, but never let a zero-metric shell (or a stale filtered
    // response) hide a pending session that still has real metrics locally.
    final merged = ownedServerSessions
        .where(
          (s) =>
              !pending.any((p) => p.id == s.id) ||
              s.durationSec > 0 ||
              s.distanceKm > 0 ||
              s.steps > 0,
        )
        .toList(growable: true);

    merged.insertAll(0, pending);
    merged.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return merged;
  }

  /// Refresh workout list without blanking existing state
  Future<void> refresh() async {
    _bindLifetime();
    final user = ref.read(currentUserIdProvider);
    if (user == null) return;
    final generation = ++_remoteRequestGeneration;
    if (kDebugBypassAuth) {
      state = AsyncData(_generateDebugWorkouts());
      return;
    }

    final repository = ref.read(workoutRepositoryProvider);

    // Keep existing data visible while fetching updates in background
    try {
      await repository.syncPendingData();
      if (!_isLatestRemoteRequest(user, generation)) return;
      final remoteSessions = await repository.fetchSessionsRemote(user);
      if (!_isLatestRemoteRequest(user, generation)) return;
      if (remoteSessions.any((session) => session.userId != user)) {
        throw StateError('Remote workout owner mismatch');
      }
      if (!kIsWeb) {
        await _replaceCacheIfCurrent(
          repository,
          user,
          remoteSessions,
          generation,
        );
      }
      if (!_isLatestRemoteRequest(user, generation)) return;
      final updated = _mergePendingLocalSessions(
        await _includePersistedPending(repository, user, remoteSessions),
        userId: user,
      );
      if (_isLatestRemoteRequest(user, generation)) {
        state = AsyncData(updated);
      }
    } catch (e) {
      if (!_isLatestRemoteRequest(user, generation)) return;
      debugPrint(
        '[WorkoutList.refresh] Remote fetch error, maintaining local: $e',
      );
      final local = await repository.getSessionsLocal(user);
      if (_isLatestRemoteRequest(user, generation)) {
        state = AsyncData(_mergePendingLocalSessions(local, userId: user));
      }
    } finally {
      if (_isLatestRemoteRequest(user, generation)) {
        unawaited(_scheduleForegroundRefresh());
      }
    }
  }

  /// Delete a workout
  Future<void> deleteWorkout(String workoutId) async {
    _bindLifetime();
    final ownerAtStart = ref.read(currentUserIdProvider);
    if (ownerAtStart == null) throw WorkoutMutationCancelled();
    final ownerEpoch = _ownerEpoch;
    final mutationStamp = _beginWorkoutMutation(ownerAtStart);
    ++_remoteRequestGeneration;
    final repository = ref.read(workoutRepositoryProvider);
    var deletionCommitted = false;
    await _serializeCacheOperation(() async {
      // deleteSession resolves its owner when invoked. An A request queued
      // behind a slow cache write must never execute under B or a re-login A.
      if (!_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) return;
      await repository.deleteSession(workoutId);
      deletionCommitted = true;
      // Invalidate refreshes started *during* this mutation before the next
      // queued cache write is allowed to examine its request generation.
      if (_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) {
        ++_remoteRequestGeneration;
      }
    });
    if (!deletionCommitted) throw WorkoutMutationCancelled();
    _notifyWorkoutMutation(mutationStamp);
    _pendingLocalSessionsByUser[ownerAtStart]?.removeWhere(
      (session) => session.id == workoutId,
    );
    if (_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) {
      ref.invalidateSelf();
    }
  }

  /// Delete all workouts
  Future<void> deleteAllWorkouts() async {
    _bindLifetime();
    final user = ref.read(currentUserIdProvider);
    if (user == null) throw WorkoutMutationCancelled();

    final ownerEpoch = _ownerEpoch;
    final mutationStamp = _beginWorkoutMutation(user);
    ++_remoteRequestGeneration;
    final repository = ref.read(workoutRepositoryProvider);
    var deletionCommitted = false;
    await _serializeCacheOperation(() async {
      if (!_isOriginalOwnerSession(user, ownerEpoch)) return;
      await repository.deleteAllSessions(user);
      deletionCommitted = true;
      if (_isOriginalOwnerSession(user, ownerEpoch)) {
        ++_remoteRequestGeneration;
      }
    });
    if (!deletionCommitted) throw WorkoutMutationCancelled();
    _notifyWorkoutMutation(mutationStamp);
    _pendingLocalSessionsByUser.remove(user);
    if (_isOriginalOwnerSession(user, ownerEpoch)) {
      ref.invalidateSelf();
    }
  }

  /// Persist locally before attempting network sync, even if the upload fails.
  Future<void> saveSession(WorkoutSession session) async {
    _bindLifetime();
    session = WorkoutEligibility.ensurePending(session);
    final ownerAtStart = ref.read(currentUserIdProvider);
    final ownerEpoch = _ownerEpoch;
    if (ownerAtStart != null && session.userId != ownerAtStart) {
      throw StateError('Workout save requires the active account');
    }
    final mutationStamp = _beginWorkoutMutation(ownerAtStart);
    ++_remoteRequestGeneration;
    final repository = ref.read(workoutRepositoryProvider);
    await _serializeCacheOperation(() async {
      if (!_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) {
        throw StateError('Workout save account changed before local cache');
      }
      await repository.cacheSessionLocal(session, isSynced: false);
      if (_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) {
        ++_remoteRequestGeneration;
      }
    });
    _notifyWorkoutMutation(mutationStamp);
    try {
      await repository.saveSessionRemote(session);
      await _serializeCacheOperation(() async {
        if (!_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) return;
        await repository.cacheSessionLocal(session, isSynced: true);
      });
    } catch (e) {
      debugPrint('[WorkoutList] saveSession remote failed: $e');
    }
    if (_isOriginalOwnerSession(ownerAtStart, ownerEpoch)) {
      ref.invalidateSelf();
    }
  }

  /// Quick Add Workout
  Future<WorkoutSession> quickAddWorkout({
    required String activityType,
    required double durationMinutes,
    double distanceKm = 0.0,
    int steps = 0,
    double? avgSpeedKmh,
    double? caloriesKcal,
    String mode = 'indoor',
  }) async {
    _bindLifetime();
    final user = ref.read(currentUserIdProvider);
    final ownerEpoch = _ownerEpoch;
    if (user == null) throw Exception('No user logged in');

    final durationSec = (durationMinutes * 60).round();
    final resolvedCalories =
        caloriesKcal ??
        await (() async {
          final profile = await ref.read(userProfileProvider(user).future);
          if (profile == null) return 0.0;
          return profile.calculateCalories(
            activityType: activityType,
            distanceKm: distanceKm,
            speedKmh: avgSpeedKmh ?? 0.0,
            durationSec: durationSec,
          );
        })();

    if (!_isOriginalOwnerSession(user, ownerEpoch)) {
      throw WorkoutMutationCancelled();
    }

    // Quick Add -> Generate UUID -> Save immediately
    final endedAt = DateTime.now().toUtc();
    final session = WorkoutSession(
      id: const Uuid().v4(),
      userId: user,
      activityType: activityType,
      startedAt: endedAt.subtract(Duration(seconds: durationSec)),
      endedAt: endedAt,
      durationSec: durationSec,
      movingTimeSec: durationSec,
      distanceKm: distanceKm,
      steps: steps,
      avgSpeedKmh: avgSpeedKmh ?? 0.0,
      caloriesKcal: resolvedCalories,
      mode: mode,
      createdAt: endedAt,
    );

    await saveSession(session);
    return WorkoutEligibility.ensurePending(session);
  }
}

/// Active Workout Provider
@riverpod
class ActiveWorkout extends _$ActiveWorkout {
  @override
  String? build() {
    return null;
  }

  void setActive(String workoutId) {
    state = workoutId;
  }

  void clearActive() {
    state = null;
  }
}

/// Single Workout Provider
@riverpod
Future<WorkoutSession?> workout(WorkoutRef ref, String id) async {
  final user = ref.watch(currentUserIdProvider);
  if (user == null && !kDebugBypassAuth) return null;

  // 1. Instant in-memory cache hit from loaded workout list (0ms, avoids skeleton flash)
  final inMemoryList = ref.watch(workoutListProvider).valueOrNull;
  if (inMemoryList != null) {
    for (final s in inMemoryList) {
      if (s.id == id && (kDebugBypassAuth || s.userId == user)) {
        return s;
      }
    }
  }

  // 2. Fall back to local DB/repository if not in memory list
  final repository = ref.watch(workoutRepositoryProvider);
  final session = await repository.getSessionById(id);
  return (kDebugBypassAuth || session?.userId == user) ? session : null;
}

class WorkoutRoutePresentation {
  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final String source;
  final String matchStatus;
  final double? matchConfidence;

  const WorkoutRoutePresentation({
    required this.routePoints,
    required this.routeSegments,
    required this.source,
    required this.matchStatus,
    this.matchConfidence,
  });

  /// Decodes route presentation synchronously directly from an in-memory WorkoutSession.
  static WorkoutRoutePresentation fromWorkout(WorkoutSession workout) {
    final matchedSegments = _decodeRouteSegments(workout.matchedRouteJson);
    if (matchedSegments.isNotEmpty &&
        workout.routeMatchStatus != 'match_failed_fallback_filtered' &&
        workout.routeMatchStatus != 'not_requested') {
      return WorkoutRoutePresentation(
        routePoints: matchedSegments.expand((segment) => segment).toList(),
        routeSegments: matchedSegments,
        source: workout.routeMatchStatus.startsWith('reconstructed_')
            ? 'reconstructed'
            : 'matched',
        matchStatus: workout.routeMatchStatus,
        matchConfidence: workout.routeMatchConfidence,
      );
    }

    final filteredSegments = _decodeRouteSegments(workout.filteredRouteJson);
    if (filteredSegments.isNotEmpty) {
      return WorkoutRoutePresentation(
        routePoints: filteredSegments.expand((segment) => segment).toList(),
        routeSegments: filteredSegments,
        source: 'filtered',
        matchStatus: workout.routeMatchStatus,
        matchConfidence: workout.routeMatchConfidence,
      );
    }

    return WorkoutRoutePresentation(
      routePoints: const [],
      routeSegments: const [],
      source: 'none',
      matchStatus: workout.routeMatchStatus,
      matchConfidence: workout.routeMatchConfidence,
    );
  }
}

/// Empty canonical geometry is an explicit decision, never raw GPS approval.
bool hasCanonicalRouteContract(WorkoutSession workout) {
  final metadata = ScientificResultMetadata.decode(
    workout.routeMatchMetricsJson,
  );
  final summary = metadata['client_research_summary'];
  final audit = summary is Map ? summary['audit'] : null;
  bool modern(Map data) =>
      data.containsKey('coverage') ||
      data.containsKey('distance_selection_policy') ||
      data.containsKey('raw_gps_fix_count') ||
      data.containsKey('scientific_result_version');
  return modern(metadata) ||
      (summary is Map) ||
      (audit is Map && modern(audit)) ||
      ScientificResultMetadata.hasFinalServerVerdict(metadata);
}

final workoutRoutePresentationProvider =
    FutureProvider.family<WorkoutRoutePresentation, String>((ref, id) async {
      final workout = await ref.watch(workoutProvider(id).future);

      // Raw GPS fallback is not public: a rejected detail lookup must not
      // disclose another account's retained local GPS history.
      if (workout == null) {
        return const WorkoutRoutePresentation(
          routePoints: [],
          routeSegments: [],
          source: 'none',
          matchStatus: 'not_found',
        );
      }

      final fromSession = WorkoutRoutePresentation.fromWorkout(workout);
      if (fromSession.routePoints.isNotEmpty ||
          hasCanonicalRouteContract(workout)) {
        return fromSession;
      }

      final points = (await LocalDB.getPointsForSession(id))
          .where((point) => point.deviceSource != 'indoor_synthetic_route')
          .toList(growable: false);
      final rawRoute = points
          .map((point) => LatLng(point.latitude, point.longitude))
          .toList(growable: false);

      final rawSegments = <List<LatLng>>[];
      if (points.isNotEmpty) {
        var currentSegment = <LatLng>[
          LatLng(points.first.latitude, points.first.longitude),
        ];
        for (var i = 1; i < points.length; i++) {
          final dtSec =
              points[i].timestamp
                  .difference(points[i - 1].timestamp)
                  .abs()
                  .inMilliseconds /
              1000.0;
          if (dtSec > WorkoutTrackingEngine.kStaleSignalGapThresholdSec) {
            if (currentSegment.isNotEmpty) {
              rawSegments.add(currentSegment);
            }
            currentSegment = [LatLng(points[i].latitude, points[i].longitude)];
          } else {
            currentSegment.add(LatLng(points[i].latitude, points[i].longitude));
          }
        }
        if (currentSegment.isNotEmpty) {
          rawSegments.add(currentSegment);
        }
      }

      return WorkoutRoutePresentation(
        routePoints: rawRoute,
        routeSegments: rawSegments.isNotEmpty
            ? rawSegments
            : (rawRoute.length >= 2 ? [rawRoute] : const <List<LatLng>>[]),
        source: 'raw',
        matchStatus: workout.routeMatchStatus,
        matchConfidence: workout.routeMatchConfidence,
      );
    });

@riverpod
Future<List<LatLng>> workoutRoute(WorkoutRouteRef ref, String id) async {
  final presentation = await ref.watch(
    workoutRoutePresentationProvider(id).future,
  );
  return presentation.routePoints;
}

List<List<LatLng>> _decodeRouteSegments(String raw) {
  if (raw.isEmpty || raw == '[]') return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];

    final segments = <List<LatLng>>[];
    for (final segment in decoded) {
      if (segment is! List) continue;
      final points = <LatLng>[];
      for (final point in segment) {
        if (point is! Map) continue;
        final lat = (point['lat'] as num?)?.toDouble();
        final lng = (point['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        points.add(LatLng(lat, lng));
      }
      if (points.isNotEmpty) {
        segments.add(points);
      }
    }
    return segments;
  } catch (_) {
    return const [];
  }
}

// --- Timer Logic ---

class TimerState {
  final int seconds;
  final bool isRunning;

  TimerState({required this.seconds, required this.isRunning});

  TimerState copyWith({int? seconds, bool? isRunning}) {
    return TimerState(
      seconds: seconds ?? this.seconds,
      isRunning: isRunning ?? this.isRunning,
    );
  }
}

class TimerNotifier extends StateNotifier<TimerState> {
  Timer? _timer;

  TimerNotifier() : super(TimerState(seconds: 0, isRunning: true)) {
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      state = state.copyWith(seconds: state.seconds + 1);
    });
  }

  void pause() {
    _timer?.cancel();
    state = state.copyWith(isRunning: false);
  }

  void resume() {
    state = state.copyWith(isRunning: true);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final timerProvider =
    StateNotifierProvider.autoDispose<TimerNotifier, TimerState>((ref) {
      return TimerNotifier();
    });

class TodayStats {
  final double distanceKm;
  final int durationSec;
  final int? caloriesKcal;
  final bool caloriesEstimated;
  final int steps;
  final int workoutCount;
  final bool available;
  final bool includesPartialEstimates;
  final int subOneCalorieWorkouts;
  final bool singleWorkoutLessThanOne;

  const TodayStats({
    required this.distanceKm,
    required this.durationSec,
    required this.caloriesKcal,
    bool caloriesEstimated = false,
    bool? includesPartialEstimates,
    required this.steps,
    required this.workoutCount,
    this.available = true,
    this.subOneCalorieWorkouts = 0,
    this.singleWorkoutLessThanOne = false,
  }) : includesPartialEstimates = includesPartialEstimates ?? caloriesEstimated,
       caloriesEstimated = includesPartialEstimates ?? caloriesEstimated;

  static const empty = TodayStats(
    distanceKm: 0,
    durationSec: 0,
    caloriesKcal: 0,
    steps: 0,
    workoutCount: 0,
  );
}

final todayStatsProvider = Provider<TodayStats>((ref) {
  final workouts = ref.watch(workoutListProvider).valueOrNull ?? [];
  final today = ref.watch(localDateProvider);

  List<WorkoutSession> todayCredited(FitnessCreditMetric metric) =>
      WorkoutEligibility.credited(workouts, metric: metric)
          .where((w) => DateTimeHelper.localDateOnly(w.startedAt) == today)
          .toList();

  final creditedWorkouts = todayCredited(FitnessCreditMetric.workout);

  final calories = PersonalCalories.summarize(
    workouts,
    ownerId: _calorieOwner(ref),
    startLocalDate: today,
    endLocalDate: today,
    resolveDisplay: (w) => SavedCalorieProjection.resolve(
      w,
      proof: LocalCalorieProofStore.resolveForWorkout(w),
    ),
  );
  return TodayStats(
    distanceKm: todayCredited(
      FitnessCreditMetric.distance,
    ).fold(0.0, (sum, workout) => sum + workout.distanceKm),
    durationSec: todayCredited(
      FitnessCreditMetric.duration,
    ).fold(0, (sum, workout) => sum + workout.durationSec),
    caloriesKcal: calories.totalKcal,
    caloriesEstimated: calories.includesPartialEstimates,
    available: calories.available,
    includesPartialEstimates: calories.includesPartialEstimates,
    subOneCalorieWorkouts: calories.subOneCalorieWorkouts,
    singleWorkoutLessThanOne: calories.singleWorkoutLessThanOne,
    steps: todayCredited(
      FitnessCreditMetric.steps,
    ).fold(0, (sum, workout) => sum + workout.steps),
    workoutCount: creditedWorkouts.length,
  );
});

String _calorieOwner(Ref ref) {
  try {
    return ref.watch(currentUserIdProvider) ?? '';
  } catch (_) {
    return '';
  }
}

/// Interrupted checkpoint recovery is explicit, not an automatic final upload.
/// Keep recoverable progress regardless of age; never offer an active recording.
final recoverableInterruptedSessionProvider =
    FutureProvider.autoDispose<WorkoutSession?>((ref) async {
      final user = ref.watch(currentUserIdProvider);
      if (user == null) return null;

      try {
        final unsynced = await LocalDB.getUnsyncedWorkoutsForUser(user);
        if (unsynced.isEmpty) return null;

        unsynced.sort((a, b) => b.endedAt.compareTo(a.endedAt));
        for (final workout in unsynced) {
          if (workout.userId != user ||
              LocalDB.isRecordingActive(workout.sessionId)) {
            continue;
          }
          if (LocalDB.isRecordingCheckpoint(workout)) {
            return workout.toEntity();
          }
        }
      } catch (e) {
        debugPrint(
          '[Recovery] recoverableInterruptedSessionProvider error: $e',
        );
      }
      return null;
    });
