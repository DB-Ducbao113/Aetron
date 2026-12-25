import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticPressable extends StatefulWidget {
  const KineticPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.onHighlightChanged,
    this.pressedOpacity = 0.62,
    this.pressedScale = 0.96,
    this.haptic = false,
    this.minWidth = 0.0,
    this.minHeight = 0.0,
    this.padding,
    this.borderRadius,
    this.hoverColor,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHighlightChanged;
  final double pressedOpacity;
  final double pressedScale;
  final bool haptic;
  final double minWidth;
  final double minHeight;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? hoverColor;
  final HitTestBehavior behavior;

  @override
  State<KineticPressable> createState() => _KineticPressableState();
}

class _KineticPressableState extends State<KineticPressable> {
  static const Map<ShortcutActivator, Intent> _activateShortcuts = {
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _setPressed(bool value) {
    if (_pressed == value) {
      return;
    }
    setState(() => _pressed = value);
    widget.onHighlightChanged?.call(value);
  }

  void _handleHoverChanged(bool value) {
    if (_hovered != value) {
      setState(() => _hovered = value);
    }
  }

  void _handleFocusChanged(bool value) {
    if (_focused != value) {
      setState(() => _focused = value);
    }
  }

  void _invokeTap() {
    final handler = widget.onTap;
    if (handler == null) {
      return;
    }
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    handler();
  }

  @override
  void didUpdateWidget(covariant KineticPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _pressed) {
      _pressed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onHighlightChanged?.call(false);
        }
      });
    }
    if (!_enabled && _focused) {
      _focused = false;
    }
  }

  Duration _resolveDuration(bool reduceMotion) {
    if (reduceMotion) {
      return Duration.zero;
    }
    return Duration(milliseconds: _pressed ? 85 : 260);
  }

  Widget _wrapLayout(Widget child) {
    var content = child;
    if (widget.padding != null) {
      content = Padding(padding: widget.padding!, child: content);
    }
    if (widget.minWidth > 0 || widget.minHeight > 0) {
      content = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minWidth,
          minHeight: widget.minHeight,
        ),
        child: content,
      );
    }
    return content;
  }

  Widget _wrapHoverAndFocus(BuildContext context, Widget child) {
    if (!_enabled) {
      return child;
    }
    final radius =
        widget.borderRadius ?? BorderRadius.circular(KineticTokens.radiusSM);
    var content = child;
    if (_hovered && widget.hoverColor != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          color: widget.hoverColor,
          borderRadius: radius,
        ),
        child: content,
      );
    }
    if (_focused) {
      final colors = context.kinetic;
      final ringColor = colors.highContrast
          ? colors.borderControl
          : colors.primary;
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: ringColor, width: 2.0),
        ),
        child: content,
      );
    }
    return content;
  }

  Widget _wrapPressFeedback(
    Widget child,
    bool reduceMotion,
    Duration duration,
  ) {
    final activePress = _pressed && _enabled;
    var content = child;
    if (widget.pressedOpacity < 0.999) {
      content = AnimatedOpacity(
        opacity: activePress ? widget.pressedOpacity : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: content,
      );
    }
    if ((widget.pressedScale - 1.0).abs() > 0.001 && !reduceMotion) {
      content = AnimatedScale(
        scale: activePress ? widget.pressedScale : 1.0,
        duration: duration,
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: content,
      );
    }
    return content;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = _resolveDuration(reduceMotion);
    var content = _wrapLayout(widget.child);
    content = _wrapHoverAndFocus(context, content);
    content = _wrapPressFeedback(content, reduceMotion, duration);
    final actions = <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          _invokeTap();
          return null;
        },
      ),
    };
    return FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowHoverHighlight: _handleHoverChanged,
      onShowFocusHighlight: _handleFocusChanged,
      shortcuts: _activateShortcuts,
      actions: actions,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: widget.onTap == null ? null : _invokeTap,
        onLongPress: widget.onLongPress,
        child: content,
      ),
    );
  }
}
