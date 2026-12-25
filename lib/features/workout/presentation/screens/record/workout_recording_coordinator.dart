import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:isar/isar.dart';
import 'package:latlong2/latlong.dart';

final workoutRecordingCoordinatorProvider =
    Provider.autoDispose<WorkoutRecordingCoordinator>((ref) {
      return WorkoutRecordingCoordinator(
        rawTracking: ref.watch(rawTrackingRemoteDataSourceProvider),
        workoutRemote: ref.watch(workoutRemoteDataSourceProvider),
        processingRemote: ref.watch(workoutProcessingRemoteDataSourceProvider),
        currentUserId: () => ref.read(currentUserIdProvider),
      );
    });

class WorkoutRecordingCoordinator {
  WorkoutRecordingCoordinator({
    required RawTrackingRemoteDataSource rawTracking,
    required WorkoutRemoteDataSource workoutRemote,
    required WorkoutProcessingRemoteDataSource processingRemote,
    required String? Function() currentUserId,
    Future<void> Function(LocalGPSPoint)? persistGps,
    Future<void> Function(LocalStepInterval)? persistStep,
    DateTime Function()? snapshotClock,
  }) : _rawTracking = rawTracking,
       _workoutRemote = workoutRemote,
       _processingRemote = processingRemote,
       _currentUserId = currentUserId,
       _persistGps = persistGps ?? LocalDB.saveRawGpsPoint,
       _persistStep = persistStep ?? LocalDB.saveRawStepInterval,
       _usesDefaultPersistGps = persistGps == null,
       _usesDefaultPersistStep = persistStep == null,
       _snapshotClock = snapshotClock ?? DateTime.now;

  final RawTrackingRemoteDataSource _rawTracking;
  final WorkoutRemoteDataSource _workoutRemote;
  final WorkoutProcessingRemoteDataSource _processingRemote;
  final String? Function() _currentUserId;
  final Future<void> Function(LocalGPSPoint) _persistGps;
  final Future<void> Function(LocalStepInterval) _persistStep;
  final bool _usesDefaultPersistGps;
  final bool _usesDefaultPersistStep;
  final DateTime Function() _snapshotClock;
  final _localWrites = <Future<void>>{};
  final _failedLocalWrites = <Future<void> Function()>[];
  final WorkoutTrackingEngine _trackingEngine = const WorkoutTrackingEngine();

  static const int _kRawGpsFlushThreshold = 24;
  static const int _kRawStepFlushThreshold = 6;
  static const Duration _kRawTrackingFlushInterval = Duration(seconds: 5);
  // Full route snapshots are auxiliary recovery data. Raw tracking and
  // local durability retain their independent five-second flush cadence.
  static const Duration _kLiveRouteSnapshotInterval = Duration(seconds: 30);

  final List<LocalGPSPoint> _sessionGps = [];
  final List<LocalStepInterval> _sessionSteps = [];
  final List<_BufferedRawGpsPoint> _pendingRawGpsPoints = [];
  final List<_BufferedRawStepInterval> _pendingRawStepIntervals = [];

  DateTime? _lastRawStepIntervalEnd;
  DateTime? _lastLiveRouteSnapshotAttemptAt;
  String? _activeWorkoutId;
  String? _activeOwnerId;
  int? _activeDeleteGeneration;
  int _lifecycleEpoch = 0;
  bool _ownerInvalidated = false;
  bool _remoteWorkoutShellReady = false;
  bool _isFlushingRawGpsPoints = false;
  bool _isFlushingRawStepIntervals = false;
  bool _isSyncingLiveRouteSnapshot = false;
  bool _hasLocalStorageError = false;
  Timer? _rawTrackingFlushTimer;
  _PendingLiveRouteSnapshot? _pendingLiveRouteSnapshot;

  int get pendingRawGpsPointCount => _pendingRawGpsPoints.length;
  int get pendingRawStepIntervalCount => _pendingRawStepIntervals.length;
  bool get hasLocalStorageError => _hasLocalStorageError;

  Future<void> _persistRaw(Future<void> Function() write) {
    late final Future<void> attempt;
    attempt = Future<void>.sync(write)
        .then<void>(
          (_) {},
          onError: (Object error, StackTrace stack) {
            _failedLocalWrites.add(write);
            _hasLocalStorageError = true;
            debugPrint(
              '[Workout][StorageError] Raw record retained for retry: $error',
            );
          },
        )
        .whenComplete(() => _localWrites.remove(attempt));
    _localWrites.add(attempt);
    return attempt;
  }

