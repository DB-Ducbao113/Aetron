import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Thrown when durable raw-session custody metadata is malformed or untrusted.
final class RawCustodyFormatException implements FormatException {
  const RawCustodyFormatException(this.message);

  @override
  final String message;

  @override
  dynamic get source => null;

  @override
  int? get offset => null;

  @override
  String toString() => 'RawCustodyFormatException: $message';
}

/// Scoped handle for a single in-memory or durable delete-fence attempt.
final class DeleteFenceToken {
  const DeleteFenceToken._({
    required this.dirPath,
    required this.ownerId,
    required this.attemptId,
  });

  final String dirPath;
  final String ownerId;
  final int attemptId;
}

final class _DeleteFenceState {
  final Set<int> activeAttempts = {};
  bool quarantined = false;
  bool createdDurableFile = false;

  bool get isActive => activeAttempts.isNotEmpty;
}

final class _DeletedSessionTombstone {
  const _DeletedSessionTombstone({
    required this.ownerId,
    required this.deletedAtGeneration,
  });

  final String ownerId;
  final int deletedAtGeneration;
}

/// Manages durable owner markers and retryable account-deletion fences for raw
/// GPS and step records. All in-memory state is keyed by canonical directory
/// path so isolated databases and tests never bleed custody state.
final class RawSessionCustodyStore {
  RawSessionCustodyStore._();

  static const String markerDirectoryName = 'raw-session-owners';
  static const String deleteFenceDirectoryName = 'raw-session-delete-fences';
  static const int _maxControlFileBytes = 64 * 1024;

  static int _tempCounter = 0;
  static int _nextFenceAttemptId = 0;
  static final Map<String, Map<String, _DeleteFenceState>> _deleteFences = {};
  static final Map<String, Map<String, _DeletedSessionTombstone>>
      _deletedSessionTombstones = {};
  static final Map<String, Map<String, int>> _ownerDeleteGenerations = {};

  static String _dirKey(String dirPath) => p.normalize(dirPath);

  static Directory _markerDir(String dirPath) =>
      Directory(p.join(_dirKey(dirPath), markerDirectoryName));

  static Directory _deleteFenceDir(String dirPath) =>
      Directory(p.join(_dirKey(dirPath), deleteFenceDirectoryName));

  static File _markerFile(String dirPath, String sessionId) =>
      File(p.join(_markerDir(dirPath).path, _encodedFileName(sessionId)));

  static File _deleteFenceFile(String dirPath, String ownerId) =>
      File(p.join(_deleteFenceDir(dirPath).path, _encodedFileName(ownerId)));

  static _DeleteFenceState _fenceState(String dirPath, String ownerId) =>
      _deleteFences
          .putIfAbsent(_dirKey(dirPath), () => <String, _DeleteFenceState>{})
          .putIfAbsent(ownerId, _DeleteFenceState.new);

  static String _encodedFileName(String id) {
    _validateIdentifier(id);
    return '${Uri.encodeComponent(id)}.json';
  }

  static void _validateIdentifier(String id) {
    if (id.isEmpty ||
        id.contains('/') ||
        id.contains('\\') ||
        id.contains('\x00')) {
      throw const RawCustodyFormatException('invalid custody identifier');
    }
  }

  static String _decodeStrictFileName(String fileName) {
    if (!fileName.endsWith('.json')) {
      throw const RawCustodyFormatException('unexpected marker file extension');
    }
    final stem = fileName.substring(0, fileName.length - 5);
    if (stem.isEmpty) {
      throw const RawCustodyFormatException('empty marker filename');
    }
    final String decoded;
    try {
      decoded = Uri.decodeComponent(stem);
    } on ArgumentError {
      throw const RawCustodyFormatException('invalid marker percent-encoding');
    }
    if (Uri.encodeComponent(decoded) != stem) {
      throw const RawCustodyFormatException('non-canonical marker filename');
    }
    _validateIdentifier(decoded);
    return decoded;
  }

  /// Inspects a custody root directory without following symlinks so dangling
  /// links and non-directory entries fail closed instead of looking absent.
  static FileSystemEntityType _requireAbsentOrDirectory(
    Directory dir,
    String label,
  ) {
    final type = FileSystemEntity.typeSync(dir.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.directory) {
      throw RawCustodyFormatException('$label root is not a directory');
    }
    return type;
  }

