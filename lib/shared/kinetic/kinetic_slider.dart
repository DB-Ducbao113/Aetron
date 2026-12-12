import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_slider_track_painter.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class _StepTrackIntent extends Intent {
  const _StepTrackIntent(this.direction);

  final int direction;
}

class KineticSlider extends StatefulWidget {
  const KineticSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.neutralValue,
    this.semanticsLabel,
    this.semanticFormatter,
    this.activeColor,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final double? neutralValue;
  final String? semanticsLabel;
  final String Function(double)? semanticFormatter;
  final Color? activeColor;

  @override
  State<KineticSlider> createState() => _KineticSliderState();
}

class _KineticSliderState extends State<KineticSlider> {
  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.arrowLeft): _StepTrackIntent(-1),
    SingleActivator(LogicalKeyboardKey.arrowRight): _StepTrackIntent(1),
  };

  bool _pressed = false;
  bool _dragging = false;
  bool _focused = false;
  bool _showFocusRing = false;
  int? _lastDivision;
  double? _lastEmitted;

  bool get _hasRange => widget.max > widget.min;
  bool get _enabled => widget.onChanged != null && _hasRange;
  bool get _lifted => _pressed || _dragging;

  int? get _validDivisions {
    final count = widget.divisions;
    return count != null && count > 0 ? count : null;
  }

  double get _stepFraction =>
      _validDivisions != null ? 1.0 / _validDivisions! : 0.05;

  @override
  void didUpdateWidget(covariant KineticSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _pressed = false;
      _dragging = false;
      _focused = false;
      _showFocusRing = false;
      _lastDivision = null;
      _lastEmitted = null;
    }
  }

  double _normalize(double raw) {
    if (!_hasRange || !raw.isFinite) {
      return 0.0;
    }
    return ((raw - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);
  }

  double _quantize(double fraction) {
    final clamped = fraction.clamp(0.0, 1.0);
    final count = _validDivisions;
    return count == null ? clamped : (clamped * count).round() / count;
  }

  double _denormalize(double fraction) =>
      widget.min + fraction * (widget.max - widget.min);

  double _fractionForX(double localX, double width) {
    final usable = width - kineticSliderTrackInset * 2.0;
    if (usable <= 0.0) {
      return 0.0;
    }
    final raw = ((localX - kineticSliderTrackInset) / usable).clamp(0.0, 1.0);
    return Directionality.of(context) == TextDirection.rtl ? 1.0 - raw : raw;
  }

  void _emit(double rawFraction, {bool commitEnd = false}) {
    if (!_enabled) {
      return;
    }
    final quantized = _quantize(rawFraction);
    final count = _validDivisions;
    if (count != null) {
      final step = (quantized * count).round();
      if (_lastDivision != null && _lastDivision != step) {
        HapticFeedback.selectionClick();
      }
      _lastDivision = step;
    }
    final nextValue = _denormalize(quantized);
    final baseline = _lastEmitted ?? widget.value;
    _lastEmitted = nextValue;
    if ((nextValue - baseline).abs() > 1e-9) {
      widget.onChanged?.call(nextValue);
    }
    if (commitEnd) {
      _lastDivision = null;
      _lastEmitted = null;
      widget.onChangeEnd?.call(nextValue);
    }
  }

  void _handleTapUp(double localX, double width) {
    setState(() => _pressed = false);
    _emit(_fractionForX(localX, width), commitEnd: true);
  }

  void _handleDragStart(double localX, double width) {
    setState(() {
      _pressed = false;
      _dragging = true;
    });
    _emit(_fractionForX(localX, width));
  }

  void _finishDrag() {
    if (!_dragging) {
      return;
    }
    final finalValue = _lastEmitted ?? widget.value;
    setState(() => _dragging = false);
    _lastDivision = null;
    _lastEmitted = null;
    widget.onChangeEnd?.call(finalValue);
  }

  void _stepBy(int direction) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final signed = isRtl ? -direction : direction;
    _emit(_normalize(widget.value) + signed * _stepFraction, commitEnd: true);
  }

  double? _resolveVisualNeutral(bool isRtl) {
    final neutral = widget.neutralValue;
    if (neutral == null || !_hasRange) {
      return null;
    }
    final normalized = _normalize(neutral);
    return isRtl ? 1.0 - normalized : normalized;
  }

  Widget _buildInteractiveTrack(KineticColors colors, double width) {
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final progress = _quantize(_normalize(widget.value));
    final duration = reduceMotion
        ? Duration.zero
        : Duration(milliseconds: _lifted ? 110 : 210);
    final surface = buildKineticSliderSurface(
      colors: colors,
      width: width,
      visualT: isRtl ? 1.0 - progress : progress,
      visualNeutral: _resolveVisualNeutral(isRtl),
      isRtl: isRtl,
      divisions: _validDivisions,
      activeColor: widget.activeColor,
      lifted: _lifted,
      highContrast: highContrast,
      opaqueOnly: highContrast || reduceTransparency,
      showFocusRing: _showFocusRing && _enabled,
      duration: duration,
    );
    return GestureDetector(
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: _enabled ? (d) => _handleTapUp(d.localPosition.dx, width) : null,
      onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
      onHorizontalDragStart: _enabled
          ? (d) => _handleDragStart(d.localPosition.dx, width)
          : null,
      onHorizontalDragUpdate: _enabled
          ? (d) => _emit(_fractionForX(d.localPosition.dx, width))
          : null,
      onHorizontalDragEnd: _enabled ? (_) => _finishDrag() : null,
      onHorizontalDragCancel: _enabled ? _finishDrag : null,
      child: surface,
    );
  }

  String _format(double value) =>
      widget.semanticFormatter?.call(value) ??
      '${(_normalize(value) * 100.0).round()}%';

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentT = _normalize(widget.value);
    final step = _stepFraction;
    final actions = <Type, Action<Intent>>{
      _StepTrackIntent: CallbackAction<_StepTrackIntent>(
        onInvoke: (intent) {
          _stepBy(intent.direction);
          return null;
        },
      ),
    };
    final control = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled
          ? SystemMouseCursors.grab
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
        slider: true,
        enabled: _enabled,
        focusable: _enabled,
        focused: _focused,
        label: widget.semanticsLabel,
        value: _format(widget.value),
        increasedValue: _format(
          _denormalize((currentT + step).clamp(0.0, 1.0)),
        ),
        decreasedValue: _format(
          _denormalize((currentT - step).clamp(0.0, 1.0)),
        ),
        onIncrease: _enabled
            ? () => _emit(currentT + step, commitEnd: true)
            : null,
        onDecrease: _enabled
            ? () => _emit(currentT - step, commitEnd: true)
            : null,
        child: SizedBox(
          height: KineticTokens.minTouchTarget,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (_, constraints) {
              final width = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 200.0;
              return _buildInteractiveTrack(colors, width);
            },
          ),
        ),
      ),
    );
    return _enabled ? control : Opacity(opacity: 0.45, child: control);
  }
}
