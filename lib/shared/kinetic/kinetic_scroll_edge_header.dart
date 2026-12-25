import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_centered_header_row.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_hairline.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticScrollEdgeHeader extends StatelessWidget {
  // Leave the transition unkeyed so AnimatedSwitcher assigns each outgoing
  // entry its own key when scroll direction changes before a fade completes.
  static Widget _fadeBackdrop(Widget child, Animation<double> animation) =>
      FadeTransition(opacity: animation, child: child);

  const KineticScrollEdgeHeader({
    super.key,
    required this.title,
    this.scrolled = false,
    this.leading,
    this.trailing,
    this.eyebrow,
    this.bottom,
    this.padding,
    this.centerTitle,
    this.blurSigma = 22.0,
    this.softEdge = false,
    this.largeTitle = false,
  });

  final String title;
  final bool scrolled;
  final Widget? leading;
  final Widget? trailing;
  final String? eyebrow;
  final Widget? bottom;
  final EdgeInsetsGeometry? padding;
  final bool? centerTitle;
  final double blurSigma;
  final bool softEdge;
  final bool largeTitle;

  Widget _buildTitleBlock(
    KineticColors colors, {
    required bool centered,
    required Duration duration,
  }) {
    final alignment = centered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final textAlign = centered ? TextAlign.center : TextAlign.start;
    final eyebrowText = eyebrow;
    final titleStyle = largeTitle && !scrolled && !centered
        ? KineticTypography.tabTitle.copyWith(color: colors.textPrimary)
        : KineticTypography.headlineMedium.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.25,
          );
    return Semantics(
      header: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignment,
        children: [
          if (eyebrowText != null && eyebrowText.isNotEmpty) ...[
            Text(
              eyebrowText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: KineticTypography.pageEyebrow.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: scrolled ? colors.textMutedOnGlass : colors.textMuted,
              ),
            ),
            const SizedBox(height: 2.0),
          ],
          AnimatedDefaultTextStyle(
            duration: duration,
            curve: Curves.easeOutCubic,
            style: titleStyle,
            child: largeTitle
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: centered
                        ? Alignment.center
                        : AlignmentDirectional.centerStart,
                    child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      textAlign: textAlign,
                    ),
                  )
                : Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: textAlign,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredRow(Widget titleBlock) {
    final eyebrowText = eyebrow;
    return KineticCenteredHeaderRow(
      title: titleBlock,
      leading: leading,
      trailing: trailing,
      hasEyebrow: eyebrowText != null && eyebrowText.isNotEmpty,
    );
  }

  Widget _buildChromeRow(
    KineticColors colors, {
    required bool centered,
    required Duration duration,
  }) {
    final titleBlock = _buildTitleBlock(
      colors,
      centered: centered,
      duration: duration,
    );
    if (centered) {
      return _buildCenteredRow(titleBlock);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8.0)],
          Expanded(child: titleBlock),
          if (trailing != null) ...[const SizedBox(width: 8.0), trailing!],
        ],
      ),
    );
  }

  Widget _buildScrolledBackdrop(
    KineticColors colors, {
    required bool useOpaque,
    required bool useNativeScrim,
    required bool highContrast,
  }) {
    if (useNativeScrim && !useOpaque) {
      final topAlpha = softEdge ? 0.86 : 0.82;
      final bottomAlpha = softEdge ? 0.0 : 0.68;
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.background.withValues(alpha: topAlpha),
                  colors.background.withValues(alpha: bottomAlpha),
                ],
              ),
            ),
          ),
          if (!softEdge || highContrast)
            Positioned(
              left: 0.0,
              right: 0.0,
              bottom: 0.0,
              child: KineticHairline(thickness: highContrast ? 1.2 : 0.5),
            ),
        ],
      );
    }
    final translucentFill = colors.isDark
        ? const Color(0x661C1C1E)
        : const Color(0x6CF2F2F7);
    final layer = softEdge && !useOpaque
        ? DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [translucentFill, translucentFill.withValues(alpha: 0)],
              ),
            ),
          )
        : ColoredBox(color: useOpaque ? colors.surface1 : translucentFill);
    final surface = useOpaque
        ? layer
        : ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: layer,
            ),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        surface,
        if (!softEdge || highContrast)
          Positioned(
            left: 0.0,
            right: 0.0,
            bottom: 0.0,
            child: KineticHairline(thickness: highContrast ? 1.2 : 0.5),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final useNativeScrim = NativeLiquidGlass.enabledOf(context);
    final canGlass = KineticGlassSurface.canRenderGlass(context);
    final useOpaque =
        highContrast || reduceTransparency || (!canGlass && !useNativeScrim);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.animNormal;
    final resolvedPadding =
        padding ?? const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0);
    final resolvedCenter = centerTitle ?? (leading != null);
    final content = SafeArea(
      bottom: false,
      child: Padding(
        padding: resolvedPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildChromeRow(
              colors,
              centered: resolvedCenter,
              duration: duration,
            ),
            if (bottom != null) ...[const SizedBox(height: 8.0), bottom!],
          ],
        ),
      ),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: duration,
              transitionBuilder: _fadeBackdrop,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                fit: StackFit.expand,
                children: [...previousChildren, ?currentChild],
              ),
              child: scrolled
                  ? KeyedSubtree(
                      key: const ValueKey<bool>(true),
                      child: _buildScrolledBackdrop(
                        colors,
                        useOpaque: useOpaque,
                        useNativeScrim: useNativeScrim,
                        highContrast: highContrast,
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey<bool>(false)),
            ),
          ),
        ),
        GlassSurfaceScope(
          insideGlass:
              (!useNativeScrim && scrolled && !useOpaque) ||
              GlassSurfaceScope.isInsideGlass(context),
          child: content,
        ),
      ],
    );
  }
}
