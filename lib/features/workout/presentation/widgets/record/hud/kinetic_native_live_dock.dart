import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticNativeLiveDock extends StatelessWidget {
  const KineticNativeLiveDock({
    super.key,
    required this.isPaused,
    required this.isLocked,
    required this.canToggle,
    required this.isVi,
    required this.controlHeight,
    required this.onPauseResume,
    required this.onStop,
    required this.onToggleLock,
  });

  final bool isPaused;
  final bool isLocked;
  final bool canToggle;
  final bool isVi;
  final double controlHeight;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;
  final VoidCallback onToggleLock;

  void _triggerPauseResume() {
    HapticFeedback.mediumImpact();
    onPauseResume();
  }

  void _triggerStop() {
    HapticFeedback.heavyImpact();
    onStop();
  }

  Widget _buildIconOrb(
    BuildContext context,
    KineticColors colors, {
    required String label,
    required String symbol,
    required Color foreground,
    required VoidCallback onTap,
    bool active = false,
  }) => SizedBox.square(
    dimension: controlHeight,
    child: NativeGlassControl(
      properties: <String, Object?>{
        'kind': 'button',
        'surfaceStyle': 'regular',
        'label': label,
        'symbol': symbol,
        'iconSize': 20.0,
        'visualSize': controlHeight,
        'active': active,
        'accent': colors.accentFill.toARGB32(),
        'foreground': foreground.toARGB32(),
        'dark': colors.isDark,
        'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
      },
      onTap: (_) => onTap(),
    ),
  );

  Widget _buildActionCapsule(
    BuildContext context,
    KineticColors colors, {
    required String label,
    required String accessibilityLabel,
    required String symbol,
    required VoidCallback onTap,
    bool prominent = false,
    bool destructive = false,
    bool enabled = true,
  }) {
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final resolvedDestructiveFill = prominent
        ? colors.destructiveFill
        : resolveRecordDangerInk(colors, highContrast: highContrast);
    return SizedBox(
      height: controlHeight,
      child: NativeGlassControl(
        properties: <String, Object?>{
          'kind': 'action',
          'surfaceStyle': 'regular',
          'label': label,
          'accessibilityLabel': accessibilityLabel,
          'symbol': symbol,
          'prominent': prominent,
          'destructive': destructive,
          'enabled': enabled,
          'accent': colors.accentFill.toARGB32(),
          'destructiveFill': resolvedDestructiveFill.toARGB32(),
          'foreground': colors.textPrimary.toARGB32(),
          'dark': colors.isDark,
          'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
        },
        onTap: (_) {
          if (enabled) {
            onTap();
          }
        },
      ),
    );
  }

  String _lockLabel() {
    if (isVi) {
      return isLocked ? 'Mở khóa màn hình' : 'Khóa màn hình';
    }
    return isLocked ? 'Unlock screen' : 'Lock screen';
  }

  Widget _buildRunningControls(BuildContext context, KineticColors colors) {
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final dangerInk = resolveRecordDangerInk(
      colors,
      highContrast: highContrast,
    );
    return Expanded(
      child: Row(
        children: [
          Expanded(
            child: _buildActionCapsule(
              context,
              colors,
              label: isVi ? 'Tạm dừng' : 'Pause',
              accessibilityLabel: isVi ? 'Tạm dừng bài tập' : 'Pause workout',
              symbol: 'pause.fill',
              enabled: canToggle,
              onTap: _triggerPauseResume,
            ),
          ),
          const SizedBox(width: 12),
          _buildIconOrb(
            context,
            colors,
            label: isVi ? 'Kết thúc bài tập' : 'Finish workout',
            symbol: 'flag.fill',
            foreground: dangerInk,
            onTap: _triggerStop,
          ),
        ],
      ),
    );
  }

  Widget _buildPausedControls(
    BuildContext context,
    KineticColors colors, {
    required bool stacked,
  }) {
    final resume = _buildActionCapsule(
      context,
      colors,
      label: isVi ? 'Tiếp tục' : 'Resume',
      accessibilityLabel: isVi ? 'Tiếp tục bài tập' : 'Resume workout',
      symbol: 'play.fill',
      prominent: true,
      enabled: canToggle,
      onTap: _triggerPauseResume,
    );
    final finish = _buildActionCapsule(
      context,
      colors,
      label: isVi ? 'Kết thúc' : 'Finish',
      accessibilityLabel: isVi ? 'Kết thúc bài tập' : 'Finish workout',
      symbol: 'flag.fill',
      destructive: true,
      onTap: _triggerStop,
    );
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
    final lock = _buildIconOrb(
      context,
      colors,
      label: _lockLabel(),
      symbol: BladeIcon.sfSymbolFor(BladeIconName.lock, active: isLocked),
      foreground: isLocked ? colors.primary : colors.textPrimary,
      active: isLocked,
      onTap: () {
        HapticFeedback.heavyImpact();
        onToggleLock();
      },
    );
    final shouldStack = shouldStackRecordActions(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackPaused = shouldStack || constraints.maxWidth < 308;
            final controls = isPaused
                ? _buildPausedControls(context, colors, stacked: stackPaused)
                : _buildRunningControls(context, colors);
            return Row(children: [lock, const SizedBox(width: 12), controls]);
          },
        ),
      ),
    );
  }
}
