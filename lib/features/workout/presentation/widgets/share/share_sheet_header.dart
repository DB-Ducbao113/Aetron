import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class ShareSheetHeader extends StatelessWidget {
  const ShareSheetHeader({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderAccent;

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.glassInnerTint(
              context,
              colors.primary,
              opaqueFallback: colors.primaryTint,
            ),
            border: Border.all(
              color: borderColor,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
          child: Center(
            child: BladeIcon(
              BladeIconName.export,
              color: colors.primary,
              size: 18,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isVi ? 'Chia sẻ buổi tập' : 'Share workout',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.pageEyebrow.copyWith(
                  color: colors.textMutedOnGlass,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Semantics(
                header: true,
                child: Text(
                  isVi ? 'Thẻ thành tích' : 'Achievement card',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
