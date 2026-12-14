import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ShareCardStatsGrid extends StatelessWidget {
  const ShareCardStatsGrid({
    super.key,
    required this.metrics,
    required this.palette,
    required this.isVi,
    required this.compact,
  });

  final ShareCardMetrics metrics;
  final ShareCardPalette palette;
  final bool isVi;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final paceIcon = metrics.activityKind == ShareActivityKind.cycling
        ? BladeIconName.bolt
        : BladeIconName.pulse;
    final rowGap = compact ? 10.0 : 14.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ShareMetricCell(
                icon: BladeIconName.clock,
                label: isVi ? 'Thời gian' : 'Duration',
                value: metrics.durationDisplay,
                palette: palette,
                platform: platform,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ShareMetricCell(
                icon: paceIcon,
                label: metrics.primaryMetricLabel,
                value: metrics.primaryMetricValue,
                palette: palette,
                platform: platform,
              ),
            ),
          ],
        ),
        SizedBox(height: rowGap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ShareMetricCell(
                icon: BladeIconName.flame,
                label: isVi ? 'Calo đốt' : 'Calories',
                subtitle: metrics.hasPartialCalories
                    ? (isVi
                          ? 'Chỉ phần GPS đủ dữ liệu'
                          : 'Supported GPS portion only')
                    : null,
                value: metrics.caloriesDisplay,
                palette: palette,
                platform: platform,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: metrics.hasSteps
                  ? _ShareMetricCell(
                      icon: BladeIconName.walk,
                      label: isVi ? 'Số bước' : 'Steps',
                      value: metrics.stepsDisplay,
                      palette: palette,
                      platform: platform,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    );
  }
}

class _ShareMetricCell extends StatelessWidget {
  const _ShareMetricCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    required this.platform,
    this.subtitle,
  });

  final BladeIconName icon;
  final String label;
  final String value;
  final String? subtitle;
  final ShareCardPalette palette;
  final TargetPlatform platform;

  @override
  Widget build(BuildContext context) {
    final valueStyle = KineticTypography.tabular(
      KineticTypography.bodyLarge.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: palette.primaryInk,
        height: 1.2,
      ),
      platform: platform,
    );

    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: BladeIcon(icon, size: 15, color: palette.accentColor),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.unitLabel.copyWith(
                    fontWeight: FontWeight.w700,
                    color: palette.secondaryInk,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, maxLines: 1, style: valueStyle),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: KineticTypography.unitLabel.copyWith(
                      color: palette.secondaryInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