  static void _requireRegularFile(String path) {
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'custody entry is not a regular file',
      );
    }
  }

  static Map<String, dynamic> _readValidatedJson(File file) {
    _requireRegularFile(file.path);
    final length = file.lengthSync();
    if (length > _maxControlFileBytes) {
      throw const RawCustodyFormatException('custody file exceeds size limit');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(file.readAsStringSync());
    } on FormatException {
      throw const RawCustodyFormatException('malformed custody JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const RawCustodyFormatException('custody payload is not an object');
    }
    return decoded;
  }

  static Future<void> _atomicWriteBytes(
    Directory dir,
    File target,
    List<int> bytes, {
    required String rootLabel,
  }) async {
    _requireAbsentOrDirectory(dir, rootLabel);
    await dir.create(recursive: true);
    final existingType = FileSystemEntity.typeSync(
      target.path,
      followLinks: false,
    );
    if (existingType != FileSystemEntityType.notFound &&
        existingType != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'custody target is not a regular file',
      );
    }
    final temp = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.${++_tempCounter}.tmp',
    );
    try {
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
    } catch (_) {
      if (await temp.exists()) {
        try {
          await temp.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  static Future<void> _atomicWriteJson(
    Directory dir,
    File target,
    Map<String, Object?> payload, {
    required String rootLabel,
  }) => _atomicWriteBytes(
    dir,
    target,
    utf8.encode(jsonEncode(payload)),
    rootLabel: rootLabel,
  );

  /// Validates every entry in `raw-session-owners/` without following symlinks.
  /// Returns `sessionId -> userId`. Throws [RawCustodyFormatException] on any
  /// malformed, spoofed, bad-encoding, symlink, or non-file entry.
  static Future<Map<String, String>> scanMarkers(String dirPath) async {
    final dir = _markerDir(dirPath);
    final dirType = _requireAbsentOrDirectory(dir, 'marker');
    if (dirType == FileSystemEntityType.notFound) return const {};

    final result = <String, String>{};
    await for (final entity in dir.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is! File) {
        throw const RawCustodyFormatException(
          'non-file entry in marker folder',
        );
      }
      final expectedSessionId = _decodeStrictFileName(name);
      final map = _readValidatedJson(entity);
      final sessionId = map['sessionId'];
      final userId = map['userId'];
      if (sessionId is! String || sessionId != expectedSessionId) {
        throw const RawCustodyFormatException('marker sessionId mismatch');
      }
      if (userId is! String || userId.isEmpty) {
        throw const RawCustodyFormatException('marker userId missing');
      }
      result[sessionId] = userId;
    }
    return result;
  }

  /// Reads and validates one session's durable owner marker without following
  /// symlinks. Returns null only when no marker exists yet.
  static String? readMarkerOwner(String dirPath, String sessionId) {
    final dir = _markerDir(dirPath);
    if (_requireAbsentOrDirectory(dir, 'marker') ==
        FileSystemEntityType.notFound) {
      return null;
    }
    final file = _markerFile(dirPath, sessionId);
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'marker entry is not a regular file',
      );
    }
    final map = _readValidatedJson(file);
    final recordedSession = map['sessionId'];
    final recordedOwner = map['userId'];
    if (recordedSession is! String ||
        recordedSession != sessionId ||
        recordedOwner is! String ||
        recordedOwner.isEmpty) {
      throw const RawCustodyFormatException('invalid session owner marker');
    }
    return recordedOwner;
  }

  /// Returns raw marker bytes when a regular marker file exists, else null.
  static Future<List<int>?> readMarkerBytesIfPresent(
    String dirPath,
    String sessionId,
  ) async {
    final dir = _markerDir(dirPath);
    if (_requireAbsentOrDirectory(dir, 'marker') ==
        FileSystemEntityType.notFound) {
      return null;
    }
    final file = _markerFile(dirPath, sessionId);
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'marker entry is not a regular file',
      );
    }
    return file.readAsBytes();
  }

  /// Writes a durable owner marker atomically using the legacy JSON shape.
  static Future<void> writeMarker(
    String dirPath,
    String sessionId,
    String ownerId,
  ) async {
    _validateIdentifier(sessionId);
    if (ownerId.isEmpty) {
      throw const RawCustodyFormatException('empty marker ownerId');
    }
    await _atomicWriteJson(
      _markerDir(dirPath),
      _markerFile(dirPath, sessionId),
      {'sessionId': sessionId, 'userId': ownerId},
      rootLabel: 'marker',
    );
  }

  /// Restores prior marker bytes (or removes a newly written file) on rollback.
  static Future<void> restoreMarkerBytes(
    String dirPath,
    String sessionId,
    List<int>? previousBytes,
  ) async {
    if (previousBytes == null) {
      await removeMarker(dirPath, sessionId);
      return;
    }
    await _atomicWriteBytes(
      _markerDir(dirPath),
      _markerFile(dirPath, sessionId),
      previousBytes,
      rootLabel: 'marker',
    );
  }

  static Future<void> removeMarker(String dirPath, String sessionId) async {
    final dir = _markerDir(dirPath);
    if (_requireAbsentOrDirectory(dir, 'marker') ==
        FileSystemEntityType.notFound) {
      return;
    }
    final file = _markerFile(dirPath, sessionId);
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return;
    if (type != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'marker entry is not a regular file',
      );
    }
    await file.delete();
  }

  /// Records deletion tombstones keyed by session ID and owner generation.
  /// Tombstones are retained even when a fresh coordinator reuses the ID so
  /// unproven direct callbacks and stale generations remain rejected.
  static void recordDeletedSessions(
    String dirPath,
    Iterable<String> sessionIds, {
    required String ownerId,
    required int deletedAtGeneration,
  }) {
    final key = _dirKey(dirPath);
    final map = _deletedSessionTombstones.putIfAbsent(
      key,
      () => <String, _DeletedSessionTombstone>{},
    );
    for (final id in sessionIds) {
      if (id.isEmpty) continue;
      final existing = map[id];
      if (existing == null ||
          deletedAtGeneration >= existing.deletedAtGeneration) {
        map[id] = _DeletedSessionTombstone(
          ownerId: ownerId,
          deletedAtGeneration: deletedAtGeneration,
        );
      }
    }
  }

  static bool isSessionDeleted(String dirPath, String sessionId) =>
      _deletedSessionTombstones[_dirKey(dirPath)]?.containsKey(sessionId) ??
      false;

  static int currentDeleteGeneration(String dirPath, String ownerId) =>
      _ownerDeleteGenerations[_dirKey(dirPath)]?[ownerId] ?? 0;

  static int bumpDeleteGeneration(String dirPath, String ownerId) {
    final map = _ownerDeleteGenerations.putIfAbsent(
      _dirKey(dirPath),
      () => <String, int>{},
    );
    final next = (map[ownerId] ?? 0) + 1;
    map[ownerId] = next;
    return next;
  }

  /// Acquires an in-memory-only fence token for a short local cleanup barrier.
  static DeleteFenceToken? beginInMemoryDeleteFence(
    String? dirPath,
    String ownerId,
  ) {
    if (dirPath == null || dirPath.isEmpty || ownerId.isEmpty) return null;
    final key = _dirKey(dirPath);
    final state = _fenceState(key, ownerId);
    final attemptId = ++_nextFenceAttemptId;
    state.activeAttempts.add(attemptId);
    return DeleteFenceToken._(
      dirPath: key,
      ownerId: ownerId,
      attemptId: attemptId,
    );
  }

  /// Releases only the caller's in-memory fence token without altering durable
  /// receipts or other overlapping attempts.
  static void releaseInMemoryDeleteFence(DeleteFenceToken? token) {
    if (token == null) return;
    _deleteFences[token.dirPath]?[token.ownerId]?.activeAttempts.remove(
      token.attemptId,
    );
  }

  /// Establishes both in-memory AND durable delete protection before remote
  /// side effects run. Fails closed if the fence root or entry is untrusted
  /// or cannot be persisted.
  static Future<DeleteFenceToken> beginDurableDeleteFence(
    String dirPath,
    String ownerId, {
    String reason = 'delete_in_progress',
  }) async {
    _validateIdentifier(ownerId);
    final key = _dirKey(dirPath);
    final dir = _deleteFenceDir(key);
    final target = _deleteFenceFile(key, ownerId);
    final dirType = _requireAbsentOrDirectory(dir, 'delete fence');
    final targetType = dirType == FileSystemEntityType.notFound
        ? FileSystemEntityType.notFound
        : FileSystemEntity.typeSync(target.path, followLinks: false);
    if (targetType != FileSystemEntityType.notFound &&
        targetType != FileSystemEntityType.file) {
      throw const RawCustodyFormatException(
        'delete fence entry is not a file',
      );
    }

    final state = _fenceState(key, ownerId);
    if (!state.isActive && !state.quarantined) {
      if (targetType == FileSystemEntityType.notFound) {
        await _atomicWriteJson(
          dir,
          target,
          {
            'userId': ownerId,
            'reason': reason,
            'retryable': true,
            'updatedAt': DateTime.now().toUtc().toIso8601String(),
          },
          rootLabel: 'delete fence',
        );
        state.createdDurableFile = true;
      } else {
        // Pre-existing retryable receipt stays authoritative across retries.
        state.createdDurableFile = false;
      }
    }
    final attemptId = ++_nextFenceAttemptId;
    state.activeAttempts.add(attemptId);
    return DeleteFenceToken._(
      dirPath: key,
      ownerId: ownerId,
      attemptId: attemptId,
    );
  }

  /// Releases only a definite pre-side-effect attempt. Never clears another
  /// active attempt, a quarantined owner, or a pre-existing durable receipt.
  static Future<void> abortPreSideEffectDeleteFence(
    DeleteFenceToken? token,
  ) async {
    if (token == null) return;
    final state = _deleteFences[token.dirPath]?[token.ownerId];
    if (state == null) return;
    state.activeAttempts.remove(token.attemptId);
    if (state.isActive || state.quarantined) return;
    if (!state.createdDurableFile) return;

    state.createdDurableFile = false;
    final dir = _deleteFenceDir(token.dirPath);
    if (_requireAbsentOrDirectory(dir, 'delete fence') ==
        FileSystemEntityType.notFound) {
      return;
    }
    final file = _deleteFenceFile(token.dirPath, token.ownerId);
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.file) {
      await file.delete();
    } else if (type != FileSystemEntityType.notFound) {
      throw const RawCustodyFormatException(
        'delete fence entry is not a file',
      );
    }
  }

  /// Persists a sticky retryable deletion receipt so raw writes stay blocked
  /// across process restarts until deletion cleanup completes.
  static Future<void> quarantineDeleteFence(
    String dirPath,
    String ownerId, {
    required String reason,
    DeleteFenceToken? token,
  }) async {
    _validateIdentifier(ownerId);
    final key = _dirKey(dirPath);
    final state = _fenceState(key, ownerId);
    state.quarantined = true;
    state.createdDurableFile = false;
    if (token != null && token.dirPath == key && token.ownerId == ownerId) {
      state.activeAttempts.remove(token.attemptId);
    }
    await _atomicWriteJson(
      _deleteFenceDir(key),
      _deleteFenceFile(key, ownerId),
      {
        'userId': ownerId,
        'reason': reason,
        'retryable': true,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      },
      rootLabel: 'delete fence',
    );
  }

  static Future<void> completeDeleteFence(
    String dirPath,
    String ownerId, {
    DeleteFenceToken? token,
  }) async {
    _validateIdentifier(ownerId);
    final key = _dirKey(dirPath);
    final state = _deleteFences[key]?[ownerId];
    if (token != null &&
        state != null &&
        token.dirPath == key &&
        token.ownerId == ownerId) {
      state.activeAttempts.remove(token.attemptId);
    }
    if (state != null && state.isActive) return;

    final dir = _deleteFenceDir(key);
    final dirType = _requireAbsentOrDirectory(dir, 'delete fence');
    if (dirType != FileSystemEntityType.notFound) {
      final file = _deleteFenceFile(key, ownerId);
      final type = FileSystemEntity.typeSync(file.path, followLinks: false);
      if (type == FileSystemEntityType.file) {
        await file.delete();
      } else if (type != FileSystemEntityType.notFound) {
        throw const RawCustodyFormatException(
          'delete fence entry is not a file',
        );
      }
    }
    if (state != null) {
      state.quarantined = false;
      state.createdDurableFile = false;
    }
  }

  /// Checks both in-memory fences and durable disk receipts (fail-closed on
  /// dangling symlink roots or non-directory/non-file entries).
  static bool isOwnerFenced(String dirPath, String ownerId) {
    if (ownerId.isEmpty) return false;
    final key = _dirKey(dirPath);
    final state = _deleteFences[key]?[ownerId];
    if (state != null && (state.isActive || state.quarantined)) return true;

    final dir = _deleteFenceDir(key);
    final dirType = FileSystemEntity.typeSync(dir.path, followLinks: false);
    if (dirType == FileSystemEntityType.notFound) return false;
    if (dirType != FileSystemEntityType.directory) return true;

    final file = _deleteFenceFile(key, ownerId);
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    return type != FileSystemEntityType.notFound;
  }

  static String? _assertWriteAllowedAndReadMarker({
    required String dirPath,
    required String sessionId,
    required String? ownerId,
    required String? existingRowOwner,
    int? deleteGeneration,
  }) {
    _validateIdentifier(sessionId);
    final key = _dirKey(dirPath);
    if (deleteGeneration != null) {
      if (ownerId == null || ownerId.isEmpty) {
        throw StateError('Owner required for generation-checked raw write');
      }
      if (deleteGeneration != currentDeleteGeneration(key, ownerId)) {
        throw StateError('Session invalidated by account deletion');
      }
    }
    if (ownerId != null && ownerId.isNotEmpty && isOwnerFenced(key, ownerId)) {
      throw StateError('Account deletion pending for owner');
    }
    if (existingRowOwner != null && existingRowOwner.isNotEmpty) {
      if (isOwnerFenced(key, existingRowOwner)) {
        throw StateError('Account deletion pending for session owner');
      }
      if (ownerId != null &&
          ownerId.isNotEmpty &&
          existingRowOwner != ownerId) {
        throw StateError('Workout session belongs to another account');
      }
    }

    final markerOwner = readMarkerOwner(key, sessionId);
    if (markerOwner != null) {
      if (isOwnerFenced(key, markerOwner)) {
        throw StateError('Account deletion pending for marker owner');
      }
      if (ownerId != null && ownerId.isNotEmpty && markerOwner != ownerId) {
        throw StateError('Session owner marker belongs to another account');
      }
    }

    final tombstone = _deletedSessionTombstones[key]?[sessionId];
    if (tombstone != null) {
      // Retain deletion lineage across session-ID reuse: only a fresh,
      // generation-bound coordinator for the same owner may write; unproven
      // direct callbacks (null owner/generation) and stale generations stay
      // rejected for both GPS and steps.
      final canWriteReused =
          deleteGeneration != null &&
          ownerId != null &&
          ownerId.isNotEmpty &&
          tombstone.ownerId == ownerId &&
          deleteGeneration >= tombstone.deletedAtGeneration &&
          deleteGeneration == currentDeleteGeneration(key, ownerId) &&
          !isOwnerFenced(key, ownerId) &&
          (existingRowOwner == null || existingRowOwner == ownerId) &&
          (markerOwner == null || markerOwner == ownerId);
      if (!canWriteReused) {
        throw StateError('Session has been deleted');
      }
    }
    return markerOwner;
  }

  /// Synchronous custody guard shared by Isar `writeTxn` commit barriers.
  static void assertRawWriteAllowedSync({
    required String dirPath,
    required String sessionId,
    required String? ownerId,
    required String? existingRowOwner,
    int? deleteGeneration,
  }) {
    _assertWriteAllowedAndReadMarker(
      dirPath: dirPath,
      sessionId: sessionId,
      ownerId: ownerId,
      existingRowOwner: existingRowOwner,
      deleteGeneration: deleteGeneration,
    );
  }

  /// Enforces owner/marker/fence/tombstone checks before writing raw data.
  /// When [ownerId] is provided and no marker exists yet, writes the durable
  /// owner marker so marker-only sessions survive cold restart.
  static Future<void> assertAndBootstrapRawWrite({
    required String dirPath,
    required String sessionId,
    required String? ownerId,
    required String? existingRowOwner,
    int? deleteGeneration,
  }) async {
    final key = _dirKey(dirPath);
    final markerOwner = _assertWriteAllowedAndReadMarker(
      dirPath: key,
      sessionId: sessionId,
      ownerId: ownerId,
      existingRowOwner: existingRowOwner,
      deleteGeneration: deleteGeneration,
    );
    if (markerOwner == null && ownerId != null && ownerId.isNotEmpty) {
      await writeMarker(key, sessionId, ownerId);
    }
  }
}
