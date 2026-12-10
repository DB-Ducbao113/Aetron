import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class AetronLogoAmbientGlow extends StatelessWidget {
  const AetronLogoAmbientGlow({
    super.key,
    required this.glowAnimation,
    required this.backgroundColor,
  });

  final Animation<double> glowAnimation;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: glowAnimation,
        builder: (context, _) {
          final g = globeClampFinite(glowAnimation.value, 0.0, 1.0);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.20, -0.30),
                radius: 1.25,
                colors: <Color>[
                  KineticColors.dark.accentFill.withValues(alpha: 0.24 * g),
                  KineticColors.dark.surface2.withValues(alpha: 0.42 * g),
                  backgroundColor,
                ],
                stops: const <double>[0.0, 0.48, 1.0],
              ),
            ),
          );
        },
      ),
    );
  }
}

class AetronLogoDrawStage extends StatelessWidget {
  const AetronLogoDrawStage({
    super.key,
    required this.controller,
    required this.strokeAnim,
    required this.fillAnim,
    required this.wordmarkAnim,
    required this.shimmerAnim,
    required this.availableWidth,
    required this.leftInset,
    required this.horizontalPadding,
    required this.markColor,
    required this.wordmarkColor,
    required this.tipColor,
    required this.layout,
  });

  final Animation<double> controller;
  final Animation<double> strokeAnim;
  final Animation<double> fillAnim;
  final Animation<double> wordmarkAnim;
  final Animation<double> shimmerAnim;
  final double availableWidth;
  final double leftInset;
  final double horizontalPadding;
  final Color markColor;
  final Color wordmarkColor;
  final Color tipColor;
  final KineticLayoutMetrics layout;

  Widget _buildMark(double markWidth, double markHeight) {
    return RepaintBoundary(
      child: SizedBox(
        key: const ValueKey('aetron-logo-draw-mark'),
        width: markWidth,
        height: markHeight,
        child: CustomPaint(
          size: Size(markWidth, markHeight),
          painter: AetronBrandMarkPainter(
            strokeProgress: strokeAnim.value,
            fillProgress: fillAnim.value,
            shimmerProgress: shimmerAnim.value,
            color: markColor,
            tipColor: tipColor,
          ),
        ),
      ),
    );
  }

  Widget _buildWordmark(double width, double height, double safeWordmark) {
    final slideOffset = (1.0 - safeWordmark) * 8.0;
    return RepaintBoundary(
      child: Transform.translate(
        offset: Offset(0.0, slideOffset),
        child: SizedBox(
          key: const ValueKey('aetron-logo-draw-wordmark'),
          width: width,
          height: height,
          child: CustomPaint(
            size: Size(width, height),
            painter: AetronWordmarkPainter(
              progress: safeWordmark,
              shimmerProgress: shimmerAnim.value,
              accentColor: markColor,
              color: wordmarkColor,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safePad = globeClampFinite(horizontalPadding, 0.0, 200.0);
    final useSplit = shouldUseAetronSplitLayout(layout);
    final bounds = useSplit
        ? resolveAetronSplitBounds(
            layout: layout,
            availableWidth: availableWidth,
            leftInset: leftInset,
          )
        : null;
    final rawBasis = bounds == null
        ? globeClampExtent(availableWidth, 0.0, 10000.0)
        : math.min(bounds.primaryWidth, bounds.secondaryWidth);
    final basisWidth = math.max(0.0, rawBasis - safePad * 2.0);
    final markWidth = math.min(basisWidth * 0.44, 176.0);
    final markHeight =
        markWidth * (AetronLogoPaths.markHeight / AetronLogoPaths.markWidth);
    final wordmarkWidth = math.min(basisWidth * 0.46, 184.0);
    final wordmarkHeight =
        wordmarkWidth *
        (AetronLogoPaths.wordmarkHeight / AetronLogoPaths.wordmarkWidth);
    final panePadding = EdgeInsets.symmetric(horizontal: safePad);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final safeWordmark = globeClampFinite(wordmarkAnim.value, 0.0, 1.0);
        final mark = _buildMark(markWidth, markHeight);
        final wordmark = _buildWordmark(
          wordmarkWidth,
          wordmarkHeight,
          safeWordmark,
        );
        if (bounds != null) {
          return Row(
            children: [
              SizedBox(
                width: bounds.primaryWidth,
                child: Padding(
                  padding: panePadding,
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: mark),
                  ),
                ),
              ),
              SizedBox(width: bounds.gap),
              SizedBox(
                width: bounds.secondaryWidth,
                child: Padding(
                  padding: panePadding,
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: wordmark),
                  ),
                ),
              ),
            ],
          );
        }
        return Center(
          child: Padding(
            padding: panePadding,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [mark, const SizedBox(height: 24.0), wordmark],
              ),
            ),
          ),
        );
      },
    );
  }
}