  /// Before acknowledging a workout, finish in-flight writes and retry any
  /// failed raw writes once. A failed retry leaves the data in memory and
  /// blocks the terminal save; it is never treated as a durable record.
  Future<void> drainLocalWrites() async {
    while (_localWrites.isNotEmpty) {
      await Future.wait(_localWrites.toList());
    }
    final retries = List<Future<void> Function()>.of(_failedLocalWrites);
    _failedLocalWrites.clear();
    for (final write in retries) {
      _persistRaw(write);
    }
    while (_localWrites.isNotEmpty) {
      await Future.wait(_localWrites.toList());
    }
    _hasLocalStorageError = _failedLocalWrites.isNotEmpty;
    if (_hasLocalStorageError) {
      throw StateError('Raw workout records could not be persisted');
    }
  }

  /// Capture admission order now; later callbacks cannot join this checkpoint.
  Future<Map<String, dynamic>> captureCheckpointEvidence() async {
    final epoch = _lifecycleEpoch;
    final gps = List<LocalGPSPoint>.of(_sessionGps);
    final steps = List<LocalStepInterval>.of(_sessionSteps);
    await drainLocalWrites();
    if (epoch != _lifecycleEpoch) {
      throw StateError('Recording changed during checkpoint');
    }
    int maxId(Iterable<int> ids) => ids.fold(0, (a, b) => a > b ? a : b);
    final stepIdentities = <(int, int), LocalStepInterval>{};
    for (final step in steps) {
      stepIdentities.putIfAbsent((
        step.intervalStart.microsecondsSinceEpoch,
        step.intervalEnd.microsecondsSinceEpoch,
      ), () => step);
    }
    return {
      'version': 1,
      'gps_max_local_id': maxId(gps.map((p) => p.id)),
      'step_max_local_id': maxId(steps.map((s) => s.id)),
      'gps': {
        for (final p in gps)
          (p.timestamp.microsecondsSinceEpoch, p.latitude, p.longitude),
      }.map((p) => [p.$1, p.$2, p.$3]).toList(),
      'steps': stepIdentities.values
          .map(
            (s) => [
              s.intervalStart.microsecondsSinceEpoch,
              s.intervalEnd.microsecondsSinceEpoch,
              s.stepsCount,
              s.deviceSource,
            ],
          )
          .toList(),
    };
  }

