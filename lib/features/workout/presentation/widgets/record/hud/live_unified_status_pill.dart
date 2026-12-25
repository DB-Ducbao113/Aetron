import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class LiveUnifiedStatusPill extends StatelessWidget {
  const LiveUnifiedStatusPill({
    super.key,
    required this.statusText,
    required this.sourceLabel,
    required this.pulseColor,
    required this.pulseAnimation,
    required this.isAlertState,
    required this.highContrast,
    required this.opaque,
    required this.compactText,
  });

  final String statusText;
  final String sourceLabel;
  final Color pulseColor;
  final Animation<double> pulseAnimation;
  final bool isAlertState;
  final bool highContrast;
  final bool opaque;
  final bool compactText;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final warningInk = resolveRecordWarningInk(
      colors,
      highContrast: highContrast,
    );
    return buildRecordMapSurface(
      radius: KineticTokens.radiusPill,
      backgroundColor: resolveMapGlassFill(
        colors,
        opaque: opaque,
        lightAlpha: 0.90,
        darkAlpha: 0.86,
      ),
      borderColor: resolveMapGlassBorder(
        colors,
        highContrast: highContrast,
        accent: isAlertState ? warningInk : null,
      ),
      highContrast: highContrast,
      opaque: opaque,
      shadows: opaque || colors.isDark ? null : KineticTokens.shadowCardLight(),
      padding: EdgeInsets.symmetric(
        horizontal: compactText ? 11 : 14,
        vertical: 10,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: sourceLabel,
            child: FadeTransition(
              opacity: isAlertState
                  ? const AlwaysStoppedAnimation<double>(1.0)
                  : pulseAnimation,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pulseColor,
                ),
                child: const SizedBox.square(dimension: 8),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: buildTabularMixedText(
              statusText,
              baseStyle: KineticTypography.bodySmall.copyWith(
                fontSize: 13,
                fontWeight: isAlertState ? FontWeight.w700 : FontWeight.w600,
                color: isAlertState ? warningInk : colors.textPrimary,
              ),
              platform: Theme.of(context).platform,
            ),
          ),
        ],
      ),
    );
  }
}

class LiveMetricsModePill extends StatelessWidget {
  const LiveMetricsModePill({
    super.key,
    required this.isLargeMetricsMode,
    required this.isVi,
    required this.highContrast,
    required this.opaque,
    required this.iconOnly,
    required this.onTap,
  });

  final bool isLargeMetricsMode;
  final bool isVi;
  final bool highContrast;
  final bool opaque;
  final bool iconOnly;
  final VoidCallback onTap;

  String _resolveLabel() {
    if (isLargeMetricsMode) {
      return isVi ? 'Xem bản đồ' : 'Map View';
    }
    return isVi ? 'Số liệu lớn' : 'Big Metrics';
  }

  String _resolveCurrentState() {
    if (isLargeMetricsMode) {
      return isVi ? 'Đang ở chế độ số liệu lớn' : 'Currently in Big Metrics';
    }
    return isVi ? 'Đang ở chế độ bản đồ' : 'Currently in Map View';
  }

  String _resolveHint() {
    if (isLargeMetricsMode) {
      return isVi
          ? 'Chạm để chuyển sang xem bản đồ'
          : 'Tap to switch to Map View';
    }
    return isVi
        ? 'Chạm để chuyển sang số liệu lớn'
        : 'Tap to switch to Big Metrics';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final label = _resolveLabel();
    final fill = resolveMapGlassFill(
      colors,
      opaque: opaque,
      lightAlpha: 0.90,
      darkAlpha: 0.86,
    );
    final border = resolveMapGlassBorder(
      colors,
      highContrast: highContrast,
      accent: isLargeMetricsMode ? colors.primary : null,
    );
    final shadows = opaque || colors.isDark
        ? null
        : KineticTokens.shadowCardLight();
    final content = buildRecordMapSurface(
      radius: KineticTokens.radiusPill,
      backgroundColor: fill,
      borderColor: border,
      highContrast: highContrast,
      opaque: opaque,
      shadows: shadows,
      emphasis: isLargeMetricsMode,
      padding: EdgeInsets.symmetric(
        horizontal: iconOnly ? 12 : 14,
        vertical: 10,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(
            isLargeMetricsMode ? BladeIconName.map : BladeIconName.chart,
            size: 16,
            color: !colors.isDark && !highContrast
                ? colors.splitFastest
                : colors.primary,
          ),
          if (!iconOnly) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.label.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isLargeMetricsMode
                      ? (!colors.isDark && !highContrast
                            ? colors.splitFastest
                            : colors.primary)
                      : colors.textPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: true,
      label: label,
      value: _resolveCurrentState(),
      hint: _resolveHint(),
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.78,
        pressedScale: 0.98,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(2.5),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: content,
      ),
    );
  }
}
