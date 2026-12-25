import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class ProfileCreaseAwareSplit extends StatelessWidget {
  const ProfileCreaseAwareSplit({
    super.key,
    required this.horizontalPadding,
    required this.primary,
    required this.secondary,
  });

  final double horizontalPadding;
  final Widget primary;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    final metrics = KineticAdaptiveLayout.of(context);
    final rightInset =
        MediaQuery.viewPaddingOf(context).right + horizontalPadding;
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    final compactChild = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        primary,
        const SizedBox(height: KineticTokens.spaceLG),
        secondary,
      ],
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        final available = math.max(0.0, constraints.maxWidth);
        final leftOffset = math.max(
          0.0,
          metrics.size.width - available - rightInset,
        );
        if (metrics.isSplitHorizontal && honorCrease && leftOffset > 1.0) {
          final gap = math.min(metrics.creaseGap, available);
          final maxLeft = math.max(0.0, available - gap);
          final leftWidth = (metrics.primaryPaneExtent - leftOffset).clamp(
            0.0,
            maxLeft,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: leftWidth, child: primary),
              SizedBox(width: gap),
              Expanded(child: secondary),
            ],
          );
        }
        return KineticAdaptiveSplitPane(
          spacing: KineticTokens.spaceLG,
          primary: primary,
          secondary: secondary,
          compactChild: compactChild,
        );
      },
    );
  }
}

class ProfileScrollHeaderFrame extends StatelessWidget {
  const ProfileScrollHeaderFrame({
    super.key,
    required this.scrolled,
    required this.horizontalPadding,
    required this.child,
  });

  final bool scrolled;
  final double horizontalPadding;
  final Widget child;

  Widget _buildBackdrop(
    KineticColors colors, {
    required bool useOpaque,
    required bool useNativeScrim,
    required bool highContrast,
  }) {
    if (useNativeScrim && !useOpaque) {
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.background.withValues(alpha: 0.84),
                  colors.background.withValues(alpha: 0.68),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: KineticHairline(thickness: highContrast ? 1.0 : 0.5),
          ),
        ],
      );
    }
    final fill = colors.isDark
        ? const Color(
            0xFF1C1C1E,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0xCC / 255.0))
        : const Color(
            0xFFF2F2F7,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0xD8 / 255.0));
    final layer = ColoredBox(color: useOpaque ? colors.surface1 : fill);
    final surface = useOpaque
        ? layer
        : ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: layer,
            ),
          );
    return Stack(
      fit: StackFit.expand,
      children: [
        surface,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: KineticHairline(thickness: highContrast ? 1.0 : 0.5),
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
    final hasBlurBackdrop = scrolled && !useOpaque && !useNativeScrim;
    final allowNativeChildGlass =
        !hasBlurBackdrop &&
        (NativeLiquidGlassScope.maybeEnabledOf(context) ?? true);
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.animFast;

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                fit: StackFit.expand,
                children: [...previousChildren, ?currentChild],
              ),
              child: scrolled
                  ? KeyedSubtree(
                      key: const ValueKey<bool>(true),
                      child: _buildBackdrop(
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
        NativeLiquidGlassScope(
          enabled: allowNativeChildGlass,
          child: GlassSurfaceScope(
            insideGlass:
                hasBlurBackdrop || GlassSurfaceScope.isInsideGlass(context),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  10,
                  horizontalPadding,
                  10,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
