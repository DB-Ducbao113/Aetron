import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_lock_hold_control.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_lock_metrics_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RecordScreenLockOverlay extends StatefulWidget {
  const RecordScreenLockOverlay({
    super.key,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    required this.onUnlock,
  });

  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final VoidCallback onUnlock;

  @override
  State<RecordScreenLockOverlay> createState() =>
      _RecordScreenLockOverlayState();
}

class _RecordScreenLockOverlayState extends State<RecordScreenLockOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _kHoldDuration = Duration(milliseconds: 1200);

  late final AnimationController _holdController;
  int? _activePointer;
  bool _confirmOpen = false;
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _holdController = AnimationController(vsync: this, duration: _kHoldDuration)
      ..addStatusListener(_onHoldStatus);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_unlocked) {
      _activePointer = null;
      _holdController.stop();
      _holdController.value = 0.0;
    }
  }

  void _onHoldStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_unlocked && mounted) {
      _unlocked = true;
      _activePointer = null;
      HapticFeedback.mediumImpact();
      widget.onUnlock();
    }
  }

  void _beginHold(int pointer) {
    if (_activePointer != null || _unlocked) {
      return;
    }
    _activePointer = pointer;
    HapticFeedback.lightImpact();
    guardRecordAsync(
      _holdController.forward(from: _holdController.value),
      'RecordLockHold',
    );
  }

  void _cancelHold(int pointer) {
    if (_activePointer != pointer || _unlocked) {
      return;
    }
    _activePointer = null;
    guardRecordAsync(_holdController.reverse(), 'RecordLockCancel');
  }

  Future<void> _openAccessibleUnlockConfirm() async {
    if (_confirmOpen || _unlocked) {
      return;
    }
    _confirmOpen = true;
    bool? confirmed;
    try {
      confirmed = await showRecordUnlockConfirmDialog(
        context,
        isVi: widget.isVi,
      );
    } finally {
      _confirmOpen = false;
    }
    if (confirmed == true && mounted && !_unlocked) {
      _unlocked = true;
      HapticFeedback.mediumImpact();
      widget.onUnlock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _holdController
      ..removeStatusListener(_onHoldStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final ringColor = resolveRecordWarningInk(
      colors,
      highContrast: highContrast,
    );
    final title = widget.isVi ? 'Màn hình đã khóa' : 'Screen locked';
    final backdropColor = opaque
        ? colors.background
        : colors.background.withValues(alpha: 0.82);

    final content = GlassSurfaceScope(
      insideGlass: !opaque,
      child: Builder(
        builder: (glassContext) {
          final cardBorder = highContrast
              ? colors.borderControl
              : colors.glassInnerBorder(glassContext);
          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RecordLockMetricsCard(
                        activityType: widget.activityType,
                        useMetricUnits: widget.useMetricUnits,
                        isVi: widget.isVi,
                        highContrast: highContrast,
                      ),
                      const SizedBox(height: 24),
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.glassInnerSurface(glassContext),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(
                              KineticTokens.radiusHero,
                            ),
                            side: BorderSide(
                              color: cardBorder,
                              width: highContrast ? 1.5 : 0.5,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: KineticTypography.headlineSmall
                                      .copyWith(
                                        color: colors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              RecordLockHoldControl(
                                controller: _holdController,
                                isVi: widget.isVi,
                                reduceMotion: reduceMotion,
                                highContrast: highContrast,
                                ringColor: ringColor,
                                onBeginHold: _beginHold,
                                onCancelHold: _cancelHold,
                              ),
                              const SizedBox(height: 16),
                              KineticButton(
                                label: widget.isVi ? 'Mở khóa' : 'Unlock',
                                variant: KineticButtonVariant.secondary,
                                isFullWidth: false,
                                preferNativeGlass: false,
                                onPressed: () => guardRecordAsync(
                                  _openAccessibleUnlockConfirm(),
                                  'RecordUnlockConfirm',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    final tintedLayer = ColoredBox(
      color: backdropColor,
      child: alignToRightPaneIfSplit(context, content),
    );
    final backdrop = opaque
        ? tintedLayer
        : ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurPill,
                sigmaY: KineticTokens.blurPill,
              ),
              child: tintedLayer,
            ),
          );

    return BlockSemantics(
      blocking: true,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: Listener(behavior: HitTestBehavior.opaque, child: backdrop),
      ),
    );
  }
}
