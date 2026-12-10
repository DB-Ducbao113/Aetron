import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_lock_metrics_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const double _kHoldDiscDiameter = 88.0;
const double _kHoldDiscRadius = _kHoldDiscDiameter / 2.0;
const double _kHoldCancelSlop = 12.0;
const double _kHoldCancelRadius = _kHoldDiscRadius + _kHoldCancelSlop;

class RecordLockHoldControl extends StatelessWidget {
  const RecordLockHoldControl({
    super.key,
    required this.controller,
    required this.isVi,
    required this.reduceMotion,
    required this.highContrast,
    required this.ringColor,
    required this.onBeginHold,
    required this.onCancelHold,
  });

  final Animation<double> controller;
  final bool isVi;
  final bool reduceMotion;
  final bool highContrast;
  final Color ringColor;
  final ValueChanged<int> onBeginHold;
  final ValueChanged<int> onCancelHold;

  void _handlePointerMove(BuildContext context, PointerMoveEvent event) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return;
    }
    final discCenter = Offset(renderObject.size.width / 2.0, _kHoldDiscRadius);
    if ((event.localPosition - discCenter).distance > _kHoldCancelRadius) {
      onCancelHold(event.pointer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final holdLabel = isVi ? 'Giữ 1,2 giây để mở khóa' : 'Hold 1.2s to unlock';
    final effectiveHighContrast =
        highContrast ||
        colors.highContrast ||
        NativeLiquidGlass.increaseContrastOf(context);
    final useGlassInner =
        !effectiveHighContrast &&
        !NativeLiquidGlass.reduceTransparencyOf(context) &&
        GlassSurfaceScope.isInsideGlass(context);
    final discColor = useGlassInner
        ? colors.glassInnerSurface(context)
        : colors.surface2;
    final borderColor = effectiveHighContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final trackColor = effectiveHighContrast
        ? colors.borderControl.withValues(alpha: 0.45)
        : ringColor.withValues(alpha: colors.isDark ? 0.24 : 0.18);
    return Semantics(
      button: true,
      label: holdLabel,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => onBeginHold(event.pointer),
        onPointerMove: (event) => _handlePointerMove(context, event),
        onPointerUp: (event) => onCancelHold(event.pointer),
        onPointerCancel: (event) => onCancelHold(event.pointer),
        child: AnimatedBuilder(
          animation: controller,
          builder: (_, _) {
            final value = safeUnitProgress(controller.value, 1.0);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: _kHoldDiscDiameter,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: discColor,
                          border: reduceMotion || effectiveHighContrast
                              ? Border.all(
                                  color: borderColor,
                                  width: effectiveHighContrast ? 1.5 : 0.75,
                                )
                              : null,
                        ),
                        child: const SizedBox.expand(),
                      ),
                      if (!reduceMotion)
                        Positioned.fill(
                          child: CustomPaint(
                            painter: HoldUnlockArcPainter(
                              progress: value,
                              color: ringColor,
                              trackColor: trackColor,
                            ),
                          ),
                        ),
                      BladeIcon(BladeIconName.lock, size: 32, color: ringColor),
                    ],
                  ),
                ),
                if (reduceMotion) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 180,
                    child: KineticProgressTrack(
                      progress: value,
                      height: 6,
                      fillColor: ringColor,
                      duration: Duration.zero,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  holdLabel,
                  textAlign: TextAlign.center,
                  style: KineticTypography.label.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
