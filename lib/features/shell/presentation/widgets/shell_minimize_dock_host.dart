import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class ShellMinimizeDockHost extends StatefulWidget {
  const ShellMinimizeDockHost({
    super.key,
    required this.backgroundColor,
    required this.useSidebar,
    required this.currentIndex,
    required this.body,
    required this.onChanged,
    required this.onNativeChanged,
  });

  final Color backgroundColor;
  final bool useSidebar;
  final int currentIndex;
  final Widget body;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onNativeChanged;

  @override
  State<ShellMinimizeDockHost> createState() => _ShellMinimizeDockHostState();
}

class _ShellMinimizeDockHostState extends State<ShellMinimizeDockHost> {
  static const double _collapseThreshold = 26.0;
  static const double _expandThreshold = 14.0;
  bool _minimized = false;
  double _accumulatedDelta = 0.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!NativeLiquidGlass.enabledOf(context)) {
      _minimized = false;
      _accumulatedDelta = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant ShellMinimizeDockHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex ||
        widget.useSidebar ||
        widget.currentIndex == activityTabIndex) {
      _minimized = false;
      _accumulatedDelta = 0.0;
    }
  }

  void _setMinimized(bool value) {
    _accumulatedDelta = 0.0;
    if (_minimized != value) {
      setState(() => _minimized = value);
    }
  }

  void _resetExpanded() {
    _setMinimized(false);
  }

  bool _shouldTrackScroll(ScrollNotification notification) {
    if (widget.useSidebar || widget.currentIndex == activityTabIndex) {
      return false;
    }
    if (!NativeLiquidGlass.enabledOf(context)) {
      return false;
    }
    if (notification.depth != 0 || notification.metrics.outOfRange) {
      return false;
    }
    return notification.metrics.axis == Axis.vertical;
  }

  void _applyScrollDelta(double delta, ScrollMetrics metrics) {
    if (delta.abs() < 0.5) {
      return;
    }
    final atBottom = metrics.pixels >= metrics.maxScrollExtent - 4.0;
    if (atBottom && delta > 0) {
      return;
    }
    final reversed =
        (delta > 0 && _accumulatedDelta < 0) ||
        (delta < 0 && _accumulatedDelta > 0);
    if (reversed) {
      _accumulatedDelta = 0.0;
    }
    _accumulatedDelta += delta;
    if (!_minimized && _accumulatedDelta >= _collapseThreshold) {
      _setMinimized(true);
    } else if (_minimized && _accumulatedDelta <= -_expandThreshold) {
      _setMinimized(false);
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    if (!_shouldTrackScroll(notification)) {
      return false;
    }
    if (notification.metrics.pixels <= 12.0) {
      _resetExpanded();
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta;
      if (delta != null) {
        _applyScrollDelta(delta, notification.metrics);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.backgroundColor,
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScroll,
        child: widget.body,
      ),
      bottomNavigationBar: widget.useSidebar
          ? null
          : AetronBottomBar(
              currentIndex: widget.currentIndex,
              minimized: _minimized,
              onExpand: _resetExpanded,
              onChanged: widget.onChanged,
              onNativeChanged: widget.onNativeChanged,
            ),
    );
  }
}
