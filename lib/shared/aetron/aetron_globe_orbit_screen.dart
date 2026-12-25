import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_orbit_viewport.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AetronGlobeOrbitScreen extends ConsumerStatefulWidget {
  final VoidCallback? onComplete;
  final Duration duration;
  final String? customTitle;
  final String? customSubtitle;
  final bool showCloseButton;
  final String? statusPillText;
  final bool forceDarkPalette;
  final bool showTelemetryChips;
  final bool showSubtitle;

  const AetronGlobeOrbitScreen({
    super.key,
    this.onComplete,
    this.duration = const Duration(milliseconds: 3600),
    this.customTitle,
    this.customSubtitle,
    this.showCloseButton = false,
    this.statusPillText,
    this.forceDarkPalette = false,
    this.showTelemetryChips = false,
    this.showSubtitle = false,
  });

  @override
  ConsumerState<AetronGlobeOrbitScreen> createState() =>
      _AetronGlobeOrbitScreenState();
}

class _AetronGlobeOrbitScreenState extends ConsumerState<AetronGlobeOrbitScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _holdDelay = Duration(milliseconds: 180);

  late final AnimationController _controller;
  late final Listenable _globeMotion;
  final ValueNotifier<double> _userRotationOffset = ValueNotifier<double>(0.0);
  bool _completed = false;
  bool _lifecyclePaused = false;
  Timer? _completionTimer;
  bool? _animationsDisabled;

  static bool _isPausedState(AppLifecycleState? state) =>
      state != null && state != AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _lifecyclePaused = _isPausedState(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_handleStatusChanged);
    _globeMotion = Listenable.merge(<Listenable>[
      _controller,
      _userRotationOffset,
    ]);
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _scheduleCompletionIfReady();
    }
  }

  void _scheduleCompletionIfReady() {
    if (_completed || _lifecyclePaused || widget.onComplete == null) {
      return;
    }
    _completed = true;
    _completionTimer?.cancel();
    _completionTimer = Timer(_holdDelay, () {
      if (mounted && !_lifecyclePaused) {
        widget.onComplete?.call();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final paused = _isPausedState(state);
    if (_lifecyclePaused == paused) {
      return;
    }
    _lifecyclePaused = paused;
    if (paused) {
      _controller.stop();
      if (_completionTimer?.isActive ?? false) {
        _completionTimer?.cancel();
        _completed = false;
      }
      return;
    }
    _configureAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = NativeLiquidGlass.reduceMotionOf(context);
    if (_animationsDisabled == disabled) {
      return;
    }
    _animationsDisabled = disabled;
    _configureAnimation();
  }

  @override
  void didUpdateWidget(covariant AetronGlobeOrbitScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final modeChanged =
        (oldWidget.onComplete == null) != (widget.onComplete == null);
    final durationChanged = oldWidget.duration != widget.duration;
    if (!modeChanged && !durationChanged) {
      return;
    }
    _controller.duration = widget.duration;
    if (modeChanged) {
      _completionTimer?.cancel();
      _completed = false;
      if (widget.onComplete != null) {
        _controller.reset();
      } else if (_controller.value >= 1.0) {
        // Phase 1.0 and 0.0 are 2*pi-equivalent, so continuing into repeat()
        // preserves the current globe rotation without jumping.
        _controller.value = 0.0;
      }
    }
    _configureAnimation();
  }

  void _configureAnimation() {
    if (_lifecyclePaused) {
      _controller.stop();
      return;
    }
    if (_animationsDisabled == true) {
      _controller.stop();
      _controller.value = widget.onComplete == null ? 0.18 : 1.0;
      _scheduleCompletionIfReady();
      return;
    }
    if (widget.onComplete == null) {
      if (widget.duration <= Duration.zero) {
        _controller.stop();
        return;
      }
      _controller.repeat();
      return;
    }
    if (widget.duration <= Duration.zero) {
      _controller.value = 1.0;
      _scheduleCompletionIfReady();
      return;
    }
    if (_completed) {
      return;
    }
    if (_controller.isCompleted) {
      _scheduleCompletionIfReady();
      return;
    }
    _controller.forward(from: _controller.value);
  }

  void _handleClose() {
    final navigator = Navigator.maybeOf(context);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (navigator == null ||
        !navigator.mounted ||
        !isCurrent ||
        !navigator.canPop()) {
      return;
    }
    navigator.pop();
  }

  void _handleHorizontalDrag(DragUpdateDetails details) {
    final delta = details.primaryDelta;
    if (delta == null || !delta.isFinite) {
      return;
    }
    _userRotationOffset.value = globeNormalizeRadians(
      _userRotationOffset.value - globeSafeDivide(delta, 85.0),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _completionTimer?.cancel();
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    _userRotationOffset.dispose();
    super.dispose();
  }

  String _resolveProgressLabel(bool isVi) {
    final custom = widget.customSubtitle?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    if (widget.showSubtitle) {
      return isVi
          ? 'Đang đồng bộ dữ liệu tập luyện...'
          : 'Syncing workout data...';
    }
    return isVi ? 'Đang tải...' : 'Loading...';
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveAetronContextColors(
      context,
      forceDark: widget.forceDarkPalette,
    );
    final highContrast = colors.highContrast;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final showClose =
        widget.showCloseButton &&
        (Navigator.maybeOf(context)?.canPop() ?? false);
    final statusLabel =
        widget.statusPillText ?? (isVi ? 'Đang tải dữ liệu' : 'Loading data');
    final overlayStyle = colors.isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return Theme(
      data: applyAetronEffectiveColors(Theme.of(context), colors),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: colors.background,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (!highContrast)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.0, -0.15),
                        radius: 1.35,
                        colors: <Color>[
                          colors.primary.withValues(alpha: 0.10),
                          colors.surface1.withValues(alpha: 0.45),
                          colors.background,
                        ],
                        stops: const <double>[0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),
              GlobeOrbitViewport(
                layout: KineticAdaptiveLayout.of(context),
                colors: colors,
                highContrast: highContrast,
                isVi: isVi,
                reduceMotion: reduceMotion,
                showClose: showClose,
                showTelemetryChips: widget.showTelemetryChips,
                forceDarkPalette: widget.forceDarkPalette,
                isDeterminate: widget.onComplete != null,
                statusLabel: statusLabel,
                progressLabel: _resolveProgressLabel(isVi),
                customTitle: widget.customTitle,
                controller: _controller,
                userRotation: _userRotationOffset,
                globeMotion: _globeMotion,
                onClose: _handleClose,
                onHorizontalDrag: _handleHorizontalDrag,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
