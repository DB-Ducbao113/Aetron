import 'dart:async';

import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

const Duration _kSlowRepeatInterval = Duration(milliseconds: 140);
const Duration _kMediumRepeatInterval = Duration(milliseconds: 75);
const Duration _kFastRepeatInterval = Duration(milliseconds: 40);
const int _kSlowRepeatTickLimit = 5;
const int _kMediumRepeatTickLimit = 14;

class GoalStepperButton extends StatefulWidget {
  const GoalStepperButton({
    super.key,
    required this.isIncrement,
    required this.accentColor,
    required this.enabled,
    required this.semanticLabel,
    required this.onStep,
  });

  final bool isIncrement;
  final Color accentColor;
  final bool enabled;
  final String semanticLabel;
  final VoidCallback onStep;

  @override
  State<GoalStepperButton> createState() => _GoalStepperButtonState();
}

class _GoalStepperButtonState extends State<GoalStepperButton> {
  Timer? _repeatTimer;
  int _repeatTicks = 0;
  bool _isPressed = false;
  bool _isLongPressing = false;

  Duration _intervalForTick(int tickCount) {
    if (tickCount < _kSlowRepeatTickLimit) {
      return _kSlowRepeatInterval;
    }
    if (tickCount < _kMediumRepeatTickLimit) {
      return _kMediumRepeatInterval;
    }
    return _kFastRepeatInterval;
  }

  void _cancelTimer() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
    _repeatTicks = 0;
  }

  void _stopRepeat() {
    _cancelTimer();
    if (_isLongPressing && mounted) {
      setState(() => _isLongPressing = false);
      return;
    }
    _isLongPressing = false;
  }

  void _scheduleNextTick() {
    _repeatTimer = Timer(_intervalForTick(_repeatTicks), _handleRepeatTick);
  }

  void _handleHighlightChanged(bool pressed) {
    if (_isPressed != pressed && mounted) {
      setState(() => _isPressed = pressed);
    }
  }

  void _handleRepeatTick() {
    if (!mounted || !widget.enabled) {
      _stopRepeat();
      return;
    }
    _repeatTicks += 1;
    widget.onStep();
    if (!mounted || !widget.enabled) {
      _stopRepeat();
      return;
    }
    _scheduleNextTick();
  }

  void _startRepeat(LongPressStartDetails _) {
    if (!widget.enabled) {
      return;
    }
    _cancelTimer();
    if (!_isLongPressing) {
      setState(() => _isLongPressing = true);
    }
    widget.onStep();
    if (!mounted || !widget.enabled) {
      _stopRepeat();
      return;
    }
    _scheduleNextTick();
  }

  @override
  void didUpdateWidget(covariant GoalStepperButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _cancelTimer();
      _isPressed = false;
      _isLongPressing = false;
    }
  }

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }

  Widget _buildGlyph(BuildContext context, Color color) {
    if (widget.isIncrement) {
      return BladeIcon(BladeIconName.plus, size: 20, color: color);
    }
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return ExcludeSemantics(
        child: NativeSfSymbol(
          symbol: 'minus',
          size: 20,
          color: color,
          fallback: Icon(CupertinoIcons.minus, size: 20, color: color),
        ),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 20,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1.5),
            ),
            child: const SizedBox(width: 12.5, height: 2.0),
          ),
        ),
      ),
    );
  }

  Color _resolveFillColor(KineticColors colors) {
    if (!widget.enabled) {
      return colors.surface2.withValues(alpha: 0.4);
    }
    return colors.surface2;
  }

  Color _resolveGlyphColor(KineticColors colors) {
    if (!widget.enabled) {
      return colors.textMuted.withValues(alpha: 0.42);
    }
    return widget.accentColor;
  }

  Border _resolveBorder(KineticColors colors, {required bool highContrast}) {
    if (!highContrast) {
      return Border.all(color: colors.borderSubtle, width: 0.5);
    }
    final borderColor = widget.enabled
        ? colors.borderControl
        : colors.borderSubtle;
    return Border.all(color: borderColor, width: 1.5);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isGoalHighContrast(context, colors);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionPress;
    final activePress = widget.enabled && (_isPressed || _isLongPressing);
    final pressDuration = reduceMotion
        ? Duration.zero
        : Duration(milliseconds: activePress ? 85 : 220);
    final stepHandler = widget.enabled ? widget.onStep : null;
    Widget buttonFace = AnimatedContainer(
      duration: duration,
      width: KineticTokens.minTouchTarget,
      height: KineticTokens.minTouchTarget,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _resolveFillColor(colors),
        border: _resolveBorder(colors, highContrast: highContrast),
      ),
      child: Center(child: _buildGlyph(context, _resolveGlyphColor(colors))),
    );
    buttonFace = AnimatedOpacity(
      opacity: activePress ? 0.72 : 1.0,
      duration: pressDuration,
      curve: Curves.easeOutCubic,
      child: buttonFace,
    );
    if (!reduceMotion) {
      buttonFace = AnimatedScale(
        scale: activePress ? 0.94 : 1.0,
        duration: pressDuration,
        curve: activePress ? Curves.easeOutCubic : Curves.easeOutBack,
        child: buttonFace,
      );
    }

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: stepHandler,
      child: GestureDetector(
        onLongPressStart: widget.enabled ? _startRepeat : null,
        onLongPressUp: _stopRepeat,
        onLongPressEnd: (_) => _stopRepeat(),
        onLongPressCancel: _stopRepeat,
        child: KineticPressable(
          onTap: stepHandler,
          onHighlightChanged: widget.enabled ? _handleHighlightChanged : null,
          pressedOpacity: 1.0,
          pressedScale: 1.0,
          minWidth: KineticTokens.minTouchTarget,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: buttonFace,
        ),
      ),
    );
  }
}
