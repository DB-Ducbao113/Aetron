import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class WorkoutEnvironmentBadge extends StatelessWidget {
  const WorkoutEnvironmentBadge({
    super.key,
    required this.environmentHint,
    required this.isVi,
  });

  final String environmentHint;
  final bool isVi;

  Widget _buildPillSurface({
    required KineticColors colors,
    required IodToneSpec tone,
    required IndoorOutdoorState state,
    required String label,
    required bool highContrast,
  }) {
    final isDashed = state == IndoorOutdoorState.unknown;
    final strokeWidth = highContrast ? 1.2 : 0.5;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(tone.icon, size: 15, color: tone.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (kIodGroundTruthControlsEnabled) ...[
            const SizedBox(width: 6),
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tone.accent,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 5),
              ),
            ),
          ],
        ],
      ),
    );
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: tone.surface,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: isDashed
            ? null
            : Border.all(color: tone.border, width: strokeWidth),
      ),
      child: content,
    );
    if (!isDashed) {
      return pill;
    }
    return CustomPaint(
      foregroundPainter: _DashedPillBorderPainter(
        color: tone.border,
        strokeWidth: strokeWidth,
      ),
      child: pill,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final state = IndoorOutdoorState.fromCode(environmentHint);
    final label = resolveIodBadgeDisplayLabel(state, isVi: isVi);
    final tone = iodStateTone(state, colors, highContrast: highContrast);
    final semanticTitle = isVi ? 'Môi trường: $label' : 'Environment: $label';
    final pill = _buildPillSurface(
      colors: colors,
      tone: tone,
      state: state,
      label: label,
      highContrast: highContrast,
    );

    if (!kIodGroundTruthControlsEnabled) {
      return Semantics(
        label: semanticTitle,
        readOnly: true,
        excludeSemantics: true,
        child: pill,
      );
    }

    void handleTap() {
      unawaited(openIodGroundTruthSheet(context, isVi: isVi));
    }

    final tapHint = isVi
        ? 'Chạm để mở bảng gắn nhãn thử nghiệm'
        : 'Tap to open label sheet';

    return KineticPressable(
      onTap: handleTap,
      haptic: true,
      pressedOpacity: 0.80,
      pressedScale: 0.97,
      minHeight: KineticTokens.minTouchTarget,
      padding: const EdgeInsets.symmetric(horizontal: 3.0),
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Semantics(
        button: true,
        enabled: true,
        label: semanticTitle,
        hint: tapHint,
        excludeSemantics: true,
        onTap: handleTap,
        child: Center(widthFactor: 1.0, child: pill),
      ),
    );
  }
}

class _DashedPillBorderPainter extends CustomPainter {
  const _DashedPillBorderPainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  static const double _dashLength = 4.5;
  static const double _gapLength = 3.0;

  Rect? _resolveStrokeRect(Size size) {
    final hasValidInput =
        size.width.isFinite &&
        size.height.isFinite &&
        strokeWidth.isFinite &&
        strokeWidth > 0.0 &&
        size.width > strokeWidth &&
        size.height > strokeWidth;
    if (!hasValidInput) {
      return null;
    }
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final hasValidRect =
        rect.width.isFinite &&
        rect.height.isFinite &&
        rect.width > 0.0 &&
        rect.height > 0.0;
    return hasValidRect ? rect : null;
  }

  void _appendDashedMetric(Path target, PathMetric metric, double total) {
    var distance = 0.0;
    while (distance < total) {
      final end = math.min(distance + _dashLength, total);
      target.addPath(metric.extractPath(distance, end), Offset.zero);
      distance += _dashLength + _gapLength;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = _resolveStrokeRect(size);
    if (rect == null) {
      return;
    }
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.shortestSide / 2),
    );
    final source = Path()..addRRect(rrect);
    final dashed = Path();
    for (final metric in source.computeMetrics()) {
      final total = metric.length;
      if (!total.isFinite || total <= 0.0) {
        continue;
      }
      _appendDashedMetric(dashed, metric, total);
    }
    canvas.drawPath(
      dashed,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _DashedPillBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
