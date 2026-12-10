import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

enum IodSignalStrength { strong, weak, inactive }

class IodSensorIndicator extends StatelessWidget {
  const IodSensorIndicator({
    super.key,
    required this.text,
    required this.strength,
    required this.strongColor,
    required this.weakColor,
    required this.platform,
  });

  final String text;
  final IodSignalStrength strength;
  final Color strongColor;
  final Color weakColor;
  final TargetPlatform platform;

  BladeIconName _iconForStrength() => switch (strength) {
    IodSignalStrength.strong => BladeIconName.check,
    IodSignalStrength.weak => BladeIconName.info,
    IodSignalStrength.inactive => BladeIconName.rec,
  };

  Color _iconColor(KineticColors colors) => switch (strength) {
    IodSignalStrength.strong => strongColor,
    IodSignalStrength.weak => weakColor,
    IodSignalStrength.inactive => colors.textSecondary,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isActive = strength != IodSignalStrength.inactive;
    final textColor = isActive ? colors.textPrimary : colors.textSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(_iconForStrength(), size: 11, color: _iconColor(colors)),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.tabular(
              KineticTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: textColor,
              ),
              platform: platform,
            ),
          ),
        ),
      ],
    );
  }
}
