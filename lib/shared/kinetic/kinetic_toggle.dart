import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_thumb.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticToggle extends StatefulWidget {
  const KineticToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticsLabel,
    this.activeColor,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticsLabel;
  final Color? activeColor;

  @override
  State<KineticToggle> createState() => _KineticToggleState();
}

class _KineticToggleState extends State<KineticToggle> {
  static const double _trackWidth = 54.0;
  static const double _trackHeight = 30.0;
  static const double _hitWidth = 64.0;
  static const double _restingThumbWidth = 28.0;
  static const double _restingThumbHeight = 24.0;
  static const double _activeThumbWidth = 36.0;
  static const double _activeThumbHeight = 26.0;
  static const double _dragTravel = 24.0;

  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  bool _pressed = false;
  bool _focused = false;
  bool _showFocusRing = false;
  double? _dragProgress;

  bool get _enabled => widget.onChanged != null;
  bool get _interactive => _pressed || _dragProgress != null;

  @override
  void didUpdateWidget(covariant KineticToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _pressed = false;
      _focused = false;
      _showFocusRing = false;
      _dragProgress = null;
    }
  }

  void _toggle() {
    final handler = widget.onChanged;
    if (handler == null) {
      return;
    }
    HapticFeedback.selectionClick();
    handler(!widget.value);
  }

  void _setPressed(bool next) {
    if (_pressed != next) {
      setState(() => _pressed = next);
    }
  }

  void _handleDragStart(DragStartDetails details) {
    setState(() {
      _pressed = true;
      _dragProgress = widget.value ? 1.0 : 0.0;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final base = _dragProgress ?? (widget.value ? 1.0 : 0.0);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final rawDelta = (details.primaryDelta ?? 0.0) / _dragTravel;
    final signedDelta = isRtl ? -rawDelta : rawDelta;
    final next = (base + signedDelta).clamp(0.0, 1.0);
    final crossed = (base < 0.5 && next >= 0.5) || (base >= 0.5 && next < 0.5);
    if (crossed) {
      HapticFeedback.selectionClick();
    }
    if ((next - base).abs() >= 0.001) {
      setState(() => _dragProgress = next);
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    final progress = _dragProgress ?? (widget.value ? 1.0 : 0.0);
    final nextValue = progress >= 0.5;
    setState(() {
      _pressed = false;
      _dragProgress = null;
    });
    if (nextValue != widget.value) {
      widget.onChanged?.call(nextValue);
    }
  }

  void _handleDragCancel() {
    setState(() {
      _pressed = false;
      _dragProgress = null;
    });
  }

  Color _resolveActiveTrackColor(KineticColors colors) =>
      widget.activeColor ??
      (colors.isDark ? const Color(0xFF30D158) : const Color(0xFF34C759));

  Widget _wrapFocusRing(KineticColors colors, bool highContrast, Widget track) {
    if (!_showFocusRing || !_enabled) {
      return track;
    }
    final ringColor = highContrast ? colors.borderControl : colors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: Border.all(color: ringColor, width: 2.0),
      ),
      child: Padding(padding: const EdgeInsets.all(2.5), child: track),
    );
  }

  Widget _buildOnOffGlyph(KineticColors colors, bool on, bool highContrast) {
    final ringColor = highContrast ? colors.textPrimary : colors.textSecondary;
    return Align(
      alignment: on
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        margin: EdgeInsetsDirectional.only(
          start: on ? 8.5 : 0.0,
          end: on ? 0.0 : 5.5,
        ),
        width: on ? 1.5 : 9.0,
        height: on ? 10.0 : 9.0,
        decoration: BoxDecoration(
          shape: on ? BoxShape.rectangle : BoxShape.circle,
          color: on ? const Color(0xFFFFFFFF) : null,
          borderRadius: on ? BorderRadius.circular(0.75) : null,
          border: on ? null : Border.all(color: ringColor, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildTrack(
    KineticColors colors, {
    required bool highContrast,
    required bool opaqueOnly,
    required bool reduceMotion,
    required bool showOnOffLabels,
  }) {
    final progress = _dragProgress ?? (widget.value ? 1.0 : 0.0);
    final visualOn = progress >= 0.5;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final visualT = isRtl ? 1.0 - progress : progress;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 210);
    final thumbDuration = reduceMotion
        ? Duration.zero
        : Duration(milliseconds: _interactive ? 120 : 220);
    final trackColor = visualOn
        ? _resolveActiveTrackColor(colors)
        : resolveKineticControlTrackColor(colors);
    final alignment = Alignment.lerp(
      Alignment.centerLeft,
      Alignment.centerRight,
      visualT,
    )!;
    final thumb = KineticGlassThumb(
      width: _interactive ? _activeThumbWidth : _restingThumbWidth,
      height: _interactive ? _activeThumbHeight : _restingThumbHeight,
      lifted: _interactive,
      dark: colors.isDark,
      opaqueOnly: opaqueOnly,
      borderControl: colors.borderControl,
      duration: thumbDuration,
    );
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: _trackWidth,
      height: _trackHeight,
      padding: EdgeInsets.symmetric(horizontal: _interactive ? 2.0 : 3.0),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: highContrast
            ? Border.all(color: colors.borderControl, width: 1.5)
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showOnOffLabels) _buildOnOffGlyph(colors, visualOn, highContrast),
          AnimatedAlign(
            duration: _dragProgress != null ? Duration.zero : duration,
            curve: Curves.easeOutCubic,
            alignment: alignment,
            child: thumb,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final showOnOffLabels = NativeLiquidGlass.onOffSwitchLabelsOf(context);
    final actions = <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          _toggle();
          return null;
        },
      ),
    };
    final track = _wrapFocusRing(
      colors,
      highContrast,
      _buildTrack(
        colors,
        highContrast: highContrast,
        opaqueOnly: highContrast || reduceTransparency,
        reduceMotion: reduceMotion,
        showOnOffLabels: showOnOffLabels,
      ),
    );
    final control = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onFocusChange: (value) {
        if (_focused != value) {
          setState(() => _focused = value);
        }
      },
      onShowFocusHighlight: (value) {
        if (_showFocusRing != value) {
          setState(() => _showFocusRing = value);
        }
      },
      shortcuts: _shortcuts,
      actions: actions,
      child: Semantics(
        toggled: widget.value,
        enabled: _enabled,
        focusable: _enabled,
        focused: _focused,
        label: widget.semanticsLabel,
        excludeSemantics: true,
        onTap: _enabled ? _toggle : null,
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => _setPressed(true) : null,
          onTapUp: _enabled ? (_) => _setPressed(false) : null,
          onTapCancel: _enabled ? () => _setPressed(false) : null,
          onTap: _enabled ? _toggle : null,
          onHorizontalDragStart: _enabled ? _handleDragStart : null,
          onHorizontalDragUpdate: _enabled ? _handleDragUpdate : null,
          onHorizontalDragEnd: _enabled ? _handleDragEnd : null,
          onHorizontalDragCancel: _enabled ? _handleDragCancel : null,
          child: SizedBox(
            width: _hitWidth,
            height: KineticTokens.minTouchTarget,
            child: Center(child: track),
          ),
        ),
      ),
    );
    return _enabled ? control : Opacity(opacity: 0.45, child: control);
  }
}