  void reset() {
    _lifecycleEpoch++;
    if (_pendingRawGpsPoints.isNotEmpty ||
        _pendingRawStepIntervals.isNotEmpty) {
      debugPrint(
        '[WorkoutRecordingCoordinator] reset called with '
        '${_pendingRawGpsPoints.length} GPS points and '
        '${_pendingRawStepIntervals.length} step intervals pending in memory '
        '(local persistence may still be in flight).',
      );
    }
    _sessionGps.clear();
    _sessionSteps.clear();
    _pendingRawGpsPoints.clear();
    _pendingRawStepIntervals.clear();
    _pendingLiveRouteSnapshot = null;
    _lastRawStepIntervalEnd = null;
    _lastLiveRouteSnapshotAttemptAt = null;
    _activeWorkoutId = null;
    _activeOwnerId = null;
    _activeDeleteGeneration = null;
    _ownerInvalidated = false;
    _remoteWorkoutShellReady = false;
    _isFlushingRawGpsPoints = false;
    _isFlushingRawStepIntervals = false;
    _isSyncingLiveRouteSnapshot = false;
    _hasLocalStorageError = false;
    _rawTrackingFlushTimer?.cancel();
    _rawTrackingFlushTimer = null;
  }

  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {
    final userId = _currentUserId();
    if (sessionId == null ||
        startedAt == null ||
        userId == null ||
        userId.isEmpty) {
      return;
    }
    if (!_bindWorkout(sessionId) || _activeOwnerId != userId) return;
    final epoch = _lifecycleEpoch;

    try {
      await _workoutRemote.createSessionShell(
        id: sessionId,
        userId: userId,
        activityType: activityType,
        mode: mode,
        startedAt: startedAt,
        createdAt: startedAt,
      );
      if (!_isCurrentWorkout(sessionId, epoch)) return;
      _remoteWorkoutShellReady = true;
      debugPrint('[Workout][RemoteShell] ready for session $sessionId');
      _ensurePeriodicFlushTimer();
      await flushPendingRawTracking(workoutId: sessionId, force: true);
      await syncLiveRouteSnapshot(force: true);
    } catch (e) {
      debugPrint('[Workout][RemoteShell] create failed for $sessionId: $e');
    }
  }

  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {
    if (workoutId == null || !_bindWorkout(workoutId)) return;
    final receipt = (receivedAt ?? _snapshotClock()).toUtc();
    final localPoint = LocalGPSPoint()
      ..sessionId = workoutId
      ..localWorkoutId = 0
      ..timestamp = position.timestamp.toUtc()
      ..receivedAt = receipt
      ..latitude = position.latitude
      ..longitude = position.longitude
      ..altitude = position.altitude
      // Preserve signed platform invalidity sentinels for research replay.
      // Suitability filtering belongs to the measurement pipeline.
      ..speed = position.speed
      ..accuracy = position.accuracy
      ..heading = position.heading
      ..headingAccuracy = position.headingAccuracy
      ..speedAccuracy = position.speedAccuracy
      ..altitudeAccuracy = position.altitudeAccuracy
      ..isMocked = position.isMocked
      ..deviceSource = deviceSource
      ..confidence = _trackingEngine.confidenceForAccuracy(
        position.accuracy >= 0 ? position.accuracy : null,
      );

    _sessionGps.add(localPoint);
    final buffered = _BufferedRawGpsPoint(
      workoutId: workoutId,
      timestamp: position.timestamp.toUtc(),
      receivedAt: receipt,
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      speed: position.speed,
      accuracy: position.accuracy,
      heading: position.heading,
      headingAccuracy: position.headingAccuracy,
      speedAccuracy: position.speedAccuracy,
      altitudeAccuracy: position.altitudeAccuracy,
      isMocked: position.isMocked,
      deviceSource: deviceSource,
      localPoint: localPoint,
    );
    final capturedEpoch = _lifecycleEpoch;
    final capturedOwner = _activeOwnerId!;
    final capturedDeleteGeneration = _activeDeleteGeneration;
    buffered.localWriteFuture = _persistRaw(() async {
      await _assertRawCustody(
        workoutId: workoutId,
        capturedOwner: capturedOwner,
        capturedEpoch: capturedEpoch,
        capturedDeleteGeneration: capturedDeleteGeneration,
        // Default LocalDB.saveRawGpsPoint performs the marker/txn custody check
        // itself; keep the pre-call check for custom persistence callbacks.
        checkLocalDb: !_usesDefaultPersistGps,
      );
      if (_usesDefaultPersistGps) {
        await LocalDB.saveRawGpsPoint(
          localPoint,
          ownerId: capturedOwner,
          deleteGeneration: capturedDeleteGeneration,
        );
      } else {
        await _persistGps(localPoint);
      }
      buffered.localWriteSucceeded = true;
    });

    _pendingRawGpsPoints.add(buffered);
    debugPrint(
      '[Workout][RawTracking] buffered raw fix #$pendingRawGpsPointCount: '
      'acc=${position.accuracy.toStringAsFixed(1)}m, '
      'time=${position.timestamp.toUtc().toIso8601String()}',
    );
    _maybeFlushRawTrackingBuffers(workoutId);
  }

  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {
    if (stepsCount <= 0) return;
    if (workoutId == null || !_bindWorkout(workoutId)) return;
    final nowUtc = (observationTime ?? DateTime.now()).toUtc();
    final intervalStart = (_lastRawStepIntervalEnd ?? startedAt ?? nowUtc)
        .toUtc();
    final intervalEnd = nowUtc.isAfter(intervalStart)
        ? nowUtc
        : intervalStart.add(const Duration(milliseconds: 1));

    final localInterval = LocalStepInterval()
      ..sessionId = workoutId
      ..intervalStart = intervalStart
      ..intervalEnd = intervalEnd
      ..stepsCount = stepsCount
      ..deviceSource = deviceSource;
    _sessionSteps.add(localInterval);
    final buffered = _BufferedRawStepInterval(
      workoutId: workoutId,
      intervalStart: intervalStart,
      intervalEnd: intervalEnd,
      stepsCount: stepsCount,
      deviceSource: deviceSource,
    );
    final capturedEpoch = _lifecycleEpoch;
    final capturedOwner = _activeOwnerId!;
    final capturedDeleteGeneration = _activeDeleteGeneration;
    buffered.localInterval = localInterval;
    buffered.localWriteFuture = _persistRaw(() async {
      await _assertRawCustody(
        workoutId: workoutId,
        capturedOwner: capturedOwner,
        capturedEpoch: capturedEpoch,
        capturedDeleteGeneration: capturedDeleteGeneration,
        // Default LocalDB.saveRawStepInterval performs the marker/txn custody
        // check itself; keep the pre-call check for custom persistence callbacks.
        checkLocalDb: !_usesDefaultPersistStep,
      );
      if (_usesDefaultPersistStep) {
        await LocalDB.saveRawStepInterval(
          localInterval,
          ownerId: capturedOwner,
          deleteGeneration: capturedDeleteGeneration,
        );
      } else {
        await _persistStep(localInterval);
      }
      buffered.localWriteSucceeded = true;
    });
    _pendingRawStepIntervals.add(buffered);
    _lastRawStepIntervalEnd = intervalEnd;
    _maybeFlushRawTrackingBuffers(workoutId);
  }

