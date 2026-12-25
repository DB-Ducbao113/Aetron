// Secure-outcome regression suite derived from independent Unit 1 review
// findings F-U1R-01..05 (P1, P2, P3, P5) plus positive controls (P4, P6, P7).
// Preserves frozen QA/compatibility/sidecar suites untouched.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/raw_session_custody_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:isar/isar.dart';

import 'helpers/native_isar_library.dart';
import 'support/custody_repro_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('r2-subprocess-cold-timeout-before-init', () async {
    final dirPath = Platform.environment['U1_REG_COLD_TIMEOUT_DIR'];
    if (dirPath == null) return;
    final temp = Directory(dirPath);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kPathProviderChannel, (_) async => temp.path);
    expect(LocalDB.isInitialized, isFalse);

    final client = FakeSupabaseClient(
      MockClient((req) async {
        if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
        throw TimeoutException('synthetic cold-start RPC timeout');
      }),
      initialUserId: kOwnerA,
    );
    final sessionA = syntheticSession(kOwnerA);
    final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
    final lane = SharedOwnerDomainLane(sampler);
    final profiles = TestProfileLocalBundle();
    await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
    final repo = UserProfileRepositoryImpl(
      profiles.dataSource,
      UserProfileRemoteDataSource(client),
      sampler: sampler,
      lane: lane,
    );

    await expectLater(
      repo.deleteAccount(kOwnerA),
      throwsA(isA<TimeoutException>()),
    );

    final fenceDir = Directory(
      '${temp.path}/${RawSessionCustodyStore.deleteFenceDirectoryName}',
    );
    expect(
      fenceDir.existsSync() && fenceDir.listSync().isNotEmpty,
      isTrue,
      reason: 'cold-start post-RPC timeout must persist a durable delete fence',
    );
    expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
    expect(client.fakeAuth.signOuts, 0);

    await initializeBundledIsar();
    final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
    coordinator.bufferRawGpsPoint(
      syntheticPosition(kBaseUtc),
      workoutId: kSessionA,
    );
    var writeBlocked = false;
    try {
      await coordinator.drainLocalWrites();
    } on StateError {
      writeBlocked = true;
    }
    final points = await LocalDB.getPointsForSession(kSessionA);
    coordinator.dispose();
    client.dispose();
    await Isar.getInstance()?.close();

    expect(writeBlocked, isTrue, reason: 'fenced owner A raw write must fail');
    expect(points, isEmpty, reason: 'no raw GPS may persist for fenced A');
  });

  test('r2-subprocess-cold-local-delete-fail-before-init', () async {
    final dirPath = Platform.environment['U1_REG_COLD_LOCAL_FAIL_DIR'];
    if (dirPath == null) return;
    final temp = Directory(dirPath);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kPathProviderChannel, (_) async => temp.path);
    expect(LocalDB.isInitialized, isFalse);

    final client = FakeSupabaseClient(
      MockClient(
        (req) async =>
            jsonResponse(req, req.url.path.contains('/storage/') ? [] : null),
      ),
      initialUserId: kOwnerA,
    );
    final sessionA = syntheticSession(kOwnerA);
    final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
    final lane = SharedOwnerDomainLane(sampler);
    final profiles = TestProfileLocalBundle()..db.failDelete = true;
    await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
    final repo = UserProfileRepositoryImpl(
      profiles.dataSource,
      UserProfileRemoteDataSource(client),
      sampler: sampler,
      lane: lane,
    );

    await expectLater(
      repo.deleteAccount(kOwnerA),
      throwsA(isA<ProfileCustodyException>()),
    );
    expect(client.fakeAuth.signOuts, 0);

    final fenceDir = Directory(
      '${temp.path}/${RawSessionCustodyStore.deleteFenceDirectoryName}',
    );
    expect(
      fenceDir.existsSync() && fenceDir.listSync().isNotEmpty,
      isTrue,
      reason: 'cold-start failed local cleanup must keep durable delete fence',
    );

    await initializeBundledIsar();
    final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
    coordinator.bufferRawGpsPoint(
      syntheticPosition(kBaseUtc),
      workoutId: kSessionA,
    );
    await expectLater(coordinator.drainLocalWrites(), throwsStateError);
    expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    coordinator.dispose();
    client.dispose();
    await Isar.getInstance()?.close();
  });

  test('r2-subprocess-cold-unavailable-storage-no-remote', () async {
    if (Platform.environment['U1_REG_COLD_NO_STORAGE'] != '1') return;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          kPathProviderChannel,
          (_) async => throw StateError('synthetic storage unavailable'),
        );
    expect(LocalDB.isInitialized, isFalse);

    final remoteRequests = <String>[];
    final client = FakeSupabaseClient(
      MockClient((req) async {
        remoteRequests.add('${req.method} ${req.url.path}');
        return jsonResponse(req, []);
      }),
      initialUserId: kOwnerA,
    );
    final sessionA = syntheticSession(kOwnerA);
    final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
    final lane = SharedOwnerDomainLane(sampler);
    final profiles = TestProfileLocalBundle();
    await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
    final repo = UserProfileRepositoryImpl(
      profiles.dataSource,
      UserProfileRemoteDataSource(client),
      sampler: sampler,
      lane: lane,
    );

    await expectLater(repo.deleteAccount(kOwnerA), throwsA(anything));
    expect(
      remoteRequests,
      isEmpty,
      reason: 'must fail closed before remote effects if fence cannot be stored',
    );
    expect(client.fakeAuth.signOuts, 0);
    client.dispose();
  });

  test(
    'F-U1R-03 (P1): unproven delayed direct pre-delete GPS and step callbacks stay rejected after deleted-ID reuse',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p1-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final oldGpsStarted = Completer<void>();
      final oldStepStarted = Completer<void>();
      final releaseOld = Completer<void>();
      final oldCoord = makeCoordinator(
        currentUserId: () => kOwnerA,
        persistGps: (point) async {
          oldGpsStarted.complete();
          await releaseOld.future;
          await LocalDB.saveRawGpsPoint(point);
        },
        persistStep: (interval) async {
          oldStepStarted.complete();
          await releaseOld.future;
          await LocalDB.saveRawStepInterval(interval);
        },
      );
      addTearDown(oldCoord.dispose);
      oldCoord.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      oldCoord.bufferRawStepInterval(
        7,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 5)),
        workoutId: kSessionA,
      );
      await Future.wait([oldGpsStarted.future, oldStepStarted.future]);

      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);

      // Fresh post-delete coordinator reuses kSessionA with bound owner + gen.
      final freshCoord = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(freshCoord.dispose);
      final freshTs = kBaseUtc.add(const Duration(seconds: 60));
      final freshTs2 = kBaseUtc.add(const Duration(seconds: 65));
      freshCoord.bufferRawGpsPoint(
        syntheticPosition(freshTs),
        workoutId: kSessionA,
      );
      freshCoord.bufferRawStepInterval(
        11,
        startedAt: freshTs,
        observationTime: freshTs2,
        workoutId: kSessionA,
      );
      await freshCoord.drainLocalWrites();

      // Second fresh write on the reused session must also succeed.
      freshCoord.bufferRawGpsPoint(
        syntheticPosition(freshTs2),
        workoutId: kSessionA,
      );
      await freshCoord.drainLocalWrites();

      // Delayed pre-delete unproven callbacks (ownerId=null, deleteGen=null).
      releaseOld.complete();
      await expectLater(oldCoord.drainLocalWrites(), throwsStateError);

      // Stale generation write must also remain rejected.
      await expectLater(
        LocalDB.saveRawGpsPoint(
          syntheticGpsPoint(kSessionA, kBaseUtc.add(const Duration(seconds: 2))),
          ownerId: kOwnerA,
          deleteGeneration: 0,
        ),
        throwsStateError,
      );

      final pts = await LocalDB.getPointsForSession(kSessionA);
      expect(pts.map((p) => p.timestamp).toList(), [freshTs, freshTs2]);
      final steps = await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA);
      expect(steps, hasLength(1));
      expect(steps.single.stepsCount, 11);
    },
  );

  test(
    'F-U1R-01 (P2): cold-start deleteAccount before LocalDB.init preserves durable fence on timeout',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p2-timeout-');
      addTearDown(() => closeAndCleanTemp(temp));
      final res = await Process.run(
        'flutter',
        [
          'test',
          '--no-pub',
          '--concurrency=1',
          'test/unit1_review_regressions_test.dart',
          '--plain-name',
          'r2-subprocess-cold-timeout-before-init',
        ],
        environment: {
          ...Platform.environment,
          'U1_REG_COLD_TIMEOUT_DIR': temp.path,
        },
      );
      expect(res.exitCode, 0, reason: '${res.stdout}\n${res.stderr}');
    },
  );

  test(
    'F-U1R-01: cold-start deleteAccount before LocalDB.init preserves durable fence on failed local cleanup',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p2-local-');
      addTearDown(() => closeAndCleanTemp(temp));
      final res = await Process.run(
        'flutter',
        [
          'test',
          '--no-pub',
          '--concurrency=1',
          'test/unit1_review_regressions_test.dart',
          '--plain-name',
          'r2-subprocess-cold-local-delete-fail-before-init',
        ],
        environment: {
          ...Platform.environment,
          'U1_REG_COLD_LOCAL_FAIL_DIR': temp.path,
        },
      );
      expect(res.exitCode, 0, reason: '${res.stdout}\n${res.stderr}');
    },
  );

  test(
    'F-U1R-01: cold-start deleteAccount fails closed with zero remote effects when storage path is unavailable',
    () async {
      final res = await Process.run(
        'flutter',
        [
          'test',
          '--no-pub',
          '--concurrency=1',
          'test/unit1_review_regressions_test.dart',
          '--plain-name',
          'r2-subprocess-cold-unavailable-storage-no-remote',
        ],
        environment: {
          ...Platform.environment,
          'U1_REG_COLD_NO_STORAGE': '1',
        },
      );
      expect(res.exitCode, 0, reason: '${res.stdout}\n${res.stderr}');
    },
  );

  test(
    'F-U1R-02 (P3): concurrent pre-avatar mismatch abort preserves active in-flight delete fences, generation, stamp, and B isolation',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p3-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      final bMarker = await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      final bBefore = await bMarker.readAsBytes();

      final rpcEntered = Completer<void>();
      final releaseRpc = Completer<void>();
      var rpcCount = 0;
      final sessionA = syntheticSession(kOwnerA);
      final sessionB = syntheticSession(kOwnerB);
      final sampler = LiveDataViewSampler(
        () => rpcEntered.isCompleted ? sessionA : sessionA,
        () => kOwnerA,
      );
      final bSampler = LiveDataViewSampler(() => sessionB, () => kOwnerB);
      final lane = SharedOwnerDomainLane(sampler);
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
          if (req.url.path.endsWith('/rpc/delete_user_account')) {
            rpcCount++;
            if (!rpcEntered.isCompleted) rpcEntered.complete();
            await releaseRpc.future;
            return jsonResponse(req, null);
          }
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final delete1 = repo.deleteAccount(kOwnerA);
      await rpcEntered.future;
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.workouts), isTrue);

      // Concurrent delete #2 hits PreDeleteOwnerMismatchError before avatar.
      client.fakeAuth.userId = kOwnerB;
      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<PreDeleteOwnerMismatchError>()),
      );

      // Active attempt #1's fences MUST remain intact across raw & all domains.
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.workouts), isTrue);
      final newRead = lane.beginRead(
        sampler.sample(kOwnerA)!,
        RefreshDomain.workouts,
      );
      expect(lane.accepts(newRead, kOwnerA), isFalse);

      // Raw GPS write for A during in-flight RPC must remain blocked.
      await expectLater(
        LocalDB.saveRawGpsPoint(
          syntheticGpsPoint(kSessionA, kBaseUtc),
          ownerId: kOwnerA,
        ),
        throwsStateError,
      );

      // B remains completely isolated and writable/readable.
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerB), isFalse);
      expect(bSampler.sample(kOwnerB), isNotNull);

      // Restore auth to A and let #1 finish cleanly (no spurious error).
      client.fakeAuth.userId = kOwnerA;
      releaseRpc.complete();
      await delete1;
      expect(rpcCount, 1);
      expect(client.fakeAuth.signOuts, 1);
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isFalse);
      expect(await profiles.dataSource.readDurableProfile(kOwnerB), isNotNull);
      expect(await bMarker.readAsBytes(), bBefore);
    },
  );

  test(
    'F-U1R-02: overlapping same-owner delete attempt does not duplicate RPC or release active fence',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p3-same-owner-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final rpcEntered = Completer<void>();
      final releaseRpc = Completer<void>();
      var rpcCount = 0;
      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
      final lane = SharedOwnerDomainLane(sampler);
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
          if (req.url.path.endsWith('/rpc/delete_user_account')) {
            rpcCount++;
            if (!rpcEntered.isCompleted) rpcEntered.complete();
            await releaseRpc.future;
            return jsonResponse(req, null);
          }
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final delete1 = repo.deleteAccount(kOwnerA);
      await rpcEntered.future;

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<ProfileCustodyException>()),
      );
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
      expect(rpcCount, 1);

      releaseRpc.complete();
      await delete1;
      expect(rpcCount, 1);
      expect(client.fakeAuth.signOuts, 1);
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isFalse);
    },
  );

  test(
    'F-U1R-04 (P5): dangling symlinked and non-directory custody roots fail closed without touching external targets',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p5-');
      addTearDown(() => closeAndCleanTemp(temp));
      final outside = await createCustodyTempDir('aetron-u1r-p5-outside-');
      addTearDown(() => closeAndCleanTemp(outside));
      final outsideSentinel = File('${outside.path}/other-owner.json');
      await outsideSentinel.writeAsString('{"sentinel":true}');
      final outsideBefore = await outsideSentinel.readAsBytes();

      final missingMarkersTarget = '${temp.path}/does-not-exist-markers';
      final missingFencesTarget = '${temp.path}/does-not-exist-fences';
      await Link('${temp.path}/${RawSessionCustodyStore.markerDirectoryName}')
          .create(missingMarkersTarget);
      await Link(
        '${temp.path}/${RawSessionCustodyStore.deleteFenceDirectoryName}',
      ).create(missingFencesTarget);

      await expectLater(
        RawSessionCustodyStore.scanMarkers(temp.path),
        throwsA(isA<RawCustodyFormatException>()),
      );
      expect(
        RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA),
        isTrue,
        reason: 'dangling delete-fence symlink root must fail closed',
      );
      expect(Directory(missingMarkersTarget).existsSync(), isFalse);
      expect(Directory(missingFencesTarget).existsSync(), isFalse);
      expect(await outsideSentinel.readAsBytes(), outsideBefore);

      // Non-directory regular files as roots also fail closed.
      final tempFileRoot = await createCustodyTempDir('aetron-u1r-p5-file-');
      addTearDown(() => closeAndCleanTemp(tempFileRoot));
      await File(
        '${tempFileRoot.path}/${RawSessionCustodyStore.markerDirectoryName}',
      ).writeAsString('not a dir');
      await File(
        '${tempFileRoot.path}/${RawSessionCustodyStore.deleteFenceDirectoryName}',
      ).writeAsString('not a dir');

      await expectLater(
        RawSessionCustodyStore.scanMarkers(tempFileRoot.path),
        throwsA(isA<RawCustodyFormatException>()),
      );
      expect(
        RawSessionCustodyStore.isOwnerFenced(tempFileRoot.path, kOwnerA),
        isTrue,
      );
    },
  );

  test(
    'F-U1R-05: restoreMarkerBytes refuses symlink target without modifying external file',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-rollback-sym-');
      addTearDown(() => closeAndCleanTemp(temp));
      final outside = await createCustodyTempDir('aetron-u1r-rollback-out-');
      addTearDown(() => closeAndCleanTemp(outside));
      final victim = File('${outside.path}/victim.json');
      await victim.writeAsString('{"keep":true}');
      final before = await victim.readAsBytes();

      await markerDir(temp).create(recursive: true);
      await Link('${markerDir(temp).path}/$kSessionA.json').create(victim.path);

      await expectLater(
        RawSessionCustodyStore.restoreMarkerBytes(
          temp.path,
          kSessionA,
          '{"sessionId":"$kSessionA","userId":"$kOwnerA"}'.codeUnits,
        ),
        throwsA(isA<RawCustodyFormatException>()),
      );
      expect(await victim.readAsBytes(), before);
    },
  );

  test(
    'P4 control: fresh coordinator after failed delete stays blocked by durable fence across auth churn',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p4-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
          throw TimeoutException('RPC timeout');
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      var activeOwner = kOwnerA;
      var activeSession = syntheticSession(kOwnerA, accessToken: 't-a1');
      final sampler = LiveDataViewSampler(
        () => activeSession,
        () => activeOwner,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<TimeoutException>()),
      );

      activeOwner = kOwnerB;
      activeSession = syntheticSession(kOwnerB, accessToken: 't-b');
      sampler.onSdkEvent();
      activeOwner = kOwnerA;
      activeSession = syntheticSession(kOwnerA, accessToken: 't-a2');
      sampler.onSdkEvent();

      final freshA2 = makeCoordinator(currentUserId: () => activeOwner);
      addTearDown(freshA2.dispose);
      freshA2.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 20))),
        workoutId: kSessionA2,
      );
      await expectLater(freshA2.drainLocalWrites(), throwsStateError);
      expect(await LocalDB.getPointsForSession(kSessionA2), isEmpty);
    },
  );

  test(
    'P6 control: pre-delete coordinator stays blocked by deleteGeneration without observing B',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p6-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final a1 = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(a1.dispose);
      a1.bufferRawGpsPoint(syntheticPosition(kBaseUtc), workoutId: kSessionA);
      await a1.drainLocalWrites();

      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);

      final a2 = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(a2.dispose);
      a2.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 30))),
        workoutId: kSessionA,
      );
      await a2.drainLocalWrites();

      a1.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 31))),
        workoutId: kSessionA,
      );
      await expectLater(a1.drainLocalWrites(), throwsStateError);
      expect(await LocalDB.getPointsForSession(kSessionA), hasLength(1));
    },
  );

  test(
    'P7 control: getPointsForSession preserves epoch, UTC flag, null receivedAt, and ordering',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-p7-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      final t1 = DateTime.utc(2026, 12, 1, 8, 0, 1, 250);
      final r1 = DateTime.utc(2026, 12, 1, 8, 0, 2, 750);
      final t2 = DateTime.utc(2026, 12, 1, 8, 0, 5, 500);
      await LocalDB.saveRawGpsPoint(
        syntheticGpsPoint(kSessionA, t2)..receivedAt = null,
      );
      await LocalDB.saveRawGpsPoint(
        syntheticGpsPoint(kSessionA, t1)..receivedAt = r1,
      );

      final pts = await LocalDB.getPointsForSession(kSessionA);
      expect(pts, hasLength(2));
      expect(pts[0].timestamp.isUtc, isTrue);
      expect(pts[0].timestamp.microsecondsSinceEpoch, t1.microsecondsSinceEpoch);
      expect(pts[0].receivedAt!.isUtc, isTrue);
      expect(
        pts[0].receivedAt!.microsecondsSinceEpoch,
        r1.microsecondsSinceEpoch,
      );
      expect(pts[1].timestamp.isUtc, isTrue);
      expect(pts[1].timestamp.microsecondsSinceEpoch, t2.microsecondsSinceEpoch);
      expect(pts[1].receivedAt, isNull);
    },
  );

  test(
    'F-U1R-05 control: custom persistGps/persistStep callbacks still enforce LocalDB custody guard',
    () async {
      final temp = await createCustodyTempDir('aetron-u1r-custom-cb-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerB);

      var customGpsCalled = 0;
      var customStepCalled = 0;
      final coord = makeCoordinator(
        currentUserId: () => kOwnerA,
        persistGps: (_) async => customGpsCalled++,
        persistStep: (_) async => customStepCalled++,
      );
      addTearDown(coord.dispose);
      coord.bufferRawGpsPoint(syntheticPosition(kBaseUtc), workoutId: kSessionA);
      coord.bufferRawStepInterval(
        5,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 5)),
        workoutId: kSessionA,
      );
      await expectLater(coord.drainLocalWrites(), throwsStateError);
      expect(customGpsCalled, 0);
      expect(customStepCalled, 0);
    },
  );
}
