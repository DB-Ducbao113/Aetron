import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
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
                child: KineticSlidingSelection(
                  index: useMetricUnits ? 0 : 1,
                  count: 2,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _UnitSegmentOption(
                            label: isVi ? 'Hệ mét' : 'Metric',
                            detail: 'kg / cm',
                            selected: useMetricUnits,
                            enabled: enabled,
                            onTap: () => onChanged(true),
                          ),
                        ),
                        Expanded(
                          child: _UnitSegmentOption(
                            label: isVi ? 'Hệ Anh' : 'Imperial',
                            detail: 'lb / ft',
                            selected: !useMetricUnits,
                            enabled: enabled,
                            onTap: () => onChanged(false),
                          ),
                        ),
                      ],
                    ),
                  ),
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
    required this.label,
    required this.detail,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String detail;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final labelColor = selected ? colors.textPrimary : colors.textSecondary;
    final detailColor = selected ? colors.textSecondary : colors.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '$label, $detail',
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: KineticPressable(
        onTap: enabled ? onTap : null,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.76,
        borderRadius: radius,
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
