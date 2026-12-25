import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _startupGpsReceipts = Expando<DateTime>();
final _suppressPermissionPrompt = Object();

/// Keep automatic acquisition from showing a new permission dialog.
Future<T> withoutLocationPermissionPrompt<T>(Future<T> Function() action) =>
    runZoned(action, zoneValues: {_suppressPermissionPrompt: true});

final _startupAcquisitions = Expando<_StartupGpsAcquisition>();
Object? startupGpsToken(LocationTrackingService service) =>
    _startupAcquisitions[service];

/// Preserves UTC receipt for fixes delayed by the startup handoff queue.
DateTime? startupGpsReceipt(Position position) => _startupGpsReceipts[position];
Object? handedOffStartupGpsToken(LocationTrackingService service) {
  final acquisition = _startupAcquisitions[service];
  return acquisition?.handedOff == true ? acquisition : null;
}

final locationTrackingServiceProvider = Provider(
  (ref) => LocationTrackingService(
    debugLocationMode: kDebugLocationMode,
    debugMockPlaybackMode: kDebugMockPlaybackMode,
  ),
);

class LocationTrackingService {
  final bool debugLocationMode;
  final bool debugMockPlaybackMode;

  LocationTrackingService({
    this.debugLocationMode = false,
    this.debugMockPlaybackMode = false,
  });

  StreamSubscription<Position>? _positionStream;
  _StartupGpsAcquisition? get _startup => _startupAcquisitions[this];
  set _startup(_StartupGpsAcquisition? value) =>
      _startupAcquisitions[this] = value;
  Object? get startupLockToken => _startup;
  int _sourceEpoch = 0;
  final _positionController = StreamController<Position>.broadcast();

  Stream<Position> get positionStream => _positionController.stream;

  Future<void> ensurePermissionsOrThrow() async {
    final t0 = DateTime.now();
    debugPrint('[GPS] ensurePermissions start');

    if (!kIsWeb) {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('location_disabled');
      }
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (Zone.current[_suppressPermissionPrompt] == true) {
        throw Exception('permission_denied');
      }
      debugPrint('[GPS] requesting permission...');
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('permission_denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('permission_denied_forever');
    }

    debugPrint(
      '[GPS] permissions OK in ${DateTime.now().difference(t0).inMilliseconds}ms',
    );
  }

