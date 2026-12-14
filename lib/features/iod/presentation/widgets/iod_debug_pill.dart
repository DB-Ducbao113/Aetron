import 'dart:async';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_debug_pill_content.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const double _kCompactViewportHeight = 700.0;

class IodDebugPill extends ConsumerStatefulWidget {
  const IodDebugPill({
    super.key,
    this.isVi = true,
    @visibleForTesting this.bypassBenchmarkGuard = false,
  });

  final bool isVi;
  final bool bypassBenchmarkGuard;

  @override
  ConsumerState<IodDebugPill> createState() => _IodDebugPillState();
}

class _IodDebugPillState extends ConsumerState<IodDebugPill> {
  bool? _expandedOverride;

  String _toggleLabel(bool expanded) {
    if (widget.isVi) {
      return expanded ? 'Thu gọn chẩn đoán' : 'Mở rộng chẩn đoán';
    }
    return expanded ? 'Collapse diagnostics' : 'Expand diagnostics';
  }

  Widget _buildSurface({
    required BuildContext context,
    required KineticColors colors,
    required IodToneSpec tone,
    required bool highContrast,
    required Widget child,
  }) {
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final opaque = highContrast || reduceTransparency;
    final borderColor = highContrast ? colors.borderControl : tone.border;
    const contentPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    if (opaque) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.surface1,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            side: BorderSide(
              color: borderColor,
              width: highContrast ? 1.5 : 1.0,
            ),
          ),
        ),
        child: Padding(padding: contentPadding, child: child),
      );
    }
    final defaultBg = colors.isDark
        ? const Color(0x6E1C1C1E)
        : const Color(0x79F7FAFE);
    final shadowColor = colors.isDark
        ? const Color(0x4D000000)
        : const Color(0x1F0F172A);
    return KineticGlassSurface(
      borderRadius: KineticTokens.radiusPill,
      sigma: KineticTokens.blurDroplet,
      backgroundColor: defaultBg,
      borderColor: borderColor,
      padding: contentPadding,
      shadows: <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
      child: child,
    );
  }

  Widget _buildToggleChip({
    required BuildContext context,
    required KineticColors colors,
    required IodToneSpec tone,
    required bool highContrast,
    required bool expanded,
  }) {
    void toggle() => setState(() => _expandedOverride = !expanded);
    return KineticPressable(
      onTap: toggle,
      haptic: true,
      pressedOpacity: 0.72,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Semantics(
        button: true,
        expanded: expanded,
        label: _toggleLabel(expanded),
        excludeSemantics: true,
        onTap: toggle,
        child: Center(
          child: _buildSurface(
            context: context,
            colors: colors,
            tone: tone,
            highContrast: highContrast,
            child: BladeIcon(
              expanded ? BladeIconName.chevL : BladeIconName.chevR,
              size: 13,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kFieldBenchmarkMode &&
        (kReleaseMode || !widget.bypassBenchmarkGuard)) {
      return const SizedBox.shrink();
    }
    final data = ref.watch(
      iodControllerProvider.select((state) {
        final snap = state.latestSnapshot;
        return (
          state.currentPrediction.state,
          state.currentPrediction.confidence,
          snap?.hasGnssStatus == true || snap?.hasGpsFix == true,
          snap?.top4Cn0DbHz,
          snap?.horizontalAccuracy,
          snap?.hasLightSensor == true,
          snap?.ambientLux,
          state.activeGroundTruth,
        );
      }),
    );
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final isCompactHeight =
        viewportHeight.isFinite && viewportHeight <= _kCompactViewportHeight;
    final isExpanded = _expandedOverride ?? !isCompactHeight;
    final tone = iodStateTone(data.$1, colors, highContrast: highContrast);
    final stateLabel = resolveIodBadgeDisplayLabel(data.$1, isVi: widget.isVi);
    final confidenceText = formatFiniteConfidencePct(data.$2);
    final gnssText = formatIodGnssText(data.$4, data.$5);
    final luxText = formatIodLuxText(data.$7);
    final semanticLabel = widget.isVi
        ? 'Chẩn đoán môi trường: $stateLabel $confidenceText, $gnssText, $luxText'
        : 'Environment diagnostics: $stateLabel $confidenceText, $gnssText, $luxText';

    void openSheet() {
      unawaited(openIodGroundTruthSheet(context, isVi: widget.isVi));
    }

    final pillBody = isExpanded
        ? IodDebugPillExpandedBody(
            tone: tone,
            stateLabel: stateLabel,
            confidenceText: confidenceText,
            gnssText: gnssText,
            luxText: luxText,
            gnssStrength: resolveIodGnssStrength(data.$3, data.$4),
            luxStrength: resolveIodLuxStrength(data.$6, data.$7),
            groundTruth: data.$8,
            highContrast: highContrast,
            platform: platform,
          )
        : IodDebugPillCompactBody(
            tone: tone,
            confidenceText: confidenceText,
            platform: platform,
          );

    final mainPill = KineticPressable(
      onTap: openSheet,
      haptic: true,
      pressedOpacity: 0.78,
      minHeight: KineticTokens.minTouchTarget,
      padding: const EdgeInsets.symmetric(horizontal: 3.0),
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        onTap: openSheet,
        child: Center(
          widthFactor: 1.0,
          child: _buildSurface(
            context: context,
            colors: colors,
            tone: tone,
            highContrast: highContrast,
            child: pillBody,
          ),
        ),
      ),
    );

    if (!isCompactHeight) {
      return mainPill;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: mainPill),
        const SizedBox(width: 4),
        _buildToggleChip(
          context: context,
          colors: colors,
          tone: tone,
          highContrast: highContrast,
          expanded: isExpanded,
        ),
      ],
    );
  }
}
