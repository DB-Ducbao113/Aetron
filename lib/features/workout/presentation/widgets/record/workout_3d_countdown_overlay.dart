import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/countdown_chrome_widgets.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/countdown_copy.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/countdown_orbital_ring.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Workout3DCountdownOverlay extends StatefulWidget {
  const Workout3DCountdownOverlay({
    super.key,
    required this.countdown,
    required this.isLockingGps,
    required this.activityType,
    required this.currentLang,
    required this.onSkip,
    this.canSkip = true,
    this.totalSeconds = 3,
    this.onCancel,
  });

  final int countdown;
  final bool isLockingGps;
  final String activityType;
  final AppLanguage currentLang;
  final VoidCallback onSkip;
  final bool canSkip;
  final int totalSeconds;
  final VoidCallback? onCancel;

  @override
  State<Workout3DCountdownOverlay> createState() =>
      _Workout3DCountdownOverlayState();
}

class _Workout3DCountdownOverlayState extends State<Workout3DCountdownOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _tickController;
  late int _prevCountdown;
  int? _lastAnnounced;
  bool _appForeground = true;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prevCountdown = widget.countdown;
    _tickController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
    );
    _triggerHaptic(widget.countdown);
    _scheduleAnnouncement();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    _syncTicker(restart: false);
  }

  @override
  void didUpdateWidget(covariant Workout3DCountdownOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.countdown != _prevCountdown) {
      _prevCountdown = widget.countdown;
      _triggerHaptic(widget.countdown);
      _scheduleAnnouncement();
      _syncTicker(restart: true);
    } else if (oldWidget.isLockingGps != widget.isLockingGps) {
      _syncTicker(restart: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_appForeground != active) {
      _appForeground = active;
      _syncTicker(restart: false);
    }
  }

  void _syncTicker({required bool restart}) {
    final active =
        _appForeground &&
        !_reduceMotion &&
        !isFlutterTest &&
        !widget.isLockingGps &&
        widget.countdown > 0;
    if (!active) {
      _tickController.stop();
      _tickController.value = 1.0;
      return;
    }
    if (restart || !_tickController.isAnimating) {
      guardRecordAsync(_tickController.forward(from: 0.0), 'CountdownTick');
    }
  }

  void _triggerHaptic(int count) {
    if (count > 0) {
      HapticFeedback.mediumImpact();
      return;
    }
    HapticFeedback.heavyImpact();
  }

  void _scheduleAnnouncement() {
    if (_lastAnnounced == widget.countdown) {
      return;
    }
    _lastAnnounced = widget.countdown;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final copy = resolveCountdownCopy(
        countdown: widget.countdown,
        isLockingGps: widget.isLockingGps,
        isVi: widget.currentLang == AppLanguage.vi,
      );
      announceRecordPolite(context, copy.announcement);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = widget.currentLang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final spec = ActivityVisualSpec.resolve(
      widget.activityType,
      colors: colors,
      lang: widget.currentLang,
      highContrast: highContrast,
    );
    final copy = resolveCountdownCopy(
      countdown: widget.countdown,
      isLockingGps: widget.isLockingGps,
      isVi: isVi,
    );
    final bgAlpha = colors.isDark ? 0.86 : 0.88;
    final bgColor = opaque
        ? colors.background
        : colors.background.withValues(alpha: bgAlpha);
    final content = SafeArea(
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountdownActivityPill(spec: spec, highContrast: highContrast),
                  const SizedBox(height: 32),
                  Semantics(
                    label: '${spec.label}, ${copy.announcement}',
                    child: AnimatedBuilder(
                      animation: _tickController,
                      builder: (_, _) => CountdownOrbitalRing(
                        countdown: safeNonNegativeInt(widget.countdown),
                        totalSeconds: widget.totalSeconds > 0
                            ? widget.totalSeconds
                            : 3,
                        tickProgress: _tickController.value,
                        accent: spec.accentColor,
                        isLockingGps: widget.isLockingGps,
                        isVi: isVi,
                        reduceMotion: _reduceMotion,
                        highContrast: highContrast,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    copy.statusText,
                    textAlign: TextAlign.center,
                    style: KineticTypography.headlineMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    copy.subText,
                    textAlign: TextAlign.center,
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  CountdownFooterAction(
                    copy: copy,
                    canSkip: widget.canSkip,
                    isLockingGps: widget.isLockingGps,
                    highContrast: highContrast,
                    onSkip: widget.onSkip,
                  ),
                ],
              ),
            ),
          ),
          if (widget.onCancel != null)
            PositionedDirectional(
              top: 8,
              start: 12,
              child: KineticCloseButton(
                semanticsLabel: isVi ? 'Hủy bắt đầu' : 'Cancel start',
                onPressed: widget.onCancel,
              ),
            ),
        ],
      ),
    );

    final scopedContent = NativeLiquidGlassScope(
      enabled: opaque,
      child: GlassSurfaceScope(insideGlass: !opaque, child: content),
    );
    final coloredContent = ColoredBox(color: bgColor, child: scopedContent);
    final paneOverlay = opaque
        ? coloredContent
        : ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurPill,
                sigmaY: KineticTokens.blurPill,
              ),
              child: coloredContent,
            ),
          );

    return BlockSemantics(
      blocking: true,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: isVi ? 'Đếm ngược bắt đầu' : 'Start countdown',
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: ModalBarrier(
                dismissible: false,
                color: Colors.transparent,
              ),
            ),
            alignToRightPaneIfSplit(
              context,
              SizedBox.expand(child: paneOverlay),
            ),
          ],
        ),
      ),
    );
  }
}