  Future<Position?> getLastKnownPosition() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      debugPrint('[GPS] lastKnown lat=${p?.latitude} lng=${p?.longitude}');
      return p;
    } catch (e) {
      debugPrint('[GPS] getLastKnownPosition error: $e');
      return null;
    }
  }

  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: timeout,
        ),
      );
      debugPrint(
        '[GPS] getCurrentPosition lat=${p.latitude}, lng=${p.longitude}, acc=${p.accuracy}m',
      );
      return p;
    } on TimeoutException {
      debugPrint('[GPS] getCurrentPosition timeout, fallback to lastKnown');
      return fallback;
    } catch (e) {
      debugPrint('[GPS] getCurrentPosition error: $e, fallback to lastKnown');
      return fallback;
    }
  }

  /// Starts a preflight source owned until cancel or recording handoff.
  Future<Position?> acquireStartupLock({
    required String activityType,
    Position? fallback,
    Duration? maxWait = const Duration(seconds: 15),
  }) async {
    cancelStartupLock();
    final epoch = ++_sourceEpoch;
    final acquisition = _StartupGpsAcquisition(activityType, epoch);
    _startup = acquisition;
    try {
      await ensurePermissionsOrThrow();
      if (!identical(_startup, acquisition) || epoch != _sourceEpoch) {
        return null;
      }
      acquisition.best =
          isFreshStartupLock(fallback, activityType: activityType)
          ? fallback
          : null;
      final previous = _positionStream;
      _positionStream = null;
      await previous?.cancel();
      if (!identical(_startup, acquisition) || epoch != _sourceEpoch) {
        return null;
      }
      final desiredAccuracy = kIsWeb
          ? 100.0
          : _startupLockAccuracy(activityType);
      final stableRadiusMeters = math.max(6.0, desiredAccuracy * 0.7);
      _positionStream =
          Geolocator.getPositionStream(
            locationSettings: _buildLocationSettings(),
          ).listen(
            (position) {
              if (acquisition.sourceEpoch != _sourceEpoch) return;
              if (!acquisition.transferred) {
                _startupGpsReceipts[position] ??= DateTime.now();
              }
              if (acquisition.transferred) {
                _positionController.add(position);
                return;
              }
              if (!identical(_startup, acquisition)) return;
              if (acquisition.handedOff) {
                acquisition.enqueue(position);
                return;
              }
              if (!isFreshStartupLock(position, activityType: activityType)) {
                return;
              }
              final best = acquisition.best;
              if (best == null ||
                  !isFreshStartupLock(best, activityType: activityType) ||
                  position.accuracy <= best.accuracy) {
                acquisition.best = position;
              }
              if (kIsWeb) {
                acquisition.finish(position);
                return;
              }
              if (position.accuracy > desiredAccuracy) return;
              final candidate = acquisition.stableCandidate;
              if (candidate == null) {
                acquisition.stableCandidate = position;
                if (position.accuracy <= desiredAccuracy * 0.65) {
                  acquisition.finish(position);
                }
                return;
              }
              final delta = Geolocator.distanceBetween(
                candidate.latitude,
                candidate.longitude,
                position.latitude,
                position.longitude,
              );
              final preferred = position.accuracy <= candidate.accuracy
                  ? position
                  : candidate;
              if (delta <= stableRadiusMeters ||
                  position.accuracy <= desiredAccuracy * 0.65) {
                acquisition.finish(preferred);
              } else {
                acquisition.stableCandidate = preferred;
              }
            },
            onError: (Object error) {
              if (acquisition.sourceEpoch != _sourceEpoch) return;
              acquisition.sourceEnded = true;
              acquisition.finish(acquisition.best);
              if (acquisition.transferred) _positionController.addError(error);
            },
            onDone: () {
              if (acquisition.sourceEpoch != _sourceEpoch) return;
              acquisition.sourceEnded = true;
              acquisition.finish(acquisition.best);
              if (acquisition.transferred) {
                _positionController.addError(StateError('gps_stream_ended'));
              }
            },
          );
      acquisition.timeout = Timer(
        maxWait ?? const Duration(seconds: 15),
        () => acquisition.finish(acquisition.best),
      );
      return await acquisition.result.future;
    } catch (_) {
      if (identical(_startup, acquisition)) cancelStartupLock();
      rethrow;
    }
  }

  /// Snapshot at Start; no extra wait and no preflight interval is replayed.
  Position? takeStartupLock({
    required String activityType,
    Object? acquisitionToken,
  }) {
    final acquisition = _startup;
    if (acquisition == null ||
        (acquisitionToken != null &&
            !identical(acquisitionToken, acquisition)) ||
        acquisition.activityType.toLowerCase() != activityType.toLowerCase()) {
      return null;
    }
    acquisition.handedOff = true;
    acquisition.pending.clear();
    final best = acquisition.best;
    final selected = isFreshStartupLock(best, activityType: activityType)
        ? best
        : null;
    acquisition.finish(selected);
    return selected;
  }

  /// A disposed countdown cannot cancel a source already handed to Record.
  void cancelStartupLock({
    Object? acquisitionToken,
    bool includeHandoff = false,
  }) {
    final acquisition = _startup;
    if (acquisition == null ||
        (acquisitionToken != null &&
            !identical(acquisitionToken, acquisition)) ||
        (acquisition.handedOff && !includeHandoff)) {
      return;
    }
    _sourceEpoch++;
    _startup = null;
    acquisition.finish(null);
    final previous = _positionStream;
    _positionStream = null;
    unawaited(previous?.cancel());
  }

  bool isFreshStartupLock(
    Position? position, {
    required String activityType,
    DateTime? now,
  }) {
    if (position == null) return false;
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90 ||
        position.longitude.abs() > 180 ||
        !position.accuracy.isFinite ||
        position.accuracy <= 0) {
      return false;
    }
    final capturedAt = position.timestamp;
    final referenceTime = now ?? DateTime.now();
    final age = referenceTime.difference(capturedAt);
    final accuracyLimit = kIsWeb
        ? 200.0
        : (_startupLockAccuracy(activityType) * 1.35);
    return age >= const Duration(seconds: -1) &&
        age <= const Duration(seconds: 10) &&
        position.accuracy <= accuracyLimit;
  }

  static bool isAccessFailure(Object error) =>
      error is PermissionDeniedException ||
      error is LocationServiceDisabledException ||
      const {
        'permission_denied',
        'permission_denied_forever',
        'location_disabled',
      }.contains(error.toString().replaceFirst('Exception: ', ''));

  Future<void> startTracking(String activityType) async {
    final epoch = ++_sourceEpoch;
    final acquisition = _startup;
    if (acquisition != null &&
        acquisition.handedOff &&
        acquisition.activityType.toLowerCase() == activityType.toLowerCase()) {
      _startup = null;
      acquisition.transferred = true;
      acquisition.sourceEpoch = epoch;
      acquisition.trimPending();
      if (acquisition.truncated) {
        _positionController.addError(
          StateError('gps_startup_handoff_truncated'),
        );
      }
      for (final position in acquisition.pending) {
        _positionController.add(position.position);
      }
      acquisition.pending.clear();
      if (!acquisition.sourceEnded && _positionStream != null) return;
    }
    // Invalidate any pending preflight permission callback before a restart.
    _startup = null;
    acquisition?.finish(null);
    await ensurePermissionsOrThrow();
    if (epoch != _sourceEpoch) return;

    final settings = _buildLocationSettings();

    debugPrint(
      '[GPS] startTracking activity=$activityType debug=$debugLocationMode mockPlayback=$debugMockPlaybackMode distanceFilter=0 forceLocationManager=$debugLocationMode',
    );

    final previous = _positionStream;
    _positionStream = null;
    await previous?.cancel();
    if (epoch != _sourceEpoch) return;
    _positionStream = Geolocator.getPositionStream(locationSettings: settings)
        .listen(
          (raw) {
            if (epoch != _sourceEpoch) return;
            if (debugLocationMode) {
              debugPrint(
                '[GPS-RAW] lat=${raw.latitude}, lng=${raw.longitude}, acc=${raw.accuracy}, speed=${raw.speed}',
              );
            }
            _positionController.add(raw);
          },
          onError: (e) {
            if (epoch != _sourceEpoch) return;
            debugPrint('[GPS] stream error: $e');
            _positionController.addError(e);
          },
          onDone: () {
            if (epoch != _sourceEpoch) return;
            // The shared broadcast controller must survive a native restart.
            _positionController.addError(StateError('gps_stream_ended'));
          },
        );

    debugPrint('[GPS] stream subscription started OK');
  }

  LocationSettings _buildLocationSettings() {
    const distanceFilter = 0;
    if (!kIsWeb && Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: distanceFilter,
        intervalDuration: debugLocationMode
            ? const Duration(milliseconds: 250)
            : const Duration(milliseconds: 500),
        forceLocationManager: debugLocationMode ? true : false,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationText: 'Tracking your workout',
          notificationTitle: 'Fitness Tracker',
          enableWakeLock: true,
        ),
      );
    }
    if (!kIsWeb && Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: distanceFilter,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
    );
  }

  double _startupLockAccuracy(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'cycling':
        return 18.0;
      case 'walking':
        return 16.0;
      case 'running':
      default:
        return 14.0;
    }
  }

  void stopTracking() {
    debugPrint('[GPS] stopTracking');
    _sourceEpoch++;
    final acquisition = _startup;
    _startup = null;
    acquisition?.finish(null);
    acquisition?.pending.clear();
    _positionStream?.cancel();
    _positionStream = null;
  }
}

