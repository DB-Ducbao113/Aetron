import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _selectedOwnerProvider = StateProvider<String>((ref) => 'qa-only-owner');
final _tokenRefreshEpochProvider = StateProvider<int>((ref) => 0);

/// A deliberately isolated repository: each fetch is completed manually so
/// stale network replies can arrive after newer requests in a fixed order.
/// No production, emulator, account, database or Supabase fixture is used.
class _OrderedRepository implements WorkoutRepository {
  @override
  Future<FieldMetadataResult> readEligibleFieldMetadata({
    required OperationStamp stamp,
    required String featureOwner,
    required String workoutId,
  }) async => const FieldMetadataResult(FieldMetadataState.unavailable);

  final fetches = <Completer<List<WorkoutSession>>>[];
  final cacheWrites = <List<String>>[];
  final cacheWriteStarts = <List<String>>[];
  final localReads = <String>[];
  final localByOwner = <String, List<WorkoutSession>>{};
  final deletionOwners = <String?>[];
  final deleteAllOwners = <String>[];
  final localSaveOwners = <String?>[];
  bool failRemoteSave = false;
  final localSyncedFlags = <bool>[];
  String? Function()? currentOwner;
  String? blockedCacheSessionId;
  Completer<void>? cacheWriteGate;
  Completer<void>? deleteGate;

  @override
  Future<List<WorkoutSession>> fetchSessionsRemote(String userId) {
    final response = Completer<List<WorkoutSession>>();
    fetches.add(response);
    return response.future;
  }

  @override
  Future<List<WorkoutSession>> getSessionsLocal(String userId) async {
    localReads.add(userId);
    return List.of(localByOwner[userId] ?? []);
  }

  @override
  Future<void> replaceLocalCache(
    String userId,
    List<WorkoutSession> sessions,
  ) async {
    final ids = [for (final s in sessions) s.id];
    cacheWriteStarts.add(ids);
    if (ids.contains(blockedCacheSessionId)) await cacheWriteGate?.future;
    cacheWrites.add(ids);
    localByOwner[userId] = List.of(sessions);
  }

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    localSaveOwners.add(currentOwner?.call());
    localSyncedFlags.add(isSynced);
    final owned = localByOwner.putIfAbsent(session.userId, () => []);
    owned.removeWhere((s) => s.id == session.id);
    owned.add(session);
  }

  @override
  Future<void> syncPendingData() async {}

  @override
  Future<void> syncFromCloud() async {}

  @override
  Future<bool> syncRouteMatchResult(String sessionId) async => true;

  @override
  Future<void> saveSessionRemote(WorkoutSession session) async {
    if (failRemoteSave) throw StateError('Simulated offline upload failure');
  }

  @override
  Future<WorkoutSession?> getSessionById(String sessionId) async => null;

  @override
  Future<List<WorkoutSession>> getSessionsByType(String activityType) async =>
      [];

  @override
  Future<void> deleteSession(String sessionId) async {
    deletionOwners.add(currentOwner?.call());
    await deleteGate?.future;
    for (final sessions in localByOwner.values) {
      sessions.removeWhere((s) => s.id == sessionId);
    }
  }

  @override
  Future<void> deleteAllSessions(String userId) async {
    deleteAllOwners.add(userId);
    localByOwner[userId] = [];
  }
}

WorkoutSession _workout(String id, {String owner = 'qa-only-owner'}) {
  final at = DateTime.utc(2026, 12, 7, 10);
  return WorkoutSession(
    id: id,
    userId: owner,
    activityType: 'walking',
    startedAt: at,
    endedAt: at.add(const Duration(minutes: 10)),
    createdAt: at,
    durationSec: 600,
    distanceKm: 1.2,
    steps: 1120,
    avgSpeedKmh: 7.2,
    caloriesKcal: 60,
    mode: 'outdoor',
  );
}

