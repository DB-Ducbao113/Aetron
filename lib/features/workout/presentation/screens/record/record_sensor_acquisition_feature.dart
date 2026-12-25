import 'dart:async';

import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_sensor_subscriptions.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_starter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/domain/constants/workout_processing_contract.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

/// One recording's GPS/step sensor startup and watchdog. Source-specific
/// adapters are injected; this coordinator never persists or credits metres.
final class RecordSensorAcquisitionFeature with WidgetsBindingObserver {
  RecordSensorAcquisitionFeature({
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required bool Function() isMounted,
    required DateTime Function() now,
    required LocationTrackingService Function() locationService,
    required StepTrackingService Function() stepService,
    required WorkoutSensorPort sensorController,
    required RecordSensorSubscriptions subscriptions,
    required WorkoutEnvironmentController environmentController,
    required WorkoutSensorBootstrapper sensorBootstrapper,
    required WorkoutSessionStarter sessionStarter,
    required RecordGpsTimeline gpsTimeline,
    required RecordTimerRegistry timers,
    required RecordGpsDiagnostics diagnostics,
    required RecordGpsFilterPort Function() gpsFilter,
    required void Function(Position) onPosition,
    required void Function(WorkoutStepUpdate) onStepUpdate,
    required void Function(ClassifierEvent) onEnvironmentChanged,
    required Future<void> Function(String activityType, String reason)
    recoverGps,
    required void Function() reconcileDistanceSource,
    required void Function() refreshIndoorWatchdog,
    required void Function() startCalorieTimer,
  }) : _readState = readState,
       _publish = publish,
       _isMounted = isMounted,
       _now = now,
       _locationService = locationService,
       _stepService = stepService,
       _sensorController = sensorController,
       _subscriptions = subscriptions,
       _environmentController = environmentController,
       _sensorBootstrapper = sensorBootstrapper,
       _sessionStarter = sessionStarter,
       _gpsTimeline = gpsTimeline,
       _timers = timers,
       _gpsDiagnostics = diagnostics,
       _gpsFilter = gpsFilter,
       _onPosition = onPosition,
       _onStepUpdate = onStepUpdate,
       _onEnvironmentChanged = onEnvironmentChanged,
       _recoverGps = recoverGps,
       _reconcileDistanceSource = reconcileDistanceSource,
       _refreshIndoorWatchdog = refreshIndoorWatchdog,
       _startCalorieTimer = startCalorieTimer;

  static const gpsHealthCheckTick = Duration(seconds: 5);
  static const gpsStreamStaleThreshold = Duration(seconds: 5);
  static const recoveryCooldown = Duration(seconds: 15);
  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final bool Function() _isMounted;
  final DateTime Function() _now;
  final LocationTrackingService Function() _locationService;
  final StepTrackingService Function() _stepService;
  final WorkoutSensorPort _sensorController;
  final RecordSensorSubscriptions _subscriptions;
  final WorkoutEnvironmentController _environmentController;
  final WorkoutSensorBootstrapper _sensorBootstrapper;
  final WorkoutSessionStarter _sessionStarter;
  final RecordGpsTimeline _gpsTimeline;
  final RecordTimerRegistry _timers;
  final RecordGpsDiagnostics _gpsDiagnostics;
  final RecordGpsFilterPort Function() _gpsFilter;
  final void Function(Position) _onPosition;
  final void Function(WorkoutStepUpdate) _onStepUpdate;
  final void Function(ClassifierEvent) _onEnvironmentChanged;
  final Future<void> Function(String activityType, String reason) _recoverGps;
  final void Function() _reconcileDistanceSource;
  final void Function() _refreshIndoorWatchdog;
  final void Function() _startCalorieTimer;
  StreamSubscription<ServiceStatus>? _serviceStatus;
  bool _observingAvailability = false;
  bool _checkingAvailability = false;
  bool _availabilityCheckPending = false;
  bool _waitingForAccess = false;
  Timer? _accessRetry;

