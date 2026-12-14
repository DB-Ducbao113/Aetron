import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

const LinearGradient _darkProgressGradient = LinearGradient(
  colors: <Color>[Color(0xFF398BF6), Color(0xFF71B6FC), Color(0xFFACE9F7)],
  stops: <double>[0.0, 0.56, 1.0],
);

const LinearGradient _lightProgressGradient = LinearGradient(
  colors: <Color>[Color(0xFF0E58BE), Color(0xFF1A6AC4), Color(0xFF1F6FD0)],
  stops: <double>[0.0, 0.56, 1.0],
);

class GlobeProgressSection extends StatelessWidget {
  const GlobeProgressSection({
    super.key,
    required this.progress,
    required this.isDeterminate,
    required this.reduceMotion,
    required this.colors,
    required this.highContrast,
    required this.label,
    required this.barWidth,
  });

  final double progress;
  final bool isDeterminate;
  final bool reduceMotion;
  final KineticColors colors;
  final bool highContrast;
  final String label;
  final double barWidth;

  Color _resolveTrackColor() {
    if (highContrast) {
      return colors.surface2;
    }
    return colors.isDark ? const Color(0x2995BDE4) : const Color(0x290E58BE);
  }

  LinearGradient _resolveFillGradient() =>
      colors.isDark ? _darkProgressGradient : _lightProgressGradient;

  Widget _buildProgressBar({
    required double safeProgress,
    required Color trackColor,
    required double safeBarWidth,
  }) {
    final Color? fillColor = highContrast ? colors.primary : null;
    final LinearGradient? fillGradient = highContrast
        ? null
        : _resolveFillGradient();
    if (isDeterminate) {
      return KineticProgressTrack(
        progress: safeProgress,
        height: 7.0,
        duration: Duration.zero,
        fillColor: fillColor,
        fillGradient: fillGradient,
        trackColor: trackColor,
      );
    }
    return _buildIndeterminateBar(
      safeProgress: safeProgress,
      trackColor: trackColor,
      safeBarWidth: safeBarWidth,
      fillColor: fillColor,
      fillGradient: fillGradient,
    );
  }

  Widget _buildIndeterminateBar({
    required double safeProgress,
    required Color trackColor,
    required double safeBarWidth,
    required Color? fillColor,
    required LinearGradient? fillGradient,
  }) {
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final border = Border.all(
      color: highContrast ? colors.borderControl : colors.borderSubtle,
      width: highContrast ? 1.5 : 0.5,
    );
    final fillDecoration = BoxDecoration(
      color: fillColor,
      gradient: fillGradient,
      borderRadius: radius,
    );
    final travelPhase = reduceMotion ? 0.42 : safeProgress;
    return Container(
      width: safeBarWidth,
      height: 7.0,
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: radius,
        border: border,
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = globeClampFinite(constraints.maxWidth, 0.0, 2000.0);
          final pillWidth = maxWidth * 0.45;
          final offset = globeFiniteOr(
            (maxWidth + pillWidth) * travelPhase - pillWidth,
            0.0,
          );
          return Stack(
            children: [
              Positioned(
                key: const ValueKey('aetron-globe-indeterminate-pill'),
                left: offset,
                top: 0.0,
                bottom: 0.0,
                width: pillWidth,
                child: DecoratedBox(decoration: fillDecoration),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final safeProgress = globeClampFinite(progress, 0.0, 1.0);
    final safeBarWidth = globeClampFinite(barWidth, 0.0, 440.0);
    final percentInt = (safeProgress * 100.0).toInt();
    final trackColor = _resolveTrackColor();
    final bar = _buildProgressBar(
      safeProgress: safeProgress,
      trackColor: trackColor,
      safeBarWidth: safeBarWidth,
    );
    final rowAlignment = isDeterminate
        ? MainAxisAlignment.spaceBetween
        : MainAxisAlignment.center;
    final labelAlign = isDeterminate ? TextAlign.start : TextAlign.center;
    final percentStyle = KineticTypography.tabular(
      KineticTypography.headlineSmall.copyWith(
        fontSize: 16.5,
        fontWeight: KineticTypography.clampMetricWeight(
          FontWeight.w700,
          platform: platform,
        ),
        color: colors.primary,
        letterSpacing: 0.4,
      ),
      platform: platform,
    );

    return Semantics(
      key: const ValueKey('aetron-globe-progress'),
      label: label,
      value: isDeterminate ? '$percentInt%' : null,
      child: SizedBox(
        width: safeBarWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: rowAlignment,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    label,
                    textAlign: labelAlign,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.bodyMedium.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                if (isDeterminate) ...[
                  const SizedBox(width: 10.0),
                  Text('$percentInt%', style: percentStyle),
                ],
              ],
            ),
            const SizedBox(height: 8.0),
            bar,
          ],
        ),
      ),
    );
  }
}

class GlobeBrandTitle extends StatelessWidget {
  const GlobeBrandTitle({
    super.key,
    required this.customTitle,
    required this.compactHeight,
    required this.highContrast,
    required this.forceDarkPalette,
    required this.colors,
  });

  final String? customTitle;
  final bool compactHeight;
  final bool highContrast;
  final bool forceDarkPalette;
  final KineticColors colors;

  Widget _buildBrandLockup() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AetronBrandLockup(
            key: const ValueKey('aetron-globe-brand-lockup'),
            markSize: compactHeight ? 24.0 : 34.0,
            wordmarkHeight: compactHeight ? 16.0 : 22.0,
            spacing: compactHeight ? 8.0 : 10.0,
            accentColor: highContrast ? colors.primary : null,
            wordmarkColor: highContrast ? colors.textPrimary : null,
            forceDark: forceDarkPalette ? true : null,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = customTitle?.trim() ?? '';
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'aetron') {
      return _buildBrandLockup();
    }
    final shadows = highContrast
        ? null
        : <Shadow>[
            Shadow(
              color: colors.primary.withValues(alpha: 0.36),
              blurRadius: 16.0,
            ),
          ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Semantics(
        header: true,
        child: Text(
          trimmed,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.headlineLarge.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            shadows: shadows,
          ),
        ),
      ),
    );
  }
}
