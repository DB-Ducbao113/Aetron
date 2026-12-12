import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_status_explainer_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_unified_status_pill.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_top_bar_labels.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

String recordDistanceSourceLabel({
  required String source,
  required bool isGpsWeak,
  required bool isVi,
}) {
  if (source == 'step_fallback') {
    return isVi ? 'Bước chân' : 'Pedometer';
  }
  if (source == 'unavailable') {
    return isVi ? 'Chưa đo' : 'No distance';
  }
  if (isGpsWeak) {
    return isVi ? 'GPS Yếu' : 'Weak GPS';
  }
  return isVi ? 'GPS Mạnh' : 'GPS Good';
}

class KineticLiveTopBar extends StatefulWidget {
  const KineticLiveTopBar({
    super.key,
    required this.activityType,
    required this.isOutdoor,
    required this.isGpsWeak,
    this.distanceSource,
    required this.isAutoPaused,
    required this.isPaused,
    this.pausedCountdownSeconds,
    required this.isLargeMetricsMode,
    required this.isVi,
    required this.onToggleMetricsMode,
    this.environmentHint,
    this.showMetricsToggle = true,
    this.animateInTests = false,
  });

  final String activityType;
  final bool isOutdoor;
  final bool isGpsWeak;
  final String? distanceSource;
  final bool isAutoPaused;
  final bool isPaused;
  final int? pausedCountdownSeconds;
  final bool isLargeMetricsMode;
  final bool isVi;
  final VoidCallback onToggleMetricsMode;
  final String? environmentHint;
  final bool showMetricsToggle;
  @visibleForTesting
  final bool animateInTests;

  @override
  State<KineticLiveTopBar> createState() => _KineticLiveTopBarState();
}

class _KineticLiveTopBarState extends State<KineticLiveTopBar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulseController;
  late final CurvedAnimation _pulseCurve;
  late final Animation<double> _pulseAnimation;
  bool _appForeground = true;
  bool _reduceMotion = false;
  bool _isExplainerOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1.0,
    );
    _pulseCurve = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );
    _pulseAnimation = Tween<double>(begin: 0.35, end: 1.0).animate(_pulseCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant KineticLiveTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_appForeground != active) {
      _appForeground = active;
      _syncPulse();
    }
  }

  void _syncPulse() {
    final shouldPulse =
        _appForeground &&
        !_reduceMotion &&
        (!isFlutterTest || widget.animateInTests) &&
        !widget.isPaused &&
        !widget.isAutoPaused;
    if (shouldPulse && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
      return;
    }
    if (!shouldPulse && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 1.0;
    }
  }

  Future<void> _openExplainer(String source) async {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (_isExplainerOpen || !isCurrent) {
      return;
    }
    _isExplainerOpen = true;
    try {
      await showLiveStatusExplainerSheet(
        context,
        source: source,
        isGpsWeak: widget.isGpsWeak,
        isVi: widget.isVi,
        environmentHint: widget.environmentHint,
      );
    } finally {
      _isExplainerOpen = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseCurve.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final source =
        widget.distanceSource ?? (widget.isOutdoor ? 'gps' : 'step_fallback');
    final sourceLabel = recordDistanceSourceLabel(
      source: source,
      isGpsWeak: widget.isGpsWeak,
      isVi: widget.isVi,
    );
    final isAlertState = widget.isPaused || widget.isAutoPaused;
    final pulseColor = isAlertState
        ? resolveRecordWarningInk(colors, highContrast: highContrast)
        : colors.primary;
    final statusText = resolveRecordTopStatusText(
      activityType: widget.activityType,
      source: source,
      environmentHint: widget.environmentHint,
      isPaused: widget.isPaused,
      isAutoPaused: widget.isAutoPaused,
      isGpsWeak: widget.isGpsWeak,
      isVi: widget.isVi,
      pausedCountdownSeconds: widget.pausedCountdownSeconds,
    );
    final sourceColor = resolveRecordSourceColor(
      source: source,
      isOutdoor: widget.isOutdoor,
      isGpsWeak: widget.isGpsWeak,
      colors: colors,
      highContrast: highContrast,
    );
    final environmentIcon = resolveRecordEnvironmentIcon(
      environmentHint: widget.environmentHint,
      isPaused: widget.isPaused,
      isAutoPaused: widget.isAutoPaused,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return BackdropGroup(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTight =
              constraints.maxWidth < 332 ||
              (constraints.maxWidth < 360 && textScale >= 1.35);
          final iconOnlyToggle =
              constraints.maxWidth < 312 || textScale >= 1.55;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                flex: iconOnlyToggle ? 4 : 3,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1.0,
                  child: LiveUnifiedStatusPill(
                    statusText: statusText,
                    source: source,
                    sourceLabel: sourceLabel,
                    sourceColor: sourceColor,
                    pulseColor: pulseColor,
                    pulseAnimation: _pulseAnimation,
                    isAlertState: isAlertState,
                    highContrast: highContrast,
                    opaque: opaque,
                    compactText: isTight,
                    isVi: widget.isVi,
                    environmentIcon: environmentIcon,
                    onTap: () => guardRecordAsync(
                      _openExplainer(source),
                      'LiveStatusExplainer',
                    ),
                  ),
                ),
              ),
              if (widget.showMetricsToggle) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: iconOnlyToggle ? 1 : 2,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: 1.0,
                    child: LiveMetricsModePill(
                      isLargeMetricsMode: widget.isLargeMetricsMode,
                      isVi: widget.isVi,
                      highContrast: highContrast,
                      opaque: opaque,
                      iconOnly: iconOnlyToggle,
                      onTap: widget.onToggleMetricsMode,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
