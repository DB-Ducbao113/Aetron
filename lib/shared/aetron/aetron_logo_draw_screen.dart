import 'dart:async';

import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_draw_stage.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AetronLogoDrawScreen extends StatefulWidget {
  final VoidCallback? onComplete;
  final Duration duration;
  final bool? forceDarkPalette;

  const AetronLogoDrawScreen({
    super.key,
    this.onComplete,
    this.duration = const Duration(milliseconds: 1400),
    this.forceDarkPalette,
  });

  @override
  State<AetronLogoDrawScreen> createState() => _AetronLogoDrawScreenState();
}

class _AetronLogoDrawScreenState extends State<AetronLogoDrawScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _holdDelay = Duration(milliseconds: 280);

  late final AnimationController _controller;
  late final CurvedAnimation _strokeAnim;
  late final CurvedAnimation _fillAnim;
  late final CurvedAnimation _shimmerAnim;
  late final CurvedAnimation _wordmarkAnim;
  late final CurvedAnimation _glowAnim;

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
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _strokeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.48, curve: Curves.easeInOutCubic),
    );
    _fillAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.34, 0.68, curve: Curves.easeOutCubic),
    );
    _wordmarkAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.42, 0.76, curve: Curves.easeOutCubic),
    );
    _shimmerAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.64, 0.92, curve: Curves.easeInOut),
    );
    _glowAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.08, 0.75, curve: Curves.easeOutQuad),
    );
    _controller.addStatusListener(_handleStatusChanged);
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
  void didUpdateWidget(covariant AetronLogoDrawScreen oldWidget) {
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
      _controller.reset();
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
      _controller.value = widget.onComplete == null ? 0.65 : 1.0;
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _completionTimer?.cancel();
    _controller.removeStatusListener(_handleStatusChanged);
    _strokeAnim.dispose();
    _fillAnim.dispose();
    _wordmarkAnim.dispose();
    _shimmerAnim.dispose();
    _glowAnim.dispose();
    _controller.dispose();
    super.dispose();
  }

  Color _resolveBackground(bool isDark, bool highContrast) {
    if (!isDark) {
      return highContrast
          ? KineticColors.lightHighContrast.background
          : KineticColors.light.background;
    }
    return highContrast
        ? KineticColors.darkHighContrast.background
        : KineticColors.dark.background;
  }

  @override
  Widget build(BuildContext context) {
    final themeColors = context.kinetic;
    final highContrast =
        themeColors.highContrast ||
        NativeLiquidGlass.increaseContrastOf(context);
    final isDark = widget.forceDarkPalette ?? themeColors.isDark;
    final bgColor = _resolveBackground(isDark, highContrast);
    final hcColors = isDark
        ? KineticColors.darkHighContrast
        : KineticColors.lightHighContrast;
    final markColor = highContrast
        ? hcColors.primary
        : AetronLogoPaths.accentColorFor(isDark: isDark);
    final wordmarkColor = highContrast
        ? hcColors.textPrimary
        : AetronLogoPaths.wordmarkColorFor(isDark: isDark);
    final tipColor = isDark
        ? AetronLogoPaths.darkTipColor
        : AetronLogoPaths.lightTipColor;
    final isVi = Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
    final layout = KineticAdaptiveLayout.of(context);
    final leftInset = resolveLeftSafeInset(context);
    final hPad = KineticTokens.horizontalPagePaddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (isDark && !highContrast)
              AetronLogoAmbientGlow(
                glowAnimation: _glowAnim,
                backgroundColor: bgColor,
              ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => Semantics(
                  image: true,
                  label: isVi ? 'Biểu trưng Aetron' : 'Aetron logo',
                  child: AetronLogoDrawStage(
                    controller: _controller,
                    strokeAnim: _strokeAnim,
                    fillAnim: _fillAnim,
                    wordmarkAnim: _wordmarkAnim,
                    shimmerAnim: _shimmerAnim,
                    availableWidth: constraints.maxWidth,
                    leftInset: leftInset,
                    horizontalPadding: hPad,
                    markColor: markColor,
                    wordmarkColor: wordmarkColor,
                    tipColor: tipColor,
                    layout: layout,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
