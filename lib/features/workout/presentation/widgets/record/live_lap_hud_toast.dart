import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_lap_toast_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_lap_toast_mapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LiveLapHudToast extends StatefulWidget {
  const LiveLapHudToast({
    super.key,
    required this.split,
    this.previousSplit,
    required this.useMetricUnits,
    required this.currentLang,
    required this.onDismiss,
  });

  final WorkoutLapSplit split;
  final WorkoutLapSplit? previousSplit;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final VoidCallback onDismiss;

  @override
  State<LiveLapHudToast> createState() => _LiveLapHudToastState();
}

class _LiveLapHudToastState extends State<LiveLapHudToast>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _kVisibleDuration = Duration(milliseconds: 4500);

  late final AnimationController _controller;
  late final CurvedAnimation _slideCurve;
  late final CurvedAnimation _fadeCurve;
  late final Animation<Offset> _slideAnimation;
  Timer? _dismissTimer;
  bool _started = false;
  bool _isDismissing = false;
  bool _appForeground = true;
  bool _reduceMotion = false;
  int _presentationId = 0;
  int? _lastAnnouncedIndex;

  Duration _resolveDuration() => _reduceMotion
      ? KineticTokens.reducedCrossfadeDuration
      : KineticTokens.animNormal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: KineticTokens.animNormal,
    );
    _slideCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fadeCurve = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, -0.35),
      end: Offset.zero,
    ).animate(_slideCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextReduce =
        isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    if (!_started) {
      _started = true;
      _reduceMotion = nextReduce;
      _presentCurrentSplit(fromStart: false);
      return;
    }
    if (_reduceMotion != nextReduce) {
      _reduceMotion = nextReduce;
      _controller.duration = _resolveDuration();
      if (nextReduce) {
        _controller.stop();
        _controller.value = _isDismissing ? 0.0 : 1.0;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_appForeground == active) {
      return;
    }
    _appForeground = active;
    if (!active) {
      _controller.stop();
      _dismissTimer?.cancel();
      _dismissTimer = null;
      return;
    }
    if (_isDismissing) {
      _controller.value = 0.0;
      widget.onDismiss();
      return;
    }
    if (!_reduceMotion && _controller.value < 1.0) {
      guardRecordAsync(_controller.forward(), 'LapToastResume');
    }
    _armDismissTimer();
  }

  @override
  void didUpdateWidget(covariant LiveLapHudToast oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.split.index != widget.split.index ||
        oldWidget.split.durationSeconds != widget.split.durationSeconds) {
      _presentCurrentSplit(fromStart: true);
    }
  }

  void _armDismissTimer() {
    _dismissTimer?.cancel();
    if (!_appForeground) {
      _dismissTimer = null;
      return;
    }
    _dismissTimer = Timer(
      _kVisibleDuration,
      () => guardRecordAsync(_hideAndDismiss(), 'LapToastAutoDismiss'),
    );
  }

  void _presentCurrentSplit({required bool fromStart}) {
    _presentationId++;
    _isDismissing = false;
    _dismissTimer?.cancel();
    _controller.duration = _resolveDuration();
    if (isFlutterTest || _reduceMotion) {
      _controller.value = 1.0;
    } else if (_appForeground) {
      final future = fromStart
          ? _controller.forward(from: 0.0)
          : _controller.forward();
      guardRecordAsync(future, 'LapToastShow');
    }
    HapticFeedback.heavyImpact();
    _scheduleAnnouncement();
    _armDismissTimer();
  }

  void _scheduleAnnouncement() {
    final index = widget.split.index;
    if (_lastAnnouncedIndex == index) {
      return;
    }
    _lastAnnouncedIndex = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final colors = context.kinetic;
      final highContrast =
          colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
      final data = buildLiveLapToastData(
        split: widget.split,
        previousSplit: widget.previousSplit,
        useMetricUnits: widget.useMetricUnits,
        isVi: widget.currentLang == AppLanguage.vi,
        colors: colors,
        highContrast: highContrast,
      );
      announceRecordPolite(context, data.announcement);
    });
  }

  Future<void> _hideAndDismiss() async {
    if (_isDismissing || !mounted) {
      return;
    }
    final id = _presentationId;
    _isDismissing = true;
    _dismissTimer?.cancel();
    _dismissTimer = null;
    try {
      if (!isFlutterTest && !_reduceMotion && _appForeground) {
        await _controller.reverse();
      } else {
        _controller.value = 0.0;
      }
      if (mounted && _isDismissing && id == _presentationId) {
        widget.onDismiss();
      }
    } finally {
      if (id == _presentationId) {
        _isDismissing = false;
      }
    }
  }

  void _requestDismiss() {
    guardRecordAsync(_hideAndDismiss(), 'LapToastDismiss');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _slideCurve.dispose();
    _fadeCurve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final isVi = widget.currentLang == AppLanguage.vi;
    final data = buildLiveLapToastData(
      split: widget.split,
      previousSplit: widget.previousSplit,
      useMetricUnits: widget.useMetricUnits,
      isVi: isVi,
      colors: colors,
      highContrast: highContrast,
    );
    final semantic = Semantics(
      liveRegion: true,
      button: true,
      label: data.announcement,
      hint: isVi ? 'Chạm để đóng' : 'Tap to dismiss',
      excludeSemantics: true,
      onTap: _requestDismiss,
      child: LiveLapToastCard(
        data: data,
        highContrast: highContrast,
        opaque: opaque,
        onTap: _requestDismiss,
      ),
    );
    if (_reduceMotion) {
      return FadeTransition(opacity: _fadeCurve, child: semantic);
    }
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(opacity: _fadeCurve, child: semantic),
    );
  }
}
