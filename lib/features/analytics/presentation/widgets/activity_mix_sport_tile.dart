import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_models.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/activity_mix_stacked_bar.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ActivityMixSportTile extends StatelessWidget {
  const ActivityMixSportTile({
    super.key,
    required this.segment,
    required this.isVi,
    required this.isSelected,
    required this.onTap,
    this.compact = false,
  });

  final ActivityMixSegment segment;
  final bool isVi;
  final bool isSelected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final sessionsText = segment.formattedSessions(isVi);
    final distanceText = segment.formattedDistance();
    final pctText = '${segment.displayPercent}%';
    final idleBorder = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final borderColor = isSelected ? segment.textColor : idleBorder;
    final borderWidth = isSelected || highContrast ? 1.5 : 0.5;
    final tilePadding = compact
        ? const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: KineticTokens.spaceSM,
          )
        : const EdgeInsets.all(KineticTokens.spaceSM);

    return Semantics(
      button: true,
      selected: isSelected,
      container: true,
      label: '${segment.label}, $pctText, $distanceText, $sessionsText',
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
        child: Container(
          padding: tilePadding,
          decoration: BoxDecoration(
            color: colors.surface2,
            borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  ActivityMixPatternSwatch(segment: segment),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      segment.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 4),
                    BladeIcon(segment.icon, size: 14, color: segment.textColor),
                  ],
                ],
              ),
              const SizedBox(height: KineticTokens.spaceXS),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  pctText,
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.pageTitleCompact.copyWith(
                      color: segment.textColor,
                    ),
                    platform: platform,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  distanceText,
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                    platform: platform,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sessionsText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.tabular(
                  KineticTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                  platform: platform,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivityMixDataTable extends StatelessWidget {
  const ActivityMixDataTable({
    super.key,
    required this.segments,
    required this.isVi,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final List<ActivityMixSegment> segments;
  final bool isVi;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;

  Widget _buildHeader(KineticColors colors) {
    final style = KineticTypography.unitLabel.copyWith(
      color: colors.textSecondary,
      letterSpacing: 0.3,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(isVi ? 'Môn' : 'Sport', style: style)),
          Expanded(
            flex: 2,
            child: Text(
              isVi ? 'Buổi' : 'Sessions',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              isVi ? 'Quãng đường' : 'Distance',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              isVi ? 'Tỷ trọng' : 'Share',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(KineticColors colors, TargetPlatform platform, int index) {
    final segment = segments[index];
    final isSelected = selectedIndex == index;
    final distanceText = segment.formattedDistance();
    final sessionsLabel = segment.formattedSessions(isVi);
    final rowLabel =
        '${segment.label}, $sessionsLabel, $distanceText, ${segment.displayPercent}%';
    final numStyle = KineticTypography.tabular(
      KineticTypography.caption.copyWith(
        color: colors.textPrimary,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
      ),
      platform: platform,
    );
    return Semantics(
      button: true,
      selected: isSelected,
      label: rowLabel,
      excludeSemantics: true,
      onTap: () => onSelectIndex(index),
      child: KineticPressable(
        onTap: () => onSelectIndex(index),
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        child: Container(
          color: isSelected ? colors.primaryTint : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    ActivityMixPatternSwatch(segment: segment, size: 12),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        segment.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: numStyle.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${segment.sessions}',
                  textAlign: TextAlign.end,
                  style: numStyle,
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  distanceText,
                  textAlign: TextAlign.end,
                  style: numStyle,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${segment.displayPercent}%',
                  textAlign: TextAlign.end,
                  style: numStyle.copyWith(
                    color: segment.textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return wrapAnalyticsDataTable(
      context: context,
      colors: colors,
      child: Column(
        children: [
          _buildHeader(colors),
          for (var i = 0; i < segments.length; i++) ...[
            const KineticHairline(),
            _buildRow(colors, platform, i),
          ],
        ],
      ),
    );
  }
}
