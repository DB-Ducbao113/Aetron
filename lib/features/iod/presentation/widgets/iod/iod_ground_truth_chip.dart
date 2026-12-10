import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class IodGroundTruthChipSelector extends ConsumerWidget {
  const IodGroundTruthChipSelector({
    super.key,
    required this.isVi,
    required this.onSelect,
  });

  final bool isVi;
  final ValueChanged<GroundTruthEnvironment> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeGroundTruth = ref.watch(
      iodControllerProvider.select((state) => state.activeGroundTruth),
    );
    return Wrap(
      spacing: KineticTokens.spaceXXS,
      runSpacing: KineticTokens.spaceXXS,
      children: GroundTruthEnvironment.values
          .map(
            (env) => IodGroundTruthChip(
              env: env,
              isSelected: activeGroundTruth == env,
              isVi: isVi,
              onTap: () => onSelect(env),
            ),
          )
          .toList(growable: false),
    );
  }
}

class IodGroundTruthChip extends StatelessWidget {
  const IodGroundTruthChip({
    super.key,
    required this.env,
    required this.isSelected,
    required this.isVi,
    required this.onTap,
  });

  final GroundTruthEnvironment env;
  final bool isSelected;
  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final tone = iodGroundTruthTone(env, colors, highContrast: highContrast);
    final label = env.localizedLabel(isVi);
    final bgColor = isSelected
        ? tone.surface
        : colors.glassInnerSurface(context, subtle: true);
    final restBorder = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final borderColor = isSelected ? tone.accent : restBorder;
    final borderWidth = isSelected || highContrast ? 1.5 : 0.5;
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;

    return Semantics(
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.78,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(3.0),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: AnimatedContainer(
          duration: duration,
          curve: KineticTokens.animCurve,
          constraints: const BoxConstraints(minHeight: 38.0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(
                tone.icon,
                size: 14,
                color: isSelected ? tone.accent : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 12,
                    color: colors.textPrimary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 4),
                BladeIcon(BladeIconName.check, size: 13, color: tone.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
