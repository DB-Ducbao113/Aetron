import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

@immutable
class StopSheetTelemetryCell {
  const StopSheetTelemetryCell({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;
}

class StopSheetTelemetryGrid extends StatelessWidget {
  const StopSheetTelemetryGrid({
    super.key,
    required this.items,
    required this.highContrast,
  });

  final List<StopSheetTelemetryCell> items;
  final bool highContrast;

  Widget _buildCell(
    StopSheetTelemetryCell item,
    KineticColors colors,
    TargetPlatform platform,
  ) {
    final semanticValue = item.unit.isEmpty
        ? item.value
        : '${item.value} ${item.unit}';
    return Semantics(
      container: true,
      label: item.label,
      value: semanticValue,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  item.value,
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.metricSmall.copyWith(
                      color: colors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                    platform: platform,
                  ),
                ),
                if (item.unit.isNotEmpty) ...[
                  const SizedBox(width: 3),
                  Text(
                    item.unit,
                    maxLines: 1,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colors.isDark
                          ? colors.primary
                          : colors.splitFastest,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPairRow(
    StopSheetTelemetryCell left,
    StopSheetTelemetryCell? right,
    KineticColors colors,
    TargetPlatform platform,
  ) => Row(
    children: [
      Expanded(child: _buildCell(left, colors, platform)),
      if (right != null) ...[
        const SizedBox(width: 12),
        const KineticHairline(axis: Axis.vertical, length: 34, thickness: 0.5),
        const SizedBox(width: 12),
        Expanded(child: _buildCell(right, colors, platform)),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final radius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      KineticTokens.spaceMD,
    );
    final sideColor = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (rows.isNotEmpty) {
        rows.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: KineticHairline(thickness: 0.5),
          ),
        );
      }
      final right = i + 1 < items.length ? items[i + 1] : null;
      rows.add(_buildPairRow(items[i], right, colors, platform));
    }

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: sideColor, width: highContrast ? 1.2 : 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}

final Animatable<double> _kDiscardDialogOpacity = CurveTween(
  curve: Curves.easeOutCubic,
);
final Animatable<double> _kDiscardDialogScale = Tween<double>(
  begin: 1.08,
  end: 1.0,
).chain(_kDiscardDialogOpacity);

Future<bool?> showDiscardWorkoutConfirmDialog(
  BuildContext context, {
  required bool isVi,
}) {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final duration = reduceMotion ? Duration.zero : KineticTokens.animFast;
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isVi ? 'Đóng' : 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.48 : 0.28),
    transitionDuration: duration,
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation.drive(_kDiscardDialogOpacity),
        child: ScaleTransition(
          scale: animation.drive(_kDiscardDialogScale),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogCtx, _, _) {
      final colors = dialogCtx.kinetic;
      final fullWidth = shouldStackRecordActions(dialogCtx);
      return alignToRightPaneIfSplit(
        dialogCtx,
        KineticGlassDialog(
          highLegibility: true,
          title: Semantics(
            header: true,
            child: Text(
              isVi ? 'Hủy bỏ buổi tập?' : 'Discard workout?',
              style: KineticTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          content: Text(
            isVi
                ? 'Xóa vĩnh viễn buổi tập đang ghi? Thao tác này không thể hoàn tác.'
                : 'Permanently delete this workout recording? This cannot be undone.',
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
          actions: [
            KineticButton(
              label: isVi ? 'Giữ lại' : 'Keep',
              variant: KineticButtonVariant.secondary,
              isFullWidth: fullWidth,
              preferNativeGlass: false,
              onPressed: () => popRecordRouteIfCurrent(dialogCtx, false),
            ),
            KineticButton(
              label: isVi ? 'Hủy bỏ' : 'Discard',
              variant: KineticButtonVariant.danger,
              isFullWidth: fullWidth,
              preferNativeGlass: false,
              onPressed: () => popRecordRouteIfCurrent(dialogCtx, true),
            ),
          ],
        ),
      );
    },
  );
}