Future<void> _drain() async {
  await pumpEventQueue(times: 10);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'unavailable raw custody preserves history but withholds credit',
    () async {
      final repo = _OrderedRepository();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);
      await container.read(workoutListProvider.future);
      await _drain();
      final verified = _workout('verified').copyWith(
        routeMatchMetricsJson:
            '{"achievement_eligibility":{"version":1,"authority":"server","status":"valid","evidence":{"credit_contract":{"version":1,"distance":true,"duration":true,"steps":true,"calories":false,"workout":true,"personal_records":true,"distance_km":1.2,"duration_sec":600,"steps_count":1120,"calories_kcal":null}}}}',
      );
      expect(WorkoutEligibility.countsTowardFitness(verified), isTrue);
      // This isolated repository does not open Isar. The raw custody query
      // therefore cannot certify that there is no pending local evidence.
      final delivered = Completer<WorkoutSession>();
      final observation = container.listen(workoutListProvider, (_, next) {
        final sessions = next.valueOrNull;
        if (sessions == null || delivered.isCompleted) return;
        for (final session in sessions) {
          if (session.id == verified.id) {
            delivered.complete(session);
            break;
          }
        }
      });
      addTearDown(observation.close);
      repo.fetches.single.complete([verified]);
      final displayed = await delivered.future.timeout(
        const Duration(seconds: 5),
      );
      expect(displayed.id, verified.id);
      expect(displayed.distanceKm, verified.distanceKm);
      expect(
        WorkoutEligibility.status(displayed),
        WorkoutEligibilityStatus.pending,
      );
      expect(WorkoutEligibility.countsTowardFitness(displayed), isFalse);
    },
  );

  test(
    'a late initial background fetch must not undo a newer refresh',
    () async {
      final repo = _OrderedRepository();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      expect(await container.read(workoutListProvider.future), isEmpty);
      await _drain();
      expect(repo.fetches, hasLength(1));

      final newerRefresh = container
          .read(workoutListProvider.notifier)
          .refresh();
      await _drain();
      expect(repo.fetches, hasLength(2));

      repo.fetches[1].complete([_workout('fresh')]);
      await newerRefresh;
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['fresh'],
      );

      repo.fetches[0].complete([_workout('stale')]);
      await _drain();
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['fresh'],
        reason:
            'An older network snapshot cannot replace a later refresh result',
      );
      expect(repo.cacheWrites.last, ['fresh']);
    },
  );

  test(
    'overlapping refreshes apply the latest start, not the latest finish',
    () async {
      final repo = _OrderedRepository();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([]);
      await _drain();

      final notifier = container.read(workoutListProvider.notifier);
      final firstRefresh = notifier.refresh();
      await _drain();
      expect(repo.fetches, hasLength(2));
      final secondRefresh = notifier.refresh();
      await _drain();
      expect(repo.fetches, hasLength(3));

      repo.fetches[2].complete([_workout('fresh-2')]);
      await secondRefresh;
      repo.fetches[1].complete([_workout('stale-1')]);
      await firstRefresh;
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['fresh-2'],
        reason: 'A slower earlier refresh must never revert the list or cache',
      );
      expect(repo.cacheWrites.last, ['fresh-2']);
    },
  );

  test(
    'failed A refresh after switching to B cannot display A pending data',
    () async {
      final repo = _OrderedRepository();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith(
            (ref) => ref.watch(_selectedOwnerProvider),
          ),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([]);
      await _drain();

      final notifier = container.read(workoutListProvider.notifier);
      notifier.insertLocalSession(_workout('pending-a'));
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['pending-a'],
      );

      final staleRefresh = notifier.refresh();
      await _drain();
      expect(repo.fetches, hasLength(2));

      container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
      await container.read(workoutListProvider.future);
      await _drain();
      expect(repo.fetches, hasLength(3));
      repo.fetches[2].complete([_workout('only-b', owner: 'other-owner')]);
      await _drain();
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['only-b'],
      );

      final aLocalReadsBefore = repo.localReads
          .where((user) => user == 'qa-only-owner')
          .length;
      // The real repository rejects an A fetch when the authenticated owner
      // changes. The old catch path could merge A pending data into B state.
      repo.fetches[1].completeError(StateError('owner changed'));
      await staleRefresh;
      await _drain();
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['only-b'],
        reason: 'B must never see A optimistic workouts after A request fails',
      );
      expect(
        repo.localReads.where((user) => user == 'qa-only-owner').length,
        aLocalReadsBefore,
        reason: 'Stale A failure cannot trigger a new A local read under B',
      );
    },
  );

  test(
    'slow old cache write cannot persist after a newer remote refresh',
    () async {
      final repo = _OrderedRepository()
        ..blockedCacheSessionId = 'old-cache'
        ..cacheWriteGate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([_workout('old-cache')]);
      await _drain();
      expect(repo.cacheWriteStarts, [
        ['old-cache'],
      ]);
      expect(repo.cacheWrites, isEmpty);

      final latestRefresh = container
          .read(workoutListProvider.notifier)
          .refresh();
      await _drain();
      expect(repo.fetches, hasLength(2));
      repo.fetches[1].complete([_workout('fresh-cache')]);
      await _drain();

      // Once a replaceLocalCache has entered Isar it cannot be cancelled.
      // A newer refresh must wait behind it and commit *after* it, not before.
      repo.cacheWriteGate!.complete();
      await latestRefresh;
      await _drain();
      expect(repo.cacheWrites, [
        ['old-cache'],
        ['fresh-cache'],
      ]);
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['fresh-cache'],
      );
    },
  );

  test(
    'completed delete cannot be undone by an older in-flight cache write',
    () async {
      final repo = _OrderedRepository()
        ..blockedCacheSessionId = 'deleted-session'
        ..cacheWriteGate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([_workout('deleted-session')]);
      await _drain();
      expect(repo.cacheWriteStarts, [
        ['deleted-session'],
      ]);
      expect(repo.localByOwner['qa-only-owner'], isNull);

      final deletion = container
          .read(workoutListProvider.notifier)
          .deleteWorkout('deleted-session');
      await _drain();
      // The previously-started cache replacement cannot be stopped; ensure
      // delete runs after that old write rather than being overwritten by it.
      repo.cacheWriteGate!.complete();
      await deletion;
      await _drain();
      expect(
        repo.localByOwner['qa-only-owner'],
        isEmpty,
        reason: 'Deleted workout cannot reappear from a late cached snapshot',
      );
    },
  );

  test('delete-all commits after old cache replacement, not before', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-all'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-all')]);
    await _drain();
    expect(repo.cacheWriteStarts, [
      ['old-all'],
    ]);

    final deleteAll = container
        .read(workoutListProvider.notifier)
        .deleteAllWorkouts();
    await _drain();
    repo.cacheWriteGate!.complete();
    await deleteAll;
    await _drain();
    expect(repo.localByOwner['qa-only-owner'], isEmpty);
  });

  test('saved session survives an earlier delayed cache replacement', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'prior-cloud'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('prior-cloud')]);
    await _drain();
    expect(repo.cacheWriteStarts, [
      ['prior-cloud'],
    ]);

    final save = container
        .read(workoutListProvider.notifier)
        .saveSession(_workout('just-saved'));
    await _drain();
    repo.cacheWriteGate!.complete();
    await save;
    await _drain();
    expect(
      repo.localByOwner['qa-only-owner']!.map((s) => s.id),
      contains('just-saved'),
      reason: 'The old cloud snapshot cannot erase a newly finalized session',
    );
  });

  test(
    'refresh begun during pending delete cannot replay deleted rows',
    () async {
      final repo = _OrderedRepository()..deleteGate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([]);
      await _drain();
      repo.localByOwner['qa-only-owner'] = [_workout('delete-in-flight')];

      final notifier = container.read(workoutListProvider.notifier);
      final pendingDelete = notifier.deleteWorkout('delete-in-flight');
      await _drain();
      final racingRefresh = notifier.refresh();
      await _drain();
      expect(repo.fetches, hasLength(2));
      repo.fetches[1].complete([_workout('delete-in-flight')]);
      await _drain();

      repo.deleteGate!.complete();
      await pendingDelete;
      await racingRefresh;
      await _drain();
      expect(
        repo.localByOwner['qa-only-owner'],
        isEmpty,
        reason: 'A refresh captured while delete was pending cannot replay it',
      );
    },
  );

  test(
    'completed A delete cannot invalidate a pending B owner refresh',
    () async {
      final repo = _OrderedRepository()..deleteGate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith(
            (ref) => ref.watch(_selectedOwnerProvider),
          ),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);

      await container.read(workoutListProvider.future);
      await _drain();
      repo.fetches[0].complete([]);
      await _drain();

      final pendingDelete = container
          .read(workoutListProvider.notifier)
          .deleteWorkout('a-old');
      await _drain();
      container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
      await container.read(workoutListProvider.future);
      await _drain();
      expect(repo.fetches, hasLength(2));

      // A operation completion cannot cancel B's unfinished background fetch or
      // invalidate B's already-built provider and force an unrelated reload.
      repo.deleteGate!.complete();
      await pendingDelete;
      repo.fetches[1].complete([_workout('b-fresh', owner: 'other-owner')]);
      await _drain();
      expect(
        container.read(workoutListProvider).requireValue.map((s) => s.id),
        ['b-fresh'],
      );
      expect(repo.fetches, hasLength(2));
    },
  );

  test('queued A delete must not execute as B after owner switch', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);

    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();
    expect(repo.cacheWriteStarts, [
      ['old-cache'],
    ]);
    final staleDelete = container
        .read(workoutListProvider.notifier)
        .deleteWorkout('shared-id');
    repo.localByOwner['other-owner'] = [
      _workout('shared-id', owner: 'other-owner'),
    ];
    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    await _drain();
    final notifier = container.read(workoutListProvider.notifier);
    notifier.insertLocalSession(_workout('shared-id', owner: 'other-owner'));

    final cancelled = expectLater(staleDelete, throwsStateError);
    repo.cacheWriteGate!.complete();
    await cancelled;
    await _drain();
    expect(
      repo.deletionOwners,
      isEmpty,
      reason: 'A queued delete cannot resolve a B-owned repository call',
    );
    expect(repo.localByOwner['other-owner']!.map((s) => s.id), ['shared-id']);
    expect(
      container.read(workoutListProvider).requireValue.map((s) => s.id),
      contains('shared-id'),
      reason: 'A pending delete cannot clear B optimistic entries',
    );
  });

  test('queued A delete must not execute after A to B to A', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();

    final staleDelete = container
        .read(workoutListProvider.notifier)
        .deleteWorkout('do-not-delete');
    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    container.read(_selectedOwnerProvider.notifier).state = 'qa-only-owner';
    await container.read(workoutListProvider.future);

    final cancelled = expectLater(staleDelete, throwsStateError);
    repo.cacheWriteGate!.complete();
    await cancelled;
    expect(
      repo.deletionOwners,
      isEmpty,
      reason: 'Reauthenticated A is a distinct session lifecycle',
    );
  });

  test('same-owner token refresh does not cancel queued deletion', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) {
          ref.watch(_tokenRefreshEpochProvider);
          return ref.watch(_selectedOwnerProvider);
        }),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();

    final deletion = container
        .read(workoutListProvider.notifier)
        .deleteWorkout('same-owner');
    container.read(_tokenRefreshEpochProvider.notifier).state++;
    await container.read(workoutListProvider.future);
    repo.cacheWriteGate!.complete();
    await deletion;
    expect(repo.deletionOwners, ['qa-only-owner']);
  });

  test('committed A deletion cannot discard B optimistic session', () async {
    final repo = _OrderedRepository()..deleteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([]);
    await _drain();
    final notifier = container.read(workoutListProvider.notifier);
    notifier.insertLocalSession(_workout('same-id'));
    final deletion = notifier.deleteWorkout('same-id');
    await _drain();
    expect(repo.deletionOwners, ['qa-only-owner']);

    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    container
        .read(workoutListProvider.notifier)
        .insertLocalSession(_workout('same-id', owner: 'other-owner'));
    repo.deleteGate!.complete();
    await deletion;
    expect(
      container.read(workoutListProvider).requireValue.map((s) => s.id),
      contains('same-id'),
      reason: 'A deletion may clean A optimistic data only',
    );
  });

  test('queued A delete-all is cancelled after A to B to A', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();
    final deleteAll = container
        .read(workoutListProvider.notifier)
        .deleteAllWorkouts();
    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    container.read(_selectedOwnerProvider.notifier).state = 'qa-only-owner';
    await container.read(workoutListProvider.future);
    final cancelled = expectLater(deleteAll, throwsStateError);
    repo.cacheWriteGate!.complete();
    await cancelled;
    expect(repo.deleteAllOwners, isEmpty);
  });

  test('queued A save cannot commit after A to B to A', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();
    final save = container
        .read(workoutListProvider.notifier)
        .saveSession(_workout('save-in-old-session'));
    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    container.read(_selectedOwnerProvider.notifier).state = 'qa-only-owner';
    await container.read(workoutListProvider.future);
    repo.cacheWriteGate!.complete();
    await expectLater(save, throwsStateError);
    expect(repo.localSaveOwners, isEmpty);
  });

  test('old A remote response cannot win after A to B to A', () async {
    final repo = _OrderedRepository();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(
          (ref) => ref.watch(_selectedOwnerProvider),
        ),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    expect(repo.fetches, hasLength(1));

    container.read(_selectedOwnerProvider.notifier).state = 'other-owner';
    await container.read(workoutListProvider.future);
    await _drain();
    expect(repo.fetches, hasLength(2));
    container.read(_selectedOwnerProvider.notifier).state = 'qa-only-owner';
    await container.read(workoutListProvider.future);
    await _drain();
    expect(repo.fetches, hasLength(3));

    repo.fetches[2].complete([_workout('current-a')]);
    await _drain();
    repo.fetches[0].complete([_workout('stale-before-b')]);
    repo.fetches[1].complete([_workout('stale-b', owner: 'other-owner')]);
    await _drain();
    expect(container.read(workoutListProvider).requireValue.map((s) => s.id), [
      'current-a',
    ]);
    expect(repo.localByOwner['qa-only-owner']!.map((s) => s.id), ['current-a']);
    expect(
      repo.localByOwner['other-owner'],
      isNull,
      reason: 'Stale B response cannot cache after returning to A',
    );
  });

  test('same-owner token refresh permits queued finalized save', () async {
    final repo = _OrderedRepository()
      ..blockedCacheSessionId = 'old-cache'
      ..cacheWriteGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) {
          ref.watch(_tokenRefreshEpochProvider);
          return ref.watch(_selectedOwnerProvider);
        }),
        workoutRepositoryProvider.overrideWithValue(repo),
      ],
    );
    repo.currentOwner = () => container.read(currentUserIdProvider);
    addTearDown(container.dispose);
    final keepAlive = container.listen(workoutListProvider, (_, _) {});
    addTearDown(keepAlive.close);
    await container.read(workoutListProvider.future);
    await _drain();
    repo.fetches[0].complete([_workout('old-cache')]);
    await _drain();

    final save = container
        .read(workoutListProvider.notifier)
        .saveSession(_workout('saved-after-token-renewal'));
    container.read(_tokenRefreshEpochProvider.notifier).state++;
    await container.read(workoutListProvider.future);
    repo.cacheWriteGate!.complete();
    await save;
    // The local-first save writes once before upload and once to acknowledge
    // successful synchronization, under the same authenticated owner.
    expect(repo.localSaveOwners, ['qa-only-owner', 'qa-only-owner']);
    expect(repo.localSyncedFlags, [false, true]);
    expect(
      repo.localByOwner['qa-only-owner']!.map((s) => s.id),
      contains('saved-after-token-renewal'),
    );
  });

  test(
    'failed remote upload keeps the finalized workout in local history',
    () async {
      final repo = _OrderedRepository()..failRemoteSave = true;
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'qa-only-owner'),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(workoutListProvider, (_, _) {});
      addTearDown(keepAlive.close);
      await container.read(workoutListProvider.future);

      await container
          .read(workoutListProvider.notifier)
          .saveSession(_workout('saved-while-offline'));

      expect(repo.localSyncedFlags, [false]);
      expect(
        repo.localByOwner['qa-only-owner']!.map((s) => s.id),
        contains('saved-while-offline'),
      );
      expect(repo.localByOwner['qa-only-owner']!.single.distanceKm, 1.2);
    },
  );
}
