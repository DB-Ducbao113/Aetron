import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/stop_sheet_telemetry_builder.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/stop_sheet_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Future<bool?> showKineticWorkoutStopConfirmation(
  BuildContext context, {
  required double distanceMeters,
  required int durationSeconds,
  required int caloriesBurned,
  required double speedKmh,
  required String activityType,
  required bool useMetricUnits,
  required bool isVi,
  double? avgSpeedKmh,
  String distanceSource = 'gps',
  bool caloriesAvailable = true,
  bool caloriesLessThanOne = false,
  VoidCallback? onDiscard,
}) {
  HapticFeedback.mediumImpact();
  return showKineticGlassSheet<bool>(
    context: context,
    builder: (ctx) => alignToRightPaneIfSplit(
      ctx,
      KineticWorkoutStopSheet(
        distanceMeters: distanceMeters,
        durationSeconds: durationSeconds,
        caloriesBurned: caloriesBurned,
        speedKmh: speedKmh,
        avgSpeedKmh: avgSpeedKmh,
        distanceSource: distanceSource,
        caloriesAvailable: caloriesAvailable,
        caloriesLessThanOne: caloriesLessThanOne,
        activityType: activityType,
        useMetricUnits: useMetricUnits,
        isVi: isVi,
        onDiscard: onDiscard,
      ),
    ),
  );
}

class KineticWorkoutStopSheet extends StatefulWidget {
  const KineticWorkoutStopSheet({
    super.key,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.caloriesBurned,
    required this.speedKmh,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    this.avgSpeedKmh,
    this.distanceSource = 'gps',
    this.caloriesAvailable = true,
    this.caloriesLessThanOne = false,
    this.onDiscard,
  });

  final double distanceMeters;
  final int durationSeconds;
  final int caloriesBurned;
  final double speedKmh;
  final double? avgSpeedKmh;
  final String distanceSource;
  final bool caloriesAvailable;
  final bool caloriesLessThanOne;
  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final VoidCallback? onDiscard;

  @override
  State<KineticWorkoutStopSheet> createState() =>
      _KineticWorkoutStopSheetState();
}

class _KineticWorkoutStopSheetState extends State<KineticWorkoutStopSheet> {
  bool _isDiscarding = false;

  List<StopSheetTelemetryCell> _buildTelemetryItems() =>
      buildStopSheetTelemetryItems(
        distanceMeters: widget.distanceMeters,
        durationSeconds: widget.durationSeconds,
        caloriesBurned: widget.caloriesBurned,
        speedKmh: widget.speedKmh,
        avgSpeedKmh: widget.avgSpeedKmh,
        distanceSource: widget.distanceSource,
        caloriesAvailable: widget.caloriesAvailable,
        caloriesLessThanOne: widget.caloriesLessThanOne,
        activityType: widget.activityType,
        useMetricUnits: widget.useMetricUnits,
        isVi: widget.isVi,
      );

  Future<void> _handleDiscard() async {
    final handler = widget.onDiscard;
    if (handler == null || _isDiscarding) {
      return;
    }
    final navigator = Navigator.maybeOf(context);
    final route = ModalRoute.of(context);
    _isDiscarding = true;
    var didPop = false;
    try {
      final confirmed = await showDiscardWorkoutConfirmDialog(
        context,
        isVi: widget.isVi,
      );
      final canPop =
          confirmed == true &&
          navigator != null &&
          navigator.mounted &&
          (route?.isCurrent ?? false) &&
          navigator.canPop();
      if (canPop) {
        navigator.pop(false);
        didPop = true;
      }
    } finally {
      _isDiscarding = false;
    }
    if (didPop) {
      handler();
    }
  }

  void _popWithResult(bool value) {
    if (_isDiscarding) {
      return;
    }
    if (value) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    popRecordRouteIfCurrent(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = widget.isVi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final title = isVi ? 'Bạn có chắc chắn muốn dừng?' : 'Finish this workout?';

    return KineticGlassBottomSheet(
      floating: true,
      highLegibility: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      showCloseButton: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Builder(
        builder: (sheetBodyContext) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.glassInnerTint(
                        sheetBodyContext,
                        colors.primary,
                        opaqueFallback: colors.primaryTint,
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: BladeIcon(
                          BladeIconName.flag,
                          size: 22,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.start,
                        style: KineticTypography.headlineSmall.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              StopSheetTelemetryGrid(
                items: _buildTelemetryItems(),
                highContrast: highContrast,
              ),
              const SizedBox(height: 18),
              KineticButton(
                label: isVi
                    ? 'Kết thúc & lưu bài tập'
                    : 'Finish & save session',
                icon: BladeIcon.iconDataFor(BladeIconName.flag),
                height: 52,
                preferNativeGlass: false,
                onPressed: () => _popWithResult(true),
              ),
              const SizedBox(height: 10),
              KineticButton(
                label: isVi ? 'Tiếp tục tập luyện' : 'Continue workout',
                icon: BladeIcon.iconDataFor(BladeIconName.play),
                variant: KineticButtonVariant.secondary,
                height: KineticTokens.buttonHeightHero,
                preferNativeGlass: false,
                onPressed: () => _popWithResult(false),
              ),
              if (widget.onDiscard != null) ...[
                const SizedBox(height: 16),
                KineticButton(
                  label: isVi ? 'Hủy bỏ buổi tập' : 'Discard workout',
                  icon: BladeIcon.iconDataFor(BladeIconName.trash),
                  variant: KineticButtonVariant.danger,
                  height: KineticTokens.buttonHeight,
                  preferNativeGlass: false,
                  onPressed: () =>
                      guardRecordAsync(_handleDiscard(), 'RecordStopDiscard'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
