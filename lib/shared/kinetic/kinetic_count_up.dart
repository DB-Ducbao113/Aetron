import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';

class KineticCountUp extends StatefulWidget {
  final num value;
  final int decimalPlaces;
  final TextStyle? style;
  final String? prefix;
  final String? suffix;
  final TextStyle? suffixStyle;
  final Duration duration;
  final Curve curve;
  final String Function(num current)? formatter;

  const KineticCountUp({
    super.key,
    required this.value,
    int? decimalPlaces,
    int? decimals,
    this.style,
    this.prefix,
    String? suffix,
    String? unit,
    this.suffixStyle,
    this.duration = KineticTokens.motionCounter,
    this.curve = KineticTokens.motionCounterCurve,
    this.formatter,
  }) : decimalPlaces = decimalPlaces ?? decimals ?? 0,
       suffix = suffix ?? unit;

  @override
  State<KineticCountUp> createState() => _KineticCountUpState();
}

class _KineticCountUpState extends State<KineticCountUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late CurvedAnimation _animation;
  num _fromValue = 0;
  num _toValue = 0;
  bool _motionStarted = false;
  bool _reduceMotion = false;

  bool get _isTestOrReduced => isFlutterTest || _reduceMotion;

  @override
  void initState() {
    super.initState();
    _toValue = widget.value;
    _fromValue = 0;
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _animation = CurvedAnimation(parent: _controller, curve: widget.curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = KineticTokens.reduceMotionOf(context);
    if (!_motionStarted) {
      _motionStarted = true;
      if (_isTestOrReduced) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
      return;
    }
    if (_isTestOrReduced && _controller.value < 1.0) {
      _fromValue = _toValue;
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant KineticCountUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previousValue = _currentValue;
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.curve != widget.curve) {
      _animation.dispose();
      _animation = CurvedAnimation(parent: _controller, curve: widget.curve);
    }
    if (oldWidget.value != widget.value) {
      if (_isTestOrReduced) {
        _fromValue = widget.value;
        _toValue = widget.value;
        _controller.value = 1.0;
      } else {
        _fromValue = previousValue;
        _toValue = widget.value;
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  num get _currentValue {
    if (_isTestOrReduced) {
      return _toValue;
    }
    return _fromValue + (_toValue - _fromValue) * _animation.value;
  }

  String _formatNumber(num val) {
    if (widget.formatter != null) {
      return widget.formatter!(val);
    }
    if (widget.decimalPlaces > 0) {
      return val.toStringAsFixed(widget.decimalPlaces);
    }
    return val.round().toString();
  }

  Widget _buildValueRow(
    String fullText,
    String suffix,
    TextStyle effectiveStyle,
  ) {
    final fallbackSuffixStyle = effectiveStyle.copyWith(
      fontSize: math.max(11.0, (effectiveStyle.fontSize ?? 14) * 0.45),
      fontWeight: FontWeight.w700,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(fullText, style: effectiveStyle),
        if (suffix.isNotEmpty) ...[
          const SizedBox(width: 3),
          Text(suffix, style: widget.suffixStyle ?? fallbackSuffixStyle),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final effectiveStyle = KineticTypography.tabular(
      widget.style ?? const TextStyle(),
      platform: platform,
    );
    final suffix = widget.suffix;
    final semanticSuffix = suffix != null && suffix.isNotEmpty
        ? ' $suffix'
        : '';
    final semanticValue =
        '${widget.prefix ?? ''}${_formatNumber(widget.value)}$semanticSuffix';

    return Semantics(
      label: semanticValue,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final fullText =
              '${widget.prefix ?? ''}${_formatNumber(_currentValue)}';
          if (suffix != null) {
            return _buildValueRow(fullText, suffix, effectiveStyle);
          }
          return Text(fullText, style: effectiveStyle);
        },
      ),
    );
  }
}
