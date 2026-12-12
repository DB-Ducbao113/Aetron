import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordLockMetricsCard extends ConsumerWidget {
  const RecordLockMetricsCard({
    super.key,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    required this.highContrast,
  });

  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final bool highContrast;

  Widget _buildColumn(
    KineticColors colors,
    TargetPlatform platform, {
    required String label,
    required String value,
  }) => Expanded(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.caption.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: KineticTypography.tabular(
              KineticTypography.metricSmall.copyWith(color: colors.textPrimary),
              platform: platform,
            ),
          ),
        ),
      ],
    ),
  );

  String _thirdLabel(bool isCycling) {
    if (isCycling) {
      return isVi ? 'Tốc độ' : 'Speed';
    }
    return isVi ? 'Nhịp độ' : 'Pace';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final slice = ref.watch(
      workoutSessionProvider.select(
        (s) => (
          s.distanceMeters,
          s.durationSeconds,
          s.speedKmh,
          s.recordingSource,
        ),
      ),
    );
    final distance = formatLiveDistance(
      distanceMeters: slice.$1,
      useMetricUnits: useMetricUnits,
      distanceSource: slice.$4,
      isVi: isVi,
    );
    final clock = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(slice.$2),
    );
    final isCycling = ActivityVisualSpec.isCyclingType(activityType);
    final safeSpeed = safeNonNegativeFinite(slice.$3);
    final convertedSpeed = useMetricUnits
        ? safeSpeed
        : safeNonNegativeFinite(WorkoutFormatters.kmhToMph(safeSpeed));
    final speedUnit = WorkoutFormatters.speedUnitLabel(
      useMetric: useMetricUnits,
    );
    final paceOrSpeed = isCycling
        ? '${convertedSpeed.toStringAsFixed(1)} $speedUnit'
        : WorkoutFormatters.formatPaceFromSpeedKmh(
            safeSpeed,
            useMetric: useMetricUnits,
          );
    final distDisplay = distance.unitText.isEmpty
        ? distance.valueText
        : '${distance.valueText} ${distance.unitText}';

    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusHero),
          side: BorderSide(
            color: highContrast
                ? colors.borderControl
                : colors.glassInnerBorder(context),
            width: highContrast ? 1.5 : 0.5,
          ),
        ),
        shadows: highContrast || insideGlass
            ? null
            : KineticTokens.shadowPanel(Colors.black),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          children: [
            _buildColumn(
              colors,
              platform,
              label: isVi ? 'Quãng đường' : 'Distance',
              value: distDisplay,
            ),
            const KineticHairline(axis: Axis.vertical, length: 30),
            _buildColumn(
              colors,
              platform,
              label: isVi ? 'Thời gian' : 'Time',
              value: clock,
            ),
            const KineticHairline(axis: Axis.vertical, length: 30),
            _buildColumn(
              colors,
              platform,
              label: _thirdLabel(isCycling),
              value: paceOrSpeed,
            ),
          ],
        ),
      ),
    );
  }
}

class HoldUnlockArcPainter extends CustomPainter {
  const HoldUnlockArcPainter({
    required this.progress,
    required this.color,
    this.trackColor,
  });

  final double progress;
  final Color color;
  final Color? trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.5;
    if (!size.width.isFinite ||
        !size.height.isFinite ||
        size.shortestSide <= stroke) {
      return;
    }
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final resolvedTrack = trackColor;
    if (resolvedTrack != null) {
      canvas.drawArc(
        rect,
        0.0,
        math.pi * 2,
        false,
        Paint()
          ..color = resolvedTrack
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }
    final clamped = safeUnitProgress(progress, 1.0);
    if (clamped <= 0.001) {
      return;
    }
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * clamped,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant HoldUnlockArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

final Animatable<double> _kUnlockDialogOpacity = CurveTween(
  curve: Curves.easeOutCubic,
);
final Animatable<double> _kUnlockDialogScale = Tween<double>(
  begin: 1.08,
  end: 1.0,
).chain(_kUnlockDialogOpacity);

Future<bool?> showRecordUnlockConfirmDialog(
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
        opacity: animation.drive(_kUnlockDialogOpacity),
        child: ScaleTransition(
          scale: animation.drive(_kUnlockDialogScale),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogCtx, _, _) {
      final colors = dialogCtx.kinetic;
      final fullWidth = shouldStackRecordActions(dialogCtx);
      final title = isVi ? 'Xác nhận mở khóa màn hình?' : 'Unlock screen?';
      final body = isVi
          ? 'Các nút điều khiển bài tập sẽ hoạt động trở lại.'
          : 'Workout touch controls will be enabled again.';
      return alignToRightPaneIfSplit(
        dialogCtx,
        KineticGlassDialog(
          highLegibility: true,
          title: Semantics(
            header: true,
            child: Text(
              title,
              style: KineticTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          content: Text(
            body,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
            ),
          ),
          actions: [
            KineticButton(
              label: isVi ? 'Giữ khóa' : 'Keep locked',
              variant: KineticButtonVariant.secondary,
              isFullWidth: fullWidth,
              preferNativeGlass: false,
              onPressed: () => popRecordRouteIfCurrent(dialogCtx, false),
            ),
            KineticButton(
              label: isVi ? 'Mở khóa' : 'Unlock',
              variant: KineticButtonVariant.primary,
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
