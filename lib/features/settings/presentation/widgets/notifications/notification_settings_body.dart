import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_master_toggle_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_os_permission_banner.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_prefs_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_quiet_hours_group.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_smart_reminders_group.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_split_layout.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class NotificationSettingsBody extends StatelessWidget {
  const NotificationSettingsBody({
    super.key,
    required this.isVi,
    required this.embeddedInSplitView,
    required this.horizontalPadding,
    this.topPadding = 8.0,
    required this.bottomPadding,
    required this.prefs,
    required this.primaryController,
    required this.secondaryController,
    required this.onOpenSystemSettings,
    required this.onUpdateMaster,
    required this.onToggleWorkoutAndStreak,
    required this.onToggleGoalsAndMilestones,
    required this.onToggleQuietHours,
    required this.onPickMorningTime,
    required this.onPickQuietStart,
    required this.onPickQuietEnd,
  });

  final bool isVi;
  final bool embeddedInSplitView;
  final double horizontalPadding;
  final double topPadding;
  final double bottomPadding;
  final NotificationPrefsSnapshot prefs;
  final ScrollController primaryController;
  final ScrollController secondaryController;
  final VoidCallback onOpenSystemSettings;
  final ValueChanged<bool> onUpdateMaster;
  final ValueChanged<bool> onToggleWorkoutAndStreak;
  final ValueChanged<bool> onToggleGoalsAndMilestones;
  final ValueChanged<bool> onToggleQuietHours;
  final VoidCallback onPickMorningTime;
  final VoidCallback onPickQuietStart;
  final VoidCallback onPickQuietEnd;

  @override
  Widget build(BuildContext context) {
    final leadingChildren = <Widget>[
      if (!prefs.isOsAllowed) ...[
        NotificationOsPermissionBanner(
          osPermissionState: prefs.osPermissionState,
          isVi: isVi,
          onOpenSettings: onOpenSystemSettings,
          onRequestEnable: () => onUpdateMaster(true),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
      ],
      NotificationMasterToggleCard(
        isVi: isVi,
        enabled: prefs.masterEnabled,
        onChanged: onUpdateMaster,
      ),
    ];
    final reminderChildren = <Widget>[
      NotificationSmartRemindersGroup(
        isVi: isVi,
        masterEnabled: prefs.masterEnabled,
        workoutAndStreakEnabled: prefs.workoutAndStreakEnabled,
        goalsAndMilestonesEnabled: prefs.goalsAndMilestonesEnabled,
        morningTime: prefs.morningTime,
        onToggleWorkoutAndStreak: onToggleWorkoutAndStreak,
        onToggleGoalsAndMilestones: onToggleGoalsAndMilestones,
        onPickMorningTime: onPickMorningTime,
      ),
      const SizedBox(height: KineticTokens.spaceLG),
      NotificationQuietHoursGroup(
        isVi: isVi,
        masterEnabled: prefs.masterEnabled,
        quietHoursEnabled: prefs.quietHours,
        quietStart: prefs.quietStart,
        quietEnd: prefs.quietEnd,
        onToggleQuietHours: onToggleQuietHours,
        onTapStart: onPickQuietStart,
        onTapEnd: onPickQuietEnd,
      ),
    ];
    final systemRow = NotificationSystemSettingsRow(
      isVi: isVi,
      onTap: onOpenSystemSettings,
    );
    if (embeddedInSplitView) {
      return ListView(
        controller: primaryController,
        primary: false,
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          topPadding,
          horizontalPadding,
          bottomPadding,
        ),
        children: [
          ...leadingChildren,
          const SizedBox(height: KineticTokens.spaceLG),
          ...reminderChildren,
          const SizedBox(height: KineticTokens.spaceLG),
          systemRow,
        ],
      );
    }
    return SettingsSplitLayout(
      horizontalPadding: horizontalPadding,
      topPadding: topPadding,
      bottomPadding: bottomPadding,
      primaryController: primaryController,
      secondaryController: secondaryController,
      primaryChildren: leadingChildren,
      secondaryChildren: reminderChildren,
      footer: systemRow,
    );
  }
}

class NotificationSystemSettingsRow extends StatelessWidget {
  const NotificationSystemSettingsRow({
    super.key,
    required this.isVi,
    required this.onTap,
  });

  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final title = isVi
        ? 'Cài đặt thông báo hệ thống'
        : 'System Notification Settings';
    final subtitle = isVi
        ? 'Quản lý biểu ngữ, âm thanh và quyền trên thiết bị'
        : 'Manage banners, sounds, and device permissions';
    const radius = KineticTokens.radiusInsetGrouped;

    return Semantics(
      container: true,
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: KineticCard(
        useLiquidGlass: false,
        borderRadius: radius,
        padding: EdgeInsets.zero,
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(radius),
          child: KineticPressable(
            onTap: onTap,
            haptic: true,
            pressedOpacity: 0.72,
            minHeight: 48.0,
            borderRadius: BorderRadius.circular(radius),
            padding: const EdgeInsets.symmetric(
              horizontal: KineticTokens.spaceMD,
              vertical: 12.0,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 32.0,
                    height: 32.0,
                    decoration: ShapeDecoration(
                      color: colors.primary.withValues(
                        alpha: colors.isDark ? 0.18 : 0.12,
                      ),
                      shape: KineticTokens.squircleBorder(
                        KineticTokens.radiusSM,
                      ),
                    ),
                    child: Center(
                      child: BladeIcon(
                        BladeIconName.sliders,
                        size: 17.0,
                        color: colors.primary,
                        strokeWidth: 1.7,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.bodyLarge.copyWith(
                          color: colors.textPrimary,
                          fontSize: 15.0,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        subtitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.bodySmall.copyWith(
                          color: colors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8.0),
                BladeIcon(
                  BladeIconName.export,
                  size: 16.0,
                  color: colors.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