  void markRemoteWorkoutShellReady() {
    final userId = _currentUserId();
    if (userId == null ||
        userId.isEmpty ||
        (_activeOwnerId != null && _activeOwnerId != userId)) {
      return;
    }
    _activeOwnerId ??= userId;
    _remoteWorkoutShellReady = true;
    _ensurePeriodicFlushTimer();
    final workoutId = _activeWorkoutId;
    if (workoutId != null && workoutId.isNotEmpty) {
      unawaited(flushPendingRawTracking(workoutId: workoutId, force: true));
    }
  }

  void queueLiveRouteSnapshot({
    required String? workoutId,
    required List<List<LatLng>> routeSegments,
    required double lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) {
    if (workoutId == null || !_bindWorkout(workoutId)) return;

    final now = _snapshotClock();
    final lastAttempt = _lastLiveRouteSnapshotAttemptAt;
    if (lastAttempt != null &&
        now.difference(lastAttempt) < _kLiveRouteSnapshotInterval) {
      return;
    }

    _pendingLiveRouteSnapshot = _PendingLiveRouteSnapshot(
      workoutId: workoutId,
      routeSegments: routeSegments
          .where((segment) => segment.isNotEmpty)
          .map((segment) => List<LatLng>.from(segment))
          .toList(growable: false),
      lastGpsGapDurationSec: lastGpsGapDurationSec,
      isGpsSignalWeak: isGpsSignalWeak,
    );
    _ensurePeriodicFlushTimer();
    unawaited(syncLiveRouteSnapshot(force: false));
  }

  Future<void> flushPendingRawTracking({
    required String workoutId,
    required bool force,
  }) async {
    if (kIsWeb) {
      return; // web has no Isar; raw points uploaded via live snapshot
    }
    if (!_remoteWorkoutShellReady || !_bindWorkout(workoutId)) return;
    final epoch = _lifecycleEpoch;
    if (!_isCurrentWorkout(workoutId, epoch)) return;

    // A forced final flush must observe a previously started batch settling.
    if (force) {
      var waitCycles = 0;
      while ((_isFlushingRawGpsPoints || _isFlushingRawStepIntervals) &&
          waitCycles < 50) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        waitCycles++;
      }
      if (!_isCurrentWorkout(workoutId, epoch)) return;
    }

    if ((force || _pendingRawGpsPoints.length >= _kRawGpsFlushThreshold) &&
        !_isFlushingRawGpsPoints) {
      _isFlushingRawGpsPoints = true;
      try {
        final memoryBatch = _pendingRawGpsPoints
            .where((p) => p.workoutId == workoutId)
            .toList(growable: false);
        await Future.wait(
          memoryBatch.map((p) => p.localWriteFuture).whereType<Future<void>>(),
        );
        if (!_isCurrentWorkout(workoutId, epoch)) return;
        if (memoryBatch.any((p) => !p.localWriteSucceeded)) {
          throw StateError('GPS batch waiting for durable local persistence');
        }
        var payloadsToUpload = memoryBatch
            .map((point) => point.toPayload(workoutId))
            .toList(growable: false);
        List<int> localIdsToMark = [];
        if (memoryBatch.isEmpty && force) {
          final unsyncedLocal = await LocalDB.getUnsyncedGpsPointsForSession(
            workoutId,
          );
          localIdsToMark = unsyncedLocal
              .map((point) => point.id)
              .where((id) => id != Isar.autoIncrement)
              .toList(growable: false);
          payloadsToUpload = unsyncedLocal
              .map(LocalDB.rawGpsPointToPayload)
              .toList(growable: false);
        }
        if (!_isCurrentWorkout(workoutId, epoch)) return;

        if (payloadsToUpload.isNotEmpty) {
          await _rawTracking.saveRawGpsPoints(payloadsToUpload);
          if (!_isCurrentWorkout(workoutId, epoch)) return;
          if (memoryBatch.isNotEmpty) {
            final pendingWrites = memoryBatch
                .map((p) => p.localWriteFuture)
                .whereType<Future<void>>()
                .toList(growable: false);
            if (pendingWrites.isNotEmpty) {
              await Future.wait(pendingWrites);
            }
            if (!_isCurrentWorkout(workoutId, epoch)) return;
            final durableBatch = memoryBatch
                .where((point) => point.localWriteSucceeded)
                .toList(growable: false);
            final persistedIds = durableBatch
                .map((point) => point.persistedLocalId)
                .whereType<int>()
                .toList(growable: false);
            if (persistedIds.isNotEmpty) {
              await LocalDB.markGpsPointsAsSyncedByIds(
                sessionId: workoutId,
                pointIds: persistedIds,
              );
            }
            if (!_isCurrentWorkout(workoutId, epoch)) return;
            final acked = Set<_BufferedRawGpsPoint>.identity()
              ..addAll(durableBatch);
            _pendingRawGpsPoints.removeWhere(acked.contains);
          } else if (localIdsToMark.isNotEmpty) {
            await LocalDB.markGpsPointsAsSyncedByIds(
              sessionId: workoutId,
              pointIds: localIdsToMark,
            );
          }
          debugPrint(
            '[Workout][RawTracking] uploaded ${payloadsToUpload.length} raw GPS points',
          );
        }
      } catch (e) {
        debugPrint(
          '[Workout][RawTracking] GPS upload failed for $workoutId: $e',
        );
      } finally {
        if (epoch == _lifecycleEpoch) _isFlushingRawGpsPoints = false;
      }
    }

    if (!_isCurrentWorkout(workoutId, epoch)) return;
    if ((force || _pendingRawStepIntervals.length >= _kRawStepFlushThreshold) &&
        !_isFlushingRawStepIntervals) {
      _isFlushingRawStepIntervals = true;
      try {
        final memoryBatch = _pendingRawStepIntervals
            .where((interval) => interval.workoutId == workoutId)
            .toList(growable: false);
        await Future.wait(
          memoryBatch.map((p) => p.localWriteFuture).whereType<Future<void>>(),
        );
        if (!_isCurrentWorkout(workoutId, epoch)) return;
        if (memoryBatch.any((p) => !p.localWriteSucceeded)) {
          throw StateError('Step batch waiting for durable local persistence');
        }
        var payloadsToUpload = memoryBatch
            .map((interval) => interval.toPayload(workoutId))
            .toList(growable: false);
        List<int> localIdsToMark = [];
        if (memoryBatch.isEmpty && force) {
          final unsyncedLocal =
              await LocalDB.getUnsyncedStepIntervalsForSession(workoutId);
          localIdsToMark = unsyncedLocal
              .map((interval) => interval.id)
              .where((id) => id != Isar.autoIncrement)
              .toList(growable: false);
          payloadsToUpload = unsyncedLocal
              .map((interval) => interval.toPayload())
              .toList(growable: false);
        }
        if (!_isCurrentWorkout(workoutId, epoch)) return;

        if (payloadsToUpload.isNotEmpty) {
          await _rawTracking.saveRawStepIntervals(payloadsToUpload);
          if (!_isCurrentWorkout(workoutId, epoch)) return;
          if (memoryBatch.isNotEmpty) {
            final pendingWrites = memoryBatch
                .map((interval) => interval.localWriteFuture)
                .whereType<Future<void>>()
                .toList(growable: false);
            if (pendingWrites.isNotEmpty) {
              await Future.wait(pendingWrites);
            }
            if (!_isCurrentWorkout(workoutId, epoch)) return;
            final durableBatch = memoryBatch
                .where((interval) => interval.localWriteSucceeded)
                .toList(growable: false);
            final persistedIds = durableBatch
                .map((interval) => interval.persistedLocalId)
                .whereType<int>()
                .toList(growable: false);
            if (persistedIds.isNotEmpty) {
              await LocalDB.markStepIntervalsAsSyncedByIds(
                sessionId: workoutId,
                intervalIds: persistedIds,
              );
            }
            if (!_isCurrentWorkout(workoutId, epoch)) return;
            final acked = Set<_BufferedRawStepInterval>.identity()
              ..addAll(durableBatch);
            _pendingRawStepIntervals.removeWhere(acked.contains);
          } else if (localIdsToMark.isNotEmpty) {
            await LocalDB.markStepIntervalsAsSyncedByIds(
              sessionId: workoutId,
              intervalIds: localIdsToMark,
            );
          }
          debugPrint(
            '[Workout][RawTracking] uploaded ${payloadsToUpload.length} raw step intervals',
          );
        }
      } catch (e) {
        debugPrint(
          '[Workout][RawTracking] step upload failed for $workoutId: $e',
        );
      } finally {
        if (epoch == _lifecycleEpoch) _isFlushingRawStepIntervals = false;
      }
    }
  }

