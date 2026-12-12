import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

class KineticSheetDragHost extends StatefulWidget {
  const KineticSheetDragHost({
    super.key,
    required this.enableDrag,
    required this.isDismissible,
    required this.reduceMotion,
    required this.child,
  });

  final bool enableDrag;
  final bool isDismissible;
  final bool reduceMotion;
  final Widget child;

  @override
  State<KineticSheetDragHost> createState() => _KineticSheetDragHostState();
}

class _KineticSheetDragHostState extends State<KineticSheetDragHost>
    with SingleTickerProviderStateMixin {
  static const double _maxUpwardOvershoot = -22.0;
  static const double _maxNonDismissibleDrag = 36.0;
  static const double _resistance = 0.2;
  static const double _dismissVelocity = 700.0;
  static const double _dismissFraction = 0.28;

  final GlobalKey _contentKey = GlobalKey();
  late final AnimationController _offsetController;
  bool _scrollDragging = false;
  bool _popInFlight = false;

  @override
  void initState() {
    super.initState();
    _offsetController = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  @override
  void didUpdateWidget(covariant KineticSheetDragHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enableDrag) {
      _scrollDragging = false;
      _offsetController.stop();
      _offsetController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _offsetController.dispose();
    super.dispose();
  }

  void _applyDelta(double delta) {
    final current = _offsetController.value;
    final proposed = current + delta;
    if (proposed >= 0.0) {
      if (widget.isDismissible) {
        _offsetController.value = proposed;
        return;
      }
      final resistedDown = current + delta * _resistance;
      _offsetController.value = resistedDown.clamp(0.0, _maxNonDismissibleDrag);
      return;
    }
    final resistedUp = current + delta * _resistance;
    _offsetController.value = resistedUp.clamp(_maxUpwardOvershoot, 0.0);
  }

  void _stopOffsetAnimation() {
    if (_offsetController.isAnimating) {
      _offsetController.stop();
    }
  }

  void _snapBack() {
    if (!mounted) {
      return;
    }
    if (widget.reduceMotion || NativeLiquidGlass.reduceMotionOf(context)) {
      _offsetController.value = 0.0;
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springGestureRelease,
      _offsetController.value,
      0.0,
      0.0,
      snapToEnd: true,
    );
    _offsetController.animateWith(simulation);
  }

  void _settleDrag(double velocity) {
    if (_popInFlight) {
      return;
    }
    final height = _contentKey.currentContext?.size?.height ?? 320.0;
    final exceedsDistance = _offsetController.value > height * _dismissFraction;
    final shouldPop =
        widget.isDismissible &&
        (velocity > _dismissVelocity || exceedsDistance);
    if (!shouldPop) {
      _snapBack();
      return;
    }
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) {
      _snapBack();
      return;
    }
    _popInFlight = true;
    unawaited(
      navigator.maybePop().then((popped) {
        if (!mounted) {
          return;
        }
        if (!popped) {
          _popInFlight = false;
          _snapBack();
        }
      }),
    );
  }

  void _handleScrollOverscroll(OverscrollNotification notification) {
    if (notification.dragDetails == null) {
      return;
    }
    final atTop =
        notification.metrics.pixels <= notification.metrics.minScrollExtent;
    if (notification.overscroll < 0.0 && atTop) {
      _scrollDragging = true;
      _stopOffsetAnimation();
      _applyDelta(-notification.overscroll);
      return;
    }
    if (_scrollDragging &&
        notification.overscroll > 0.0 &&
        _offsetController.value > 0.0) {
      final next = _offsetController.value - notification.overscroll;
      _offsetController.value = math.max(0.0, next);
    }
  }

  void _handleScrollUpdate(ScrollUpdateNotification notification) {
    final overscroll =
        notification.metrics.minScrollExtent - notification.metrics.pixels;
    final dragging = notification.dragDetails != null;
    if (dragging && overscroll > 0.0) {
      _scrollDragging = true;
      _stopOffsetAnimation();
      _offsetController.value = widget.isDismissible
          ? overscroll
          : (overscroll * _resistance).clamp(0.0, _maxNonDismissibleDrag);
      return;
    }
    if (!_scrollDragging) {
      return;
    }
    if (dragging) {
      _offsetController.value = 0.0;
      _scrollDragging = false;
      return;
    }
    _scrollDragging = false;
    _settleDrag(0.0);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    final eligible =
        widget.enableDrag &&
        notification.depth == 0 &&
        metrics.axis == Axis.vertical &&
        metrics.axisDirection == AxisDirection.down &&
        metrics is! FixedExtentMetrics;
    if (!eligible) {
      return false;
    }
    if (notification is OverscrollNotification) {
      _handleScrollOverscroll(notification);
    } else if (notification is ScrollUpdateNotification) {
      _handleScrollUpdate(notification);
    } else if (notification is ScrollEndNotification && _scrollDragging) {
      _scrollDragging = false;
      _settleDrag(0.0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final keyedChild = KeyedSubtree(key: _contentKey, child: widget.child);
    if (!widget.enableDrag) {
      return keyedChild;
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        onVerticalDragStart: (_) => _stopOffsetAnimation(),
        onVerticalDragUpdate: (d) => _applyDelta(d.primaryDelta ?? 0.0),
        onVerticalDragEnd: (d) => _settleDrag(d.primaryVelocity ?? 0.0),
        onVerticalDragCancel: _snapBack,
        child: AnimatedBuilder(
          animation: _offsetController,
          builder: (_, child) => Transform.translate(
            offset: Offset(0.0, _offsetController.value),
            child: child,
          ),
          child: keyedChild,
        ),
      ),
    );
  }
}
