import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// V5 control section of the record screen's flat bottom panel.
/// The panel surface / top radius / top border are provided by
/// RecordScreen; this widget renders only the controls row.
///
/// Layout (V5 board grammar):
/// - Running: round lock button · one wide flat primary "Pause" ·
///   round finish (flag) button. All pre-existing actions stay reachable.
/// - Paused: round lock button · primary "Resume" · secondary "Finish"
///   side by side.
/// Every callback, haptic, semantics label and disabled condition is
/// identical to the previous dock — presentation only.
class KineticLiveControlDock extends StatelessWidget {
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
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    if (NativeLiquidGlass.enabledOf(context) && !isSaving) {
      return _buildNativeDock(context, colors);
    }

    if (isPaused && !isSaving) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 10,
            overflowSpacing: 10,
            children: [
              _buildLockButton(colors),
              IntrinsicWidth(child: _buildResumeButton(colors)),
              IntrinsicWidth(child: _buildFinishButton(colors)),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            // 1. Sweat-proof Screen Lock Button (round icon button)
            _buildLockButton(colors),
            const SizedBox(width: 10),

            if (isSaving) ...[
              Expanded(child: _buildFinishButton(colors)),
            ] else ...[
              // 2. One wide flat primary Pause button
              Expanded(child: _buildPauseButton(colors)),
              const SizedBox(width: 10),

              // 3. Finish as a round icon button while running
              _buildFinishIconButton(colors),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNativeDock(BuildContext context, KineticColors colors) {
    Widget action({
      required String label,
      required String symbol,
      required VoidCallback onTap,
      bool prominent = false,
      bool destructive = false,
      bool enabled = true,
      int flex = 1,
    }) {
      final button = SizedBox(
        height: KineticTokens.liveControlHeight,
        child: NativeGlassControl(
          properties: {
            'kind': 'action',
            'label': label,
            'symbol': symbol,
            'prominent': prominent,
            'destructive': destructive,
            'enabled': enabled,
            'accent': colors.primary.toARGB32(),
            'foreground': destructive
                ? colors.tertiary.toARGB32()
                : colors.textPrimary.toARGB32(),
            'dark': colors.isDark,
            'reduceMotion': KineticTokens.reduceMotionOf(context),
          },
          onTap: (_) => onTap(),
        ),
      );
      return flex == 1 ? button : Expanded(flex: flex, child: button);
    }

    final lock = KineticGlassIconButton(
      label: isVi
          ? (isLocked ? 'Mở khóa màn hình' : 'Khóa màn hình')
          : (isLocked ? 'Unlock screen' : 'Lock screen'),
      icon: BladeIcon(
        BladeIconName.lock,
        size: 18,
        color: isLocked ? colors.primary : colors.textPrimary,
      ),
      active: isLocked,
      size: KineticTokens.liveControlHeight,
      onPressed: () {
        HapticFeedback.heavyImpact();
        onToggleLock();
      },
    );

    final finishIcon = KineticGlassIconButton(
      label: isVi ? 'Kết thúc bài tập' : 'Finish workout',
      icon: BladeIcon(BladeIconName.flag, size: 18, color: colors.tertiary),
      size: KineticTokens.liveControlHeight,
      onPressed: () {
        HapticFeedback.heavyImpact();
        onStop();
      },
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            lock,
            const SizedBox(width: 10),
            if (!isPaused) ...[
              Expanded(
                child: action(
                  label: isVi ? 'Tạm dừng' : 'Pause',
                  symbol: 'pause.fill',
                  prominent: true,
                  enabled: canToggle,
                  onTap: () {
                    if (!canToggle) return;
                    HapticFeedback.mediumImpact();
                    onPauseResume();
                  },
                ),
              ),
              const SizedBox(width: 10),
              finishIcon,
            ] else ...[
              action(
                label: isVi ? 'Tiếp tục' : 'Resume',
                symbol: 'play.fill',
                prominent: true,
                enabled: canToggle,
                flex: 3,
                onTap: () {
                  if (!canToggle) return;
                  HapticFeedback.mediumImpact();
                  onPauseResume();
                },
              ),
              const SizedBox(width: 10),
              action(
                label: isVi ? 'Kết thúc' : 'Finish',
                symbol: 'flag.fill',
                destructive: true,
                flex: 2,
                onTap: () {
                  HapticFeedback.heavyImpact();
                  onStop();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLockButton(KineticColors colors) {
    return Semantics(
      label: isVi
          ? (isLocked ? 'Mở khóa màn hình' : 'Khóa màn hình')
          : (isLocked ? 'Unlock screen' : 'Lock screen'),
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.heavyImpact();
            onToggleLock();
          },
          customBorder: const CircleBorder(),
          child: KineticTouchFinish(
            radius: KineticTokens.liveControlHeight / 2,
            emphasis: isLocked,
            child: Container(
              width: KineticTokens.liveControlHeight,
              height: KineticTokens.liveControlHeight,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isLocked
                    ? colors.primary.withValues(alpha: 0.2)
                    : colors.surface2,
                border: Border.all(
                  color: isLocked ? colors.primary : colors.borderSubtle,
                  width: 1.2,
                ),
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.lock,
                  size: 18,
                  color: isLocked ? colors.primary : colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPauseButton(KineticColors colors) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.liveControlHeight,
      ),
      child: Semantics(
        label: isVi ? 'Tạm dừng bài tập' : 'Pause workout',
        button: true,
        child: ElevatedButton.icon(
          onPressed: canToggle && !isSaving
              ? () {
                  HapticFeedback.mediumImpact();
                  onPauseResume();
                }
              : null,
          icon: BladeIcon(
            BladeIconName.pause,
            size: 20,
            color: colors.onPrimary,
          ),
          label: Text(
            isVi ? 'Tạm dừng' : 'Pause',
            style: KineticTypography.unitLabel.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResumeButton(KineticColors colors) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.liveControlHeight,
      ),
      child: Semantics(
        label: isVi ? 'Tiếp tục bài tập' : 'Resume workout',
        button: true,
        child: ElevatedButton.icon(
          onPressed: canToggle && !isSaving
              ? () {
                  HapticFeedback.mediumImpact();
                  onPauseResume();
                }
              : null,
          icon: BladeIcon(
            BladeIconName.play,
            size: 20,
            color: colors.onPrimary,
          ),
          label: Text(
            isVi ? 'Tiếp tục' : 'Resume',
            style: KineticTypography.unitLabel.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinishIconButton(KineticColors colors) {
    return Semantics(
      label: isVi ? 'Kết thúc bài tập' : 'Finish workout',
      button: true,
      excludeSemantics: true,
      child: Tooltip(
        message: isVi ? 'Kết thúc bài tập' : 'Finish workout',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isSaving
                ? null
                : () {
                    HapticFeedback.heavyImpact();
                    onStop();
                  },
            customBorder: const CircleBorder(),
            child: KineticTouchFinish(
              radius: 27,
              enabled: !isSaving,
              child: Container(
                width: KineticTokens.liveControlHeight,
                height: KineticTokens.liveControlHeight,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface2,
                  border: Border.all(color: colors.tertiary, width: 1.4),
                ),
                child: Center(
                  child: isSaving
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.tertiary,
                            ),
                          ),
                        )
                      : BladeIcon(
                          BladeIconName.flag,
                          size: 18,
                          color: colors.tertiary,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinishButton(KineticColors colors) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.liveControlHeight,
      ),
      child: Semantics(
        label: isVi ? 'Kết thúc bài tập' : 'Finish workout',
        button: true,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isSaving
                ? null
                : () {
                    HapticFeedback.heavyImpact();
                    onStop();
                  },
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            child: KineticTouchFinish(
              radius: KineticTokens.radiusPill,
              enabled: !isSaving,
              child: AnimatedContainer(
                duration: KineticTokens.motionTab,
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
                  border: Border.all(color: colors.borderStrong, width: 1.5),
                ),
                child: Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (isSaving)
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.tertiary,
                            ),
                          ),
                        )
                      else
                        BladeIcon(
                          BladeIconName.flag,
                          size: 18,
                          color: colors.tertiary,
                        ),
                      Text(
                        isSaving
                            ? (isVi ? 'Đang lưu' : 'Saving')
                            : (isVi ? 'Kết thúc' : 'Finish'),
                        style: KineticTypography.unitLabel.copyWith(
                          fontWeight: FontWeight.w900,
                          color: colors.tertiary,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