  /// Force-drain in-memory records then the durable Isar backlog. A failed
  /// upload keeps the local workout pending instead of queuing an incomplete
  /// server audit. Server count checks are still required.
  Future<bool> flushForFinalization(String workoutId) async {
    if (kIsWeb) return true;
    if (!_bindWorkout(workoutId) ||
        !_isCurrentWorkout(workoutId, _lifecycleEpoch)) {
      return false;
    }
    try {
      await drainLocalWrites();
    } on StateError {
      return false;
    }
    for (var i = 0; i < 2; i++) {
      await flushPendingRawTracking(workoutId: workoutId, force: true);
    }
    if (_isFlushingRawGpsPoints ||
        _isFlushingRawStepIntervals ||
        _pendingRawGpsPoints.isNotEmpty ||
        _pendingRawStepIntervals.isNotEmpty ||
        _localWrites.isNotEmpty ||
        _hasLocalStorageError ||
        _failedLocalWrites.isNotEmpty) {
      return false;
    }
    return (await LocalDB.getUnsyncedGpsPointsForSession(workoutId)).isEmpty &&
        (await LocalDB.getUnsyncedStepIntervalsForSession(workoutId)).isEmpty;
  }

  Future<void> syncLiveRouteSnapshot({required bool force}) async {
    final snapshot = _pendingLiveRouteSnapshot;
    if (!_remoteWorkoutShellReady || snapshot == null) return;
    final epoch = _lifecycleEpoch;
    if (!_isCurrentWorkout(snapshot.workoutId, epoch)) return;
    if (_isSyncingLiveRouteSnapshot) return;

    final now = _snapshotClock();
    final lastAttemptAt = _lastLiveRouteSnapshotAttemptAt;
    if (!force &&
        lastAttemptAt != null &&
        now.difference(lastAttemptAt) < _kLiveRouteSnapshotInterval) {
      return;
    }

    _isSyncingLiveRouteSnapshot = true;
    _lastLiveRouteSnapshotAttemptAt = now;
    try {
      final routePointCount = snapshot.routeSegments.fold<int>(
        0,
        (sum, segment) => sum + segment.length,
      );
      await _workoutRemote.saveLiveRouteSnapshot(
        sessionId: snapshot.workoutId,
        routeSegments: snapshot.routeSegments,
        shouldRequestRouteCorrection: routePointCount >= 10,
        lastGpsGapDurationSec: snapshot.lastGpsGapDurationSec > 0
            ? snapshot.lastGpsGapDurationSec
            : null,
        isGpsSignalWeak: snapshot.isGpsSignalWeak,
      );
      if (!_isCurrentWorkout(snapshot.workoutId, epoch)) return;
      if (identical(_pendingLiveRouteSnapshot, snapshot)) {
        _pendingLiveRouteSnapshot = null;
      }
      debugPrint(
        '[Workout][RouteSnapshot] synced '
        '${snapshot.routeSegments.length} segments / $routePointCount points',
      );
    } catch (e) {
      debugPrint(
        '[Workout][RouteSnapshot] sync failed for ${snapshot.workoutId}: $e',
      );
    } finally {
      if (epoch == _lifecycleEpoch) _isSyncingLiveRouteSnapshot = false;
    }
  }

