import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class IodQaModeBanner extends StatelessWidget {
  const IodQaModeBanner({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final tone = iodQaBannerTone(colors, highContrast: highContrast);
    final message = isVi
        ? 'CHẾ ĐỘ QA / THỬ NGHIỆM · ẨN TRONG BẢN RELEASE'
        : 'QA / BENCHMARK MODE · HIDDEN IN RELEASE';

    return Semantics(
      container: true,
      readOnly: true,
      label: message,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.surface,
          borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          border: Border.all(
            color: tone.border,
            width: highContrast ? 1.2 : 0.5,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              BladeIcon(tone.icon, size: 14, color: tone.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
