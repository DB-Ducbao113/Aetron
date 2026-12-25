import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Display-only cache. The canonical row and its sync payload remain authoritative.
abstract final class LocalCalorieProofStore {
  static const _maxFileBytes = 4 * 1024 * 1024;
  static const _maxFiles = 1024;
  static const _maxTotalBytes = 32 * 1024 * 1024;
  static final _writes = AsyncSerialQueue();
  @visibleForTesting
  static Future<void> Function()? beforeProofRename;
  static Directory? _directory;
  static int _bootstrapGeneration = 0;
  static int _deleteRevision = 0;
  static final Map<String, int> _ownerGeneration = {};
  static final Map<String, int> _sessionGeneration = {};
  static final Set<String> _deletedOwners = {};
  static final Set<String> _deletedSessions = {};

  /// Explicitly starts a fresh owner lifecycle after account deletion.
  static Future<void> beginOwnerLifecycle(String ownerId) {
    final revision = _deleteRevision;
    return _writes.run(() async {
      if (revision != _deleteRevision) {
        throw StateError('Deletion raced lifecycle');
      }
      _deletedOwners.remove(ownerId);
    });
  }

  /// Starts a fresh session lifecycle and returns a scoped write token.
  static Future<CalorieProofLifecycle> beginSessionLifecycle({
    required String ownerId,
    required String sessionId,
  }) async {
    final revision = _deleteRevision;
    late CalorieProofLifecycle token;
    await _writes.run(() async {
      if (revision != _deleteRevision || _deletedOwners.contains(ownerId)) {
        throw StateError('Deletion raced lifecycle or owner is inactive');
      }
      final key = '${_ownerPrefix(ownerId)}${_digest(sessionId)}';
      _deletedSessions.remove(key);
      token = CalorieProofLifecycle._(
        ownerId,
        key,
        _bootstrapGeneration,
        _ownerGeneration[ownerId] ?? 0,
        _sessionGeneration[key] ?? 0,
      );
    });
    return token;
  }

  static bool _allowed(
    String owner,
    String key,
    CalorieProofLifecycle? token,
    int bootstrap,
    int ownerGeneration,
    int sessionGeneration,
  ) {
    if (bootstrap != _bootstrapGeneration ||
        ownerGeneration != (_ownerGeneration[owner] ?? 0) ||
        sessionGeneration != (_sessionGeneration[key] ?? 0) ||
        _deletedOwners.contains(owner) ||
        _deletedSessions.contains(key)) {
      return false;
    }
    if (ownerGeneration == 0 && sessionGeneration == 0 && token == null) {
      return true;
    }
    return token != null &&
        token._owner == owner &&
        token._key == key &&
        token._bootstrap == bootstrap &&
        token._ownerGeneration == ownerGeneration &&
        token._sessionGeneration == sessionGeneration;
  }

  static final Map<String, Map<String, dynamic>> _proofs = {};
  static final Map<String, _CachedProof> _validated = {};
  static final Map<String, (int, int)> _observed = {};

