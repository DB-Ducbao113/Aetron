import 'dart:convert';
import 'dart:io';
import 'local_calorie_proof_store.dart' hide AsyncSerialQueue;
import 'package:flutter/foundation.dart';
import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_client_result_archive.dart';
import 'package:fitness_exercise_application/features/workout/data/local/raw_session_custody_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/route_match_result.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:isar/isar.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class LocalDB {
  static Isar? _isar;
  static Future<void>? _initFuture;
  static bool _terminalOpenFailure = false;
  static bool _recoveryAttempted = false;
  static final Set<String> _activeRecordingIds = {};
  static final Map<String, String> _rawSessionOwners = {};
  static final _rawWriteQueue = AsyncSerialQueue();
  static final _persistedRawOwners = Expando<Map<String, String>>();
  static final _ownerWrites = KeyedAsyncSerialQueue<String>();
  static final Map<String, int> _ownerEpochs = {};
  static final Set<String> _deletingOwners = {};
  static final Set<String> _deletedOwners = {};
  static final Map<String, int> _deletionEpochs = {};
  // Retain custody after removing disk markers, to reject late raw callbacks.
  static final Map<String, String> _purgedSessionOwners = {};

  static int ownerEpoch(String owner) => _ownerEpochs[owner] ?? 0;
  static bool isOwnerDeletionFenced(String owner) =>
      _deletingOwners.contains(owner) || _deletedOwners.contains(owner);
  static bool _canWriteOwner(String owner, int epoch) =>
      !isOwnerDeletionFenced(owner) && ownerEpoch(owner) == epoch;

  static int beginOwnerDeletion(String owner) {
    if (!isOwnerDeletionFenced(owner)) {
      _ownerEpochs[owner] = ownerEpoch(owner) + 1;
      _deletingOwners.add(owner);
      _deletionEpochs[owner] = ownerEpoch(owner);
    }
    return _deletionEpochs[owner] ?? ownerEpoch(owner);
  }

  static void commitOwnerDeletion(String owner) {
    beginOwnerDeletion(owner);
    _deletingOwners.remove(owner);
    _deletedOwners.add(owner);
  }

  static void cancelOwnerDeletion(String owner, int epoch) {
    if (_deletionEpochs[owner] == epoch && !_deletedOwners.contains(owner)) {
      _deletingOwners.remove(owner);
      _deletionEpochs.remove(owner);
    }
  }

  static void beginVerifiedOwnerLifecycle(String owner) {
    _ownerEpochs[owner] = ownerEpoch(owner) + 1;
    _deletingOwners.remove(owner);
    _deletedOwners.remove(owner);
    _deletionEpochs.remove(owner);
  }

  static Future<void> _writeForOwner(
    String owner,
    int epoch,
    Future<void> Function() write,
  ) => _ownerWrites.run(owner, () async {
    if (!_canWriteOwner(owner, epoch)) return;
    await write();
  });

  static void bindRawSessionOwner(String sessionId, String ownerId) {
    final existing =
        _rawSessionOwners[sessionId] ?? _purgedSessionOwners[sessionId];
    if (existing != null && existing != ownerId) {
      throw StateError('Raw workout belongs to another account');
    }
    _rawSessionOwners[sessionId] = ownerId;
  }

  static File _ownerFile(Isar isar, String sessionId) => File(
    p.join(
      isar.directory!,
      'raw-session-owners',
      '${Uri.encodeComponent(sessionId)}.json',
    ),
  );

  static Future<Map<String, String>> _durableRawOwners(Isar isar) async {
    final directory = Directory(p.join(isar.directory!, 'raw-session-owners'));
    final owners = <String, String>{};
    if (!await directory.exists()) return owners;
    await for (final entry in directory.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      final marker =
          jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
      final sessionId = (marker['sessionId'] ?? marker['session_id']) as String?;
      final ownerId = (marker['userId'] ?? marker['owner_id']) as String?;
      if (sessionId != null && ownerId != null) {
        owners[sessionId] = ownerId;
      }
    }
    return owners;
  }

  /// Persist before raw rows, so a crash before the first checkpoint keeps custody.
  static Future<void> _persistRawOwner(Isar isar, String sessionId) async {
    final file = _ownerFile(isar, sessionId);
    final owner = _rawSessionOwners[sessionId];
    final cached = (_persistedRawOwners[isar] ??= {})[sessionId];
    if (cached != null) {
      if (owner != null && owner != cached) {
        throw StateError('Raw workout belongs to another account');
      }
      return;
    }
    if (await file.exists()) {
      final marker =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final markerOwner = (marker['userId'] ?? marker['owner_id']) as String?;
      if (owner != null && markerOwner != null && markerOwner != owner) {
        throw StateError('Raw workout belongs to another account');
      }
      if (markerOwner != null) {
        _persistedRawOwners[isar]![sessionId] = markerOwner;
      }
      return;
    }
    if (owner == null) return; // Legacy unowned evidence is never guessed.
    await _writeRawOwner(isar, sessionId, owner);
  }

  static Future<void> _writeRawOwner(
    Isar isar,
    String sessionId,
    String owner,
  ) async {
    final file = _ownerFile(isar, sessionId);
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.pending');
    await temporary.writeAsString(
      jsonEncode({'sessionId': sessionId, 'userId': owner}),
      flush: true,
    );
    await temporary.rename(file.path);
    (_persistedRawOwners[isar] ??= {})[sessionId] = owner;
  }

  @visibleForTesting
  static void forgetRawOwnerCache() => _rawSessionOwners.clear();

  static void registerRecording(String id) => _activeRecordingIds.add(id);
  static void unregisterRecording(String id) => _activeRecordingIds.remove(id);
  static bool isRecordingActive(String id) => _activeRecordingIds.contains(id);
  static bool isRecordingCheckpoint(LocalWorkout workout) =>
      ScientificResultMetadata.decode(
        workout.routeMatchMetricsJson,
      )['recording_checkpoint'] ==
      true;

  /// Directory that owns [_isar]. A reused instance must live in the exact same
  /// directory, so it is remembered next to the instance.
  static String? _dirPath;
  static String? _lastDirPath;

  static void _resetStaticCachesIfDirectoryChanged(String nextDirPath) {
    final previous = _lastDirPath;
    if (previous != null && previous != nextDirPath) {
      _rawSessionOwners.clear();
      _purgedSessionOwners.clear();
      _ownerEpochs.clear();
      _deletingOwners.clear();
      _deletedOwners.clear();
      _deletionEpochs.clear();
    }
    _lastDirPath = nextDirPath;
  }

  /// The schema every open must use. Kept in one place so the initial open and
  /// the recovery re-open can never drift apart.
  static const _schemas = [
    LocalWorkoutSchema,
    LocalGPSPointSchema,
    LocalStepIntervalSchema,
  ];

  /// True only when [_isar] is a fully initialized database: either opened
  /// here, or an instance re-used from the Isar registry after it was verified
  /// against the document directory.
  ///
  /// A *placeholder* instance (constructed but never initialized) reports
  /// `isOpen == true` while its internal `_collections` is still unassigned, so
  /// every query on it throws `LateInitializationError: Field '_collections@...'
  /// has not been initialized` — which is exactly how History ended up
  /// permanently empty.
  static bool _openedByUs = false;

  static bool get isInitialized =>
      _openedByUs && _isar != null && _isar!.isOpen && _dirPath != null;

  static Future<String> _resolveCustodyDirPath() async {
    final initialized = _dirPath;
    if (initialized != null && initialized.isNotEmpty) return initialized;
    final documents = await getApplicationDocumentsDirectory();
    if (kFieldBenchmarkMode) {
      return p.join(documents.path, FieldBenchmarkConfig.directoryName);
    }
    return documents.path;
  }

  /// Establishes both in-memory and durable raw delete protection before any
  /// remote account-deletion effect runs. Fails closed if the storage root
  /// cannot be resolved or fenced.
  static Future<DeleteFenceToken?> beginDurableDeleteFence(
    String userId,
  ) async {
    if (kIsWeb) return null;
    final dirPath = await _resolveCustodyDirPath();
    return RawSessionCustodyStore.beginDurableDeleteFence(dirPath, userId);
  }

  static Future<void> abortPreSideEffectDeleteFence(DeleteFenceToken? token) =>
      RawSessionCustodyStore.abortPreSideEffectDeleteFence(token);

  static Future<void> quarantineDeleteFence(
    String userId, {
    required String reason,
    DeleteFenceToken? token,
  }) async {
    if (kIsWeb) return;
    final dirPath = token?.dirPath ?? await _resolveCustodyDirPath();
    await RawSessionCustodyStore.quarantineDeleteFence(
      dirPath,
      userId,
      reason: reason,
      token: token,
    );
  }

  static Future<void> completeDeleteFence(
    String userId, {
    DeleteFenceToken? token,
  }) async {
    if (kIsWeb) return;
    final dirPath = token?.dirPath ?? await _resolveCustodyDirPath();
    await RawSessionCustodyStore.completeDeleteFence(
      dirPath,
      userId,
      token: token,
    );
  }

  static int currentDeleteGeneration(String ownerId) {
    final dirPath = _dirPath;
    if (kIsWeb || !isInitialized || dirPath == null || ownerId.isEmpty) {
      return 0;
    }
    return RawSessionCustodyStore.currentDeleteGeneration(dirPath, ownerId);
  }

  /// Checks raw-write custody when [LocalDB] is initialized. Bootstraps the
  /// durable owner marker when [ownerId] is provided and no marker exists yet.
  static Future<void> assertRawWriteAllowed(
    String sessionId, {
    String? ownerId,
    int? deleteGeneration,
  }) async {
    if (kIsWeb || !isInitialized) return;
    final isar = _isar!;
    final dirPath = _dirPath!;
    final existing = await isar.localWorkouts
        .filter()
        .sessionIdEqualTo(sessionId)
        .findFirst();
    await RawSessionCustodyStore.assertAndBootstrapRawWrite(
      dirPath: dirPath,
      sessionId: sessionId,
      ownerId: ownerId,
      existingRowOwner: existing?.userId,
      deleteGeneration: deleteGeneration,
    );
  }

  static Future<void> init() async {
    if (_openedByUs && _isar != null && _isar!.isOpen) return;
    if (_isar != null && !_isar!.isOpen) {
      // Clear closed instance state so failed re-open never reuses a stale path.
      _isar = null;
      _openedByUs = false;
      _dirPath = null;
    }
    if (_terminalOpenFailure) return;
    if (_initFuture != null) return _initFuture!;

    _initFuture = _open();
    try {
      await _initFuture!;
    } finally {
      _initFuture = null;
    }
  }

  static Future<void> _open() async {
    if (kIsWeb) return;

    late final Directory dir;
    try {
      final documents = await getApplicationDocumentsDirectory();
      dir = kFieldBenchmarkMode
          ? await Directory(
              p.join(documents.path, FieldBenchmarkConfig.directoryName),
            ).create(recursive: true)
          : documents;
    } catch (e) {
      // No platform channel for the path provider (e.g. headless unit tests,
      // background process, or platform isolate). Nothing is broken — `init()`
      // retries once the engine is back.
      debugPrint('[LocalDB] no document directory yet: $e');
      return;
    }

    await LocalCalorieProofStore.bootstrap(dir);
    _resetStaticCachesIfDirectoryChanged(dir.path);

    final registered = Isar.getInstance();
    if (registered != null &&
        _openedByUs &&
        identical(registered, _isar) &&
        hasAttachedCollections(registered)) {
      // Re-entrant `_open()` (init raced with itself): trust only our own,
      // already verified instance.
      _isar = registered;
      _dirPath = dir.path;
      return;
    }

    try {
      _isar = await Isar.open(
        _schemas,
        directory: dir.path,
        inspector: false,
        relaxedDurability: false,
      );
      _openedByUs = true;
      _dirPath = dir.path;
      _terminalOpenFailure = false;
      _recoveryAttempted = false;
      debugPrint('[LocalDB] opened at ${dir.path}');
    } catch (e) {
      debugPrint('[LocalDB] _open error: $e');
      _openedByUs = false;
      _isar = null;
      _dirPath = null;
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('already been opened')) {
        if (await _adoptRegisteredInstance(dir.path)) return;
        // CLEANUP: A stale instance from an earlier app run (hot restart) is
        // holding the native handle. Closing it unblocks the open below and,
        // crucially, hands back a database whose `_collections` is initialized
        // — unlike `Isar.getInstance()`, which returns the placeholder whose
        // queries throw LateInitializationError and left History empty.
        final stale = Isar.getInstance();
        if (stale != null) {
          try {
            await stale.close();
            debugPrint('[LocalDB] closed stale Isar instance, retrying open');
          } catch (closeError) {
            debugPrint('[LocalDB] stale instance close error: $closeError');
          }
          try {
            _isar = await Isar.open(
              _schemas,
              directory: dir.path,
              inspector: false,
              relaxedDurability: false,
            );
            _openedByUs = true;
            _dirPath = dir.path;
            debugPrint('[LocalDB] opened after releasing stale instance');
            return;
          } catch (retryError) {
            debugPrint('[LocalDB] reopen after close error: $retryError');
            _isar = null;
            _openedByUs = false;
            _dirPath = null;
            if (isRecoverableCacheOpenError(retryError)) {
              await _recoverDamagedCache(dir, retryError);
            }
          }
        }
        return;
      }
      if (isRecoverableCacheOpenError(e)) {
        await _recoverDamagedCache(dir, e);
      }
      // Any other failure leaves `_isar` null on purpose. Adopting
      // `Isar.getInstance()` there returned a placeholder whose queries threw
      // LateInitializationError on every read.
    }
  }

  /// Adopt the instance currently registered with Isar **only** when it provably
  /// lives in [dirPath] (same database file) or is one we verified earlier.
  ///
  /// Adopting a foreign instance used to produce a database that reported
  /// `isOpen == true` while every query threw `LateInitializationError: Field
  /// '_collections@...' has not been initialized`, which is why the workout list
  /// and History came up empty. Returns true when [_isar] is usable.
  static Future<bool> _adoptRegisteredInstance(String dirPath) async {
    final existing = Isar.getInstance();
    if (existing == null) return false;
    if (_openedByUs &&
        identical(existing, _isar) &&
        hasAttachedCollections(existing)) {
      _dirPath = dirPath;
      return true;
    }
    bool sameFile;
    try {
      final existingDir = existing.directory;
      sameFile =
          existingDir != null &&
          existingDir == dirPath &&
          existing.path == p.join(dirPath, 'default.isar');
    } catch (e) {
      debugPrint('[LocalDB] registered instance path is unavailable: $e');
      sameFile = false;
    }
    if (!sameFile || !hasAttachedCollections(existing)) return false;
    _isar = existing;
    _openedByUs = true;
    _dirPath = dirPath;
    debugPrint('[LocalDB] reusing open instance at $dirPath');
    return true;
  }

  /// Isar registers an instance before it attaches generated collections.
  /// When opening fails between those two steps, `getInstance()` returns an
  /// object whose `isOpen`, `directory`, and `path` all look valid, but every
  /// collection access throws a `LateInitializationError`.
  ///
  /// Probe the same collections used by this database before adopting a
  /// registered instance. Kept public only so the half-open regression can be
  /// reproduced without depending on a real database file.
  @visibleForTesting
  static bool hasAttachedCollections(Isar isar) {
    try {
      isar.localWorkouts;
      isar.localGPSPoints;
      isar.localStepIntervals;
      return true;
    } catch (e) {
      debugPrint('[LocalDB] registered instance has no collections: $e');
      return false;
    }
  }

  @visibleForTesting
  static bool isRecoverableCacheOpenError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('collection id') ||
        message.contains('schema') ||
        message.contains('corrupt') ||
        message.contains('illegalarg');
  }

  /// Moves the unreadable database aside so no local bytes are destroyed.
  /// Supabase can hydrate the newly-created cache; the backup remains available
  /// for manual recovery if it contained a workout that never reached cloud.
  @visibleForTesting
  static Future<String?> backupCacheForRecovery(
    Directory directory, {
    DateTime? timestamp,
  }) async {
    final database = File(p.join(directory.path, 'default.isar'));
    final lock = File(p.join(directory.path, 'default.isar.lock'));
    String? backupPath;

    if (await database.exists()) {
      final compactTimestamp = (timestamp ?? DateTime.now().toUtc())
          .toUtc()
          .toIso8601String()
          .replaceAll(RegExp(r'[-:.]'), '');
      backupPath = p.join(
        directory.path,
        'default.isar.recovery-$compactTimestamp.bak',
      );
      await database.rename(backupPath);
    }
    if (await lock.exists()) {
      await lock.delete();
    }
    return backupPath;
  }

  static Future<void> _recoverDamagedCache(
    Directory directory,
    Object cause,
  ) async {
    if (_recoveryAttempted) {
      _terminalOpenFailure = true;
      debugPrint(
        '[LocalDB] cache recovery already attempted; using cloud-only mode '
        'until the app restarts (cause: $cause)',
      );
      return;
    }
    _recoveryAttempted = true;

    final registered = Isar.getInstance();
    if (registered != null) {
      try {
        await registered.close();
      } catch (closeError) {
        debugPrint('[LocalDB] recovery close error: $closeError');
      }
    }

    try {
      final backupPath = await backupCacheForRecovery(directory);
      if (backupPath != null) {
        debugPrint('[LocalDB] preserved unreadable cache at $backupPath');
      }

      final reopened = await Isar.open(
        _schemas,
        directory: directory.path,
        inspector: false,
        relaxedDurability: false,
      );
      if (!hasAttachedCollections(reopened)) {
        throw StateError('Recreated Isar has no attached collections');
      }
      if (backupPath != null) {
        await restoreReadableBackup(File(backupPath), reopened);
      }
      _isar = reopened;
      _openedByUs = true;
      _dirPath = directory.path;
      _terminalOpenFailure = false;
      _recoveryAttempted = false;
      debugPrint('[LocalDB] recreated cache after open error: $cause');
    } catch (recoveryError) {
      _isar = null;
      _openedByUs = false;
      _dirPath = null;
      _terminalOpenFailure = true;
      final failed = Isar.getInstance();
      if (failed != null) {
        try {
          await failed.close();
        } catch (_) {
          // The terminal guard prevents repeated opens until app restart.
        }
      }
      debugPrint(
        '[LocalDB] cache recovery failed; using cloud-only mode until restart: '
        '$recoveryError',
      );
    }
  }

  static Isar get instance {
    final isar = _isar;
    if (isar == null || !_openedByUs) {
      if (kIsWeb) throw StateError('LocalDB not supported on web');
      debugPrint(
        '[LocalDB] instance requested but the database is not open '
        '(directory=${_dirPath ?? 'unknown'})',
      );
      throw StateError('LocalDB has not been initialized');
    }
    return isar;
  }

  /// Only attempt the backup from this recovery, never replay historical
  /// backups (which may contain deliberately deleted workouts). Open a copy
  /// so failed migration or recovery cannot modify the original evidence.
  @visibleForTesting
  static Future<bool> restoreReadableBackup(
    File backup,
    Isar destination,
  ) async {
    Directory? scratch;
    Isar? source;
    try {
      scratch = await backup.parent.createTemp('isar-salvage-');
      await backup.copy(p.join(scratch.path, 'salvage.isar'));
      source = await Isar.open(
        _schemas,
        name: 'salvage',
        directory: scratch.path,
        inspector: false,
        relaxedDurability: false,
      );
      final workouts = await source.localWorkouts.where().findAll();
      final gps = await source.localGPSPoints.where().findAll();
      final steps = await source.localStepIntervals.where().findAll();
      await destination.writeTxn(() async {
        if (await destination.localWorkouts.count() != 0 ||
            await destination.localGPSPoints.count() != 0 ||
            await destination.localStepIntervals.count() != 0) {
          throw StateError('Recovery destination is not empty');
        }
        await destination.localWorkouts.putAll(workouts);
        await destination.localGPSPoints.putAll(gps);
        await destination.localStepIntervals.putAll(steps);
      });
      debugPrint(
        '[LocalDB] restored ${workouts.length} workouts from recovery copy',
      );
      return true;
    } catch (error) {
      debugPrint(
        '[LocalDB] backup not recoverable automatically; original preserved: $error',
      );
      return false;
    } finally {
      if (source != null) await source.close();
      if (scratch != null) await scratch.delete(recursive: true);
    }
  }

  // New Workout Methods

  /// Insert locally. Used when finishing a session.
  static Future<void> saveSession(LocalWorkout workout, {int? ownerEpoch}) {
    final epoch = ownerEpoch ?? LocalDB.ownerEpoch(workout.userId);
    return _writeForOwner(
      workout.userId,
      epoch,
      () => _saveSession(workout, epoch),
    );
  }

  static Future<void> _saveSession(LocalWorkout workout, int epoch) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) {
      debugPrint(
        '[LocalDB] CRITICAL: Isar is unavailable; cannot save workout session ${workout.sessionId}',
      );
      throw StateError(
        'LocalDB Isar instance is unavailable for saving workout session',
      );
    }
    await isar.writeTxn(() async {
      if (!_canWriteOwner(workout.userId, epoch)) return;
      final existing = await isar.localWorkouts
          .filter()
          .sessionIdEqualTo(workout.sessionId)
          .findFirst();
      if (existing != null) {
        if (existing.userId != workout.userId) {
          throw StateError('Workout id belongs to another account');
        }
        final terminalReplacesCheckpoint =
            !isRecordingCheckpoint(workout) && isRecordingCheckpoint(existing);
        if ((!terminalReplacesCheckpoint &&
                workout.endedAt.isBefore(existing.endedAt)) ||
            (isRecordingCheckpoint(workout) &&
                !isRecordingCheckpoint(existing))) {
          throw StateError('Stale workout snapshot');
        }
        if (workout.isSynced &&
            !existing.isSynced &&
            !existing.sameSnapshot(workout)) {
          throw StateError('Sync acknowledgement does not match local workout');
        }
        if (existing.isSynced && existing.sameSnapshot(workout)) {
          workout.isSynced = true;
        }
        workout.id = existing.id;
      }
      if (kFieldBenchmarkMode &&
          !workout.isSynced &&
          !isRecordingCheckpoint(workout)) {
        await archiveFieldClientResult(
          Directory(_dirPath!),
          workout.toEntity(),
          supabaseOrigin: FieldBenchmarkConfig.validateOrigin(
            FieldBenchmarkConfig.supabaseUrl,
          ),
          recoverUncommitted:
              existing == null || isRecordingCheckpoint(existing),
        );
      }
      if (!_canWriteOwner(workout.userId, epoch)) return;
      await isar.localWorkouts.put(workout);
    });
  }

  /// Get all sessions for a user, sorted descending. UI uses this.
  static Future<List<LocalWorkout>> getSessionsByUser(String userId) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    final workouts = await isar.localWorkouts
        .filter()
        .userIdEqualTo(userId)
        .sortByStartedAtDesc()
        .findAll();
    return workouts
        .where(
          (w) =>
              !isRecordingCheckpoint(w) &&
              (w.durationSec > 0 || w.distanceKm > 0 || w.steps > 0),
        )
        .toList();
  }

  /// Filtered by activity type.
  static Future<List<LocalWorkout>> getSessionsByUserByType(
    String userId,
    String activityType,
  ) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    final workouts = await isar.localWorkouts
        .filter()
        .userIdEqualTo(userId)
        .activityTypeEqualTo(activityType, caseSensitive: false)
        .sortByStartedAtDesc()
        .findAll();
    return workouts
        .where(
          (w) =>
              !isRecordingCheckpoint(w) &&
              (w.durationSec > 0 || w.distanceKm > 0 || w.steps > 0),
        )
        .toList();
  }

  static Future<LocalWorkout?> getSessionById(String sessionId) async {
    if (kIsWeb) return null;
    await init();
    final isar = _isar;
    if (isar == null) return null;
    return await isar.localWorkouts
        .filter()
        .sessionIdEqualTo(sessionId)
        .findFirst();
  }

  /// Session-key deletion also covers raw rows written before the first checkpoint.
  static Future<void> deleteSessionData(
    String sessionId, {
    required String ownerId,
  }) =>
      _rawWriteQueue.run(() => _deleteSessionData(sessionId, ownerId: ownerId));

  static Future<void> _deleteSessionData(
    String sessionId, {
    required String ownerId,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    // A signed-out lookup can run before storage startup. Real Discard first
    // drains its raw writes, so its database must already be open.
    if (isar == null && ownerId == 'local_user') return;
    if (isar == null) throw StateError('Workout deletion storage unavailable');
    var deletedOwnedSession = false;
    await isar.writeTxn(() async {
      final workout = await isar.localWorkouts
          .filter()
          .sessionIdEqualTo(sessionId)
          .findFirst();
      if (workout != null && workout.userId != ownerId) {
        throw StateError('Workout id belongs to another account');
      }
      final rawOwner =
          (await _durableRawOwners(isar))[sessionId] ??
          _rawSessionOwners[sessionId];
      if (rawOwner != null && rawOwner != ownerId) {
        throw StateError('Raw workout belongs to another account');
      }
      // Fail closed when neither a workout row nor a raw owner marker proves
      // custody, so unknown-owner/legacy raw rows are never deleted.
      if (workout == null && rawOwner == null) {
        final hasGps = await isar.localGPSPoints
            .filter()
            .sessionIdEqualTo(sessionId)
            .isNotEmpty();
        final hasSteps = await isar.localStepIntervals
            .filter()
            .sessionIdEqualTo(sessionId)
            .isNotEmpty();
        if (hasGps || hasSteps) {
          throw StateError('Raw workout ownership is unknown');
        }
        return;
      }
      deletedOwnedSession = true;
      await isar.localGPSPoints
          .filter()
          .sessionIdEqualTo(sessionId)
          .deleteAll();
      await isar.localStepIntervals
          .filter()
          .sessionIdEqualTo(sessionId)
          .deleteAll();
      if (workout != null) await isar.localWorkouts.delete(workout.id);
    });
    if (!deletedOwnedSession) return;
    _rawSessionOwners.remove(sessionId);
    final marker = _ownerFile(isar, sessionId);
    if (await marker.exists()) await marker.delete();
    _persistedRawOwners[isar]?.remove(sessionId);
  }

  static Future<bool> deleteWorkout(int id) async {
    if (kIsWeb) return true;
    try {
      await init();
      final isar = _isar;
      if (isar == null) return false;
      final workout = await isar.localWorkouts.get(id);
      final sessionId = workout?.sessionId;
      await isar.writeTxn(() async {
        if (sessionId != null && sessionId.isNotEmpty) {
          await isar.localGPSPoints
              .filter()
              .sessionIdEqualTo(sessionId)
              .deleteAll();
          await isar.localStepIntervals
              .filter()
              .sessionIdEqualTo(sessionId)
              .deleteAll();
        }
        await isar.localWorkouts.delete(id);
      });
      if (workout != null && sessionId != null && sessionId.isNotEmpty) {
        await LocalCalorieProofStore.removeSession(
          ownerId: workout.userId,
          sessionId: sessionId,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[LocalDB] deleteWorkout error: $e');
      return false;
    }
  }

  static Future<List<LocalWorkout>> getUnsyncedWorkouts() async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    return await isar.localWorkouts.filter().isSyncedEqualTo(false).findAll();
  }

  /// Get unsynced workouts belonging strictly to a specific user.
  static Future<List<LocalWorkout>> getUnsyncedWorkoutsForUser(
    String userId,
  ) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    return await isar.localWorkouts
        .filter()
        .userIdEqualTo(userId)
        .isSyncedEqualTo(false)
        .findAll();
  }

  /// Assign workouts recorded before sign-in to the user who explicitly signs
  /// in on this device. Raw GPS and step rows are linked by session id and do
  /// not need to be rewritten.
  static Future<int> claimGuestWorkouts(String userId) => _rawWriteQueue.run(
    () => _ownerWrites.run(
      userId,
      () => isOwnerDeletionFenced(userId)
          ? Future.value(0)
          : _claimGuestWorkouts(userId),
    ),
  );

  static Future<int> _claimGuestWorkouts(String userId) async {
    if (kIsWeb || userId.isEmpty || userId == 'local_user') return 0;
    await init();
    final isar = _isar;
    final dirPath = _dirPath;
    if (isar == null || !isar.isOpen || dirPath == null) return 0;
    if (RawSessionCustodyStore.isOwnerFenced(dirPath, userId)) {
      throw StateError('Account deletion pending for owner');
    }
    final guestWorkouts = await isar.localWorkouts
        .filter()
        .userIdEqualTo('local_user')
        .findAll();
    final candidates = guestWorkouts
        .where((w) => !isRecordingActive(w.sessionId))
        .toList();
    if (candidates.isEmpty) return 0;

    final previousMarkers = <String, List<int>?>{};
    final claimable = <LocalWorkout>[];
    for (final workout in candidates) {
      final sessionId = workout.sessionId;
      if (sessionId.isEmpty ||
          RawSessionCustodyStore.isSessionDeleted(dirPath, sessionId)) {
        continue;
      }
      final markerOwner = RawSessionCustodyStore.readMarkerOwner(
        dirPath,
        sessionId,
      );
      if (markerOwner != null && markerOwner != 'local_user') {
        continue;
      }
      previousMarkers[sessionId] =
          await RawSessionCustodyStore.readMarkerBytesIfPresent(
            dirPath,
            sessionId,
          );
      claimable.add(workout);
    }
    if (claimable.isEmpty) return 0;

    final updatedMarkers = <String>[];
    Future<void> rollbackMarkers(Iterable<String> sessionIds) async {
      for (final sessionId in sessionIds) {
        try {
          await RawSessionCustodyStore.restoreMarkerBytes(
            dirPath,
            sessionId,
            previousMarkers[sessionId],
          );
        } catch (restoreError) {
          debugPrint('[LocalDB] claim marker rollback error: $restoreError');
        }
      }
    }

    try {
      for (final workout in claimable) {
        await RawSessionCustodyStore.writeMarker(
          dirPath,
          workout.sessionId,
          userId,
        );
        updatedMarkers.add(workout.sessionId);
      }
    } catch (_) {
      await rollbackMarkers(updatedMarkers.reversed);
      rethrow;
    }

    final skippedMarkers = <String>[];
    try {
      final count = await isar.writeTxn(() async {
        if (isOwnerDeletionFenced(userId)) {
          skippedMarkers.addAll(updatedMarkers);
          return 0;
        }
        var claimed = 0;
        for (final candidate in claimable) {
          if (isRecordingActive(candidate.sessionId)) {
            skippedMarkers.add(candidate.sessionId);
            continue;
          }
          final current = await isar.localWorkouts.get(candidate.id);
          if (current == null || current.userId != 'local_user') {
            skippedMarkers.add(candidate.sessionId);
            continue;
          }
          _rawSessionOwners[current.sessionId] = userId;
          (_persistedRawOwners[isar] ??= {})[current.sessionId] = userId;
          current.userId = userId;
          current.isSynced = false;
          await isar.localWorkouts.put(current);
          claimed++;
        }
        return claimed;
      });
      if (skippedMarkers.isNotEmpty) {
        await rollbackMarkers(skippedMarkers);
      }
      return count;
    } catch (_) {
      await rollbackMarkers(updatedMarkers.reversed);
      rethrow;
    }
  }

  /// Explicit destructive operation for account/workout deletion, not logout.
  static Future<bool> clearAllForUser(String userId) {
    // Invalidate admitted writes even for a workout-only purge. Account deletion
    // keeps its separate fence until failure recovery or a verified new lifecycle.
    _ownerEpochs[userId] = ownerEpoch(userId) + 1;
    return _rawWriteQueue.run(
      () => _ownerWrites.run(userId, () => _clearAllForUser(userId)),
    );
  }

  static Future<bool> _clearAllForUser(String userId) async {
    if (kIsWeb) return true;
    if (userId.isEmpty) return false;
    DeleteFenceToken? fenceToken;
    try {
      await init();
      final isar = _isar;
      final activeDirPath = _dirPath;
      if (isar == null || !isar.isOpen || activeDirPath == null) return false;
      fenceToken = RawSessionCustodyStore.beginInMemoryDeleteFence(
        activeDirPath,
        userId,
      );
      final markers = await RawSessionCustodyStore.scanMarkers(activeDirPath);
      final markerSessionsForUser = markers.entries
          .where((entry) => entry.value == userId)
          .map((entry) => entry.key)
          .toSet();
      final deletedSessionIds = <String>{};
      await isar.writeTxn(() async {
        final workouts = await isar.localWorkouts
            .filter()
            .userIdEqualTo(userId)
            .findAll();
        final durableOwners = await _durableRawOwners(isar);
        for (final sessionId in markerSessionsForUser) {
          final existing = await isar.localWorkouts
              .filter()
              .sessionIdEqualTo(sessionId)
              .findFirst();
          if (existing != null && existing.userId != userId) {
            throw StateError('Marker conflicts with workout row owner');
          }
        }
        final sessionIds = workouts
            .map((w) => w.sessionId)
            .where((s) => s.isNotEmpty)
            .toSet();
        sessionIds.addAll(
          durableOwners.entries
              .where((entry) => entry.value == userId)
              .map((entry) => entry.key),
        );
        sessionIds.addAll(
          _rawSessionOwners.entries
              .where((entry) => entry.value == userId)
              .map((entry) => entry.key),
        );
        sessionIds.addAll(markerSessionsForUser);
        deletedSessionIds.addAll(sessionIds);
        for (final sessionId in sessionIds) {
          _purgedSessionOwners[sessionId] = userId;
          await isar.localGPSPoints
              .filter()
              .sessionIdEqualTo(sessionId)
              .deleteAll();
          await isar.localStepIntervals
              .filter()
              .sessionIdEqualTo(sessionId)
              .deleteAll();
        }
        await isar.localWorkouts.filter().userIdEqualTo(userId).deleteAll();
      });
      final owners = await _durableRawOwners(isar);
      for (final entry in owners.entries.where(
        (entry) => entry.value == userId,
      )) {
        await _ownerFile(isar, entry.key).delete();
        _rawSessionOwners.remove(entry.key);
        _persistedRawOwners[isar]?.remove(entry.key);
      }
      final nextDeleteGeneration = RawSessionCustodyStore.bumpDeleteGeneration(
        activeDirPath,
        userId,
      );
      RawSessionCustodyStore.recordDeletedSessions(
        activeDirPath,
        deletedSessionIds,
        ownerId: userId,
        deletedAtGeneration: nextDeleteGeneration,
      );
      await LocalCalorieProofStore.removeOwner(userId);
      for (final sessionId in deletedSessionIds) {
        final markerOwner = markers[sessionId];
        if (markerOwner == null || markerOwner == userId) {
          await RawSessionCustodyStore.removeMarker(activeDirPath, sessionId);
        }
      }
      return true;
    } catch (e) {
      debugPrint('[LocalDB] clearAllForUser error: $e');
      return false;
    } finally {
      RawSessionCustodyStore.releaseInMemoryDeleteFence(fenceToken);
    }
  }

  /// Hydrate local DB from cloud models to implement sync across devices.
  static Future<void> syncRemoteSessions(
    List<WorkoutSession> remotes, {
    String? forUserId,
    bool authoritativeSnapshot = false,
    int? ownerEpoch,
  }) {
    final owner =
        forUserId ?? (remotes.isNotEmpty ? remotes.first.userId : null);
    if (owner == null) return Future.value();
    final epoch = ownerEpoch ?? LocalDB.ownerEpoch(owner);
    return _writeForOwner(
      owner,
      epoch,
      () => _syncRemoteSessions(
        remotes,
        forUserId: owner,
        authoritativeSnapshot: authoritativeSnapshot,
        epoch: epoch,
      ),
    );
  }

  static Future<void> _syncRemoteSessions(
    List<WorkoutSession> remotes, {
    required String forUserId,
    required bool authoritativeSnapshot,
    required int epoch,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    final targetUserId = forUserId;
    final scopedRemotes = remotes
        .where((session) => session.userId == targetUserId)
        .toList(growable: false);

    await isar.writeTxn(() async {
      for (final remote in scopedRemotes) {
        if (!_canWriteOwner(forUserId, epoch)) return;
        // Skip orphaned recording shells with 0 metrics
        if (remote.durationSec <= 0 &&
            remote.distanceKm <= 0 &&
            remote.steps <= 0) {
          continue;
        }

        var existing = await isar.localWorkouts
            .filter()
            .sessionIdEqualTo(remote.id)
            .findFirst();
        final hasFinalScienceVerdict =
            ScientificResultMetadata.hasFinalServerVerdict(
              remote.routeMatchMetricsJson,
            );

        if (existing == null) {
          // If it doesn't exist locally, add it to the cache
          final newWorkout = LocalWorkout.fromEntity(remote, isSynced: true);
          if (hasFinalScienceVerdict) {
            newWorkout.cacheConfirmedFilteredRoute(remote.filteredRouteJson);
          }
          if (!_canWriteOwner(forUserId, epoch)) return;
          await isar.localWorkouts.put(newWorkout);
        } else {
          // The server can have a stale shell or an earlier revision. Local
          // pending work (including recording checkpoints) must survive it.
          if (existing.userId != remote.userId || !existing.isSynced) continue;
          // If it exists locally, ensure it matches the cloud source of truth
          existing.userId = remote.userId;
          existing.activityType = remote.activityType;
          existing.startedAt = remote.startedAt;
          existing.endedAt = remote.endedAt;
          existing.durationSec = remote.durationSec;
          existing.movingTimeSec = remote.movingTimeSec;
          existing.distanceKm = remote.distanceKm;
          existing.steps = remote.steps;
          existing.avgSpeedKmh = remote.avgSpeedKmh;
          existing.caloriesKcal = remote.caloriesKcal;
          existing.mode = remote.mode;
          existing.createdAt = remote.createdAt;
          existing.lapSplitsJson = jsonEncode(
            remote.lapSplits.map((split) => split.toJson()).toList(),
          );
          final shouldPreserveLocalAnalysis =
              ScientificResultMetadata.movementRejectionReason(
                    remote.routeMatchMetricsJson,
                  ) ==
                  null &&
              remote.gpsAnalysis.totalDistanceKm <= 0 &&
              remote.gpsAnalysis.validDistanceKm <= 0 &&
              existing.gpsAnalysisJson.isNotEmpty &&
              existing.gpsAnalysisJson != '{}';
          final shouldPreserveFilteredRoute =
              !hasFinalScienceVerdict &&
              (remote.filteredRouteJson.isEmpty ||
                  remote.filteredRouteJson == '[]') &&
              existing.filteredRouteJson.isNotEmpty &&
              existing.filteredRouteJson != '[]';
          final shouldPreserveMatchedRoute =
              !hasFinalScienceVerdict &&
              (remote.matchedRouteJson.isEmpty ||
                  remote.matchedRouteJson == '[]') &&
              existing.matchedRouteJson.isNotEmpty &&
              existing.matchedRouteJson != '[]';
          if (!shouldPreserveLocalAnalysis) {
            existing.gpsAnalysisJson = jsonEncode(remote.gpsAnalysis.toJson());
          } else if (hasFinalScienceVerdict &&
              ScientificResultMetadata.usesRecordedGpsDistance(
                remote.routeMatchMetricsJson,
              )) {
            final analysis = ScientificResultMetadata.decode(
              existing.gpsAnalysisJson,
            );
            analysis['validityFlag'] = remote.gpsAnalysis.validityFlag.name;
            existing.gpsAnalysisJson = jsonEncode(analysis);
          }
          if (!shouldPreserveFilteredRoute) {
            if (hasFinalScienceVerdict) {
              existing.cacheConfirmedFilteredRoute(remote.filteredRouteJson);
            } else {
              existing.filteredRouteJson = remote.filteredRouteJson;
            }
          }
          if (!shouldPreserveMatchedRoute) {
            existing.matchedRouteJson = remote.matchedRouteJson;
          }
          if (!shouldPreserveMatchedRoute || hasFinalScienceVerdict) {
            existing.routeMatchStatus = remote.routeMatchStatus.isNotEmpty
                ? remote.routeMatchStatus
                : existing.routeMatchStatus;
          }
          existing.routeMatchConfidence = remote.routeMatchConfidence;
          existing.routeDistanceSource = remote.routeDistanceSource.isNotEmpty
              ? remote.routeDistanceSource
              : existing.routeDistanceSource;
          existing.matchedDistanceKm = remote.matchedDistanceKm;
          existing.routeMatchMetricsJson = ScientificResultMetadata.mergeCache(
            existing.routeMatchMetricsJson,
            remote.routeMatchMetricsJson,
          );
          // A server row can exist while this device still owes raw records
          // and a processing job. Do not discard that pending retry state.
          existing.isSynced =
              existing.isSynced ||
              !ScientificResultMetadata.hasResearchSummary(
                remote.routeMatchMetricsJson,
              ) ||
              hasFinalScienceVerdict;

          if (!_canWriteOwner(forUserId, epoch)) return;
          await isar.localWorkouts.put(existing);
        }
      }

      if (authoritativeSnapshot && targetUserId.isNotEmpty) {
        final remoteIds = scopedRemotes.map((r) => r.id).toSet();
        final localForUser = await isar.localWorkouts
            .filter()
            .userIdEqualTo(targetUserId)
            .findAll();
        for (final local in localForUser) {
          if (!shouldDeleteLocalSessionMissingFromRemote(
            isSynced: local.isSynced,
            isPresentRemotely: remoteIds.contains(local.sessionId),
          )) {
            continue;
          }
          final pendingGps = await isar.localGPSPoints
              .filter()
              .sessionIdEqualTo(local.sessionId)
              .isSyncedEqualTo(false)
              .count();
          final pendingSteps = await isar.localStepIntervals
              .filter()
              .sessionIdEqualTo(local.sessionId)
              .isSyncedEqualTo(false)
              .count();
          if (pendingGps > 0 || pendingSteps > 0) continue;

          // A successful cloud response is authoritative. Synced rows that
          // disappeared remotely were deleted elsewhere and must be removed
          // locally too; turning them back into pending rows resurrected them
          // on the next upload. Unsynced rows remain queued and are never
          // deleted by reconciliation.
          await isar.localGPSPoints
              .filter()
              .sessionIdEqualTo(local.sessionId)
              .deleteAll();
          await isar.localStepIntervals
              .filter()
              .sessionIdEqualTo(local.sessionId)
              .deleteAll();
          await isar.localWorkouts.delete(local.id);
        }
      }
    });
  }

  @visibleForTesting
  static bool shouldDeleteLocalSessionMissingFromRemote({
    required bool isSynced,
    required bool isPresentRemotely,
  }) => isSynced && !isPresentRemotely;

  // GPS Point Methods
  static Future<void> savePoints(List<LocalGPSPoint> points) async {
    for (final point in points) {
      await saveRawGpsPoint(point);
    }
  }

  static Future<void> saveRawGpsPoint(
    LocalGPSPoint point, {
    String? ownerId,
    int? deleteGeneration,
  }) => _writeRawForSession(
    point.sessionId,
    (canWrite) => _saveRawGpsPoint(
      point,
      canWrite,
      ownerId: ownerId,
      deleteGeneration: deleteGeneration,
    ),
  );

  static Future<String?> _rawOwner(String sessionId) async {
    final known =
        _rawSessionOwners[sessionId] ?? _purgedSessionOwners[sessionId];
    if (known != null) return known;
    final workout = await getSessionById(sessionId);
    if (workout != null) return workout.userId;
    final isar = _isar;
    if (isar == null) return null;
    return (await _durableRawOwners(isar))[sessionId];
  }

  static Future<void> _writeRawForSession(
    String sessionId,
    Future<void> Function(bool Function() canWrite) write,
  ) {
    final epochs = Map<String, int>.of(_ownerEpochs);
    return _rawWriteQueue.run(() async {
      if (kIsWeb) return;
      final owner = await _rawOwner(sessionId);
      if (owner == null) {
        await write(() => true); // Legacy custody is never guessed.
        return;
      }
      final epoch = epochs[owner] ?? 0;
      await _writeForOwner(
        owner,
        epoch,
        () => write(() => _canWriteOwner(owner, epoch)),
      );
    });
  }

  static Future<void> _saveRawGpsPoint(
    LocalGPSPoint point,
    bool Function() canWrite, {
    String? ownerId,
    int? deleteGeneration,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    final dirPath = _dirPath;
    if (isar == null || !isar.isOpen || dirPath == null) {
      debugPrint(
        '[LocalDB] CRITICAL: Isar is unavailable; cannot persist raw GPS point for session ${point.sessionId}',
      );
      throw StateError(
        'LocalDB Isar instance is unavailable for raw GPS persistence',
      );
    }
    final existing = await isar.localWorkouts
        .filter()
        .sessionIdEqualTo(point.sessionId)
        .findFirst();
    await RawSessionCustodyStore.assertAndBootstrapRawWrite(
      dirPath: dirPath,
      sessionId: point.sessionId,
      ownerId: ownerId,
      existingRowOwner: existing?.userId,
      deleteGeneration: deleteGeneration,
    );
    await isar.writeTxn(() async {
      if (!canWrite()) return;
      final current = await isar.localWorkouts
          .filter()
          .sessionIdEqualTo(point.sessionId)
          .findFirst();
      RawSessionCustodyStore.assertRawWriteAllowedSync(
        dirPath: dirPath,
        sessionId: point.sessionId,
        ownerId: ownerId,
        existingRowOwner: current?.userId,
        deleteGeneration: deleteGeneration,
      );
      await _persistRawOwner(isar, point.sessionId);
      if (!canWrite()) return;
      point.id = await isar.localGPSPoints.put(point);
    });
  }

  /// Get all GPS points for a workout by its local Isar integer ID.
  /// Prefer [getPointsForSession] (uses sessionId index).
  static Future<List<LocalGPSPoint>> getPointsForWorkout(int workoutId) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    final workout = await isar.localWorkouts.get(workoutId);
    if (workout == null) return const [];
    return await isar.localGPSPoints
        .filter()
        .sessionIdEqualTo(workout.sessionId)
        .sortByTimestamp()
        .findAll();
  }

  /// Get unsynced GPS points for a session by its local Isar integer ID.
  static Future<List<LocalGPSPoint>> getUnsyncedPoints(int workoutId) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    final workout = await isar.localWorkouts.get(workoutId);
    if (workout == null) return const [];
    return await isar.localGPSPoints
        .filter()
        .sessionIdEqualTo(workout.sessionId)
        .isSyncedEqualTo(false)
        .sortByTimestamp()
        .findAll();
  }

  static Future<List<LocalGPSPoint>> getUnsyncedGpsPointsForSession(
    String sessionId,
  ) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) {
      throw StateError('Raw GPS custody unavailable: Isar is not open');
    }
    return await isar.localGPSPoints
        .filter()
        .sessionIdEqualTo(sessionId)
        .isSyncedEqualTo(false)
        .sortByTimestamp()
        .findAll();
  }

  static Future<List<LocalGPSPoint>> getPointsForSession(
    String sessionId,
  ) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) return const [];
    final points = await isar.localGPSPoints
        .filter()
        .sessionIdEqualTo(sessionId)
        .sortByTimestamp()
        .findAll();
    // Isar deserializes stored timestamps in local TZ; normalize raw GPS
    // capture/receipt instants back to UTC.
    for (final point in points) {
      point.timestamp = point.timestamp.toUtc();
      if (point.receivedAt != null) {
        point.receivedAt = point.receivedAt!.toUtc();
      }
    }
    return points;
  }

  static Future<void> markPointsAsSynced(List<int> pointIds) async {
    await markGpsPointsAsSynced(pointIds);
  }

  static Future<void> markGpsPointsAsSynced(List<int> pointIds) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    await isar.writeTxn(() async {
      for (final id in pointIds) {
        final point = await isar.localGPSPoints.get(id);
        if (point != null) {
          point.isSynced = true;
          await isar.localGPSPoints.put(point);
        }
      }
    });
  }

  /// Marks only the exact persisted Isar GPS point IDs belonging to
  /// [sessionId] as synced, preventing out-of-order or in-flight rows and
  /// other workouts from being prematurely acknowledged.
  static Future<int> markGpsPointsAsSyncedByIds({
    required String sessionId,
    required Iterable<int> pointIds,
  }) async {
    if (kIsWeb || sessionId.isEmpty) return 0;
    final uniqueIds = pointIds
        .where((id) => id != Isar.autoIncrement)
        .toSet()
        .toList(growable: false);
    if (uniqueIds.isEmpty) return 0;
    await init();
    final isar = _isar;
    if (isar == null) {
      throw StateError('Raw GPS acknowledgement unavailable: Isar is not open');
    }
    var updated = 0;
    await isar.writeTxn(() async {
      final fetched = await isar.localGPSPoints.getAll(uniqueIds);
      final matching = <LocalGPSPoint>[];
      for (final point in fetched) {
        if (point != null && point.sessionId == sessionId && !point.isSynced) {
          point.isSynced = true;
          matching.add(point);
        }
      }
      if (matching.isNotEmpty) {
        await isar.localGPSPoints.putAll(matching);
        updated = matching.length;
      }
    });
    return updated;
  }

  static Future<void> markGpsPointsAsSyncedForSession(
    String sessionId, {
    DateTime? upToTimestamp,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    final unsynced = await getUnsyncedGpsPointsForSession(sessionId);
    final targetPoints = upToTimestamp == null
        ? unsynced
        : unsynced.where((p) => !p.timestamp.isAfter(upToTimestamp)).toList();
    if (targetPoints.isEmpty) return;
    await isar.writeTxn(() async {
      for (final point in targetPoints) {
        point.isSynced = true;
      }
      await isar.localGPSPoints.putAll(targetPoints);
    });
  }

  static RawGpsPointPayload rawGpsPointToPayload(LocalGPSPoint point) {
    return RawGpsPointPayload(
      workoutId: point.sessionId,
      timestamp: point.timestamp,
      receivedAt: point.receivedAt,
      latitude: point.latitude,
      longitude: point.longitude,
      altitude: point.altitude,
      speed: point.speed,
      accuracy: point.accuracy,
      heading: point.heading,
      headingAccuracy: point.headingAccuracy,
      speedAccuracy: point.speedAccuracy,
      altitudeAccuracy: point.altitudeAccuracy,
      isMocked: point.isMocked,
      deviceSource: point.deviceSource,
    );
  }

  static Future<void> saveRawStepInterval(
    LocalStepInterval interval, {
    String? ownerId,
    int? deleteGeneration,
  }) => _writeRawForSession(
    interval.sessionId,
    (canWrite) => _saveRawStepInterval(
      interval,
      canWrite,
      ownerId: ownerId,
      deleteGeneration: deleteGeneration,
    ),
  );

  static Future<void> _saveRawStepInterval(
    LocalStepInterval interval,
    bool Function() canWrite, {
    String? ownerId,
    int? deleteGeneration,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    final dirPath = _dirPath;
    if (isar == null || !isar.isOpen || dirPath == null) {
      debugPrint(
        '[LocalDB] CRITICAL: Isar is unavailable; cannot persist step interval for session ${interval.sessionId}',
      );
      throw StateError(
        'LocalDB Isar instance is unavailable for raw step interval persistence',
      );
    }
    final existing = await isar.localWorkouts
        .filter()
        .sessionIdEqualTo(interval.sessionId)
        .findFirst();
    await RawSessionCustodyStore.assertAndBootstrapRawWrite(
      dirPath: dirPath,
      sessionId: interval.sessionId,
      ownerId: ownerId,
      existingRowOwner: existing?.userId,
      deleteGeneration: deleteGeneration,
    );
    await isar.writeTxn(() async {
      if (!canWrite()) return;
      final current = await isar.localWorkouts
          .filter()
          .sessionIdEqualTo(interval.sessionId)
          .findFirst();
      RawSessionCustodyStore.assertRawWriteAllowedSync(
        dirPath: dirPath,
        sessionId: interval.sessionId,
        ownerId: ownerId,
        existingRowOwner: current?.userId,
        deleteGeneration: deleteGeneration,
      );
      await _persistRawOwner(isar, interval.sessionId);
      if (!canWrite()) return;
      interval.id = await isar.localStepIntervals.put(interval);
    });
  }

  static Future<List<LocalStepInterval>> getUnsyncedStepIntervalsForSession(
    String sessionId,
  ) async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) {
      throw StateError('Raw step custody unavailable: Isar is not open');
    }
    return await isar.localStepIntervals
        .filter()
        .sessionIdEqualTo(sessionId)
        .isSyncedEqualTo(false)
        .sortByIntervalStart()
        .findAll();
  }

  /// Field export includes acknowledged as well as pending observations.
  static Future<List<LocalStepInterval>> getStepIntervalsForSession(
    String sessionId,
  ) async {
    await init();
    final intervals = await instance.localStepIntervals
        .filter()
        .sessionIdEqualTo(sessionId)
        .sortByIntervalStart()
        .findAll();
    // Stable capture order when native interval timestamps tie.
    intervals.sort((a, b) {
      final time = a.intervalStart.compareTo(b.intervalStart);
      return time != 0 ? time : a.id.compareTo(b.id);
    });
    return intervals;
  }

  static Future<void> markStepIntervalsAsSynced(List<int> intervalIds) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    await isar.writeTxn(() async {
      for (final id in intervalIds) {
        final interval = await isar.localStepIntervals.get(id);
        if (interval != null) {
          interval.isSynced = true;
          await isar.localStepIntervals.put(interval);
        }
      }
    });
  }

  /// Acknowledge the precise persisted intervals for one workout only.
  static Future<int> markStepIntervalsAsSyncedByIds({
    required String sessionId,
    required Iterable<int> intervalIds,
  }) async {
    if (kIsWeb || sessionId.isEmpty) return 0;
    final ids = intervalIds
        .where((id) => id != Isar.autoIncrement)
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return 0;
    await init();
    final isar = _isar;
    if (isar == null) {
      throw StateError(
        'Raw step acknowledgement unavailable: Isar is not open',
      );
    }
    return isar.writeTxn(() async {
      final fetched = await isar.localStepIntervals.getAll(ids);
      final matching = fetched
          .whereType<LocalStepInterval>()
          .where((row) => row.sessionId == sessionId && !row.isSynced)
          .toList();
      for (final row in matching) {
        row.isSynced = true;
      }
      await isar.localStepIntervals.putAll(matching);
      return matching.length;
    });
  }

  static Future<void> markStepIntervalsAsSyncedForSession(
    String sessionId, {
    DateTime? upToTimestamp,
  }) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    final unsynced = await getUnsyncedStepIntervalsForSession(sessionId);
    final targetIntervals = upToTimestamp == null
        ? unsynced
        : unsynced.where((i) => !i.intervalEnd.isAfter(upToTimestamp)).toList();
    if (targetIntervals.isEmpty) return;
    await isar.writeTxn(() async {
      for (final interval in targetIntervals) {
        interval.isSynced = true;
      }
      await isar.localStepIntervals.putAll(targetIntervals);
    });
  }

  static Future<List<String>> getSessionIdsWithUnsyncedRawTracking() async {
    if (kIsWeb) return const [];
    await init();
    final isar = _isar;
    if (isar == null) {
      throw StateError('Raw tracking custody unavailable: Isar is not open');
    }
    final unsyncedPoints = await isar.localGPSPoints
        .filter()
        .isSyncedEqualTo(false)
        .findAll();
    final unsyncedSteps = await isar.localStepIntervals
        .filter()
        .isSyncedEqualTo(false)
        .findAll();
    final sessionIds = <String>{};
    for (final p in unsyncedPoints) {
      if (p.sessionId.isNotEmpty) sessionIds.add(p.sessionId);
    }
    for (final s in unsyncedSteps) {
      if (s.sessionId.isNotEmpty) sessionIds.add(s.sessionId);
    }
    return sessionIds.toList();
  }

  static Future<void> updateRouteMatchResult(RouteMatchResult result) async {
    if (kIsWeb) return;
    await init();
    final isar = _isar;
    if (isar == null) return;
    await isar.writeTxn(() async {
      final workout = await isar.localWorkouts
          .filter()
          .sessionIdEqualTo(result.sessionId)
          .findFirst();
      if (workout == null) return;

      workout.matchedRouteJson = result.matchedRouteJson;
      workout.routeMatchStatus = result.routeMatchStatus;
      workout.routeMatchConfidence = result.routeMatchConfidence;
      workout.routeDistanceSource = result.routeDistanceSource;
      workout.matchedDistanceKm = result.matchedDistanceKm;
      workout.routeMatchMetricsJson = ScientificResultMetadata.mergeCache(
        workout.routeMatchMetricsJson,
        result.routeMatchMetricsJson,
      );

      await isar.localWorkouts.put(workout);
    });
  }
}
