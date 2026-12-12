import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

class HistoryMonthCalendarHeader extends StatelessWidget {
  static final DateFormat _enMonthYearFormat = DateFormat('MMM yyyy', 'en_US');

  final int year;
  final int month;
  final AppLanguage currentLang;
  final TargetPlatform platform;
  final ValueChanged<DateTime> onMonthChanged;
  final VoidCallback onTodayTap;

  const HistoryMonthCalendarHeader({
    super.key,
    required this.year,
    required this.month,
    required this.currentLang,
    required this.platform,
    required this.onMonthChanged,
    required this.onTodayTap,
  });

  Widget _buildNavButton({
    required BladeIconName icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.62,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          widthFactor: 1.0,
          child: BladeIcon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final title = isVi
        ? 'Tháng ${month.toString().padLeft(2, '0')}/$year'
        : _enMonthYearFormat.format(DateTime(year, month, 1));
    final prevButton = _buildNavButton(
      icon: BladeIconName.chevL,
      label: isVi ? 'Tháng trước' : 'Previous month',
      color: colors.textPrimary,
      onTap: () => onMonthChanged(DateTime(year, month - 1, 1)),
    );
    final nextButton = _buildNavButton(
      icon: BladeIconName.chevR,
      label: isVi ? 'Tháng sau' : 'Next month',
      color: colors.textPrimary,
      onTap: () => onMonthChanged(DateTime(year, month + 1, 1)),
    );
    final todayAction = KineticTextAction(
      label: isVi ? 'Hôm nay' : 'Today',
      style: KineticTextActionStyle.tinted,
      fontSize: 12,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      onPressed: onTodayTap,
    );
    final titleNode = Expanded(
      child: Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            title,
            maxLines: 1,
            style: KineticTypography.tabular(
              KineticTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              platform: platform,
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final stackToday = constraints.maxWidth < 340 || textScale >= 1.35;
        if (!stackToday) {
          return Row(
            children: [prevButton, titleNode, nextButton, todayAction],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [prevButton, titleNode, nextButton]),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: todayAction,
            ),
          ],
        );
      },
    );
  }
}
