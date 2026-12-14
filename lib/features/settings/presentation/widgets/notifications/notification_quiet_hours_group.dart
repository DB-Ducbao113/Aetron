import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/notification_time_chip.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class NotificationQuietHoursGroup extends StatelessWidget {
  const NotificationQuietHoursGroup({
    super.key,
    required this.isVi,
    required this.masterEnabled,
    required this.quietHoursEnabled,
    required this.quietStart,
    required this.quietEnd,
    required this.onToggleQuietHours,
    required this.onTapStart,
    required this.onTapEnd,
  });

  final bool isVi;
  final bool masterEnabled;
  final bool quietHoursEnabled;
  final String quietStart;
  final String quietEnd;
  final ValueChanged<bool> onToggleQuietHours;
  final VoidCallback onTapStart;
  final VoidCallback onTapEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final showWindow = quietHoursEnabled && masterEnabled;
    final sectionTitle = isVi ? 'Khung giờ yên tĩnh' : 'Quiet hours';
    final quietTitle = isVi ? 'Chế độ yên tĩnh' : 'Quiet Mode';
    final quietSub = isVi
        ? 'Tắt thông báo trong khoảng thời gian nghỉ ngơi'
        : 'Mute alerts during sleep and rest hours';
    final accent = masterEnabled ? colors.secondary : colors.textMuted;
    final toggleHandler = masterEnabled ? onToggleQuietHours : null;
    final tapHandler = masterEnabled
        ? () => onToggleQuietHours(!quietHoursEnabled)
        : null;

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
                  KineticSettingsTile(
                    bladeIcon: BladeIconName.moon,
                    title: quietTitle,
                    subtitle: quietSub,
                    accentColor: accent,
                    enabled: masterEnabled,
                    mergeTrailingSemantics: true,
                    trailing: KineticToggle(
                      value: showWindow,
                      semanticsLabel: quietTitle,
                      onChanged: toggleHandler,
                    ),
                    onTap: tapHandler,
                  ),
                  _QuietWindowExpansion(
                    visible: showWindow,
                    isVi: isVi,
                    highContrast: highContrast,
                    duration: duration,
                    quietStart: quietStart,
                    quietEnd: quietEnd,
                    onTapStart: onTapStart,
                    onTapEnd: onTapEnd,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuietWindowExpansion extends StatelessWidget {
  const _QuietWindowExpansion({
    required this.visible,
    required this.isVi,
    required this.highContrast,
    required this.duration,
    required this.quietStart,
    required this.quietEnd,
    required this.onTapStart,
    required this.onTapEnd,
  });

  final bool visible;
  final bool isVi;
  final bool highContrast;
  final Duration duration;
  final String quietStart;
  final String quietEnd;
  final VoidCallback onTapStart;
  final VoidCallback onTapEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hairlineColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final hairlineThickness = highContrast ? 1.2 : 0.5;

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
                _QuietWindowPickerRow(
                  isVi: isVi,
                  quietStart: quietStart,
                  quietEnd: quietEnd,
                  onTapStart: onTapStart,
                  onTapEnd: onTapEnd,
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}

class _QuietWindowPickerRow extends StatelessWidget {
  const _QuietWindowPickerRow({
    required this.isVi,
    required this.quietStart,
    required this.quietEnd,
    required this.onTapStart,
    required this.onTapEnd,
  });

  final bool isVi;
  final String quietStart;
  final String quietEnd;
  final VoidCallback onTapStart;
  final VoidCallback onTapEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final startLabel = isVi
        ? 'Giờ bắt đầu yên tĩnh: $quietStart'
        : 'Quiet hours start: $quietStart';
    final endLabel = isVi
        ? 'Giờ kết thúc yên tĩnh: $quietEnd'
        : 'Quiet hours end: $quietEnd';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceMD,
        vertical: 12.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 32.0,
                  height: 32.0,
                  decoration: ShapeDecoration(
                    color: colors.secondary.withValues(
                      alpha: colors.isDark ? 0.18 : 0.12,
                    ),
                    shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
                  ),
                  child: Center(
                    child: BladeIcon(
                      BladeIconName.clock,
                      size: 17.0,
                      color: colors.secondary,
                      strokeWidth: 1.7,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Text(
                  isVi ? 'Thời gian nghỉ ngơi' : 'Quiet Window',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.bodyLarge.copyWith(
                    fontSize: 15.0,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 44.0),
            child: Row(
              children: [
                Expanded(
                  child: NotificationTimeChip(
                    time: quietStart,
                    expanded: true,
                    semanticsLabel: startLabel,
                    onTap: onTapStart,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  child: BladeIcon(
                    BladeIconName.arrow,
                    size: 16.0,
                    color: colors.textMuted,
                  ),
                ),
                Expanded(
                  child: NotificationTimeChip(
                    time: quietEnd,
                    expanded: true,
                    semanticsLabel: endLabel,
                    onTap: onTapEnd,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
