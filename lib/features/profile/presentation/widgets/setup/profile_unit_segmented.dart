import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors, Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class ProfileUnitSegmented extends StatelessWidget {
  const ProfileUnitSegmented({
    super.key,
    required this.useMetricUnits,
    required this.onChanged,
    required this.currentLang,
    this.enabled = true,
  });

  final bool useMetricUnits;
  final ValueChanged<bool> onChanged;
  final AppLanguage currentLang;
  final bool enabled;

  BoxDecoration _buildLensDecoration(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    if (highContrast || reduceTransparency) {
      return BoxDecoration(
        color: colors.surface1,
        border: Border.all(color: colors.primary, width: 1.5),
        borderRadius: pillRadius,
      );
    }
    return BoxDecoration(
      color: isIOS || colors.isDark ? colors.recessedPill : colors.surface1,
      border: Border.all(
        color: colors.isDark
            ? Colors.white.withValues(alpha: 0.10)
            : const Color.fromRGBO(60, 60, 67, 0.12),
        width: 0.75,
      ),
      borderRadius: pillRadius,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final highContrast = isSetupHighContrast(context, colors);
    final trackColor = colors.isDark ? colors.surface1 : colors.surface2;
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    final metricLabel = isVi ? 'Hệ mét' : 'Metric';
    final imperialLabel = isVi ? 'Hệ Anh' : 'Imperial';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 2, bottom: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: KineticTokens.spaceXS,
            runSpacing: 2,
            children: [
              Text(
                isVi ? 'Đơn vị đo ưa thích' : 'Preferred units',
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textSecondary,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                isVi ? 'Áp dụng cho toàn ứng dụng' : 'Applies across the app',
                style: KineticTypography.caption.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
        Semantics(
          container: true,
          label: isVi ? 'Đơn vị đo ưa thích' : 'Preferred units',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: pillRadius,
                border: Border.all(
                  color: borderColor,
                  width: highContrast ? 1.5 : 0.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(KineticTokens.spaceXXS),
                child: KineticDragSelection<bool>(
                  expandItems: true,
                  lensRadius: KineticTokens.radiusPill,
                  lensDecoration: _buildLensDecoration(
                    context,
                    colors,
                    highContrast,
                  ),
                  snapshot: SelectionSnapshot<bool>(
                    items: [
                      SelectionItem<bool>(
                        id: true,
                        label: '$metricLabel, kg / cm',
                        enabled: enabled,
                      ),
                      SelectionItem<bool>(
                        id: false,
                        label: '$imperialLabel, lb / ft',
                        enabled: enabled,
                      ),
                    ],
                    visualMatchIds: {useMetricUnits},
                    lensAnchorId: useMetricUnits,
                  ),
                  feedback: HapticFeedback.selectionClick,
                  commitFeedback: true,
                  notifySameValue: false,
                  isSameValue: (id) => id == useMetricUnits,
                  onCommit: onChanged,
                  itemBuilder: (context, view) {
                    final isMetric = view.id;
                    final highlighted =
                        view.isCommittedMatch || view.isPreviewCandidate;
                    return _UnitSegmentOption(
                      key: view.layoutKey,
                      label: isMetric ? metricLabel : imperialLabel,
                      detail: isMetric ? 'kg / cm' : 'lb / ft',
                      selected: highlighted,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UnitSegmentOption extends StatelessWidget {
  const _UnitSegmentOption({
    super.key,
    required this.label,
    required this.detail,
    required this.selected,
  });

  final String label;
  final String detail;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final labelColor = selected ? colors.textPrimary : colors.textSecondary;
    final detailColor = selected ? colors.textSecondary : colors.textMuted;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: KineticTokens.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: KineticTypography.segmentedLabel.copyWith(
                color: labelColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: KineticTypography.caption.copyWith(
                color: detailColor,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
