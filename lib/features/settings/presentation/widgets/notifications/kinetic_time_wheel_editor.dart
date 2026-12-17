import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_presets.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_wheel_stepper.dart'
    show buildKineticWheelLoupe;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticTimeSheetHeader extends StatelessWidget {
  const KineticTimeSheetHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 36.0,
            height: 36.0,
            decoration: ShapeDecoration(
              color: colors.primary.withValues(
                alpha: colors.isDark ? 0.18 : 0.12,
              ),
              shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
            ),
            child: Center(
              child: BladeIcon(
                BladeIconName.clock,
                color: colors.primary,
                size: 18.0,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12.0),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.headlineMedium.copyWith(
              fontSize: 18.0,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class KineticTimeWheelEditor extends StatelessWidget {
  const KineticTimeWheelEditor({
    super.key,
    required this.hourController,
    required this.minuteController,
    required this.hour,
    required this.minute,
    required this.isVi,
    required this.onHourSelected,
    required this.onMinuteSelected,
  });

  final FixedExtentScrollController hourController;
  final FixedExtentScrollController minuteController;
  final int hour;
  final int minute;
  final bool isVi;
  final ValueChanged<int> onHourSelected;
  final ValueChanged<int> onMinuteSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    const itemExtent = 40.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: buildKineticWheelLoupe(
            colors: colors,
            itemExtent: itemExtent,
            highContrast: highContrast,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                // Adjustable values must describe both neighboring selections.
                increasedValue: formatTwoDigits(wrapTimeUnit(hour, 1, 24)),
                decreasedValue: formatTwoDigits(wrapTimeUnit(hour, -1, 24)),
                child: KineticWheelPicker(
                  controller: hourController,
                  itemCount: 24,
                  initialItem: hour,
                  itemExtent: itemExtent,
                  looping: true,
                  showSelectionOverlay: false,
                  semanticsLabel: isVi ? 'Giờ' : 'Hour',
                  labelBuilder: formatTwoDigits,
                  onSelectedItemChanged: onHourSelected,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                ':',
                style: KineticTypography.tabular(
                  KineticTypography.headlineLarge.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  platform: platform,
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                increasedValue: formatTwoDigits(wrapTimeUnit(minute, 1, 60)),
                decreasedValue: formatTwoDigits(wrapTimeUnit(minute, -1, 60)),
                child: KineticWheelPicker(
                  controller: minuteController,
                  itemCount: 60,
                  initialItem: minute,
                  itemExtent: itemExtent,
                  looping: true,
                  showSelectionOverlay: false,
                  semanticsLabel: isVi ? 'Phút' : 'Minute',
                  labelBuilder: formatTwoDigits,
                  onSelectedItemChanged: onMinuteSelected,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class KineticTimeSheetActions extends StatelessWidget {
  const KineticTimeSheetActions({
    super.key,
    required this.isVi,
    required this.onCancel,
    required this.onConfirm,
  });

  final bool isVi;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;
    final stacked =
        textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340.0;
    final cancelBtn = KineticButton(
      label: isVi ? 'Hủy' : 'Cancel',
      height: KineticTokens.buttonHeight,
      variant: KineticButtonVariant.secondary,
      onPressed: onCancel,
    );
    final confirmBtn = KineticButton(
      label: isVi ? 'Xác nhận' : 'Confirm',
      icon: BladeIcon.iconDataFor(BladeIconName.check),
      height: KineticTokens.buttonHeight,
      onPressed: onConfirm,
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [confirmBtn, const SizedBox(height: 10.0), cancelBtn],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelBtn),
        const SizedBox(width: 12.0),
        Expanded(flex: 2, child: confirmBtn),
      ],
    );
  }
}

class KineticTimeStepButton extends StatelessWidget {
  const KineticTimeStepButton({
    super.key,
    required this.up,
    required this.label,
    required this.onTap,
    required this.onLongPress,
  });

  final bool up;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        onLongPress: onLongPress,
        haptic: true,
        pressedOpacity: 0.65,
        pressedScale: 0.94,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          child: Container(
            width: 36.0,
            height: 36.0,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.glassInnerSurface(context, subtle: true),
              border: Border.all(
                color: highContrast
                    ? colors.borderControl
                    : colors.glassInnerBorder(context),
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
            child: Center(
              child: CustomPaint(
                size: const Size(14.0, 8.0),
                painter: _ChevronArrowPainter(
                  up: up,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChevronArrowPainter extends CustomPainter {
  const _ChevronArrowPainter({required this.up, required this.color});

  final bool up;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final topY = up ? 1.0 : size.height - 1.0;
    final baseY = up ? size.height - 1.0 : 1.0;
    final path = Path()
      ..moveTo(1.0, baseY)
      ..lineTo(size.width / 2.0, topY)
      ..lineTo(size.width - 1.0, baseY);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ChevronArrowPainter oldDelegate) =>
      oldDelegate.up != up || oldDelegate.color != color;
}
