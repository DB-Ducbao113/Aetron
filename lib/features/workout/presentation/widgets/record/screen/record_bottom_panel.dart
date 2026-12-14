import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod_debug_pill.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_top_floating_hud_slot.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordMapUtilityRow extends ConsumerWidget {
  const RecordMapUtilityRow({
    super.key,
    required this.isVi,
    required this.hasTileError,
    required this.onLocatePressed,
    this.showLocate = true,
  });

  final bool isVi;
  final bool hasTileError;
  final VoidCallback onLocatePressed;
  final bool showLocate;

  Widget _buildLeftAccessory(WidgetRef ref) {
    if (kFieldBenchmarkMode) {
      return FittedBox(
        alignment: AlignmentDirectional.centerStart,
        fit: BoxFit.scaleDown,
        child: IodDebugPill(isVi: isVi),
      );
    }
    if (kIodGroundTruthControlsEnabled) {
      final envHint = ref.watch(
        workoutSessionProvider.select((s) => s.environmentHint),
      );
      return WorkoutEnvironmentBadge(environmentHint: envHint, isVi: isVi);
    }
    if (hasTileError) {
      return RecordOfflineTilePill(isVi: isVi);
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewPad = MediaQuery.viewPaddingOf(context);
    final startPad = viewPad.left > 0 ? viewPad.left + 8.0 : 16.0;
    final endPad = viewPad.right > 0 ? viewPad.right + 8.0 : 16.0;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(startPad, 0, endPad, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _buildLeftAccessory(ref),
            ),
          ),
          if (showLocate) ...[
            const SizedBox(width: 12),
            RecordLocateLayer(isVi: isVi, onPressed: onLocatePressed),
          ],
        ],
      ),
    );
  }
}

class RecordBottomPanel extends StatelessWidget {
  const RecordBottomPanel({
    super.key,
    required this.activityType,
    required this.useMetricUnits,
    required this.currentLang,
    required this.isLargeMetricsMode,
    required this.isCompactHeight,
    required this.isLocked,
    required this.hasTileError,
    required this.onExpandMetrics,
    required this.onLocatePressed,
    required this.onPauseResume,
    required this.onStop,
    required this.onToggleLock,
  });

  final String activityType;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool isLargeMetricsMode;
  final bool isCompactHeight;
  final bool isLocked;
  final bool hasTileError;
  final VoidCallback onExpandMetrics;
  final VoidCallback onLocatePressed;
  final ValueChanged<RecordingState> onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onToggleLock;

  void _handleVerticalDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity;
    if (velocity != null && velocity.isFinite && velocity < -260.0) {
      onExpandMetrics();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final canBlur = !opaque && KineticGlassSurface.canRenderGlass(context);
    final viewPad = MediaQuery.viewPaddingOf(context);
    final panelMargin = EdgeInsets.fromLTRB(
      10,
      0,
      10,
      math.max(10.0, viewPad.bottom),
    );
    final panelRadius = KineticTokens.adaptiveShellBorderRadius(
      context,
      symmetricRadius: KineticTokens.radiusHero,
      flushBottom: false,
    );
    final rimColor = resolveMapGlassBorder(colors, highContrast: highContrast);
    final panelFill = resolveMapGlassFill(
      colors,
      opaque: !canBlur,
      lightAlpha: 0.90,
      darkAlpha: 0.86,
    );

    final inner = NativeLiquidGlassScope(
      enabled: false,
      child: GlassSurfaceScope(
        insideGlass: canBlur,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: panelFill,
            shape: RoundedSuperellipseBorder(
              borderRadius: panelRadius,
              side: BorderSide(
                color: rimColor,
                width: highContrast ? 1.5 : 0.75,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isLargeMetricsMode)
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragEnd: _handleVerticalDrag,
                  child: RecordMiniMetricsLayer(
                    activityType: activityType,
                    useMetricUnits: useMetricUnits,
                    currentLang: currentLang,
                    compact: isCompactHeight,
                    onExpand: onExpandMetrics,
                  ),
                ),
              MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: RecordControlDockLayer(
                  isLocked: isLocked,
                  isVi: isVi,
                  onPauseResume: onPauseResume,
                  onStop: onStop,
                  onToggleLock: onToggleLock,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final framed = ClipRSuperellipse(
      borderRadius: panelRadius,
      child: canBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurPill,
                sigmaY: KineticTokens.blurPill,
              ),
              child: CustomPaint(
                foregroundPainter: OpticalEdgePainter(
                  radius: KineticTokens.radiusHero,
                  customBorderRadius: panelRadius,
                  dark: colors.isDark,
                ),
                child: inner,
              ),
            )
          : inner,
    );

    final shadows = opaque || colors.isDark
        ? null
        : KineticTokens.shadowGlassPanel(const Color(0xFF0F172A));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isLargeMetricsMode) ...[
          RecordMapUtilityRow(
            isVi: isVi,
            hasTileError: hasTileError,
            onLocatePressed: onLocatePressed,
          ),
          const SizedBox(height: 8),
        ],
        Container(
          margin: panelMargin,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(borderRadius: panelRadius),
            shadows: shadows,
          ),
          child: framed,
        ),
      ],
    );
  }
}
