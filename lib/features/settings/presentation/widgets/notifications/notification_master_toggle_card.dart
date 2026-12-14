import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class NotificationMasterToggleCard extends StatelessWidget {
  const NotificationMasterToggleCard({
    super.key,
    required this.isVi,
    required this.enabled,
    required this.onChanged,
  });

  final bool isVi;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final title = isVi ? 'Nhận thông báo' : 'Push Notifications';
    final subtitle = isVi
        ? 'Bật hoặc tắt toàn bộ nhắc nhở thể thao'
        : 'Enable or disable all fitness reminders';
    final iconColor = enabled ? colors.primary : colors.textMuted;
    final tintAlpha = colors.isDark ? 0.18 : 0.12;
    final iconBg = enabled
        ? colors.primary.withValues(alpha: tintAlpha)
        : colors.surface2;
    const radius = KineticTokens.radiusInsetGrouped;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: radius,
      padding: EdgeInsets.zero,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(radius),
        child: MergeSemantics(
          child: KineticPressable(
            onTap: () => onChanged(!enabled),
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
                      color: iconBg,
                      shape: KineticTokens.squircleBorder(
                        KineticTokens.radiusSM,
                      ),
                    ),
                    child: Center(
                      child: BladeIcon(
                        BladeIconName.bell,
                        size: 17.0,
                        color: iconColor,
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
                          fontWeight: FontWeight.w600,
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
                KineticToggle(
                  value: enabled,
                  semanticsLabel: title,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
