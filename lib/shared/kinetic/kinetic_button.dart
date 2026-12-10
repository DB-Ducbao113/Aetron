import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/blade_icon_symbols.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_content.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_surface_finish.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

export 'kinetic_button_style.dart' show KineticButtonVariant;

class KineticButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final KineticButtonVariant variant;
  final bool isLoading;
  final bool isFullWidth;
  final double height;
  final String? semanticLabel;
  final bool preferNativeGlass;

  const KineticButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = KineticButtonVariant.primary,
    this.isLoading = false,
    this.isFullWidth = true,
    this.height = KineticTokens.buttonHeight,
    this.semanticLabel,
    this.preferNativeGlass = true,
  });

  @override
  State<KineticButton> createState() => _KineticButtonState();
}

class _KineticButtonState extends State<KineticButton>
    with SingleTickerProviderStateMixin {
  static final Animatable<double> _androidScaleTween = Tween<double>(
    begin: 1.0,
    end: 0.97,
  ).chain(CurveTween(curve: KineticTokens.motionPressCurve));

  static final Animatable<double> _iosScaleTween = Tween<double>(
    begin: 1.0,
    end: 0.97,
  );

  late final AnimationController _pressController;
  late final Animation<double> _scale;
  late final Animation<double> _iosScale;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionPress,
    );
    _scale = _pressController.drive(_androidScaleTween);
    _iosScale = _pressController.drive(_iosScaleTween);
  }

  @override
  void didUpdateWidget(covariant KineticButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null || widget.isLoading) {
      if (_pressed) {
        _pressed = false;
      }
      if (_pressController.isAnimating || _pressController.value != 0.0) {
        _pressController.stop();
        _pressController.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _handleHighlightChanged(bool highlighted) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    if (isIOS && _pressed != highlighted) {
      setState(() => _pressed = highlighted);
    }
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      return;
    }
    if (isIOS) {
      _animateIosPress(highlighted);
      return;
    }
    if (highlighted) {
      _pressController.forward();
    } else {
      _pressController.reverse();
    }
  }

  void _animateIosPress(bool highlighted) {
    if (highlighted) {
      _pressController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springInteractive,
      _pressController.value,
      0.0,
      0.0,
      snapToEnd: true,
    );
    _pressController.animateWith(simulation);
  }

  void _handleTap() {
    if (widget.onPressed == null || widget.isLoading) {
      return;
    }
    if (widget.variant == KineticButtonVariant.danger) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    widget.onPressed?.call();
  }

  bool _shouldUseNativeGlass(BuildContext context, String? nativeSymbol) =>
      widget.preferNativeGlass &&
      NativeLiquidGlass.enabledOf(context) &&
      !GlassSurfaceScope.isInsideGlass(context) &&
      widget.isFullWidth &&
      widget.variant != KineticButtonVariant.ghost &&
      widget.variant != KineticButtonVariant.tinted &&
      !widget.isLoading &&
      (widget.icon == null || nativeSymbol != null);

  Widget _buildNativeControl(
    BuildContext context,
    KineticColors colors,
    String? nativeSymbol,
    bool isDisabled,
  ) => buildKineticNativeActionButton(
    context: context,
    colors: colors,
    variant: widget.variant,
    height: widget.height,
    label: widget.label,
    semanticLabel: widget.semanticLabel,
    nativeSymbol: nativeSymbol,
    isDisabled: isDisabled,
    onPressed: widget.onPressed,
  );

  Widget _wrapShadowAndBlur({
    required Widget surface,
    required KineticButtonStyleSpec spec,
    required bool canBlur,
  }) {
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    final body = canBlur
        ? ClipRRect(
            borderRadius: pillRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurPill,
                sigmaY: KineticTokens.blurPill,
              ),
              child: surface,
            ),
          )
        : surface;
    if (spec.shadows == null) {
      return body;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: pillRadius,
        boxShadow: spec.shadows,
      ),
      child: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isDisabled = widget.onPressed == null || widget.isLoading;
    final nativeSymbol = iosSymbolForIconData(widget.icon);
    if (_shouldUseNativeGlass(context, nativeSymbol)) {
      return _buildNativeControl(context, colors, nativeSymbol, isDisabled);
    }

    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final canBlur =
        !isDisabled &&
        widget.variant != KineticButtonVariant.ghost &&
        widget.variant != KineticButtonVariant.tinted &&
        KineticGlassSurface.canRenderGlass(context);
    final spec = KineticButtonStyleSpec.resolve(
      variant: widget.variant,
      colors: colors,
      isDisabled: isDisabled,
      isIOS: isIOS,
      canBlur: canBlur,
      insideGlass: insideGlass && !reduceTransparency && !highContrast,
      highContrast: highContrast,
    );
    final minHeight = math.max(widget.height, KineticTokens.minTouchTarget);
    final surface = buildKineticButtonSurface(
      spec: spec,
      minHeight: minHeight,
      isDisabled: isDisabled,
      isIOS: isIOS,
      onTap: _handleTap,
      onHighlightChanged: _handleHighlightChanged,
      content: buildKineticButtonLabelRow(
        label: widget.label,
        isLoading: widget.isLoading,
        isFullWidth: widget.isFullWidth,
        isIOS: isIOS,
        icon: widget.icon,
        fgColor: spec.fgColor,
      ),
    );
    final shadowed = _wrapShadowAndBlur(
      surface: surface,
      spec: spec,
      canBlur: canBlur,
    );
    final finishEnabled =
        !isDisabled &&
        widget.variant != KineticButtonVariant.ghost &&
        widget.variant != KineticButtonVariant.tinted;
    final suppressGlassRim =
        insideGlass &&
        (widget.variant == KineticButtonVariant.danger ||
            widget.variant == KineticButtonVariant.secondary);
    final finished = finishEnabled
        ? KineticSurfaceFinish(
            radius: KineticTokens.radiusPill,
            emphasis: widget.variant == KineticButtonVariant.primary,
            pressed: _pressed,
            contentSurface: suppressGlassRim,
            scaleOnPress: false,
            child: shadowed,
          )
        : shadowed;
    final scaleAnimation = reduceMotion
        ? const AlwaysStoppedAnimation<double>(1.0)
        : (isIOS ? _iosScale : _scale);

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      onTap: isDisabled ? null : _handleTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minHeight,
          minWidth: widget.isFullWidth
              ? double.infinity
              : KineticTokens.minTouchTarget,
        ),
        child: ScaleTransition(scale: scaleAnimation, child: finished),
      ),
    );
  }
}