  void waitForGpsAccess() {
    _waitingForAccess = true;
    if (_observingAvailability) return;
    _observingAvailability = true;
    WidgetsBinding.instance.addObserver(this);
    try {
      _serviceStatus = Geolocator.getServiceStatusStream().listen((status) {
        if (status == ServiceStatus.enabled) unawaited(_checkGpsAccess());
      }, onError: (Object _) {});
    } catch (_) {
      // Foreground lifecycle remains available on platforms without a stream.
    }
    unawaited(_checkGpsAccess());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_checkGpsAccess());
  }

  Future<void> _checkGpsAccess() async {
    if (!_waitingForAccess) return;
    if (_checkingAvailability) {
      _availabilityCheckPending = true;
      return;
    }
    final owns = _captureOwnership();
    if (!owns()) return;
    _checkingAvailability = true;
    try {
      final enabled = kIsWeb || await Geolocator.isLocationServiceEnabled();
      if (!enabled || !owns()) return;
      final permission = await Geolocator.checkPermission();
      if (!owns() ||
          (permission != LocationPermission.always &&
              permission != LocationPermission.whileInUse)) {
        return;
      }
      final lastAttempt = _gpsTimeline.lastRecoveryAttempt;
      if (lastAttempt != null) {
        final remaining = recoveryCooldown - _now().difference(lastAttempt);
        if (remaining > Duration.zero) {
          _accessRetry?.cancel();
          _accessRetry = Timer(remaining, () {
            _accessRetry = null;
            if (owns()) unawaited(_checkGpsAccess());
          });
          return;
        }
      }
      await _recoverGps(_processingState.activityType, 'access_restored');
      if (owns() && _subscriptions.hasGps) {
        _waitingForAccess = false;
        _accessRetry?.cancel();
        _accessRetry = null;
        _gpsTimeline.receivedAt(_now());
        startGpsHealthWatchdog(_processingState.activityType);
      }
    } catch (_) {
      // Access checks never prompt; another platform event may retry.
    } finally {
      _checkingAvailability = false;
      if (_availabilityCheckPending) {
        _availabilityCheckPending = false;
        unawaited(_checkGpsAccess());
      }
    }
  }

  void disposeAvailabilityObserver() {
    if (_observingAvailability) WidgetsBinding.instance.removeObserver(this);
    _observingAvailability = false;
    _waitingForAccess = false;
    _availabilityCheckPending = false;
    _accessRetry?.cancel();
    _accessRetry = null;
    unawaited(_serviceStatus?.cancel());
    _serviceStatus = null;
  }

  WorkoutSessionState get _processingState => _readState();
  set _processingState(WorkoutSessionState next) => _publish(next);
  static bool _requiresGpsTracking(String activityType) => const {
    'running',
    'walking',
    'cycling',
  }.contains(activityType.toLowerCase());

  bool Function() _captureOwnership() {
    final sessionId = _processingState.sessionId;
    final generation = _subscriptions.acquisitionGeneration;
    return () =>
        _isMounted() &&
        !_subscriptions.isDisposed &&
        _processingState.sessionId == sessionId &&
        _processingState.status == RecordingState.active &&
        generation == _subscriptions.acquisitionGeneration;
  }

  Future<void> initServicesInBackground(
    WorkoutSessionStartPlan startPlan,
  ) async {
    final owns = _captureOwnership();
    if (!owns()) return;
    try {
      if (startPlan.requiresGps) {
        _subscriptions.claimStartupGps(_locationService());
        try {
          if (startPlan.activityType.toLowerCase() != 'cycling') {
            await _environmentController.start(
              activityType: startPlan.activityType,
              onEvent: _onEnvironmentChanged,
            );
          }
        } catch (e) {
          debugPrint('[Workout] environment controller init error: $e');
        }
        if (!owns()) {
          await _environmentController.stop();
          return;
        }
        if (_isMounted()) {
          _processingState = _sessionStarter.applyGpsBootstrap(
            _processingState,
          );
        }
        unawaited(startGpsBackground(startPlan.activityType));
      } else if (_isMounted()) {
        try {
          await _environmentController.stop();
        } catch (_) {}
        if (!owns()) return;
        final locationService = _locationService();
        final lastKnown = await _sensorController.getLastKnownPosition(
          locationService,
        );
        if (!owns()) return;
        final seededState =
            lastKnown == null ||
                !locationService.isFreshStartupLock(
                  lastKnown,
                  activityType: startPlan.activityType,
                  now: _now(),
                )
            ? _processingState
            : _sensorBootstrapper.applyLastKnownPosition(
                current: _processingState,
                latitude: lastKnown.latitude,
                longitude: lastKnown.longitude,
              );
        _processingState = _sessionStarter.applyIndoorBootstrap(seededState);
        _refreshIndoorWatchdog();
      }
      if (!owns()) return;
      if (startPlan.activityType.toLowerCase() != 'cycling') {
        unawaited(startStepCounterBackground());
        _refreshIndoorWatchdog();
      }
      debugPrint(
        '[Workout] sensors and tracking successfully initiated in background',
      );
    } catch (e, stack) {
      debugPrint(
        '[Workout] Error initializing sensors in background: $e\n$stack',
      );
    }
  }

  // GPS

  Future<void> startGpsBackground(String activityType) async {
    final owns = _captureOwnership();
    if (!owns()) return;
    debugPrint('[Workout] GPS startup begin at ${_now()}');
    final locationService = _locationService();

    try {
      final lastKnown = await _sensorController.getLastKnownPosition(
        locationService,
      );
      if (!owns()) return;
      if (lastKnown != null &&
          locationService.isFreshStartupLock(
            lastKnown,
            activityType: activityType,
            now: _now(),
          ) &&
          _isMounted() &&
          _processingState.initialPosition == null &&
          _processingState.routePoints.isEmpty) {
        _processingState = _sensorBootstrapper.applyLastKnownPosition(
          current: _processingState,
          latitude: lastKnown.latitude,
          longitude: lastKnown.longitude,
        );
      }

      await withoutLocationPermissionPrompt(
        () => _subscriptions.replaceGps(
          locationService: locationService,
          activityType: activityType,
          onPosition: _onPosition,
          onError: (error, stackTrace) {
            debugPrint('[Workout] GPS stream error: $error');
            _gpsDiagnostics.logHealthEvent(
              eventType: kGpsStreamErrorEvent,
              message: kGpsStreamErrorMessage,
              reason: 'stream_error',
              logLevel: 'error',
              error: error,
            );
            unawaited(recoverGpsStream(activityType, reason: 'stream_error'));
          },
          onDone: () {
            debugPrint('[Workout] GPS stream done unexpectedly');
            _gpsDiagnostics.logHealthEvent(
              eventType: kGpsStreamDoneEvent,
              message: kGpsStreamDoneMessage,
              reason: 'stream_done',
              logLevel: 'warning',
            );
            unawaited(recoverGpsStream(activityType, reason: 'stream_done'));
          },
        ),
      );
      if (!owns()) return;
      _waitingForAccess = false;
      _gpsTimeline.startStream(_now());
      startGpsHealthWatchdog(activityType);
      debugPrint(
        '[Workout] GPS position subscription started (Algorithm: ${_gpsFilter().algorithmName})',
      );
    } catch (e) {
      debugPrint('[Workout] GPS error: $e');
      if (owns()) {
        _processingState = _sensorBootstrapper.applyGpsStartupFailure(
          _processingState,
          e.toString().replaceAll('Exception: ', ''),
        );
        if (LocationTrackingService.isAccessFailure(e)) {
          waitForGpsAccess();
        } else {
          _gpsTimeline.startStream(_now());
          startGpsHealthWatchdog(activityType);
        }
        _reconcileDistanceSource();
        _refreshIndoorWatchdog();
        _startCalorieTimer();
      }
    }
  }

  void startGpsHealthWatchdog(String activityType) {
    _timers.cancel(RecordTimerKind.gpsHealth);
    _timers.start(RecordTimerKind.gpsHealth, gpsHealthCheckTick, (_) {
      if (!_isMounted() || _processingState.status != RecordingState.active) {
        return;
      }
      if (!_requiresGpsTracking(_processingState.activityType)) return;

      final lastGpsEventTime = _gpsTimeline.lastReceivedAt;
      if (lastGpsEventTime == null) return;
      final silence = _now().difference(lastGpsEventTime);
      if (silence < gpsStreamStaleThreshold) return;

      if (!_processingState.isGpsSignalWeak) {
        final fallbackGapMarker =
            _processingState.currentLatLng ??
            (_processingState.routePoints.isNotEmpty
                ? _processingState.routePoints.last
                : null);
        _processingState = _processingState.copyWith(
          isGpsSignalWeak: true,
          gpsGapMarker: fallbackGapMarker,
        );
      }

      debugPrint(
        '[Workout] GPS watchdog detected stalled stream after ${silence.inSeconds}s',
      );
      _gpsDiagnostics.logHealthEvent(
        eventType: kGpsStreamStalledEvent,
        message: kGpsStreamStalledMessage,
        reason: 'stale_stream',
        logLevel: 'warning',
        silence: silence,
      );

      final lastAttempt = _gpsTimeline.lastRecoveryAttempt;
      if (lastAttempt != null &&
          _now().difference(lastAttempt) < recoveryCooldown) {
        debugPrint(
          '[Workout] GPS recovery on cooldown (${silence.inSeconds}s stalled, '
          'cooldown ${recoveryCooldown.inSeconds}s)',
        );
        return;
      }

      unawaited(recoverGpsStream(activityType, reason: 'stale_stream'));
    });
  }

  Future<void> recoverGpsStream(
    String activityType, {
    required String reason,
  }) => _recoverGps(activityType, reason);

  Future<void> subscribeRecoveredGpsStream(String activityType) async {
    final owns = _captureOwnership();
    if (!owns()) return;
    final locationService = _locationService();
    await withoutLocationPermissionPrompt(
      () => _subscriptions.startGps(
        locationService: locationService,
        activityType: activityType,
        onPosition: _onPosition,
        onError: (error, stackTrace) {
          debugPrint('[Workout] GPS stream error during recovery: $error');
          _gpsDiagnostics.logHealthEvent(
            eventType: kGpsStreamErrorEvent,
            message: kGpsStreamErrorMessage,
            reason: 'stream_error_during_recovery',
            logLevel: 'error',
            error: error,
          );
          unawaited(recoverGpsStream(activityType, reason: 'stream_error'));
        },
        onDone: () {
          debugPrint('[Workout] GPS stream done during recovery');
          _gpsDiagnostics.logHealthEvent(
            eventType: kGpsStreamDoneEvent,
            message: kGpsStreamDoneMessage,
            reason: 'stream_done_during_recovery',
            logLevel: 'warning',
          );
          unawaited(recoverGpsStream(activityType, reason: 'stream_done'));
        },
      ),
    );
  }

  // Steps

  Future<void> startStepCounterBackground() async {
    if (_processingState.activityType.toLowerCase() == 'cycling') return;
    final sessionId = _processingState.sessionId;
    bool ownsRecording() =>
        _isMounted() &&
        _processingState.sessionId == sessionId &&
        (_processingState.status == RecordingState.active ||
            _processingState.status == RecordingState.paused);
    debugPrint('[Workout] pedometer startup begin at ${_now()}');
    try {
      final stepService = _stepService();
      await _subscriptions.cancelStepStream();
      if (!ownsRecording()) return;
      await _subscriptions.startWorkoutSteps(
        stepService: stepService,
        activityType: _processingState.activityType,
        onStep: (update) {
          if (ownsRecording()) _onStepUpdate(update);
        },
      );
      if (!ownsRecording()) {
        await _subscriptions.cancelStepStream();
        return;
      }
      debugPrint('[Workout] pedometer subscription active');
    } catch (e) {
      debugPrint('[Workout] pedometer error: $e');
      if (ownsRecording()) {
        _processingState = _sensorBootstrapper.applyStepStartupFailure(
          _processingState,
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  // Session control
}