  static String _digest(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();
  static String _ownerPrefix(String owner) => '${_digest(owner)}-';
  static String _key(WorkoutSession s) =>
      '${_ownerPrefix(s.userId)}${_digest(s.id)}';
  static String _facts(WorkoutSession s, {bool measurementOnly = false}) =>
      _digest([
        s.userId,
        s.id,
        s.activityType,
        s.startedAt.toUtc().microsecondsSinceEpoch,
        s.endedAt.toUtc().microsecondsSinceEpoch,
        s.durationSec,
        s.movingTimeSec,
        s.distanceKm,
        s.steps,
        s.avgSpeedKmh,
        s.caloriesKcal,
        s.mode,
        s.filteredRouteJson,
        s.matchedRouteJson,
        s.routeMatchStatus,
        s.routeMatchConfidence,
        s.routeDistanceSource,
        s.matchedDistanceKm,
        measurementOnly ? _measurementMetadata(s) : s.routeMatchMetricsJson,
        s.gpsAnalysis.toJson(),
        [for (final lap in s.lapSplits) lap.toJson()],
      ]);

  static Object _measurementMetadata(WorkoutSession session) {
    final data = ScientificResultMetadata.decode(session.routeMatchMetricsJson);
    final summary = data['client_research_summary'];
    final source = summary is Map && summary['audit'] is Map
        ? summary['audit'] as Map
        : data;
    final audit = Map<String, dynamic>.from(source)
      ..remove('achievement_eligibility');
    return [audit, session.measurementCoverage.coverage?.toJson()];
  }

  static bool sameFacts(WorkoutSession left, WorkoutSession right) {
    try {
      return _facts(left) == _facts(right);
    } catch (_) {
      return false;
    }
  }

  static void clear() {
    _bootstrapGeneration++;
    _proofs.clear();
    _validated.clear();
    _observed.clear();
    _directory = null;
  }

  static Future<void> bootstrap(Directory documents) {
    final generation = ++_bootstrapGeneration;
    final revision = _deleteRevision;
    return _writes.run(() async {
      if (generation != _bootstrapGeneration) return;
      if (revision == _deleteRevision) {
        _deletedOwners.clear();
        _deletedSessions.clear();
      }
      _proofs.clear();
      _validated.clear();
      _observed.clear();
      _directory = Directory(p.join(documents.path, 'local_calorie_proofs_v1'));
      try {
        if (!await _directory!.exists()) return;
        var count = 0;
        var totalBytes = 0;
        await for (final entry in _directory!.list(followLinks: false)) {
          if (entry is! File ||
              !RegExp(
                r'^[a-f0-9]{64}-[a-f0-9]{64}\.json$',
              ).hasMatch(p.basename(entry.path))) {
            continue;
          }
          if (++count > _maxFiles) {
            _proofs.clear();
            return;
          }
          final length = await entry.length();
          totalBytes += length;
          if (totalBytes > _maxTotalBytes) {
            _proofs.clear();
            return;
          }
          if (length > _maxFileBytes) continue;
          try {
            final value = jsonDecode(await entry.readAsString());
            if (value is Map<String, dynamic> && value['version'] == 1) {
              final stat = await entry.stat();
              if (stat.size != length) continue;
              final key = p.basenameWithoutExtension(entry.path);
              _proofs[key] = value;
              _observed[key] = (
                stat.size,
                stat.modified.toUtc().microsecondsSinceEpoch,
              );
            }
          } catch (_) {
            /* Invalid cache entries are unavailable. */
          }
        }
      } catch (_) {
        _proofs.clear();
      }
    });
  }

  static Future<void> save(
    WorkoutSession session,
    Map<String, Object?> proof, {
    CalorieProofLifecycle? lifecycle,
  }) {
    final owner = session.userId;
    final key = _key(session);
    final bootstrap = _bootstrapGeneration;
    final ownerGeneration = _ownerGeneration[owner] ?? 0;
    final sessionGeneration = _sessionGeneration[key] ?? 0;
    return _writes.run(() async {
      if (!_allowed(
        owner,
        key,
        lifecycle,
        bootstrap,
        ownerGeneration,
        sessionGeneration,
      )) {
        return;
      }
      try {
        await _save(
          session,
          proof,
          () => _allowed(
            owner,
            key,
            lifecycle,
            bootstrap,
            ownerGeneration,
            sessionGeneration,
          ),
        );
      } catch (_) {
        // Display evidence must not prevent canonical workout persistence.
      }
    });
  }

  static Future<void> _save(
    WorkoutSession session,
    Map<String, Object?> proof,
    bool Function() stillAllowed,
  ) async {
    final dir = _directory;
    if (dir == null) return;
    final record = <String, dynamic>{
      'version': 1,
      'facts': _facts(session),
      'measurement_facts': _facts(session, measurementOnly: true),
      'proof': proof,
    };
    // Refuse to persist evidence which does not resolve against the final row.
    if (_resolve(session, record) == null) return;
    final encoded = utf8.encode(jsonEncode(record));
    if (encoded.length > _maxFileBytes) return;
    final key = _key(session);
    File? temp;
    try {
      await dir.create(recursive: true);
      var total = 0;
      var count = 0;
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is! File ||
            !RegExp(
              r'^[a-f0-9]{64}-[a-f0-9]{64}\.json$',
            ).hasMatch(p.basename(entry.path))) {
          continue;
        }
        if (p.basename(entry.path) == '$key.json') continue;
        count++;
        total += await entry.length();
        if (count >= _maxFiles || total + encoded.length > _maxTotalBytes) {
          return;
        }
      }
      temp = File(
        p.join(dir.path, '$key.${DateTime.now().microsecondsSinceEpoch}.tmp'),
      );
      await temp.writeAsBytes(encoded, flush: true);
      await beforeProofRename?.call();
      if (!stillAllowed()) {
        await temp.delete();
        return;
      }
      await temp.rename(p.join(dir.path, '$key.json'));
      _proofs[key] = record;
      final stat = await File(p.join(dir.path, '$key.json')).stat();
      final modified = stat.modified.toUtc().microsecondsSinceEpoch;
      _observed[key] = (stat.size, modified);
      final resolved = _resolve(session, record);
      if (resolved != null) {
        _validated[key] = _CachedProof(
          stat.size,
          modified,
          _facts(session),
          resolved,
        );
      }
    } catch (_) {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (_) {
        /* Ignore orphan temp. */
      }
    }
  }

  static Future<void> removeSession({
    required String ownerId,
    required String sessionId,
  }) {
    final key = '${_ownerPrefix(ownerId)}${_digest(sessionId)}';
    _deleteRevision++;
    _sessionGeneration[key] = (_sessionGeneration[key] ?? 0) + 1;
    _deletedSessions.add(key);
    return _writes.run(() => _removeSession(ownerId, sessionId));
  }

  static Future<void> saveProof(
    WorkoutSession session,
    Map<String, Object?> proof, {
    CalorieProofLifecycle? lifecycle,
  }) => save(session, proof, lifecycle: lifecycle);
  static LocalCalorieProofResult? resolveForWorkout(WorkoutSession session) {
    final directory = _directory;
    final key = _key(session);
    if (directory == null || !_proofs.containsKey(key)) return null;
    try {
      final path = p.join(directory.path, '$key.json');
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.file) {
        _proofs.remove(key);
        _validated.remove(key);
        return null;
      }
      final file = File(path);
      final stat = file.statSync();
      if (stat.size > _maxFileBytes) {
        _proofs.remove(key);
        _validated.remove(key);
        return null;
      }
      final facts = _facts(session);
      final modified = stat.modified.toUtc().microsecondsSinceEpoch;
      final cached = _validated[key];
      if (cached != null &&
          cached.size == stat.size &&
          cached.modified == modified &&
          cached.facts == facts) {
        return cached.result;
      }
      if (_observed[key] != (stat.size, modified)) {
        _proofs.remove(key);
        _validated.remove(key);
        _observed.remove(key);
        return null;
      }
      final result = _resolve(session, _proofs[key]!);
      if (result != null) {
        _validated[key] = _CachedProof(stat.size, modified, facts, result);
      }
      return result;
    } catch (_) {
      _proofs.remove(key);
      _validated.remove(key);
      return null;
    }
  }

  static Future<void> _removeSession(String owner, String id) async {
    final key = '${_ownerPrefix(owner)}${_digest(id)}';
    _proofs.remove(key);
    _validated.remove(key);
    _observed.remove(key);
    final dir = _directory;
    if (dir == null) return;
    if (!await dir.exists()) return;
    await for (final entry in dir.list(followLinks: false)) {
      final name = p.basename(entry.path);
      if (entry is File &&
          name.startsWith('$key.') &&
          (name == '$key.json' || name.endsWith('.tmp'))) {
        await entry.delete();
      }
    }
  }

  static Future<void> removeOwner(String owner) {
    _deleteRevision++;
    _ownerGeneration[owner] = (_ownerGeneration[owner] ?? 0) + 1;
    _deletedOwners.add(owner);
    return _writes.run(() => _removeOwner(owner));
  }

  static Future<void> _removeOwner(String owner) async {
    final prefixes = {
      _ownerPrefix(owner),
      '${sha256.convert(utf8.encode(owner))}-',
    };
    _proofs.removeWhere((key, _) => prefixes.any(key.startsWith));
    _validated.removeWhere((key, _) => prefixes.any(key.startsWith));
    _observed.removeWhere((key, _) => prefixes.any(key.startsWith));
    final dir = _directory;
    if (dir == null || !await dir.exists()) return;
    await for (final entry in dir.list(followLinks: false)) {
      final name = p.basename(entry.path);
      if (entry is File &&
          prefixes.any(name.startsWith) &&
          (name.endsWith('.json') || name.endsWith('.tmp'))) {
        await entry.delete();
      }
    }
  }

  static LocalCalorieProofResult? resolve(WorkoutSession session) {
    final record = _proofs[_key(session)];
    return record == null ? null : _resolve(session, record);
  }

  static LocalCalorieProofResult? _resolve(
    WorkoutSession session,
    Map<String, dynamic> record,
  ) {
    try {
      if (record['version'] != 1 ||
          (record['facts'] != _facts(session) &&
              record['measurement_facts'] !=
                  _facts(session, measurementOnly: true))) {
        return null;
      }
      final proof = record['proof'] as Map;
      final coverageResult = session.measurementCoverage;
      final c = coverageResult.coverage;
      final data = ScientificResultMetadata.decode(
        session.routeMatchMetricsJson,
      );
      final summary = data['client_research_summary'];
      final audit = summary is Map && summary['audit'] is Map
          ? summary['audit'] as Map
          : data;
      final ledger = audit['adaptive_tracking'] as Map;
      final ledgerEdges = (ledger['eligibility_gps_edges'] as Map);
      if (proof['version'] != 1 ||
          !{'timer', 'capture'}.contains(proof['basis']) ||
          !coverageResult.isValid ||
          c == null ||
          c.clockBasis.captureClockMapping !=
              CaptureClockMapping.compatibleUtcWall ||
          c.clockBasis.wallClockReversalObserved ||
          c.weightProvenance != WeightProvenance.userProfile ||
          c.weightKgUsed == null ||
          !c.weightKgUsed!.isFinite ||
          c.weightKgUsed! <= 0 ||
          c.weightKgUsed! > kMeasurementMaxWeightKg ||
          !c.movingSupportSources.contains(
            MovingSupportSource.gpsAcceptedEdgeTicks,
          ) ||
          !{
            'walking',
            'running',
            'cycling',
          }.contains(session.activityType.toLowerCase()) ||
          !session.distanceKm.isFinite ||
          session.distanceKm <= 0 ||
          ledger['session_id'] != session.id ||
          ledger['activity_type'] != session.activityType.toLowerCase() ||
          ledger['calories_available'] != false ||
          !isSavedCalorieSnapshotSafe(ledger) ||
          ledgerEdges['version'] != 1 ||
          ledgerEdges['complete'] != true ||
          proof['elapsed_active_us'] is! int ||
          (proof['elapsed_active_us'] as int) ~/ 1000 != c.elapsedActiveMs ||
          proof['supported_moving_ms'] != c.supportedMovingMs) {
        return null;
      }
      final edges = proof['edges'] as List;
      final lanes = proof['lanes'] as Map;
      final stationary = proof['stationary'] as List;
      final native = proof['native'] as List;
      final canonical = ledgerEdges['edges'] as List;
      final epochs = ledger['epochs'] as List;
      final admitted = <String, Map>{};
      for (final raw in canonical) {
        final edge = raw as Map;
        final key = '${edge['start_us']}:${edge['end_us']}';
        if (admitted.containsKey(key)) {
          return null;
        }
        admitted[key] = edge;
      }
      if (edges.isEmpty ||
          edges.length > 8192 ||
          !_validSpans(stationary, proof['elapsed_active_us'] as int) ||
          !_validSpans(native, proof['elapsed_active_us'] as int)) {
        return null;
      }
      var totalUs = 0;
      var metres = 0.0;
      var previousActiveEnd = -1;
      var previousWallEnd = -1;
      var previousGeneration = -1;
      Map? previousCapture;
      final checkedLanes = <int>{};
      final seen = <String>{};
      for (final item in edges) {
        final e = item as Map;
        final start = e['start'] as Map;
        final end = e['end'] as Map;
        final a = start['active_us'] as int;
        final b = end['active_us'] as int;
        final wallA = e['wall_start_us'] as int;
        final wallB = e['wall_end_us'] as int;
        final wallReceipt = e['wall_receipt_us'] as int;
        final laneId = e['lane'] as int;
        final lane = lanes['$laneId'] as Map;
        if (checkedLanes.add(laneId) &&
            (!_validSpans(
                  lane['ticks'] as List,
                  proof['elapsed_active_us'] as int,
                ) ||
                !_validEvents(
                  lane['events'] as List,
                  proof['elapsed_active_us'] as int,
                ))) {
          return null;
        }
        final m = (e['metres'] as num).toDouble();
        final origin = session.startedAt.toUtc().microsecondsSinceEpoch;
        if (a < previousActiveEnd ||
            b <= a ||
            b > proof['elapsed_active_us'] ||
            wallA < previousWallEnd ||
            wallB <= wallA ||
            wallReceipt < wallB ||
            start['utc_us'] != origin + wallA ||
            end['utc_us'] != origin + wallB ||
            end['receipt_utc_us'] != origin + wallReceipt ||
            (start['receipt_utc_us'] as int) < start['utc_us'] ||
            (end['receipt_utc_us'] as int) < end['utc_us'] ||
            (start['receipt_active_us'] as int) -
                    ((start['receipt_utc_us'] as int) -
                        (start['utc_us'] as int)) !=
                a ||
            (end['receipt_active_us'] as int) -
                    ((end['receipt_utc_us'] as int) - (end['utc_us'] as int)) !=
                b ||
            e['generation'] is! int ||
            (e['generation'] as int) < 0 ||
            (e['generation'] as int) < previousGeneration ||
            (start['receipt_active_us'] as int) > proof['elapsed_active_us'] ||
            (end['receipt_active_us'] as int) > proof['elapsed_active_us'] ||
            (previousCapture != null &&
                previousCapture['utc_us'] == start['utc_us'] &&
                (previousCapture['receipt_utc_us'] != start['receipt_utc_us'] ||
                    previousCapture['receipt_active_us'] !=
                        start['receipt_active_us'] ||
                    previousCapture['active_us'] != start['active_us'])) ||
            lane['lane'] != 'gps' ||
            lane['invalid'] != false ||
            a < lane['start_us'] ||
            b > lane['end_us'] ||
            !m.isFinite ||
            m <= 0 ||
            _overlaps(stationary, a, b) ||
            _overlaps(native, a, b)) {
          return null;
        }
        final key = '$wallA:$wallB';
        final x = admitted[key];
        if (!seen.add(key) ||
            x == null ||
            x['meters'] != m ||
            x['supported'] != true ||
            x['epoch'] is! int) {
          return null;
        }
        final epochIndex = x['epoch'] as int;
        if (epochIndex < 0 || epochIndex >= epochs.length) {
          return null;
        }
        final epoch = epochs[epochIndex] as Map;
        if (epoch['source'] != 'gps' ||
            epoch['paused'] != false ||
            wallA < epoch['start_us'] ||
            wallB > epoch['end_us']) {
          return null;
        }
        if (proof['basis'] == 'timer') {
          if (!_covered(lane['ticks'] as List, a, b)) {
            return null;
          }
        } else if (!_eventsCover(lane['events'] as List, a, b)) {
          return null;
        }
        previousActiveEnd = b;
        previousWallEnd = wallB;
        previousGeneration = e['generation'] as int;
        previousCapture = end;
        totalUs += b - a;
        metres += m;
        if (totalUs > c.supportedMovingMs * 1000) {
          return null;
        }
      }
      final movingMs = totalUs ~/ 1000;
      final gpsMetres = audit['gps_live_distance_m'];
      if (movingMs <= 0 ||
          !metres.isFinite ||
          metres <= 0 ||
          gpsMetres is! num ||
          !gpsMetres.isFinite ||
          metres > gpsMetres ||
          metres > session.distanceKm * 1000) {
        return null;
      }
      final epoch = DateTime.utc(1970);
      final profile = UserProfile(
        id: '',
        userId: '',
        weightKg: c.weightKgUsed!,
        heightCm: 0,
        gender: '',
        createdAt: epoch,
        updatedAt: epoch,
      );
      final calculation =
          WorkoutMetricsCalculator.computeCaloriesWithProvenance(
            profile: profile,
            activityType: session.activityType,
            distanceMeters: metres,
            durationSec: session.durationSec,
            elapsedActiveMs: c.elapsedActiveMs,
            supportedMovingMs: movingMs,
          );
      if (calculation.metCode == null ||
          calculation.metValue == null ||
          !calculation.unroundedKcal.isFinite ||
          calculation.unroundedKcal <= 0) {
        return null;
      }
      return LocalCalorieProofResult(
        kcal: calculation.kcal.toDouble(),
        unroundedKcal: calculation.unroundedKcal,
        sourceMetres: metres,
        sourceMovingMs: movingMs,
        weightKg: c.weightKgUsed,
        sources: [
          (
            source: MovingSupportSource.gpsAcceptedEdgeTicks,
            metres: metres,
            movingMs: movingMs,
          ),
        ],
        reason: 'local_gps_partial',
      );
    } catch (_) {
      return null;
    }
  }

  static bool _validSpans(List spans, int elapsedUs) {
    for (final value in spans) {
      if (value is! List ||
          value.length != 2 ||
          value[0] is! int ||
          value[1] is! int ||
          value[0] < 0 ||
          value[1] <= value[0] ||
          value[1] > elapsedUs) {
        return false;
      }
    }
    return true;
  }

  static bool _validEvents(List events, int elapsedUs) {
    var lastUs = -1;
    int? generation, ordinal;
    for (final value in events) {
      if (value is! List ||
          value.length != 4 ||
          value[0] is! int ||
          value[1] is! int ||
          value[2] is! int ||
          value[3] is! bool ||
          value[0] <= lastUs ||
          value[0] > elapsedUs ||
          value[1] < 0 ||
          value[2] < 0 ||
          (generation == value[1] && ordinal != null && value[2] <= ordinal)) {
        return false;
      }
      lastUs = value[0] as int;
      generation = value[1] as int;
      ordinal = value[2] as int;
    }
    return true;
  }

  static bool _overlaps(List spans, int a, int b) => spans.any((raw) {
    final s = raw as List;
    return (s[0] as int) < b && (s[1] as int) > a;
  });
  static bool _covered(List spans, int a, int b) {
    var cursor = a;
    for (final raw in spans) {
      final s = raw as List;
      final x = s[0] as int;
      final y = s[1] as int;
      if (x > cursor) {
        return false;
      }
      if (y > cursor) cursor = y;
      if (cursor >= b) return true;
    }
    return false;
  }

  static bool _eventsCover(List events, int a, int b) {
    var before = -1;
    while (before + 1 < events.length && (events[before + 1] as List)[0] < a) {
      before++;
    }
    if (before < 0) {
      return false;
    }
    var after = before + 1;
    var positive = false;
    while (after < events.length && (events[after] as List)[0] <= b) {
      final e = events[after] as List;
      final previous = events[after - 1] as List;
      if (e[0] == a ||
          e[0] == b ||
          e[3] != true ||
          e[1] != previous[1] ||
          e[2] != previous[2] + 1) {
        return false;
      }
      if (e[3] == true && e[0] > a && e[0] < b) positive = true;
      after++;
    }
    if (after >= events.length) {
      return false;
    }
    final e = events[after] as List;
    final previous = events[after - 1] as List;
    return positive && e[1] == previous[1] && e[2] == previous[2] + 1;
  }
}

class AsyncSerialQueue {
  Future<void> _tail = Future.value();
  Future<void> run(Future<void> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.catchError((Object _) {});
    return result;
  }
}

/// Opaque token for writes belonging to a newly started session lifecycle.
final class CalorieProofLifecycle {
  const CalorieProofLifecycle._(
    this._owner,
    this._key,
    this._bootstrap,
    this._ownerGeneration,
    this._sessionGeneration,
  );
  final String _owner, _key;
  final int _bootstrap, _ownerGeneration, _sessionGeneration;
}

class _CachedProof {
  const _CachedProof(this.size, this.modified, this.facts, this.result);
  final int size, modified;
  final String facts;
  final LocalCalorieProofResult result;
}
