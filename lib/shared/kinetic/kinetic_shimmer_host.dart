import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticShimmerHost extends StatefulWidget {
  static const Duration defaultDuration = Duration(milliseconds: 1800);

  const KineticShimmerHost({
    super.key,
    required this.child,
    this.duration = defaultDuration,
  });

  final Widget child;
  final Duration duration;

  static double? progressOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_KineticShimmerScope>();
    if (scope == null || scope.staticMode) {
      return null;
    }
    return scope.notifier?.value;
  }

  @override
  State<KineticShimmerHost> createState() => _KineticShimmerHostState();
}

class _KineticShimmerHostState extends State<KineticShimmerHost>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  bool _reduceMotion = false;

  bool get _isBackgrounded =>
      _lifecycleState == AppLifecycleState.paused ||
      _lifecycleState == AppLifecycleState.inactive ||
      _lifecycleState == AppLifecycleState.hidden ||
      _lifecycleState == AppLifecycleState.detached;

  bool get _isStatic => isFlutterTest || _reduceMotion;

  bool get _shouldAnimate => !_isStatic && !_isBackgrounded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleState =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 0.5,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion =
        KineticTokens.reduceMotionOf(context) ||
        NativeLiquidGlass.reduceMotionOf(context);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant KineticShimmerHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      if (_shouldAnimate) {
        _controller.repeat();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncTicker();
  }

  void _syncTicker() {
    if (_shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
      return;
    }
    if (_controller.isAnimating) {
      _controller.stop();
    }
    if (_isStatic && _controller.value != 0.5) {
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _KineticShimmerScope(
    notifier: _controller,
    staticMode: _isStatic,
    child: widget.child,
  );
}

class _KineticShimmerScope extends InheritedNotifier<Animation<double>> {
  const _KineticShimmerScope({
    required super.notifier,
    required this.staticMode,
    required super.child,
  });

  final bool staticMode;

  @override
  bool updateShouldNotify(covariant _KineticShimmerScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || oldWidget.staticMode != staticMode;
}
