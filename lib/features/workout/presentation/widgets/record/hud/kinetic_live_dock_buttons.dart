import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class RecordDockCircleButton extends StatelessWidget {
  const RecordDockCircleButton({
    super.key,
    required this.size,
    required this.semanticLabel,
    required this.backgroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.emphasis = false,
  });

  final double size;
  final String semanticLabel;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final Widget icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final circle = KineticPressable(
      onTap: onTap,
      pressedOpacity: 0.80,
      minWidth: size,
      minHeight: size,
      padding: const EdgeInsets.all(2.5),
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: KineticTouchFinish(
        radius: size / 2,
        enabled: enabled,
        emphasis: emphasis,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: backgroundColor,
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(child: icon),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: circle,
    );
  }
}

class RecordDockCapsuleButton extends StatefulWidget {
  const RecordDockCapsuleButton({
    super.key,
    required this.height,
    required this.label,
    required this.semanticLabel,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.leading,
    required this.onTap,
    this.withTouchFinish = false,
  });

  final double height;
  final String label;
  final String semanticLabel;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final double borderWidth;
  final Widget leading;
  final VoidCallback? onTap;
  final bool withTouchFinish;

  @override
  State<RecordDockCapsuleButton> createState() =>
      _RecordDockCapsuleButtonState();
}

class _RecordDockCapsuleButtonState extends State<RecordDockCapsuleButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionPress,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.96,
    ).animate(_scaleController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NativeLiquidGlass.reduceMotionOf(context) &&
        _scaleController.value != 0.0) {
      _scaleController.stop();
      _scaleController.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant RecordDockCapsuleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null && _scaleController.value != 0.0) {
      _scaleController.stop();
      _scaleController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _handleHighlight(bool pressed) {
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      return;
    }
    if (pressed) {
      _scaleController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 85),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springInteractive,
      _scaleController.value,
      0.0,
      0.0,
      snapToEnd: true,
    );
    _scaleController.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final surface = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : KineticTokens.animFast,
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: ShapeDecoration(
        color: widget.backgroundColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(
            color: widget.borderColor,
            width: widget.borderWidth,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          widget.leading,
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: KineticTypography.headlineSmall.copyWith(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: widget.foregroundColor,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final finished = widget.withTouchFinish
        ? KineticTouchFinish(
            radius: KineticTokens.radiusPill,
            enabled: enabled,
            child: surface,
          )
        : surface;
    final pressable = KineticPressable(
      onTap: widget.onTap,
      onHighlightChanged: _handleHighlight,
      pressedOpacity: 0.86,
      minHeight: widget.height,
      padding: const EdgeInsets.all(2.5),
      borderRadius: radius,
      child: finished,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: reduceMotion
            ? const AlwaysStoppedAnimation<double>(1.0)
            : _scaleAnimation,
        child: pressable,
      ),
    );
  }
}
