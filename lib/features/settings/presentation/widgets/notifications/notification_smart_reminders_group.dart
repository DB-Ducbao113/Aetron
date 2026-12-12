import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_time_chip.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class NotificationSmartRemindersGroup extends StatelessWidget {
  const NotificationSmartRemindersGroup({
    super.key,
    required this.isVi,
    required this.masterEnabled,
    required this.workoutAndStreakEnabled,
    required this.goalsAndMilestonesEnabled,
    required this.morningTime,
    required this.onToggleWorkoutAndStreak,
    required this.onToggleGoalsAndMilestones,
    required this.onPickMorningTime,
  });

  final bool isVi;
  final bool masterEnabled;
  final bool workoutAndStreakEnabled;
  final bool goalsAndMilestonesEnabled;
  final String morningTime;
  final ValueChanged<bool> onToggleWorkoutAndStreak;
  final ValueChanged<bool> onToggleGoalsAndMilestones;
  final VoidCallback onPickMorningTime;

  Widget _buildToggleTile({
    required KineticColors colors,
    required BladeIconName icon,
    required String title,
    required String subtitle,
    required bool currentValue,
    required ValueChanged<bool> onChanged,
  }) {
    final active = currentValue && masterEnabled;
    final accent = masterEnabled ? colors.tertiary : colors.textMuted;
    final toggleHandler = masterEnabled ? onChanged : null;
    final tapHandler = masterEnabled ? () => onChanged(!currentValue) : null;
    return KineticSettingsTile(
      bladeIcon: icon,
      title: title,
      subtitle: subtitle,
      accentColor: accent,
      enabled: masterEnabled,
      mergeTrailingSemantics: true,
      trailing: KineticToggle(
        value: active,
        semanticsLabel: title,
        onChanged: toggleHandler,
      ),
      onTap: tapHandler,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final sectionTitle = isVi ? 'Tùy chọn nhắc nhở' : 'Smart Reminders';
    final workoutTitle = isVi ? 'Luyện tập & Chuỗi ngày' : 'Workouts & Streak';
    final workoutSub = isVi
        ? 'Nhắc giờ tập hàng ngày · giữ chuỗi ngày tập'
        : 'Daily workout alerts · keep your training streak';
    final goalsTitle = isVi ? 'Mục tiêu & Thành tích' : 'Goals & Achievements';
    final goalsSub = isVi
        ? 'Cập nhật tiến độ tuần · thông báo huy hiệu mới'
        : 'Weekly target updates · badge unlocks';

    return Semantics(
      enabled: masterEnabled,
      child: ExcludeFocus(
        excluding: !masterEnabled,
        child: AbsorbPointer(
          absorbing: !masterEnabled,
          child: KineticSettingsSectionGroup(
            title: sectionTitle,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildToggleTile(
                    colors: colors,
                    icon: BladeIconName.flame,
                    title: workoutTitle,
                    subtitle: workoutSub,
                    currentValue: workoutAndStreakEnabled,
                    onChanged: onToggleWorkoutAndStreak,
                  ),
                  _MorningReminderExpansion(
                    visible: workoutAndStreakEnabled && masterEnabled,
                    enabled: masterEnabled,
                    isVi: isVi,
                    highContrast: highContrast,
                    duration: duration,
                    morningTime: morningTime,
                    onPickMorningTime: onPickMorningTime,
                  ),
                ],
              ),
              _buildToggleTile(
                colors: colors,
                icon: BladeIconName.trophy,
                title: goalsTitle,
                subtitle: goalsSub,
                currentValue: goalsAndMilestonesEnabled,
                onChanged: onToggleGoalsAndMilestones,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MorningReminderExpansion extends StatelessWidget {
  const _MorningReminderExpansion({
    required this.visible,
    required this.enabled,
    required this.isVi,
    required this.highContrast,
    required this.duration,
    required this.morningTime,
    required this.onPickMorningTime,
  });

  final bool visible;
  final bool enabled;
  final bool isVi;
  final bool highContrast;
  final Duration duration;
  final String morningTime;
  final VoidCallback onPickMorningTime;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final morningTitle = isVi ? 'Giờ nhắc tập mỗi ngày' : 'Daily Reminder Time';
    final hairlineColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final hairlineThickness = highContrast ? 1.2 : 0.5;
    final tapHandler = enabled ? onPickMorningTime : null;

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: visible
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KineticHairline(
                  indent: 60.0,
                  thickness: hairlineThickness,
                  color: hairlineColor,
                ),
                KineticSettingsTile(
                  bladeIcon: BladeIconName.clock,
                  title: morningTitle,
                  accentColor: colors.primary,
                  enabled: enabled,
                  semanticLabel: '$morningTitle, $morningTime',
                  trailing: ExcludeSemantics(
                    child: NotificationTimeChip(time: morningTime),
                  ),
                  onTap: tapHandler,
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}
