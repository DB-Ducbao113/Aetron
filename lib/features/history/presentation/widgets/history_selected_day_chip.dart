import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_date_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class HistorySelectedDayChip extends StatelessWidget {
  final DateTime selectedDay;
  final AppLanguage currentLang;
  final bool showExpandRangeAction;
  final VoidCallback onClear;
  final VoidCallback? onExpandRange;

  const HistorySelectedDayChip({
    super.key,
    required this.selectedDay,
    required this.currentLang,
    required this.onClear,
    this.showExpandRangeAction = false,
    this.onExpandRange,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final formatted = formatShortDayMonth(selectedDay, currentLang);
    final label = isVi ? 'Đang xem ngày $formatted' : 'Showing $formatted';
    final clearSemantics = isVi
        ? 'Xóa lọc ngày $formatted'
        : 'Clear date filter $formatted';

    return Wrap(
      spacing: KineticTokens.spaceXS,
      runSpacing: KineticTokens.spaceXXS,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          button: true,
          label: clearSemantics,
          excludeSemantics: true,
          onTap: onClear,
          child: KineticPressable(
            onTap: onClear,
            haptic: true,
            pressedOpacity: 0.72,
            minHeight: KineticTokens.minTouchTarget,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            child: Center(
              widthFactor: 1.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
                  border: highContrast
                      ? Border.all(color: colors.borderControl, width: 1.5)
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      BladeIconName.cal,
                      size: 13,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.tabular(
                          KineticTypography.caption.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                          platform: platform,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    BladeIcon(BladeIconName.x, size: 13, color: colors.primary),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showExpandRangeAction && onExpandRange != null)
          KineticTextAction(
            label: isVi ? 'Xem tất cả kỳ' : 'Show all dates',
            style: KineticTextActionStyle.tinted,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            onPressed: onExpandRange,
          ),
      ],
    );
  }
}
