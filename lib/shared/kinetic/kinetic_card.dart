import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_surface_finish.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? topAccentColor;
  final Color? glowColor;
  final bool hasGlow;
  final double borderRadius;
  final String? semanticLabel;
  final Gradient? gradient;
  final bool useLiquidGlass;
  final bool allowChromeGlass;

  const KineticCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(KineticTokens.spaceMD),
    this.margin,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.topAccentColor,
    this.glowColor,
    this.hasGlow = false,
    this.borderRadius = KineticTokens.radiusLG,
    this.semanticLabel,
    this.gradient,
    this.useLiquidGlass = false,
    this.allowChromeGlass = false,
  });

  @override
  State<KineticCard> createState() => _KineticCardState();
}

class _KineticCardState extends State<KineticCard> {
  bool _pressed = false;

  BorderSide _resolveBorderSide(
    KineticColors colors,
    bool isLight,
    bool highContrast,
  ) {
    if (highContrast) {
      return BorderSide(
        color: widget.borderColor ?? colors.borderControl,
        width: 1.5,
      );
    }
    return BorderSide(
      color: widget.borderColor ?? colors.borderSubtle,
      width: 0.5,
    );
  }

  List<BoxShadow> _resolveShadows(
    KineticColors colors,
    bool isLight,
    bool isIOS,
  ) {
    if (!isIOS && widget.hasGlow) {
      return [
        BoxShadow(
          color: (widget.glowColor ?? colors.primary).withValues(alpha: 0.14),
          blurRadius: 18,
          spreadRadius: -2,
        ),
      ];
    }
    return isLight
        ? KineticTokens.shadowCardLight()
        : KineticTokens.shadowCardDark();
  }

  LinearGradient _defaultLegacyGradient(bool isLight) {
    if (isLight) {
      return const LinearGradient(
        begin: Alignment(-0.7, -1.0),
        end: Alignment(0.8, 1.0),
        colors: [Color(0x5CF6FBFF), Color(0x46F0F7FF), Color(0x37C6E0FA)],
      );
    }
    return const LinearGradient(
      begin: Alignment(-0.7, -1.0),
      end: Alignment(0.8, 1.0),
      colors: [Color(0x3D3A4A60), Color(0x2F263447), Color(0x371F2D40)],
    );
  }

  Widget _buildSurface(
    BuildContext context,
    KineticColors colors,
    bool isLight,
    bool isIOS,
    bool highContrast,
    List<BoxShadow>? shadows,
  ) {
    final allowGlass =
        widget.useLiquidGlass &&
        widget.allowChromeGlass &&
        KineticGlassSurface.canRenderGlass(context);
    if (allowGlass) {
      final legacyGradient = widget.gradient ?? _defaultLegacyGradient(isLight);
      final defaultBorder = Colors.white.withValues(
        alpha: isLight ? 0.88 : 0.18,
      );
      final glassBorder = widget.borderColor ?? defaultBorder;
      return KineticGlassSurface(
        borderRadius: widget.borderRadius,
        sigma: isLight ? 14.0 : 18.0,
        padding: widget.padding,
        backgroundColor: widget.backgroundColor,
        borderColor: glassBorder,
        gradient: legacyGradient,
        shadows: shadows,
        child: widget.child,
      );
    }

    final radius = BorderRadius.circular(widget.borderRadius);
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final bg = widget.backgroundColor ?? colors.glassInnerSurface(context);
    final effectiveBorder = insideGlass && widget.borderColor == null
        ? BorderSide(
            color: colors.glassInnerBorder(context),
            width: highContrast ? 1.5 : 0.5,
          )
        : _resolveBorderSide(colors, isLight, highContrast);
    return Container(
      padding: widget.padding,
      decoration: ShapeDecoration(
        color: widget.gradient == null ? bg : null,
        gradient: widget.gradient,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: effectiveBorder,
        ),
        shadows: insideGlass ? null : shadows,
      ),
      child: widget.child,
    );
  }

  Widget _wrapTopAccent(Widget content, List<BoxShadow> shadows) {
    final accent = widget.topAccentColor;
    if (accent == null) {
      return content;
    }
    final radius = BorderRadius.circular(widget.borderRadius);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: radius),
        shadows: shadows,
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: Stack(
          children: [
            content,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 3,
              child: ColoredBox(color: accent),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wrapTap(Widget content, KineticColors colors, bool isIOS) {
    final onTap = widget.onTap;
    if (onTap == null) {
      return content;
    }
    return KineticPressable(
      onTap: onTap,
      onHighlightChanged: isIOS
          ? (value) => setState(() => _pressed = value)
          : null,
      pressedOpacity: isIOS ? 0.96 : 0.90,
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final isInteractive = widget.onTap != null;

    final shadows = _resolveShadows(colors, isLight, isIOS);
    final hasAccent = widget.topAccentColor != null;
    var content = _buildSurface(
      context,
      colors,
      isLight,
      isIOS,
      highContrast,
      hasAccent ? null : shadows,
    );
    content = _wrapTopAccent(content, shadows);
    content = KineticSurfaceFinish(
      radius: widget.borderRadius,
      pressed: _pressed && isInteractive,
      contentSurface: true,
      scaleOnPress: isInteractive,
      child: content,
    );
    content = _wrapTap(content, colors, isIOS);

    if (widget.margin != null) {
      content = Padding(padding: widget.margin!, child: content);
    }

    final label = widget.semanticLabel;
    if (label != null) {
      content = MergeSemantics(
        child: Semantics(label: label, button: isInteractive, child: content),
      );
    }

    return content;
  }
}
