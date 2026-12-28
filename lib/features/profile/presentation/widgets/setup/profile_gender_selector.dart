import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class ProfileGenderSelector extends StatelessWidget {
  const ProfileGenderSelector({
    super.key,
    required this.selectedGender,
    required this.currentLang,
    required this.enabled,
    required this.onChanged,
  });

  final String selectedGender;
  final AppLanguage currentLang;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final maleLabel = AppTranslations.get('male', currentLang);
    final femaleLabel = AppTranslations.get('female', currentLang);
    final stacked = shouldStackSetupActions(context);
    final activeGender = selectedGender == 'female' ? 'female' : 'male';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppTranslations.get('gender', currentLang),
          style: KineticTypography.label.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        KineticDragSelection<String>(
          axis: stacked ? Axis.vertical : Axis.horizontal,
          expandItems: !stacked,
          itemSpacing: stacked ? KineticTokens.spaceXS : KineticTokens.spaceSM,
          lensRadius: KineticTokens.radiusMD,
          showLensOnlyWhileDragging: true,
          snapshot: SelectionSnapshot<String>(
            items: [
              SelectionItem<String>(
                id: 'male',
                label: maleLabel,
                enabled: enabled,
              ),
              SelectionItem<String>(
                id: 'female',
                label: femaleLabel,
                enabled: enabled,
              ),
            ],
            visualMatchIds: selectedGender == 'male' || selectedGender == 'female'
                ? {selectedGender}
                : const {},
            lensAnchorId: selectedGender == 'male' || selectedGender == 'female'
                ? activeGender
                : null,
          ),
          feedback: HapticFeedback.selectionClick,
          commitFeedback: true,
          notifySameValue: false,
          isSameValue: (id) => id == selectedGender,
          onCommit: onChanged,
          itemBuilder: (context, view) {
            final isMale = view.id == 'male';
            final highlighted =
                view.isCommittedMatch || view.isPreviewCandidate;
            return _GenderChoiceTile(
              key: view.layoutKey,
              label: isMale ? maleLabel : femaleLabel,
              isMale: isMale,
              selected: highlighted,
            );
          },
        ),
      ],
    );
  }
}

class _GenderChoiceTile extends StatelessWidget {
  const _GenderChoiceTile({
    super.key,
    required this.label,
    required this.isMale,
    required this.selected,
  });

  final String label;
  final bool isMale;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isSetupHighContrast(context, colors);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final activeColor = isMale ? colors.primary : colors.goalTealText;
    final fillColor = selected
        ? activeColor.withValues(alpha: 0.14)
        : colors.surface2;
    final unselectedBorder = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final borderColor = selected ? activeColor : unselectedBorder;
    final borderWidth = selected || highContrast ? 1.5 : 0.5;
    final radius = BorderRadius.circular(KineticTokens.radiusMD);
    final iconColor = selected ? activeColor : colors.textSecondary;
    final textColor = selected ? colors.textPrimary : colors.textSecondary;

    return Padding(
      padding: const EdgeInsets.all(2.5),
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : KineticTokens.motionTab,
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceSM,
          vertical: KineticTokens.spaceSM,
        ),
        decoration: ShapeDecoration(
          color: fillColor,
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(
              child: SizedBox.square(
                dimension: 18,
                child: CustomPaint(
                  painter: _GenderGlyphPainter(
                    isMale: isMale,
                    color: iconColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.bodyMedium.copyWith(
                  color: textColor,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenderGlyphPainter extends CustomPainter {
  const _GenderGlyphPainter({required this.isMale, required this.color});

  final bool isMale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 24.0;
    if (!unit.isFinite || unit <= 0) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (isMale) {
      canvas.drawCircle(Offset(10 * unit, 14 * unit), 5.5 * unit, paint);
      canvas.drawLine(
        Offset(14 * unit, 10 * unit),
        Offset(19.5 * unit, 4.5 * unit),
        paint,
      );
      canvas.drawLine(
        Offset(15 * unit, 4.5 * unit),
        Offset(19.5 * unit, 4.5 * unit),
        paint,
      );
      canvas.drawLine(
        Offset(19.5 * unit, 4.5 * unit),
        Offset(19.5 * unit, 9 * unit),
        paint,
      );
      return;
    }
    canvas.drawCircle(Offset(12 * unit, 9 * unit), 5.5 * unit, paint);
    canvas.drawLine(
      Offset(12 * unit, 14.5 * unit),
      Offset(12 * unit, 21 * unit),
      paint,
    );
    canvas.drawLine(
      Offset(8.5 * unit, 18 * unit),
      Offset(15.5 * unit, 18 * unit),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GenderGlyphPainter oldDelegate) {
    return oldDelegate.isMale != isMale || oldDelegate.color != color;
  }
}
