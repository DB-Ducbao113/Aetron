import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticAnalyticsHeader extends StatelessWidget {
  const KineticAnalyticsHeader({
    super.key,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    this.isOffline = false,
    required this.isVi,
    this.referenceDate,
    this.showTitle = true,
  });

  final TimePeriod selectedPeriod;
  final ValueChanged<TimePeriod> onPeriodChanged;
  final bool isOffline;
  final bool isVi;
  final DateTime? referenceDate;
  final bool showTitle;

  void _handleIndexChanged(int index) {
    if (index < 0 || index >= TimePeriod.values.length) {
      return;
    }
    onPeriodChanged(TimePeriod.values[index]);
  }

  Widget _buildSegmentedControl(BuildContext context) {
    final labels = TimePeriod.values
        .map((period) => period.labelFor(isVi))
        .toList(growable: false);
    final selectedIndex = TimePeriod.values.indexOf(selectedPeriod);
    final semanticLabel = isVi ? 'Khoảng thời gian' : 'Time period';
    final baseFont = KineticTypography.segmentedLabel.fontSize ?? 12.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;

    final control = KineticSegmentedControl(
      labels: labels,
      selectedIndex: selectedIndex,
      height: KineticTokens.minTouchTarget,
      semanticLabel: semanticLabel,
      onChanged: _handleIndexChanged,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final needsScroll = textScale >= 1.5 && constraints.maxWidth <= 380;
        if (!needsScroll) {
          return control;
        }
        final expandedWidth = math.max(
          constraints.maxWidth,
          labels.length * 124.0 * (textScale / 1.5),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: expandedWidth, child: control),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final refDate = referenceDate ?? DateTime.now();
    final highContrast = analyticsHighContrastOf(context, colors);
    final eyebrowColor = colors.isDark || highContrast
        ? colors.textMuted
        : const Color(0xFF556476);

    return Padding(
      padding: const EdgeInsets.only(bottom: KineticTokens.spaceXS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isVi ? 'Hiệu suất' : 'Performance',
                    style: KineticTypography.tabEyebrow.copyWith(
                      color: eyebrowColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      isVi ? 'Phân tích' : 'Analytics',
                      style: KineticTypography.tabTitleOf(colors),
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            selectedPeriod.dateRangeSubtitle(refDate, isVi),
            style: KineticTypography.tabular(
              KineticTypography.bodySmall.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              platform: platform,
            ),
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          _buildSegmentedControl(context),
          if (isOffline) ...[
            const SizedBox(height: KineticTokens.spaceSM),
            KineticOfflineBanner(
              language: isVi ? AppLanguage.vi : AppLanguage.en,
            ),
          ],
        ],
      ),
    );
  }
}
