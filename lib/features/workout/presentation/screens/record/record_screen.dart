import 'dart:ui';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/ground_truth_label.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/field_trial_controls.dart';

import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/guided_program_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/live_lap_hud_toast.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_3d_countdown_overlay.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_target_progress_hud.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/locate_button.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_permission_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_control_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_workout_stop_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:async';

class RecordScreen extends ConsumerStatefulWidget {
  final String activityType;
  final bool requireGps;
  final StructuredRunningProgram? guidedProgram;
  final WorkoutTarget? workoutTarget;

  const RecordScreen({
    super.key,
    required this.activityType,
    this.requireGps = true,
    this.guidedProgram,
    this.workoutTarget,
  });

  @override
  ConsumerState<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends ConsumerState<RecordScreen> {
  String? _navigatedSessionId;
  static const int _kStartupCountdownSeconds = 3;

  /// Approximate height of the V5 bottom panel's metrics section
  /// (label row + hero distance + 3-stat row). Used only to float the
  /// locate button above the merged panel in map mode.
  static const double _kPanelMetricsHeight = 176;
  bool _isLargeMetricsMode = false;
  bool _isScreenLocked = false;
  Timer? _startupCountdownTimer;
  int _startupCountdown = _kStartupCountdownSeconds;
  bool _isPreparingWorkout = true;
  bool _isLockingStartupGps = false;
  bool _hasStartedWorkout = false;
  bool _hasSkippedGpsLock = false;
  Completer<Position?>? _skipGpsLockCompleter;
  Future<Position?>? _startupGpsLockFuture;
  // An overlay tap or a stale permission callback must never turn an
  // unverified Start attempt into an active, locally persisted recording.
  bool _startupPreflightVerified = false;
  bool _fieldSetupCompleted = false;
  String? _lastFieldMarker;
  int _startupAttemptId = 0;

  int _guidedStepIndex = 0;
  int _stepElapsedSeconds = 0;
  int _lastHandledDuration = 0;
  bool _isGuidedProgramCompleted = false;

  WorkoutLapSplit? _activeToastSplit;
  WorkoutLapSplit? _activeToastPrevSplit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWorkout());
  }

  @override
  void dispose() {
    _startupAttemptId++;
    _startupPreflightVerified = false;
    _startupCountdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _startWorkout() async {
    final existing = ref.read(workoutSessionProvider);
    if (existing.status == RecordingState.active ||
        existing.status == RecordingState.paused ||
        existing.status == RecordingState.stopping ||
        existing.status == RecordingState.error) {
      if (mounted) {
        setState(() {
          _isPreparingWorkout = false;
          _isLockingStartupGps = false;
          _hasStartedWorkout = true;
        });
      }
      return;
    }
    final attempt = ++_startupAttemptId;
    _startupPreflightVerified = false;
    _startupCountdownTimer?.cancel();
    _startupGpsLockFuture = null;
    _hasSkippedGpsLock = false;
    _skipGpsLockCompleter = Completer<Position?>();
    if (mounted) {
      setState(() {
        _isPreparingWorkout = true;
        _isLockingStartupGps = false;
        _hasStartedWorkout = false;
        _startupCountdown = _kStartupCountdownSeconds;
      });
    }

    final notifier = ref.read(workoutSessionProvider.notifier);
    if (kFieldBenchmarkMode && !_fieldSetupCompleted) {
      final setup = await showDialog<FieldTrialSetup>(
        context: context,
        barrierDismissible: false,
        builder: (_) => FieldTrialSetupDialog(activity: widget.activityType),
      );
      if (!mounted || attempt != _startupAttemptId) return;
      if (setup == null) {
        Navigator.of(context).maybePop();
        return;
      }
      notifier.prepareFieldTrial(setup);
      _fieldSetupCompleted = true;
    }
    try {
      if (widget.requireGps) {
        final locationService = ref.read(locationTrackingServiceProvider);
        await locationService.ensurePermissionsOrThrow();
        if (!mounted || attempt != _startupAttemptId) return;
        _startupGpsLockFuture = locationService.acquireStartupLock(
          activityType: widget.activityType,
          maxWait: const Duration(seconds: 6),
        );
      }
      // Pedestrian workouts may fall back to native steps; Cycling is GPS-only.
      await _ensureMotionPermissionOrThrow();
    } catch (e) {
      if (mounted && attempt == _startupAttemptId) {
        _showStartError(e.toString().replaceAll('Exception: ', ''));
      }
      return;
    }
    if (!mounted || attempt != _startupAttemptId) return;
    _startupPreflightVerified = true;

    final userId = ref.read(currentUserIdProvider);
    if (userId != null) {
      final profileAsync = ref.read(userProfileProvider(userId));
      if (profileAsync.hasValue && profileAsync.value != null) {
        final profile = profileAsync.value!;
        notifier.setUserProfile(
          weightKg: profile.weightKg,
          heightCm: profile.heightCm,
          gender: profile.gender,
        );
      } else {
        // Fetch asynchronously in background without blocking the countdown timer
        ref
            .read(userProfileProvider(userId).future)
            .then((profile) {
              if (mounted && attempt == _startupAttemptId && profile != null) {
                notifier.setUserProfile(
                  weightKg: profile.weightKg,
                  heightCm: profile.heightCm,
                  gender: profile.gender,
                );
              }
            })
            .catchError((_) {});
      }
    }

    _startupCountdownTimer = Timer.periodic(const Duration(seconds: 1), (
      timer,
    ) {
      if (!mounted ||
          attempt != _startupAttemptId ||
          !_startupPreflightVerified) {
        timer.cancel();
        return;
      }

      if (_startupCountdown <= 1) {
        timer.cancel();
        unawaited(_startAfterCountdown(notifier, attempt: attempt));
        return;
      }

      setState(() {
        _startupCountdown -= 1;
      });
    });
  }

  Future<void> _startAfterCountdown(
    WorkoutSessionNotifier notifier, {
    required int attempt,
  }) async {
    if (!mounted ||
        _hasStartedWorkout ||
        !_startupPreflightVerified ||
        attempt != _startupAttemptId) {
      return;
    }
    setState(() {
      _startupCountdown = 0;
      _isPreparingWorkout = false;
      _isLockingStartupGps = false;
      _hasStartedWorkout = true;
    });

    Position? startupGpsLock;
    if (widget.requireGps) {
      if (_hasSkippedGpsLock) {
        try {
          startupGpsLock = await Geolocator.getLastKnownPosition();
        } catch (_) {}
      } else {
        final gpsFuture = _startupGpsLockFuture;
        if (gpsFuture != null) {
          try {
            startupGpsLock = await gpsFuture.timeout(
              const Duration(milliseconds: 600),
              onTimeout: () => null,
            );
          } catch (_) {}
        }
      }
    }

    if (!mounted ||
        !_startupPreflightVerified ||
        attempt != _startupAttemptId) {
      return;
    }
    notifier.startWorkout(widget.activityType, startupGpsLock: startupGpsLock);
  }

  void _skipCountdown() {
    if (!_startupPreflightVerified || !mounted || _hasStartedWorkout) return;
    _hasSkippedGpsLock = true;
    _startupCountdownTimer?.cancel();
    if (_skipGpsLockCompleter != null && !_skipGpsLockCompleter!.isCompleted) {
      _skipGpsLockCompleter!.complete(null);
    }
    final notifier = ref.read(workoutSessionProvider.notifier);
    unawaited(_startAfterCountdown(notifier, attempt: _startupAttemptId));
  }

  Future<void> _ensureMotionPermissionOrThrow() async {
    if (kIsWeb || widget.activityType.toLowerCase() == 'cycling') return;

    final permission = Theme.of(context).platform == TargetPlatform.iOS
        ? Permission.sensors
        : Permission.activityRecognition;
    final status = await permission.status;
    if (status.isGranted || status.isLimited) return;
    if (status.isPermanentlyDenied || status.isRestricted) {
      if (widget.requireGps) return;
      throw Exception('activity_permission_denied_forever');
    }

    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    if (!mounted ||
        !await showAetronPermissionSheet(
          context,
          kind: AetronPermissionKind.motion,
          isVietnamese: isVi,
        )) {
      // Motion is optional for a GPS workout. The background step service
      // checks permission without prompting again, leaving fallback unavailable.
      if (widget.requireGps) return;
      throw Exception('activity_permission_denied');
    }

    final requested = await permission.request();
    if (requested.isGranted || requested.isLimited) return;
    if (widget.requireGps) return;
    if (requested.isPermanentlyDenied || requested.isRestricted) {
      throw Exception('activity_permission_denied_forever');
    }
    throw Exception('activity_permission_denied');
  }

  Future<void> _openSettingsFromStart(
    Future<bool> Function() openSettings,
  ) async {
    // The settings API returns when it opens Settings. Leave the Record
    // entry point ready for a fresh Start after the permission is changed.
    if (!mounted) return;
    _startupPreflightVerified = false;
    _startupAttemptId++;
    _startupCountdownTimer?.cancel();
    Navigator.of(context).pop();
    await openSettings();
  }

  void _showStartError(String code) {
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final isIOS = !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS;
    final openSettingsLabel = isVi ? 'Mở Cài Đặt' : 'Open Settings';
    final tryAgainLabel = isVi ? 'Thử Lại' : 'Try Again';
    String title;
    String message;
    String actionLabel;
    Future<void> Function() onAction;
    Widget? secondaryAction;

    switch (code) {
      case 'location_disabled':
        title = isVi ? 'GPS Đang Tắt' : 'GPS is Off';
        message = kIsWeb
            ? (isVi
                  ? 'Hãy cho phép trang web truy cập vị trí rồi thử lại.'
                  : 'Allow location access for this website, then try again.')
            : isIOS
            ? (isVi
                  ? 'Bật Dịch vụ định vị trong Cài đặt > Quyền riêng tư & Bảo mật, sau đó quay lại và nhấn Bắt đầu.'
                  : 'In Settings, open Privacy & Security and turn on Location Services. Return and tap Start.')
            : (isVi
                  ? 'Bật Vị trí trong Cài đặt, sau đó quay lại và nhấn Bắt đầu.'
                  : 'Turn on Location in Settings. Return and tap Start.');
        actionLabel = kIsWeb ? tryAgainLabel : openSettingsLabel;
        onAction = kIsWeb
            ? _startWorkout
            : () => _openSettingsFromStart(Geolocator.openLocationSettings);
        break;
      case 'permission_denied':
      case 'permission_denied_forever':
        final blocked = code == 'permission_denied_forever';
        title = blocked
            ? (isVi ? 'Quyền Vị Trí Bị Chặn' : 'Permission Blocked')
            : (isVi ? 'Cần Quyền Vị Trí' : 'Location Permission Needed');
        message = kIsWeb
            ? (isVi
                  ? 'Hãy cho phép trang web truy cập vị trí rồi thử lại.'
                  : 'Allow location access for this website, then try again.')
            : isIOS
            ? (isVi
                  ? 'Trong Cài đặt > Quyền riêng tư & Bảo mật > Dịch vụ định vị, chọn Aetron rồi chọn Khi dùng ứng dụng. Quay lại và nhấn Bắt đầu.'
                  : 'Go to Settings > Privacy & Security > Location Services > Aetron. Choose While Using the App, then return and tap Start.')
            : (isVi
                  ? 'Trong Cài đặt của Aetron, chọn Quyền rồi cho phép truy cập Vị trí khi dùng ứng dụng. Quay lại và nhấn Bắt đầu.'
                  : 'In Aetron Settings, open Permissions and allow Location while using the app. Return and tap Start.');
        actionLabel = kIsWeb ? tryAgainLabel : openSettingsLabel;
        onAction = kIsWeb
            ? _startWorkout
            : () => _openSettingsFromStart(Geolocator.openAppSettings);
        break;
      case 'activity_permission_denied':
        title = isVi ? 'Cần Quyền Cảm Biến Bước' : 'Motion Permission Needed';
        message = isVi
            ? 'Cho phép truy cập dữ liệu chuyển động khi được hỏi để đếm bước khi GPS yếu.'
            : 'When asked, allow motion access so Aetron can count steps when GPS is weak.';
        actionLabel = tryAgainLabel;
        onAction = _startWorkout;
        break;
      case 'activity_permission_denied_forever':
        title = isVi ? 'Cần Quyền Cảm Biến Bước' : 'Motion Permission Needed';
        message = isIOS
            ? (isVi
                  ? 'Bật Chuyển động & Thể chất trong Cài đặt của Aetron. Quay lại và nhấn Bắt đầu.'
                  : 'Turn on Motion & Fitness in Aetron Settings. Return and tap Start.')
            : (isVi
                  ? 'Cho phép Hoạt động thể chất trong mục Quyền của Aetron. Quay lại và nhấn Bắt đầu.'
                  : 'Allow Physical activity under Aetron Permissions. Return and tap Start.');
        actionLabel = openSettingsLabel;
        onAction = () => _openSettingsFromStart(openAppSettings);
        break;
      case 'gps_startup_lock_failed':
        title = isVi ? 'Chưa Bắt Được Tín Hiệu GPS' : 'GPS Signal Needed';
        message = isVi
            ? 'Không thể kết nối vệ tinh GPS lúc này. Bạn có thể di chuyển ra nơi thoáng hơn để thử lại, hoặc bắt đầu tập ngay bằng cảm biến bước chân.'
            : 'Could not connect to GPS satellites. Move to an open area to try again, or start tracking now using step sensors.';
        actionLabel = isVi ? 'Thử Lại' : 'Try Again';
        onAction = () async {
          if (!mounted) return;
          await _startWorkout();
        };
        secondaryAction = TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            setState(() {
              _isPreparingWorkout = false;
              _isLockingStartupGps = false;
            });
            _hasStartedWorkout = true;
            ref
                .read(workoutSessionProvider.notifier)
                .startWorkout(widget.activityType, startupGpsLock: null);
          },
          child: Text(
            isVi ? 'Tập bằng bước chân' : 'Start with Steps',
            style: TextStyle(
              color: context.kinetic.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
        break;
      default:
        title = isVi ? 'Không Thể Bắt Đầu' : 'Could Not Start';
        message = isVi
            ? 'Đã xảy ra sự cố khi chuẩn bị thiết bị cảm biến. Vui lòng kiểm tra lại quyền và thử lại.'
            : 'An issue occurred while initializing motion and GPS sensors. Please check permissions and try again.';
        actionLabel = isVi ? 'Đóng' : 'Back';
        onAction = () async {
          Navigator.of(context).pop();
        };
        break;
    }

    final colors = context.kinetic;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => KineticGlassDialog(
        title: Text(
          title,
          style: KineticTypography.headlineSmall.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: KineticTypography.bodyMedium.copyWith(
            color: colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: Text(
              isVi ? 'Hủy bỏ' : 'Cancel',
              style: TextStyle(color: colors.textMuted),
            ),
          ),
          // ignore: use_null_aware_elements
          if (secondaryAction != null) secondaryAction,
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await onAction();
            },
            child: Text(
              actionLabel,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onLocatePressed() {
    final didRequest = ref
        .read(workoutSessionProvider.notifier)
        .requestRecenter();
    if (didRequest) return;

    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVi ? 'Đang đợi tín hiệu GPS...' : 'Waiting for GPS fix...',
        ),
      ),
    );
  }

  Future<void> _confirmStop() async {
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final useMetricUnits =
        ref.read(metricUnitsPreferenceProvider).value ?? true;
    final state = ref.read(workoutSessionProvider);

    if (state.status == RecordingState.error) {
      await ref.read(workoutSessionProvider.notifier).stopWorkout();
      return;
    }
    if (state.status != RecordingState.active &&
        state.status != RecordingState.paused) {
      return;
    }
    final confirmed = await showKineticWorkoutStopConfirmation(
      context,
      distanceMeters: state.distanceMeters,
      durationSeconds: state.durationSeconds,
      caloriesBurned: state.caloriesBurned,
      speedKmh: state.speedKmh,
      activityType: widget.activityType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );

    if (confirmed == true && mounted) {
      try {
        await ref.read(workoutSessionProvider.notifier).stopWorkout();
        if (mounted) {
          final currentState = ref.read(workoutSessionProvider);
          if (currentState.status == RecordingState.finished) {
            _openSummary(currentState);
          }
        }
      } catch (e) {
        debugPrint('[RecordScreen] Error stopping workout: $e');
      }
    }
  }

  void _handlePauseResume(RecordingState status) {
    final notifier = ref.read(workoutSessionProvider.notifier);
    if (status == RecordingState.paused) {
      notifier.resumeWorkout();
      return;
    }
    if (status == RecordingState.active) {
      notifier.pauseWorkout();
    }
  }

  void _showProgramCompletedModal(
    BuildContext context,
    AppLanguage currentLang,
  ) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final programTitle = widget.guidedProgram != null
        ? AppTranslations.get(widget.guidedProgram!.titleKey, currentLang)
        : "";

    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return KineticGlassBottomSheet(
          floating: true,
          borderRadius: 28,
          borderColor: colors.primary.withValues(alpha: 0.45),
          showHandle: false,
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF2AF598),
                ),
                child: BladeIcon(
                  BladeIconName.trophy,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isVi ? "HOÀN THÀNH GIÁO ÁN! 🎉" : "PROGRAM COMPLETED! 🎉",
                style: KineticTypography.pageTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVi
                    ? "Bạn đã xuất sắc hoàn thành tất cả các hiệp của giáo án \"$programTitle\". Bạn muốn làm gì tiếp theo?"
                    : "You have successfully completed all steps of \"$programTitle\". What would you like to do next?",
                textAlign: TextAlign.center,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              KineticButton(
                label: isVi ? "🏃 TIẾP TỤC CHẠY TỰ DO" : "🏃 CONTINUE FREE RUN",
                variant: KineticButtonVariant.primary,
                onPressed: () {
                  Navigator.of(modalContext).pop();
                },
              ),
              const SizedBox(height: 12),
              KineticButton(
                label: isVi
                    ? "🏁 KẾT THÚC & XEM KẾT QUẢ"
                    : "🏁 FINISH & VIEW SUMMARY",
                variant: KineticButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(modalContext).pop();
                  _confirmStop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _openSummary(WorkoutSessionState finalState) {
    final sessionId = finalState.sessionId;
    if (!mounted || sessionId == null || sessionId.isEmpty) return;
    if (_navigatedSessionId == sessionId) return;
    _navigatedSessionId = sessionId;

    final routePointCandidates = <List<LatLng>>[
      finalState.filteredRoutePoints,
      finalState.smoothedRoutePoints,
      finalState.routePoints,
    ];
    final summaryRoutePoints = routePointCandidates.firstWhere(
      (points) => points.length >= 2,
      orElse: () => const <LatLng>[],
    );
    final routeSegmentCandidates = <List<List<LatLng>>>[
      finalState.smoothedRouteSegments,
      finalState.routeSegments,
    ];
    final summaryRouteSegments = routeSegmentCandidates
        .map(
          (segments) => segments
              .where((segment) => segment.length >= 2)
              .toList(growable: false),
        )
        .firstWhere(
          (segments) => segments.isNotEmpty,
          orElse: () => const <List<LatLng>>[],
        );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => WorkoutSummaryScreen(
          sessionId: sessionId,
          activityType: finalState.activityType,
          trackingMode: finalState.trackingMode,
          durationSeconds: finalState.durationSeconds,
          movingTimeSeconds: finalState.movingTimeSeconds,
          distanceMeters: finalState.distanceMeters,
          avgSpeedKmh: finalState.avgSpeedKmh,
          calories: finalState.caloriesBurned,
          routeMatchMetricsJson: finalState.finalRouteMatchMetricsJson,
          steps: finalState.stepCount,
          gpsAnalysis: finalState.gpsAnalysis,
          routePoints: summaryRoutePoints,
          routeSegments: summaryRouteSegments,
          lapSplits: finalState.lapSplits,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final state = ref.watch(workoutSessionProvider);
    if (ref
        .read(workoutSessionProvider.notifier)
        .hasUnfinishedRecordingForOtherUser(ref.watch(currentUserIdProvider))) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              AppTranslations.get('recording_other_owner', currentLang),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final useMetricUnits =
        ref.watch(metricUnitsPreferenceProvider).value ?? true;

    ref.listen<WorkoutSessionState>(workoutSessionProvider, (prev, next) {
      final optionalMotionFailure =
          widget.requireGps &&
          (next.errorMessage == 'activity_permission_denied' ||
              next.errorMessage == 'activity_permission_denied_forever' ||
              (next.errorMessage?.startsWith('sensor_unavailable') ?? false));
      if (!optionalMotionFailure &&
          next.status != RecordingState.error &&
          next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        _showStartError(next.errorMessage!);
      }
      final didFinishSession =
          next.status == RecordingState.finished &&
          (next.sessionId ?? '').isNotEmpty &&
          prev?.status != RecordingState.finished;
      if (didFinishSession) {
        _openSummary(next);
      }

      // Check for new lap split alert
      if (next.status == RecordingState.active &&
          next.lapSplits.length > (prev?.lapSplits.length ?? 0) &&
          next.lapSplits.isNotEmpty) {
        setState(() {
          _activeToastSplit = next.lapSplits.last;
          _activeToastPrevSplit = next.lapSplits.length >= 2
              ? next.lapSplits[next.lapSplits.length - 2]
              : null;
        });
      }
    });

    final avatar = ref.watch(currentAvatarDisplayProvider);
    final user = Supabase.instance.client.auth.currentUser;
    final ImageProvider? avatarImage = avatar.imageProvider;
    final initials = user?.email?.isNotEmpty == true
        ? user!.email!.substring(0, 1).toUpperCase()
        : 'A';

    final hasGuidedProgram =
        widget.guidedProgram != null && !_isGuidedProgramCompleted;
    final hasTargetHud =
        widget.workoutTarget != null &&
        widget.workoutTarget!.type != WorkoutTargetType.none;
    final double mapTopControlOffset =
        (hasGuidedProgram || _activeToastSplit != null)
        ? (MediaQuery.of(context).padding.top + 225.0)
        : hasTargetHud
        ? (MediaQuery.of(context).padding.top + 130.0)
        : (MediaQuery.of(context).padding.top + 72.0);

    // Guided Running Program Step Progression
    final program = widget.guidedProgram;
    if (program != null &&
        !_isGuidedProgramCompleted &&
        state.status == RecordingState.active &&
        !_isPreparingWorkout) {
      if (state.durationSeconds > _lastHandledDuration) {
        final diff = state.durationSeconds - _lastHandledDuration;
        _lastHandledDuration = state.durationSeconds;
        _stepElapsedSeconds += diff;

        while (_guidedStepIndex < program.steps.length &&
            _stepElapsedSeconds >=
                program.steps[_guidedStepIndex].durationSeconds) {
          final stepDur = program.steps[_guidedStepIndex].durationSeconds;
          if (_guidedStepIndex < program.steps.length - 1) {
            _stepElapsedSeconds -= stepDur;
            _guidedStepIndex++;
            HapticFeedback.heavyImpact();
          } else {
            _stepElapsedSeconds = stepDur;
            _isGuidedProgramCompleted = true;
            HapticFeedback.vibrate();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _showProgramCompletedModal(context, currentLang);
            });
            break;
          }
        }
      }
    } else if (state.durationSeconds > _lastHandledDuration) {
      _lastHandledDuration = state.durationSeconds;
    }

    final shouldShowGpsRoute =
        state.routePoints.length >= 2 || state.trackingMode != kIndoorMode;
    final isRecording =
        state.status == RecordingState.active ||
        state.status == RecordingState.paused;
    final canToggle = isRecording;
    final isPaused = state.status == RecordingState.paused;
    final isSaving = state.status == RecordingState.stopping;
    final saveFailed = state.status == RecordingState.error;
    final bottomDockHeight = 74.0 + MediaQuery.of(context).padding.bottom;

    // V5 bottom-panel label row content (same wording as the live top bar).
    final panelIsVi = currentLang == AppLanguage.vi;
    final panelStatusText = switch (widget.activityType.toLowerCase()) {
      'cycling' => panelIsVi ? 'Đạp xe' : 'Cycling',
      'running' => panelIsVi ? 'Chạy bộ' : 'Running',
      'walking' => panelIsVi ? 'Đi bộ' : 'Walking',
      _ => panelIsVi ? 'Tập luyện' : 'Workout',
    };
    final panelIsOutdoor = state.recordingSource == 'gps';
    final panelGpsLabel = recordDistanceSourceLabel(
      source: state.recordingSource,
      isGpsWeak: state.isGpsSignalWeak,
      isVi: panelIsVi,
    );
    final panelGpsColor = !panelIsOutdoor
        ? context.kinetic.textSecondary
        : state.isGpsSignalWeak
        ? context.kinetic.tertiary
        : context.kinetic.primary;

    return PopScope(
      canPop: !isRecording && !isSaving && !saveFailed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isRecording) {
          _confirmStop();
        }
      },
      child: Scaffold(
        backgroundColor: context.kinetic.background,
        body: Stack(
          children: [
            // 1. Full-screen Tracking Map View
            Positioned.fill(
              child: StreamBuilder<Position>(
                stream: ref
                    .read(locationTrackingServiceProvider)
                    .positionStream,
                builder: (context, snapshot) {
                  final position = snapshot.data;
                  final headingDegrees =
                      state.status == RecordingState.active &&
                          state.recordingSource == 'gps' &&
                          !state.isGpsSignalWeak &&
                          !state.isStationaryByGps &&
                          !snapshot.hasError &&
                          position != null &&
                          position.heading.isFinite &&
                          position.heading >= 0 &&
                          position.speed.isFinite &&
                          position.speed > 0 &&
                          position.headingAccuracy.isFinite &&
                          position.headingAccuracy <= 45 &&
                          DateTime.now().difference(position.timestamp).abs() <=
                              const Duration(seconds: 6)
                      ? position.heading % 360
                      : null;
                  return TrackingMapWidget(
                    routePoints: state.smoothedRoutePoints.isNotEmpty
                        ? state.smoothedRoutePoints
                        : state.routePoints,
                    routeSegments: state.smoothedRouteSegments.isNotEmpty
                        ? state.smoothedRouteSegments
                        : state.routeSegments,
                    activityType: widget.activityType,
                    initialPosition: state.initialPosition,
                    currentLocation:
                        state.smoothedCurrentLatLng ?? state.currentLatLng,
                    gpsGapMarker: state.gpsGapMarker,
                    gpsGapSegments: state.gpsGapSegments,
                    isGpsSignalWeak: state.isGpsSignalWeak,
                    headingDegrees: headingDegrees,
                    followUser: state.followUser,
                    recenterRequestId: state.recenterRequestId,
                    showRoute: shouldShowGpsRoute,
                    avatarImage: avatarImage,
                    initials: initials,
                    currentLang: currentLang,
                    topControlOffset: mapTopControlOffset,
                    onUserGesturePan: () {
                      ref
                          .read(workoutSessionProvider.notifier)
                          .onUserDraggedMap();
                    },
                  );
                },
              ),
            ),

            // 1b. Map legibility scrims — decoration only, never hit-tested.
            // HUD content (top bar, mini card, dock) sits on these.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: KineticGradients.scrimTop(context.kinetic),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: KineticGradients.scrimBottom(context.kinetic),
                  ),
                ),
              ),
            ),

            // 2. Full-screen Big Metrics View (Animated smooth crossfade)
            if (!_isPreparingWorkout)
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _isLargeMetricsMode ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeInOut,
                  child: IgnorePointer(
                    ignoring: !_isLargeMetricsMode,
                    child: KineticGlasslineScaffoldBody(
                      showBottomScrim: false,
                      child: SafeArea(
                        bottom: false,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            AetronBottomBar.horizontalPagePaddingOf(context),
                            64, // Space below top bar
                            AetronBottomBar.horizontalPagePaddingOf(context),
                            bottomDockHeight +
                                KineticTokens.segmentedControlHeight +
                                KineticTokens.spaceXL,
                          ),
                          children: [
                            _CompactRecordingHud(
                              state: state,
                              activityType: widget.activityType,
                              useMetricUnits: useMetricUnits,
                              isLargeMetricsMode: _isLargeMetricsMode,
                              guidedProgram: widget.guidedProgram,
                              guidedStepIndex: _guidedStepIndex,
                              stepRemainingSeconds:
                                  (widget.guidedProgram != null &&
                                      _guidedStepIndex <
                                          widget.guidedProgram!.steps.length)
                                  ? (widget
                                                .guidedProgram!
                                                .steps[_guidedStepIndex]
                                                .durationSeconds -
                                            _stepElapsedSeconds)
                                        .clamp(0, 999999)
                                  : 0,
                              isGuidedProgramCompleted:
                                  _isGuidedProgramCompleted,
                              workoutTarget: widget.workoutTarget,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // 3. Kinetic Live Top Bar
            if (!_isPreparingWorkout)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 14,
                right: 14,
                child: KineticLiveTopBar(
                  activityType: widget.activityType,
                  isOutdoor: state.recordingSource == 'gps',
                  distanceSource: state.recordingSource,
                  isGpsWeak: state.isGpsSignalWeak,
                  isAutoPaused: state.isAutoPaused,
                  isPaused: state.status == RecordingState.paused,
                  pausedCountdownSeconds: state.pausedAutoStopRemainingSeconds,
                  isLargeMetricsMode: _isLargeMetricsMode,
                  isVi: currentLang == AppLanguage.vi,
                  onToggleMetricsMode: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _isLargeMetricsMode = !_isLargeMetricsMode;
                    });
                  },
                ),
              ),

            // 4. Top Floating HUDs (Guided Program, Target Progress, Live Lap Split)
            // Visible in Map Mode when not in large metrics view
            if (!_isPreparingWorkout && !_isLargeMetricsMode)
              Positioned(
                top: MediaQuery.of(context).padding.top + 68,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Builder(
                    builder: (context) {
                      // 1. Live Lap Toast takes highest top-banner priority
                      if (_activeToastSplit != null) {
                        return LiveLapHudToast(
                          split: _activeToastSplit!,
                          previousSplit: _activeToastPrevSplit,
                          useMetricUnits: useMetricUnits,
                          currentLang: currentLang,
                          onDismiss: () {
                            if (mounted) {
                              setState(() => _activeToastSplit = null);
                            }
                          },
                        );
                      }

                      // 2. Guided Program Coach HUD
                      if (widget.guidedProgram != null &&
                          !_isGuidedProgramCompleted) {
                        return GuidedProgramHud(
                          program: widget.guidedProgram!,
                          currentStepIndex: _guidedStepIndex,
                          stepRemainingSeconds:
                              (_guidedStepIndex <
                                  widget.guidedProgram!.steps.length)
                              ? (widget
                                            .guidedProgram!
                                            .steps[_guidedStepIndex]
                                            .durationSeconds -
                                        _stepElapsedSeconds)
                                    .clamp(0, 999999)
                              : 0,
                          stepElapsedSeconds: _stepElapsedSeconds,
                          currentPaceMinSecKm: state.speedKmh > 0.5
                              ? (3600.0 / state.speedKmh)
                              : 0.0,
                          currentLang: currentLang,
                          onSkipStep: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              if (_guidedStepIndex <
                                  widget.guidedProgram!.steps.length - 1) {
                                _guidedStepIndex++;
                                _stepElapsedSeconds = 0;
                              } else {
                                _isGuidedProgramCompleted = true;
                                _showProgramCompletedModal(
                                  context,
                                  currentLang,
                                );
                              }
                            });
                          },
                        );
                      }

                      // 3. Live Workout Target Progress HUD
                      if (widget.workoutTarget != null &&
                          widget.workoutTarget!.type !=
                              WorkoutTargetType.none) {
                        return WorkoutTargetProgressHud(
                          target: widget.workoutTarget!,
                          distanceMeters: state.distanceMeters,
                          durationSeconds: state.durationSeconds,
                          calories: state.liveCaloriesAvailable == false
                              ? null
                              : state.caloriesBurned,
                          currentLang: currentLang,
                          accentColor: _activityAccent(widget.activityType),
                        );
                      }

                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),

            // 5. Locate Button (Map Mode only) — floats above the merged panel
            if (!_isPreparingWorkout && !_isLargeMetricsMode)
              Positioned(
                right: 16,
                bottom: bottomDockHeight + _kPanelMetricsHeight + 12,
                child: LocateButton(
                  isFollowEnabled: state.followUser,
                  onPressed: _onLocatePressed,
                  isVi: currentLang == AppLanguage.vi,
                ),
              ),

            if (!_isPreparingWorkout)
              PositionedDirectional(
                start: KineticTokens.spaceMD,
                end: KineticTokens.spaceXXL + KineticTokens.spaceXL,
                bottom:
                    bottomDockHeight +
                    (_isLargeMetricsMode ? 0 : _kPanelMetricsHeight) +
                    KineticTokens.spaceSM,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: kFieldBenchmarkMode
                      ? FieldTrialControls(
                          environment: state.environmentHint,
                          source: state.recordingSource,
                          lastMarker: _lastFieldMarker,
                          enabled:
                              state.status == RecordingState.active &&
                              !_isScreenLocked,
                          onIndoor: () {
                            final marked = ref
                                .read(workoutSessionProvider.notifier)
                                .markFieldEnvironment(
                                  GroundTruthEnvironment.indoor,
                                );
                            if (marked) {
                              setState(() => _lastFieldMarker = 'indoor');
                            }
                          },
                          onOutdoor: () {
                            final marked = ref
                                .read(workoutSessionProvider.notifier)
                                .markFieldEnvironment(
                                  GroundTruthEnvironment.outdoor,
                                );
                            if (marked) {
                              setState(() => _lastFieldMarker = 'outdoor');
                            }
                          },
                        )
                      : WorkoutEnvironmentBadge(
                          environmentHint: state.environmentHint,
                          isVi: currentLang == AppLanguage.vi,
                        ),
                ),
              ),

            // 6. V5 BOTTOM PANEL — one flat panel (top radius 24) holding the
            // map-mode metrics section above the control dock. In large
            // metrics mode only the controls remain. All callbacks unchanged.
            if (!_isPreparingWorkout)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(KineticTokens.radiusHero),
                    ),
                    boxShadow: context.kinetic.isDark
                        ? null
                        : KineticTokens.shadowPanel(const Color(0xFF0F172A)),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(KineticTokens.radiusHero),
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.kinetic.surface1.withValues(
                            alpha: context.kinetic.isDark ? 0.86 : 0.90,
                          ),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(KineticTokens.radiusHero),
                          ),
                          border: Border(
                            top: BorderSide(
                              color: context.kinetic.isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!_isLargeMetricsMode)
                              KineticMiniMetricsCard(
                                distanceMeters: state.distanceMeters,
                                durationSeconds: state.durationSeconds,
                                speedKmh: state.speedKmh,
                                avgSpeedKmh: state.avgSpeedKmh,
                                calories: state.liveCaloriesAvailable == false
                                    ? null
                                    : state.caloriesBurned,
                                activityType: widget.activityType,
                                useMetricUnits: useMetricUnits,
                                isVi: currentLang == AppLanguage.vi,
                                statusText: panelStatusText,
                                gpsLabel: panelGpsLabel,
                                gpsColor: panelGpsColor,
                                onExpand: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _isLargeMetricsMode = true;
                                  });
                                },
                              ),
                            KineticLiveControlDock(
                              isPaused: isPaused,
                              isLocked: _isScreenLocked,
                              isSaving: isSaving,
                              canToggle: canToggle,
                              isVi: currentLang == AppLanguage.vi,
                              onPauseResume: () =>
                                  _handlePauseResume(state.status),
                              onStop: _confirmStop,
                              onToggleLock: () => setState(
                                () => _isScreenLocked = !_isScreenLocked,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_isScreenLocked)
              Positioned.fill(
                child: Container(
                  color: context.kinetic.background.withValues(alpha: 0.92),
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.kinetic.surface1,
                                border: Border.all(
                                  color: context.kinetic.tertiary,
                                  width: 2,
                                ),
                              ),
                              child: BladeIcon(
                                BladeIconName.lock,
                                size: 48,
                                color: context.kinetic.tertiary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              currentLang == AppLanguage.vi
                                  ? 'Màn hình đã khóa'
                                  : 'Screen locked',
                              style: KineticTypography.headlineSmall.copyWith(
                                color: context.kinetic.textPrimary,
                                letterSpacing: 2,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              currentLang == AppLanguage.vi
                                  ? 'Chống chạm cảm ứng khi ra mồ hôi hoặc bỏ túi'
                                  : 'Touch-protected against sweat and accidental taps',
                              textAlign: TextAlign.center,
                              style: KineticTypography.bodySmall.copyWith(
                                color: context.kinetic.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 32),
                            KineticButton(
                              label: currentLang == AppLanguage.vi
                                  ? 'Chạm để mở khóa'
                                  : 'Tap to unlock',
                              icon: Icons.lock_open_rounded,
                              variant: KineticButtonVariant.secondary,
                              onPressed: () {
                                HapticFeedback.heavyImpact();
                                setState(() => _isScreenLocked = false);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_isPreparingWorkout)
              Positioned.fill(
                child: Workout3DCountdownOverlay(
                  countdown: _startupCountdown,
                  isLockingGps: _isLockingStartupGps,
                  activityType: widget.activityType,
                  currentLang: currentLang,
                  onSkip: _skipCountdown,
                ),
              ),
            // Never navigate to a summary until the terminal save is durable.
            if (saveFailed)
              Positioned.fill(
                child: ColoredBox(
                  color: context.kinetic.background,
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppTranslations.get(
                                'recording_save_failed',
                                currentLang,
                              ),
                              style: KineticTypography.headlineSmall.copyWith(
                                color: context.kinetic.textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppTranslations.get(
                                'recording_save_retry_message',
                                currentLang,
                              ),
                              style: KineticTypography.bodySmall.copyWith(
                                color: context.kinetic.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            KineticButton(
                              label: AppTranslations.get(
                                'recording_retry_save',
                                currentLang,
                              ),
                              onPressed: _confirmStop,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _activityAccent(String type) {
    final colors = context.kinetic;
    switch (type.toLowerCase()) {
      case 'running':
        return colors.secondary;
      default:
        return colors.tertiary;
    }
  }
}

class _CompactRecordingHud extends ConsumerWidget {
  const _CompactRecordingHud({
    required this.state,
    required this.activityType,
    required this.useMetricUnits,
    required this.isLargeMetricsMode,
    this.guidedProgram,
    this.guidedStepIndex = 0,
    this.stepRemainingSeconds = 0,
    this.isGuidedProgramCompleted = false,
    this.workoutTarget,
  });

  final WorkoutSessionState state;
  final String activityType;
  final bool useMetricUnits;
  final bool isLargeMetricsMode;
  final StructuredRunningProgram? guidedProgram;
  final int guidedStepIndex;
  final int stepRemainingSeconds;
  final bool isGuidedProgramCompleted;
  final WorkoutTarget? workoutTarget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Integrated Guided Program Step Pill when in Large Metrics Mode
        if (guidedProgram != null &&
            !isGuidedProgramCompleted &&
            isLargeMetricsMode &&
            guidedStepIndex < guidedProgram!.steps.length) ...[
          _IntegratedProgramPill(
            step: guidedProgram!.steps[guidedStepIndex],
            stepIndex: guidedStepIndex,
            totalSteps: guidedProgram!.steps.length,
            stepRemainingSeconds: stepRemainingSeconds,
            isVi: isVi,
          ),
          const SizedBox(height: 10),
        ],

        // Integrated Workout Target Pill when in Large Metrics Mode
        if (workoutTarget != null &&
            workoutTarget!.type != WorkoutTargetType.none &&
            guidedProgram == null &&
            isLargeMetricsMode) ...[
          _IntegratedTargetPill(
            target: workoutTarget!,
            distanceMeters: state.distanceMeters,
            durationSeconds: state.durationSeconds,
            calories: state.liveCaloriesAvailable == false
                ? null
                : state.caloriesBurned,
            isVi: isVi,
          ),
          const SizedBox(height: 10),
        ],

        KineticLiveMetricsHud(
          distanceMeters: state.distanceMeters,
          durationSeconds: state.durationSeconds,
          movingTimeSeconds: state.movingTimeSeconds,
          speedKmh: state.speedKmh,
          avgSpeedKmh: state.avgSpeedKmh,
          calories: state.liveCaloriesAvailable == false
              ? null
              : state.caloriesBurned,
          stepCount: 0,
          activityType: activityType,
          useMetricUnits: useMetricUnits,
          isVi: isVi,
          isLargeMetricsMode: isLargeMetricsMode,
        ),
      ],
    );
  }
}

class _IntegratedProgramPill extends StatelessWidget {
  final ProgramStep step;
  final int stepIndex;
  final int totalSteps;
  final int stepRemainingSeconds;
  final bool isVi;

  const _IntegratedProgramPill({
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.stepRemainingSeconds,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final minutes = (stepRemainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (stepRemainingSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: step.phaseColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
        border: Border.all(color: step.phaseColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(step.phaseIcon, size: 16, color: step.phaseColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${isVi ? "Hiệp" : "Step"} ${stepIndex + 1}/$totalSteps: ${isVi ? step.titleVi : step.titleEn}',
              style: KineticTypography.unitLabel.copyWith(
                fontWeight: FontWeight.w800,
                color: step.phaseColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
            ),
            child: Text(
              '$minutes:$seconds',
              style: KineticTypography.label.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: KineticTypography.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntegratedTargetPill extends StatelessWidget {
  final WorkoutTarget target;
  final double distanceMeters;
  final int durationSeconds;
  final int? calories;
  final bool isVi;

  const _IntegratedTargetPill({
    required this.target,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.calories,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    String targetLabel = '';
    String remainingLabel = '';

    switch (target.type) {
      case WorkoutTargetType.distance:
        final currentKm = distanceMeters / 1000.0;
        targetLabel = isVi
            ? 'Mục tiêu: ${target.value.toStringAsFixed(1)} km'
            : 'Target: ${target.value.toStringAsFixed(1)} km';
        final remainingKm = (target.value - currentKm).clamp(0.0, target.value);
        remainingLabel = isVi
            ? (remainingKm <= 0
                  ? 'Hoàn thành!'
                  : 'Còn ${remainingKm.toStringAsFixed(1)} km')
            : (remainingKm <= 0
                  ? 'Done!'
                  : '${remainingKm.toStringAsFixed(1)} km left');
        break;
      case WorkoutTargetType.duration:
        final targetSec = (target.value * 60).round();
        targetLabel = isVi
            ? 'Mục tiêu: ${target.value.toInt()} phút'
            : 'Target: ${target.value.toInt()} mins';
        final remainingSec = (targetSec - durationSeconds).clamp(0, targetSec);
        final remMins = (remainingSec / 60).ceil();
        remainingLabel = isVi
            ? (remainingSec <= 0 ? 'Hoàn thành!' : 'Còn $remMins phút')
            : (remainingSec <= 0 ? 'Done!' : '$remMins mins left');
        break;
      case WorkoutTargetType.calories:
        targetLabel = isVi
            ? 'Mục tiêu: ${target.value.toInt()} kcal'
            : 'Target: ${target.value.toInt()} kcal';
        final availableCalories = calories;
        if (availableCalories == null) {
          remainingLabel = '—';
          break;
        }
        final remKcal = (target.value - availableCalories).clamp(
          0,
          target.value.toInt(),
        );
        remainingLabel = isVi
            ? (remKcal <= 0 ? 'Hoàn thành!' : 'Còn $remKcal kcal')
            : (remKcal <= 0 ? 'Done!' : '$remKcal kcal left');
        break;
      case WorkoutTargetType.none:
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          BladeIcon(BladeIconName.target, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              targetLabel,
              style: KineticTypography.label.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
          Text(
            remainingLabel,
            style: KineticTypography.label.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
