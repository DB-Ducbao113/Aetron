import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

ShapeDecoration historyInnerTileDecoration(
  BuildContext context,
  KineticColors colors,
) {
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final fill = colors.isDark
      ? const Color(0x28787880)
      : const Color(0x10787880);
  final side = highContrast
      ? BorderSide(color: colors.borderControl, width: 1.0)
      : BorderSide.none;
  return ShapeDecoration(
    color: fill,
    shape: KineticTokens.squircleBorder(KineticTokens.radiusMD, side: side),
  );
}

class HistoryBentoCountPill extends StatelessWidget {
  final String text;
  final TargetPlatform platform;

  const HistoryBentoCountPill({
    super.key,
    required this.text,
    required this.platform,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: historyInnerTileDecoration(context, colors),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: KineticTypography.tabular(
            KineticTypography.caption.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
            platform: platform,
          ),
        ),
      ),
    );
  }
}

class HistoryHeroDistanceCell extends StatelessWidget {
  final String label;
  final double displayDistance;
  final String unit;
  final bool hasDistance;
  final String semanticLabel;

  const HistoryHeroDistanceCell({
    super.key,
    required this.label,
    required this.displayDistance,
    required this.unit,
    required this.hasDistance,
    required this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final valueStyle = KineticTypography.tabular(
      KineticTypography.metricMedium.copyWith(color: colors.textPrimary),
      platform: platform,
    );

    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(KineticTokens.spaceSM),
        decoration: historyInnerTileDecoration(context, colors),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BladeIcon(BladeIconName.route, size: 14, color: colors.primary),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textSecondary,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: hasDistance
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        KineticCountUp(
                          value: displayDistance,
                          decimals: 1,
                          style: valueStyle,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          unit,
                          maxLines: 1,
                          style: KineticTypography.label.copyWith(
                            color: colors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  : Text('—', maxLines: 1, style: valueStyle),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryCompactMetricCell extends StatelessWidget {
  final BladeIconName icon;
  final Color iconColor;
  final String label;
  final String semanticLabel;
  final Widget valueChild;

  const HistoryCompactMetricCell({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.semanticLabel,
    required this.valueChild,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceSM,
          vertical: 9,
        ),
        decoration: historyInnerTileDecoration(context, colors),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BladeIcon(icon, size: 13, color: iconColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: valueChild,
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryPaceSummaryStrip extends StatelessWidget {
  final String label;
  final String value;
  final String semanticLabel;

  const HistoryPaceSummaryStrip({
    super.key,
    required this.label,
    required this.value,
    required this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceSM,
          vertical: 9,
        ),
        decoration: historyInnerTileDecoration(context, colors),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  BladeIcon(
                    BladeIconName.bolt,
                    size: 13,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Flexible(
              flex: 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value,
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.label.copyWith(
                      color: colors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    platform: platform,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
