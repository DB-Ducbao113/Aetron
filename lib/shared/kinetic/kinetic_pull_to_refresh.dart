import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_loading_indicator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticPullToRefresh extends StatefulWidget {
  const KineticPullToRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
    this.triggerDistance = 68.0,
    this.edgeOffset = 0.0,
    this.semanticsLabel,
    this.refreshingOverlayBuilder,
    this.minimumRefreshDuration = const Duration(milliseconds: 450),
  }) : assert(triggerDistance > 0.0);

  final Widget child;
  final Future<void> Function() onRefresh;
  final double triggerDistance;
  final double edgeOffset;
  final String? semanticsLabel;
  final WidgetBuilder? refreshingOverlayBuilder;
  final Duration minimumRefreshDuration;

  @override
  State<KineticPullToRefresh> createState() => _KineticPullToRefreshState();
}

class _KineticPullToRefreshState extends State<KineticPullToRefresh> {
  static const double _clampingDamping = 0.55;
  static const double _maxOverscrollMultiplier = 1.65;
  static const double _barHeight = 4.0;
  static const double _barMinWidth = 28.0;
  static const double _barMaxWidth = 64.0;

  double _pullDistance = 0.0;
  bool _armed = false;
  bool _refreshing = false;

  double get _maxPull => widget.triggerDistance * _maxOverscrollMultiplier;

  void _updatePull(double nextDistance) {
    final clamped = nextDistance.clamp(0.0, _maxPull);
    final nextArmed = clamped >= widget.triggerDistance;
    if (nextArmed && !_armed) {
      HapticFeedback.lightImpact();
    }
    if ((clamped - _pullDistance).abs() < 0.25 && nextArmed == _armed) {
      return;
    }
    setState(() {
      _pullDistance = clamped;
      _armed = nextArmed;
    });
  }

  void _collapse() {
    if (_pullDistance == 0.0 && !_armed) {
      return;
    }
    setState(() {
      _pullDistance = 0.0;
      _armed = false;
    });
  }

  void _startRefresh() {
    if (_refreshing) {
      return;
    }
    setState(() {
      _refreshing = true;
      _armed = false;
      _pullDistance = widget.triggerDistance * 0.78;
    });
    unawaited(_runRefresh());
  }

  Future<void> _runRefresh() async {
    final minimum = Future<void>.delayed(
      widget.refreshingOverlayBuilder == null
          ? Duration.zero
          : widget.minimumRefreshDuration,
    );
    try {
      await widget.onRefresh();
    } catch (error) {
      debugPrint('Pull-to-refresh failed: ${error.runtimeType}');
    } finally {
      await minimum;
      if (mounted) {
        setState(() {
          _refreshing = false;
          _pullDistance = 0.0;
        });
      }
    }
  }

  void _handleUpdate(ScrollUpdateNotification notification) {
    final overscrollTop =
        notification.metrics.minScrollExtent - notification.metrics.pixels;
    final dragging = notification.dragDetails != null;
    if (dragging) {
      if (overscrollTop > 0.0) {
        _updatePull(overscrollTop);
      } else if (_pullDistance > 0.0) {
        _collapse();
      }
      return;
    }
    if (_armed) {
      _startRefresh();
      return;
    }
    if (_pullDistance > 0.0) {
      _updatePull(math.max(0.0, overscrollTop));
    }
  }

  void _handleOverscroll(OverscrollNotification notification) {
    if (notification.dragDetails == null) {
      return;
    }
    final atTop =
        notification.metrics.pixels <= notification.metrics.minScrollExtent;
    if (notification.overscroll < 0.0 && atTop) {
      _updatePull(_pullDistance - notification.overscroll * _clampingDamping);
      return;
    }
    if (notification.overscroll > 0.0 && _pullDistance > 0.0) {
      _updatePull(_pullDistance - notification.overscroll);
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (widget.triggerDistance <= 0.0 ||
        notification.depth != 0 ||
        metrics.axis != Axis.vertical ||
        metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    if (_refreshing) {
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      _handleUpdate(notification);
    } else if (notification is OverscrollNotification) {
      _handleOverscroll(notification);
    } else if (notification is ScrollEndNotification) {
      if (_armed) {
        _startRefresh();
      } else {
        _collapse();
      }
    }
    return false;
  }

  Widget _buildPullShimmerBar(
    KineticColors colors,
    double progress,
    bool reduceMotion,
  ) {
    final width = _barMinWidth + (_barMaxWidth - _barMinWidth) * progress;
    final opacity = _refreshing ? 1.0 : progress.clamp(0.0, 1.0);
    final top = widget.edgeOffset + (_pullDistance * 0.24).clamp(6.0, 18.0);
    final barColor = (_refreshing || _armed)
        ? colors.primary
        : colors.textSecondary;
    final bar = AnimatedOpacity(
      opacity: opacity,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: _refreshing
          ? KineticLoadingIndicator(
              key: const ValueKey('refresh-shimmer-bar'),
              color: barColor,
              width: _barMaxWidth,
              height: _barHeight,
            )
          : Container(
              key: const ValueKey('pull-progress-bar'),
              width: width,
              height: _barHeight,
              decoration: BoxDecoration(
                color: barColor.withValues(alpha: _armed ? 0.92 : 0.45),
                borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              ),
            ),
    );
    return Positioned(
      top: top,
      left: 0.0,
      right: 0.0,
      child: IgnorePointer(
        child: Center(
          child: _refreshing && widget.semanticsLabel != null
              ? Semantics(
                  liveRegion: true,
                  label: widget.semanticsLabel,
                  child: bar,
                )
              : ExcludeSemantics(child: bar),
        ),
      ),
    );
  }

  Widget _safeOverlay(BuildContext context, WidgetBuilder builder) {
    final child = builder(context);
    return widget.edgeOffset == 0
        ? SafeArea(bottom: false, child: child)
        : child;
  }

  Widget _buildRefreshingOverlay(KineticColors colors, bool reduceMotion) {
    final builder = widget.refreshingOverlayBuilder;
    if (builder == null) {
      return const SizedBox.shrink();
    }
    final overlay = ColoredBox(
      key: const ValueKey('refresh-skeleton'),
      color: colors.background,
      child: widget.semanticsLabel != null
          ? Semantics(
              liveRegion: true,
              label: widget.semanticsLabel,
              child: _safeOverlay(context, builder),
            )
          : _safeOverlay(context, builder),
    );
    return Positioned.fill(
      top: widget.edgeOffset,
      child: IgnorePointer(
        ignoring: !_refreshing,
        child: AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 160),
          child: _refreshing
              ? overlay
              : const SizedBox.expand(key: ValueKey('refresh-content')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final hasCustomOverlay = widget.refreshingOverlayBuilder != null;
    final showBar =
        (!_refreshing && _pullDistance > 0.5) ||
        (_refreshing && !hasCustomOverlay);
    final progress = widget.triggerDistance > 0.0
        ? (_pullDistance / widget.triggerDistance).clamp(0.0, 1.0)
        : 0.0;

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ExcludeSemantics(excluding: _refreshing, child: widget.child),
          if (hasCustomOverlay) _buildRefreshingOverlay(colors, reduceMotion),
          if (showBar) _buildPullShimmerBar(colors, progress, reduceMotion),
        ],
      ),
    );
  }
}
