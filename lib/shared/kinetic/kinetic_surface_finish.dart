import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

export 'kinetic_glass_surface.dart' show GlassSurfaceScope, OpticalEdgePainter;

class KineticSurfaceFinish extends StatefulWidget {
  const KineticSurfaceFinish({
    super.key,
    required this.child,
    required this.radius,
    this.pressed = false,
    this.emphasis = false,
    this.contentSurface = false,
    this.scaleOnPress = false,
  });

  final Widget child;
  final double radius;
  final bool pressed;
  final bool emphasis;
  final bool contentSurface;
  final bool scaleOnPress;

  @override
  State<KineticSurfaceFinish> createState() => _KineticSurfaceFinishState();

  static Widget materialLayer(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child, {
    bool emphasis = false,
    double radius = 999,
  }) {
    final content = child ?? const SizedBox.shrink();
    if (states.contains(WidgetState.disabled)) {
      return content;
    }
    return KineticSurfaceFinish(
      radius: radius,
      pressed: states.contains(WidgetState.pressed),
      emphasis: emphasis,
      child: content,
    );
  }
}

class _KineticSurfaceFinishState extends State<KineticSurfaceFinish> {
  final ValueNotifier<Alignment> _touch = ValueNotifier<Alignment>(
    Alignment.topLeft,
  );

  @override
  void dispose() {
    _touch.dispose();
    super.dispose();
  }

  void _updateTouch(PointerDownEvent event, bool reduceMotion) {
    final size = context.size;
    if (size == null || size.isEmpty || reduceMotion) {
      return;
    }
    final dx = (event.localPosition.dx / size.width * 2 - 1)
        .clamp(-1.0, 1.0)
        .toDouble();
    final dy = (event.localPosition.dy / size.height * 2 - 1)
        .clamp(-1.0, 1.0)
        .toDouble();
    _touch.value = Alignment(dx, dy);
  }

  bool _shouldSkipFinish(BuildContext context) =>
      Theme.of(context).platform != TargetPlatform.iOS ||
      NativeLiquidGlass.increaseContrastOf(context) ||
      NativeLiquidGlass.reduceTransparencyOf(context);

  Duration _pressDuration(bool reduceMotion) {
    if (reduceMotion) {
      return Duration.zero;
    }
    return Duration(milliseconds: widget.pressed ? 90 : 210);
  }

  Widget _buildContentFinish(bool reduceMotion) {
    if (!widget.scaleOnPress || reduceMotion) {
      return widget.child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: widget.pressed ? 1.0 : 0.0),
      duration: _pressDuration(false),
      curve: Curves.easeOutCubic,
      child: widget.child,
      builder: (context, value, child) => Transform.scale(
        scale: 1.0 - value * 0.015,
        transformHitTests: false,
        child: child,
      ),
    );
  }

  Widget _buildOpticalFrame(
    double value,
    Widget? child,
    bool isDark,
    bool reduceMotion,
  ) {
    final surface = CustomPaint(
      foregroundPainter: OpticalEdgePainter(
        radius: widget.radius,
        dark: isDark,
        press: value,
        emphasis: widget.emphasis,
        touch: _touch,
      ),
      child: child,
    );
    if (!widget.scaleOnPress || reduceMotion) {
      return surface;
    }
    return Transform.scale(
      scale: 1.0 - value * 0.018,
      transformHitTests: false,
      child: surface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    if (_shouldSkipFinish(context)) {
      return widget.child;
    }
    if (widget.contentSurface) {
      return _buildContentFinish(reduceMotion);
    }

    final isDark = context.kinetic.isDark;
    return Listener(
      onPointerDown: (event) => _updateTouch(event, reduceMotion),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: widget.pressed ? 1.0 : 0.0),
        duration: _pressDuration(reduceMotion),
        curve: Curves.easeOutCubic,
        child: widget.child,
        builder: (context, value, child) =>
            _buildOpticalFrame(value, child, isDark, reduceMotion),
      ),
    );
  }
}

class KineticTouchFinish extends StatefulWidget {
  const KineticTouchFinish({
    super.key,
    required this.child,
    required this.radius,
    this.enabled = true,
    this.contentSurface = false,
    this.emphasis = false,
  });

  final Widget child;
  final double radius;
  final bool enabled;
  final bool contentSurface;
  final bool emphasis;

  @override
  State<KineticTouchFinish> createState() => _KineticTouchFinishState();
}

class _KineticTouchFinishState extends State<KineticTouchFinish> {
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _pressed = false;

  void _release(int pointer) {
    if (_pointer != pointer) {
      return;
    }
    _pointer = null;
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  @override
  void didUpdateWidget(covariant KineticTouchFinish oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _pressed = false;
      _pointer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.iOS ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context)) {
      return widget.child;
    }
    return Listener(
      onPointerDown: (event) {
        if (!widget.enabled || _pointer != null) {
          return;
        }
        _pointer = event.pointer;
        _origin = event.position;
        setState(() => _pressed = true);
      },
      onPointerMove: (event) {
        if ((event.position - _origin).distance > 14) {
          _release(event.pointer);
        }
      },
      onPointerCancel: (event) => _release(event.pointer),
      onPointerUp: (event) => _release(event.pointer),
      child: KineticSurfaceFinish(
        radius: widget.radius,
        pressed: widget.enabled && _pressed,
        emphasis: widget.emphasis,
        contentSurface: widget.contentSurface,
        scaleOnPress: widget.enabled,
        child: widget.child,
      ),
    );
  }
}
