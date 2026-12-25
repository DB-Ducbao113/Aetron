import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/field_trial_controls.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_permission_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class RecordStartupPreflight {
  RecordStartupPreflight({
    required this.ref,
    required this.isMounted,
    required this.contextOf,
    required this.activityType,
    this.guidedProgram,
    required this.requireGps,
    required this.onChanged,
    required this.onError,
  });

  static const int countdownSeconds = 3;

  final WidgetRef ref;
  final bool Function() isMounted;
  final BuildContext Function() contextOf;
  final String activityType;
  final StructuredRunningProgram? guidedProgram;
  final bool requireGps;
  final VoidCallback onChanged;
  final ValueChanged<String> onError;

  Timer? _countdownTimer;
  int _countdown = countdownSeconds;
  bool _isPreparing = true;
  bool _hasStarted = false;
  bool _preflightVerified = false;
  int _attemptId = 0;
  bool _fieldSetupCompleted = false;
  LocationTrackingService? _startupLocationService;
  Object? _startupGpsToken;

  int get countdown => _countdown;
  bool get isPreparing => _isPreparing;
  bool get preflightVerified => _preflightVerified;

  bool _isStale(int attempt) => !isMounted() || attempt != _attemptId;

  bool _isAlreadyRunning(RecordingState status) =>
      status == RecordingState.initializing ||
      status == RecordingState.active ||
      status == RecordingState.paused ||
      status == RecordingState.stopping ||
      status == RecordingState.error;

  void _emit() {
    if (isMounted()) {
      onChanged();
    }
  }

  void _cancelStartupGps() {
    final token = _startupGpsToken;
    if (token != null) {
      _startupLocationService?.cancelStartupLock(acquisitionToken: token);
    }
    _startupGpsToken = null;
  }

  void cancel() {
    _attemptId++;
    _preflightVerified = false;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _cancelStartupGps();
  }

  void startWithStepsAfterGpsFailure() {
    _attemptId++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _preflightVerified = true;
    _isPreparing = false;
    _hasStarted = true;
    _emit();
    final notifier = ref.read(workoutSessionProvider.notifier);
    _syncUserProfile(notifier, attempt: _attemptId);
    notifier.startWorkout(activityType, guidedProgram: guidedProgram);
  }

  void _resetForAttempt() {
    _preflightVerified = false;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _cancelStartupGps();
    _startupLocationService = null;
    _isPreparing = true;
    _hasStarted = false;
    _countdown = countdownSeconds;
    _emit();
  }

  Future<bool> _runPermissionPreflight(int attempt) async {
    LocationTrackingService? attemptService;
    Object? attemptToken;
    try {
      if (requireGps) {
        final locationService = ref.read(locationTrackingServiceProvider);
        await locationService.ensurePermissionsOrThrow();
        if (_isStale(attempt)) {
          return false;
        }
        _startupLocationService = locationService;
        unawaited(
          withoutLocationPermissionPrompt(
            () => locationService.acquireStartupLock(
              activityType: activityType,
              maxWait: const Duration(seconds: 6),
            ),
          ).catchError((Object error) {
            if (kDebugMode) {
              debugPrint('[RecordGpsLock] ${error.runtimeType}');
            }
            return null;
          }),
        );
        attemptService = locationService;
        attemptToken = startupGpsToken(locationService);
        _startupGpsToken = attemptToken;
      }
      await _ensureMotionPermissionOrThrow(attempt: attempt);
      return !_isStale(attempt);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[RecordStartup] preflight failed: ${error.runtimeType}');
      }
      if (attemptToken != null) {
        attemptService?.cancelStartupLock(acquisitionToken: attemptToken);
      }
      final code = error.toString().replaceAll('Exception: ', '');
      final pedestrian = const {
        'walking',
        'running',
      }.contains(activityType.toLowerCase());
      if (pedestrian &&
          const {
            'location_disabled',
            'permission_denied',
            'permission_denied_forever',
          }.contains(code)) {
        try {
          await _ensureMotionPermissionOrThrow(
            attempt: attempt,
            requireMotion: true,
          );
          if (!_isStale(attempt)) onError('${code}_with_steps');
        } catch (motionError) {
          if (!_isStale(attempt)) {
            onError(motionError.toString().replaceAll('Exception: ', ''));
          }
        }
      } else if (!_isStale(attempt)) {
        onError(code);
      }
      return false;
    }
  }

  Future<void> begin() async {
    final existing = ref.read(workoutSessionProvider);
    if (_isAlreadyRunning(existing.status)) {
      _isPreparing = false;
      _hasStarted = true;
      _emit();
      return;
    }
    final attempt = ++_attemptId;
    _resetForAttempt();
    final notifier = ref.read(workoutSessionProvider.notifier);
    if (kFieldBenchmarkMode && !_fieldSetupCompleted) {
      final setup = await showDialog<FieldTrialSetup>(
        context: contextOf(),
        barrierDismissible: false,
        builder: (_) => FieldTrialSetupDialog(activity: activityType),
      );
      if (_isStale(attempt)) return;
      if (setup == null) {
        Navigator.of(contextOf()).maybePop();
        return;
      }
      notifier.prepareFieldTrial(setup);
      _fieldSetupCompleted = true;
    }
    final passed = await _runPermissionPreflight(attempt);
    if (!passed || _isStale(attempt)) {
      return;
    }
    _preflightVerified = true;
    _emit();
    _syncUserProfile(notifier, attempt: attempt);
    _startTimer(notifier, attempt: attempt);
  }

  Future<void> _fetchAndApplyProfile(
    WorkoutSessionNotifier notifier,
    String userId,
    int attempt,
  ) async {
    final profile = await ref.read(userProfileProvider(userId).future);
    if (!_isStale(attempt) && profile != null) {
      notifier.setUserProfile(
        weightKg: profile.weightKg,
        heightCm: profile.heightCm,
        gender: profile.gender,
      );
    }
  }

  void _syncUserProfile(
    WorkoutSessionNotifier notifier, {
    required int attempt,
  }) {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return;
    }
    final cached = ref.read(userProfileProvider(userId)).valueOrNull;
    if (cached != null) {
      notifier.setUserProfile(
        weightKg: cached.weightKg,
        heightCm: cached.heightCm,
        gender: cached.gender,
      );
      return;
    }
    guardRecordAsync(
      _fetchAndApplyProfile(notifier, userId, attempt),
      'RecordProfileSync',
    );
  }

  void _startTimer(WorkoutSessionNotifier notifier, {required int attempt}) {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isStale(attempt) || !_preflightVerified) {
        timer.cancel();
        return;
      }
      if (_countdown <= 1) {
        timer.cancel();
        guardRecordAsync(
          _startAfterCountdown(notifier, attempt: attempt),
          'RecordCountdownStart',
        );
        return;
      }
      _countdown -= 1;
      _emit();
    });
  }

  Future<void> _startAfterCountdown(
    WorkoutSessionNotifier notifier, {
    required int attempt,
  }) async {
    if (_hasStarted || !_preflightVerified || _isStale(attempt)) {
      return;
    }
    final service = _startupLocationService;
    final currentToken = service == null ? null : startupGpsToken(service);
    if (_startupGpsToken != null &&
        currentToken != null &&
        !identical(_startupGpsToken, currentToken)) {
      cancel();
      return;
    }
    _countdown = 0;
    _isPreparing = false;
    _hasStarted = true;
    _emit();
    final startupGpsLock = _resolveStartupPosition();
    if (!_preflightVerified || _isStale(attempt)) {
      return;
    }
    notifier.startWorkout(
      activityType,
      startupGpsLock: startupGpsLock,
      guidedProgram: guidedProgram,
    );
  }

  Position? _resolveStartupPosition() => requireGps
      ? _startupLocationService?.takeStartupLock(
          activityType: activityType,
          acquisitionToken: _startupGpsToken,
        )
      : null;

  void skipCountdown() {
    if (!_preflightVerified || !isMounted() || _hasStarted) {
      return;
    }
    _countdownTimer?.cancel();
    _countdownTimer = null;
    final notifier = ref.read(workoutSessionProvider.notifier);
    guardRecordAsync(
      _startAfterCountdown(notifier, attempt: _attemptId),
      'RecordSkipStart',
    );
  }

  void _throwIfPermanentlyDenied(PermissionStatus status) {
    if (status.isPermanentlyDenied || status.isRestricted) {
      throw Exception('activity_permission_denied_forever');
    }
  }

  Future<void> _ensureMotionPermissionOrThrow({
    required int attempt,
    bool requireMotion = false,
  }) async {
    if (kIsWeb && requireMotion) {
      throw Exception('activity_permission_denied');
    }
    if (kIsWeb || activityType.toLowerCase() == 'cycling') {
      return;
    }
    final platform = Theme.of(contextOf()).platform;
    final permission = platform == TargetPlatform.iOS
        ? Permission.sensors
        : Permission.activityRecognition;
    final status = await permission.status;
    if (_isStale(attempt) || status.isGranted || status.isLimited) {
      return;
    }
    if (requireGps &&
        !requireMotion &&
        (status.isPermanentlyDenied || status.isRestricted)) {
      return;
    }
    _throwIfPermanentlyDenied(status);
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final accepted = await showAetronPermissionSheet(
      contextOf(),
      kind: AetronPermissionKind.motion,
      isVietnamese: isVi,
      highLegibility: true,
    );
    if (_isStale(attempt)) {
      return;
    }
    if (!accepted) {
      if (requireGps && !requireMotion) return;
      throw Exception('activity_permission_denied');
    }
    final requested = await permission.request();
    if (_isStale(attempt) || requested.isGranted || requested.isLimited) {
      return;
    }
    if (requireGps && !requireMotion) return;
    _throwIfPermanentlyDenied(requested);
    throw Exception('activity_permission_denied');
  }
}