  Future<void> enqueueProcessingForSession(WorkoutSession session) async {
    final activityConsistency = _trackingEngine.assessActivityConsistency(
      activityType: session.activityType,
      avgSpeedKmh: session.avgSpeedKmh,
      distanceKm: session.distanceKm,
      durationSec: session.durationSec,
    );
    try {
      await _processingRemote.enqueueDeterministicJob(
        workoutId: session.id,
        payload: {
          'activity_type': session.activityType,
          'mode': session.mode,
          'duration_sec': session.durationSec,
          'moving_time_sec': session.movingTimeSec,
          'distance_km': session.distanceKm,
          'steps': session.steps,
          'avg_speed_kmh': session.avgSpeedKmh,
          'calories_kcal': session.caloriesKcal,
          'raw_gps_buffered_points': pendingRawGpsPointCount,
          'raw_step_buffered_intervals': pendingRawStepIntervalCount,
          'activity_consistency': {
            'should_invalidate_result':
                activityConsistency.shouldInvalidateResult,
            'reason': activityConsistency.reason,
            'min_expected_avg_speed_kmh':
                activityConsistency.minExpectedAvgSpeedKmh,
            'max_expected_avg_speed_kmh':
                activityConsistency.maxExpectedAvgSpeedKmh,
          },
        },
      );
    } catch (e) {
      debugPrint('[Workout][Processing] enqueue failed for ${session.id}: $e');
      rethrow;
    }
  }

