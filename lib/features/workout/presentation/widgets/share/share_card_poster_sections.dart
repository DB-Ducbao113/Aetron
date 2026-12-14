import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_stats_grid.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class SharePosterDecorations extends StatelessWidget {
  const SharePosterDecorations({super.key, required this.palette});

  final ShareCardPalette palette;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -54,
              right: -54,
              child: Container(
                width: 184,
                height: 184,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.ringColor, width: 24),
                ),
              ),
            ),
            Positioned(
              bottom: -76,
              left: -62,
              child: Container(
                width: 196,
                height: 196,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.sheenColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SharePosterTopRow extends StatelessWidget {
  const SharePosterTopRow({
    super.key,
    required this.dateDisplay,
    required this.palette,
    required this.platform,
  });

  final String dateDisplay;
  final ShareCardPalette palette;
  final TargetPlatform platform;

  @override
  Widget build(BuildContext context) {
    final dateStyle = KineticTypography.tabular(
      KineticTypography.unitLabel.copyWith(
        color: palette.secondaryInk,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AetronBrandLockup(
              key: const ValueKey('share-card-brand-lockup'),
              markSize: 28,
              wordmarkHeight: 18,
              spacing: 8,
              accentColor: palette.accentColor,
              wordmarkColor: palette.primaryInk,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(dateDisplay, maxLines: 1, style: dateStyle),
      ],
    );
  }
}

class SharePosterHeroAndStats extends StatelessWidget {
  const SharePosterHeroAndStats({
    super.key,
    required this.metrics,
    required this.palette,
    required this.platform,
    required this.isVi,
    required this.compact,
  });

  final ShareCardMetrics metrics;
  final ShareCardPalette palette;
  final TargetPlatform platform;
  final bool isVi;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final distanceStyle = KineticTypography.tabular(
      KineticTypography.metricMega.copyWith(
        fontSize: compact ? 42 : 48,
        fontWeight: FontWeight.w800,
        color: palette.primaryInk,
        height: 1.0,
      ),
      platform: platform,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: palette.pillBackground,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          ),
          child: Text(
            metrics.activityBadge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.unitLabel.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.accentColor,
              letterSpacing: 0.9,
            ),
          ),
        ),
        SizedBox(height: compact ? 10 : 14),
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metrics.distanceDisplay,
              maxLines: 1,
              style: distanceStyle,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          isVi ? 'Khoảng cách' : 'Distance',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.unitLabel.copyWith(
            fontWeight: FontWeight.w700,
            color: palette.secondaryInk,
            letterSpacing: 0.85,
          ),
        ),
        SizedBox(height: compact ? 14 : 18),
        KineticHairline(thickness: 0.8, color: palette.dividerInk),
        SizedBox(height: compact ? 12 : 16),
        ShareCardStatsGrid(
          metrics: metrics,
          palette: palette,
          isVi: isVi,
          compact: compact,
        ),
      ],
    );
  }
}

class SharePosterWatermark extends StatelessWidget {
  const SharePosterWatermark({
    super.key,
    required this.palette,
    required this.isVi,
  });

  final ShareCardPalette palette;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          Text(
            isVi ? 'Ghi lại hành trình luyện tập —' : 'Tracked with',
            textAlign: TextAlign.center,
            style: KineticTypography.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: palette.secondaryInk,
              letterSpacing: 0.3,
            ),
          ),
          AetronWordmark(
            height: 11,
            accentColor: palette.accentColor,
            color: palette.secondaryInk,
            showUnderline: false,
          ),
        ],
      ),
    );
  }
}
