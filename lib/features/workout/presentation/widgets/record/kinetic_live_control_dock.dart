import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_dock_buttons.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_native_live_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticLiveControlDock extends StatelessWidget {
  const KineticLiveControlDock({
    super.key,
    required this.isPaused,
    required this.isLocked,
    required this.isSaving,
    required this.canToggle,
    required this.isVi,
    required this.onPauseResume,
    required this.onStop,
    required this.onToggleLock,
    this.isLargeMetricsMode = false,
    this.onToggleMetricsMode,
    this.controlHeight = KineticTokens.liveMotionControlMin,
  });

  final bool isPaused;
  final bool isLocked;
  final bool isSaving;
  final bool canToggle;
  final bool isVi;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onToggleLock;
  final bool isLargeMetricsMode;
  final VoidCallback? onToggleMetricsMode;
  final double controlHeight;

  double get _effectiveHeight => controlHeight >= KineticTokens.minTouchTarget
      ? controlHeight
      : KineticTokens.liveMotionControlMin;

  String _lockSemanticLabel() {
    if (isVi) {
      return isLocked ? 'Mở khóa màn hình' : 'Khóa màn hình';
    }
    return isLocked ? 'Unlock screen' : 'Lock screen';
  }

  String _finishSemanticLabel() {
    if (isSaving) {
      return isVi ? 'Đang lưu bài tập' : 'Saving workout';
    }
    return isVi ? 'Kết thúc bài tập' : 'Finish workout';
  }

  String _finishTextLabel() {
    if (isSaving) {
      return isVi ? 'Đang lưu' : 'Saving';
    }
    return isVi ? 'Kết thúc' : 'Finish';
  }

  void _triggerPauseResume() {
    HapticFeedback.mediumImpact();
    onPauseResume();
  }

  void _triggerStop() {
    HapticFeedback.heavyImpact();
    onStop();
  }

  void _triggerLock() {
    HapticFeedback.heavyImpact();
    onToggleLock();
  }

  Color _dockFill(
    BuildContext context,
    KineticColors colors, {
    bool subtle = false,
  }) {
    final opaque =
        colors.highContrast ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    if (!opaque && GlassSurfaceScope.isInsideGlass(context)) {
      return colors.glassInnerSurface(context, subtle: subtle);
    }
    return subtle ? colors.surface3 : colors.surface2;
  }

  Widget _buildLockCircle(BuildContext context, bool highContrast) {
    final colors = context.kinetic;
    final lockedBg = colors.glassInnerTint(
      context,
      colors.primary,
      opaqueFallback: colors.primaryTint,
    );
    final bg = isLocked ? lockedBg : _dockFill(context, colors);
    final defaultBorder = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final border = isLocked ? colors.primary : defaultBorder;
    return RecordDockCircleButton(
      size: _effectiveHeight,
      semanticLabel: _lockSemanticLabel(),
      backgroundColor: bg,
      borderColor: border,
      borderWidth: highContrast || isLocked ? 1.4 : 0.5,
      emphasis: isLocked,
      onTap: _triggerLock,
      icon: BladeIcon(
        BladeIconName.lock,
        size: 20,
        color: isLocked ? colors.primary : colors.textPrimary,
      ),
    );
  }

  Widget _buildFinishCircle(BuildContext context, bool highContrast) {
    final colors = context.kinetic;
    final dangerInk = resolveRecordDangerInk(
      colors,
      highContrast: highContrast,
    );
    final label = _finishSemanticLabel();
    final border = highContrast ? dangerInk : dangerInk.withValues(alpha: 0.45);
    return RecordDockCircleButton(
      size: _effectiveHeight,
      semanticLabel: label,
      tooltip: label,
      backgroundColor: _dockFill(context, colors),
      borderColor: border,
      borderWidth: highContrast ? 1.5 : 0.5,
      onTap: isSaving ? null : _triggerStop,
      icon: isSaving
          ? KineticLoadingIndicator(color: dangerInk, width: 20, height: 6)
          : BladeIcon(BladeIconName.flag, size: 20, color: dangerInk),
    );
  }

  Widget _buildPauseCapsule(BuildContext context, bool highContrast) {
    final colors = context.kinetic;
    final enabled = canToggle && !isSaving;
    final bg = _dockFill(context, colors, subtle: !enabled);
    final fg = enabled ? colors.textPrimary : colors.textSecondary;
    final border = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context, strong: true);
    return RecordDockCapsuleButton(
      height: _effectiveHeight,
      label: isVi ? 'Tạm dừng' : 'Pause',
      semanticLabel: isVi ? 'Tạm dừng bài tập' : 'Pause workout',
      backgroundColor: bg,
      foregroundColor: fg,
      borderColor: border,
      borderWidth: highContrast ? 1.5 : 0.5,
      leading: BladeIcon(BladeIconName.pause, size: 20, color: fg),
      onTap: enabled ? _triggerPauseResume : null,
    );
  }

  Widget _buildResumeCapsule(BuildContext context, bool highContrast) {
    final colors = context.kinetic;
    final enabled = canToggle && !isSaving;
    final bg = enabled
        ? colors.accentFill
        : _dockFill(context, colors, subtle: true);
    final fg = enabled ? const Color(0xFFFFFFFF) : colors.textSecondary;
    final baseBorder = enabled ? bg : colors.glassInnerBorder(context);
    final border = highContrast ? colors.borderControl : baseBorder;
    return RecordDockCapsuleButton(
      height: _effectiveHeight,
      label: isVi ? 'Tiếp tục' : 'Resume',
      semanticLabel: isVi ? 'Tiếp tục bài tập' : 'Resume workout',
      backgroundColor: bg,
      foregroundColor: fg,
      borderColor: border,
      borderWidth: highContrast ? 1.5 : 0.5,
      leading: BladeIcon(BladeIconName.play, size: 20, color: fg),
      onTap: enabled ? _triggerPauseResume : null,
    );
  }

  Widget _buildFinishCapsule(BuildContext context, bool highContrast) {
    final colors = context.kinetic;
    final dangerInk = resolveRecordDangerInk(
      colors,
      highContrast: highContrast,
    );
    final border = highContrast ? dangerInk : dangerInk.withValues(alpha: 0.48);
    return RecordDockCapsuleButton(
      height: _effectiveHeight,
      label: _finishTextLabel(),
      semanticLabel: _finishSemanticLabel(),
      backgroundColor: _dockFill(context, colors),
      foregroundColor: dangerInk,
      borderColor: border,
      borderWidth: highContrast ? 1.5 : 0.5,
      withTouchFinish: true,
      leading: isSaving
          ? KineticLoadingIndicator(color: dangerInk, width: 20, height: 6)
          : BladeIcon(BladeIconName.flag, size: 19, color: dangerInk),
      onTap: isSaving ? null : _triggerStop,
    );
  }

  Widget _buildPausedActions(
    BuildContext context,
    bool highContrast, {
    required bool stacked,
  }) {
    final resume = _buildResumeCapsule(context, highContrast);
    final finish = _buildFinishCapsule(context, highContrast);
    if (stacked) {
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [resume, const SizedBox(height: 8), finish],
        ),
      );
    }
    return Expanded(
      child: Row(
        children: [
          Expanded(flex: 3, child: resume),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: finish),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final canUseNative =
        !colors.highContrast &&
        NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context) &&
        !isSaving;
    if (canUseNative) {
      return KineticNativeLiveDock(
        isPaused: isPaused,
        isLocked: isLocked,
        canToggle: canToggle,
        isVi: isVi,
        controlHeight: _effectiveHeight,
        onPauseResume: onPauseResume,
        onStop: onStop,
        onToggleLock: onToggleLock,
      );
    }
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final shouldStack = shouldStackRecordActions(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackPaused = shouldStack || constraints.maxWidth < 308;
            return Row(
              children: [
                _buildLockCircle(context, highContrast),
                const SizedBox(width: 12),
                if (isSaving)
                  Expanded(child: _buildFinishCapsule(context, highContrast))
                else if (!isPaused) ...[
                  Expanded(child: _buildPauseCapsule(context, highContrast)),
                  const SizedBox(width: 12),
                  _buildFinishCircle(context, highContrast),
                ] else
                  _buildPausedActions(
                    context,
                    highContrast,
                    stacked: stackPaused,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