/// Private ownership and bounded preflight result; pending contains only
/// callbacks received after Start requested handoff, in receipt order.
final class _StartupGpsAcquisition {
  _StartupGpsAcquisition(this.activityType, this.sourceEpoch);
  int sourceEpoch;
  final String activityType;
  final result = Completer<Position?>();
  // Existing live admission expires after 5 s. 64 fixes exceeds the requested
  // 4 Hz debug cadence across that window; the cap is a memory policy.
  static const handoffWindow = Duration(seconds: 5);
  static const handoffCapacity = 64;
  final pending = <({Position position, Duration receivedAt})>[];
  final handoffClock = Stopwatch()..start();
  bool truncated = false;
  void enqueue(Position position) {
    trimPending();
    if (pending.length == handoffCapacity) {
      pending.removeAt(0);
      truncated = true;
    }
    pending.add((position: position, receivedAt: handoffClock.elapsed));
  }

  void trimPending() {
    final cutoff = handoffClock.elapsed - handoffWindow;
    final count = pending.length;
    pending.removeWhere((entry) => entry.receivedAt < cutoff);
    if (pending.length != count) truncated = true;
  }

  Position? best;
  Position? stableCandidate;
  Timer? timeout;
  bool handedOff = false;
  bool transferred = false;
  bool sourceEnded = false;
  void finish(Position? position) {
    timeout?.cancel();
    if (!result.isCompleted) result.complete(position);
  }
}