  Future<void> enqueueRouteCorrectionForSession(WorkoutSession session) async {
    if (!_remoteWorkoutShellReady) return;
    if (!_hasEnoughFilteredRouteForCorrection(session.filteredRouteJson)) {
      debugPrint(
        '[Workout][RouteCorrection] skipped for ${session.id}: insufficient filtered route data',
      );
      return;
    }

    final routeSummary = _summarizeRouteSegments(session.filteredRouteJson);
    try {
      await _processingRemote.enqueueRouteCorrectionJob(
        workoutId: session.id,
        payload: {
          'session_id': session.id,
          'activity_type': session.activityType,
          'mode': session.mode,
          'started_at': session.startedAt.toUtc().toIso8601String(),
          'ended_at': session.endedAt.toUtc().toIso8601String(),
          'duration_sec': session.durationSec,
          'moving_time_sec': session.movingTimeSec,
          'distance_km_filtered': session.distanceKm,
          'gps_gap_count': session.gpsAnalysis.gpsGapCount,
          'gps_gap_duration_sec': session.gpsAnalysis.gpsGapDurationSec,
          'route_match_status': session.routeMatchStatus,
          'route_distance_source': session.routeDistanceSource,
          'route_segment_count': routeSummary.segmentCount,
          'route_point_count': routeSummary.pointCount,
        },
      );
    } catch (e) {
      debugPrint(
        '[Workout][RouteCorrection] enqueue failed for ${session.id}: $e',
      );
      rethrow;
    }
  }

  Future<void> logProcessingEvent({
    required String workoutId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {
    if (!_remoteWorkoutShellReady || workoutId.isEmpty) return;

    try {
      await _processingRemote.insertLog(
        workoutId: workoutId,
        eventType: eventType,
        message: message,
        payload: payload,
        logLevel: logLevel,
      );
    } catch (e) {
      debugPrint(
        '[Workout][Processing] log insert failed for $workoutId event=$eventType: $e',
      );
    }
  }

  void dispose() {
    reset();
  }

  void _maybeFlushRawTrackingBuffers(String? workoutId) {
    if (workoutId == null || !_bindWorkout(workoutId)) return;
    if (!_remoteWorkoutShellReady) return;

    final gpsReady = _pendingRawGpsPoints.length >= _kRawGpsFlushThreshold;
    final stepReady =
        _pendingRawStepIntervals.length >= _kRawStepFlushThreshold;
    if (!gpsReady && !stepReady) return;

    unawaited(flushPendingRawTracking(workoutId: workoutId, force: false));
  }

  // Keep the recording's UUID and owner fixed across async shell creation,
  // flushes, and callbacks from an earlier recording lifecycle.
  bool _bindWorkout(String workoutId) {
    if (workoutId.isEmpty ||
        (_activeWorkoutId != null && _activeWorkoutId != workoutId)) {
      return false;
    }
    _activeWorkoutId ??= workoutId;
    _activeOwnerId ??= _currentUserId() ?? 'local_user';
    _activeDeleteGeneration ??= LocalDB.currentDeleteGeneration(_activeOwnerId!);
    return true;
  }

  Future<void> _assertRawCustody({
    required String workoutId,
    required String capturedOwner,
    required int capturedEpoch,
    required int? capturedDeleteGeneration,
    required bool checkLocalDb,
  }) async {
    final liveOwner = _currentUserId() ?? 'local_user';
    if (capturedOwner.isEmpty || liveOwner != capturedOwner) {
      if (capturedEpoch == _lifecycleEpoch && liveOwner != _activeOwnerId) {
        _ownerInvalidated = true;
      }
      throw StateError('Recording owner changed before raw write');
    }
    if (_ownerInvalidated ||
        capturedEpoch != _lifecycleEpoch ||
        _activeWorkoutId != workoutId) {
      throw StateError('Recording lifecycle invalidated before raw write');
    }
    if (checkLocalDb) {
      await LocalDB.assertRawWriteAllowed(
        workoutId,
        ownerId: capturedOwner,
        deleteGeneration: capturedDeleteGeneration,
      );
    }
  }

  bool _isCurrentWorkout(String workoutId, int epoch) =>
      !_ownerInvalidated &&
      epoch == _lifecycleEpoch &&
      _activeWorkoutId == workoutId &&
      _activeOwnerId != 'local_user' &&
      _activeOwnerId != '' &&
      _activeOwnerId == _currentUserId();

  void _ensurePeriodicFlushTimer() {
    if (_rawTrackingFlushTimer != null) return;

    _rawTrackingFlushTimer = Timer.periodic(_kRawTrackingFlushInterval, (_) {
      final workoutId = _activeWorkoutId;
      if (!_remoteWorkoutShellReady || workoutId == null || workoutId.isEmpty) {
        return;
      }

      unawaited(flushPendingRawTracking(workoutId: workoutId, force: true));
      unawaited(syncLiveRouteSnapshot(force: false));
    });
  }

  bool _hasEnoughFilteredRouteForCorrection(String filteredRouteJson) {
    final summary = _summarizeRouteSegments(filteredRouteJson);
    return summary.pointCount >= 10 && summary.segmentCount > 0;
  }

  _RouteSegmentSummary _summarizeRouteSegments(String routeJson) {
    try {
      final decoded = jsonDecode(routeJson);
      if (decoded is! List) {
        return const _RouteSegmentSummary(segmentCount: 0, pointCount: 0);
      }

      var segmentCount = 0;
      var pointCount = 0;
      for (final segment in decoded) {
        if (segment is! List || segment.isEmpty) continue;
        segmentCount += 1;
        pointCount += segment.length;
      }

      return _RouteSegmentSummary(
        segmentCount: segmentCount,
        pointCount: pointCount,
      );
    } catch (_) {
      return const _RouteSegmentSummary(segmentCount: 0, pointCount: 0);
    }
  }
}

class _PendingLiveRouteSnapshot {
  final String workoutId;
  final List<List<LatLng>> routeSegments;
  final double lastGpsGapDurationSec;
  final bool isGpsSignalWeak;

  const _PendingLiveRouteSnapshot({
    required this.workoutId,
    required this.routeSegments,
    required this.lastGpsGapDurationSec,
    required this.isGpsSignalWeak,
  });
}

class _RouteSegmentSummary {
  final int segmentCount;
  final int pointCount;

  const _RouteSegmentSummary({
    required this.segmentCount,
    required this.pointCount,
  });
}

class _BufferedRawGpsPoint {
  final String? workoutId;
  final DateTime timestamp;
  final DateTime receivedAt;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? speed;
  final double? accuracy;
  final double? heading;
  final double? headingAccuracy;
  final double? speedAccuracy;
  final double? altitudeAccuracy;
  final bool? isMocked;
  final String? deviceSource;
  final LocalGPSPoint? localPoint;
  Future<void>? localWriteFuture;
  bool localWriteSucceeded = false;

  _BufferedRawGpsPoint({
    required this.workoutId,
    required this.timestamp,
    required this.receivedAt,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.speed,
    this.accuracy,
    this.heading,
    this.headingAccuracy,
    this.speedAccuracy,
    this.altitudeAccuracy,
    this.isMocked,
    this.deviceSource,
    this.localPoint,
  });

  int? get persistedLocalId {
    final point = localPoint;
    if (point == null || !localWriteSucceeded) return null;
    if (point.id == Isar.autoIncrement) return null;
    return point.id;
  }

  RawGpsPointPayload toPayload(String workoutId) {
    return RawGpsPointPayload(
      workoutId: workoutId,
      timestamp: timestamp,
      receivedAt: receivedAt,
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      speed: speed,
      accuracy: accuracy,
      heading: heading,
      headingAccuracy: headingAccuracy,
      speedAccuracy: speedAccuracy,
      altitudeAccuracy: altitudeAccuracy,
      isMocked: isMocked,
      deviceSource: deviceSource,
    );
  }
}

class _BufferedRawStepInterval {
  final String workoutId;
  final DateTime intervalStart;
  final DateTime intervalEnd;
  final int stepsCount;
  final String? deviceSource;
  LocalStepInterval? localInterval;
  Future<void>? localWriteFuture;
  bool localWriteSucceeded = false;

  _BufferedRawStepInterval({
    required this.workoutId,
    required this.intervalStart,
    required this.intervalEnd,
    required this.stepsCount,
    this.deviceSource,
  });

  int? get persistedLocalId {
    final interval = localInterval;
    if (interval == null || !localWriteSucceeded) return null;
    if (interval.id == Isar.autoIncrement) return null;
    return interval.id;
  }

  RawStepIntervalPayload toPayload(String workoutId) {
    return RawStepIntervalPayload(
      workoutId: workoutId,
      intervalStart: intervalStart,
      intervalEnd: intervalEnd,
      stepsCount: stepsCount,
      deviceSource: deviceSource,
    );
  }
}
