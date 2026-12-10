import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_prediction.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ground_truth_chip.dart'
    show IodGroundTruthChip, IodGroundTruthChipSelector;

class IodLiveDiagnosticSection extends ConsumerWidget {
  const IodLiveDiagnosticSection({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final telemetry = ref.watch(
      iodControllerProvider.select(
        (state) => (
          state.currentPrediction,
          state.latestSnapshot,
          state.totalSamplesCount,
        ),
      ),
    );
    return IodGroundTruthDiagnosticCard(
      prediction: telemetry.$1,
      totalSamplesCount: telemetry.$3,
      sensorReadings: formatIodSensorReadings(telemetry.$2),
      isVi: isVi,
    );
  }
}

class IodGroundTruthDiagnosticCard extends StatefulWidget {
  const IodGroundTruthDiagnosticCard({
    super.key,
    required this.prediction,
    required this.totalSamplesCount,
    required this.sensorReadings,
    required this.isVi,
  });

  final IodPrediction prediction;
  final int totalSamplesCount;
  final List<String> sensorReadings;
  final bool isVi;

  @override
  State<IodGroundTruthDiagnosticCard> createState() =>
      _IodGroundTruthDiagnosticCardState();
}

class _IodGroundTruthDiagnosticCardState
    extends State<IodGroundTruthDiagnosticCard> {
  bool _showDetails = kFieldBenchmarkMode;

  void _toggleDetails() {
    setState(() => _showDetails = !_showDetails);
  }

  Widget _buildHeaderRow({
    required KineticColors colors,
    required IodToneSpec tone,
    required TargetPlatform platform,
  }) {
    final prediction = widget.prediction;
    final stateLabel = prediction.state.localizedLabel(widget.isVi);
    final confidenceText = formatFiniteConfidencePct(prediction.confidence);
    final latencyMs = prediction.inferenceLatencyMs < 0
        ? 0
        : prediction.inferenceLatencyMs;
    final sampleCount = widget.totalSamplesCount < 0
        ? 0
        : widget.totalSamplesCount;
    final sampleWord = widget.isVi ? 'mẫu' : 'samples';
    final titleBase = KineticTypography.label.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w700,
    );
    final metaBase = KineticTypography.caption.copyWith(
      color: colors.textMuted,
      fontWeight: FontWeight.w600,
    );
    final metaNum = KineticTypography.tabular(metaBase, platform: platform);

    return Wrap(
      spacing: KineticTokens.spaceXS,
      runSpacing: KineticTokens.spaceXXS,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(tone.icon, size: 15, color: tone.accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text.rich(
                TextSpan(
                  style: titleBase,
                  children: <InlineSpan>[
                    TextSpan(text: 'AI: $stateLabel ('),
                    TextSpan(
                      text: confidenceText,
                      style: KineticTypography.tabular(
                        titleBase,
                        platform: platform,
                      ),
                    ),
                    const TextSpan(text: ')'),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        Text.rich(
          TextSpan(
            style: metaBase,
            children: <InlineSpan>[
              TextSpan(text: '${latencyMs}ms', style: metaNum),
              const TextSpan(text: ' · '),
              TextSpan(text: '$sampleCount', style: metaNum),
              TextSpan(text: ' $sampleWord'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReasoningSection(KineticColors colors, String summary) {
    final toggleLabel = widget.isVi
        ? 'Chi tiết phân loại'
        : 'Classification details';
    final summaryColor = colors.isDark
        ? colors.textSecondary
        : colors.textPrimary;
    final isApple =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    final monoFontFamily = isApple
        ? '.AppleSystemUIFontMonospaced'
        : 'monospace';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: KineticTokens.spaceXXS),
        KineticPressable(
          onTap: _toggleDetails,
          haptic: true,
          minHeight: KineticTokens.minTouchTarget,
          borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          child: Semantics(
            button: true,
            expanded: _showDetails,
            label: toggleLabel,
            excludeSemantics: true,
            onTap: _toggleDetails,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RotatedBox(
                  quarterTurns: _showDetails ? 1 : 0,
                  child: BladeIcon(
                    BladeIconName.chevR,
                    size: 13,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    toggleLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showDetails)
          Padding(
            padding: const EdgeInsets.only(top: KineticTokens.spaceXXS),
            child: Text(
              summary,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                color: summaryColor,
                fontFamily: monoFontFamily,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final tone = iodStateTone(
      widget.prediction.state,
      colors,
      highContrast: highContrast,
    );
    final borderColor = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final summary = widget.prediction.reasoningSummary;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: BorderSide(color: borderColor, width: highContrast ? 1.5 : 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(KineticTokens.spaceSM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderRow(colors: colors, tone: tone, platform: platform),
            if (summary.trim().isNotEmpty)
              _buildReasoningSection(colors, summary),
            if (widget.sensorReadings.isNotEmpty) ...[
              const SizedBox(height: KineticTokens.spaceXXS),
              Text(
                widget.sensorReadings.join(' · '),
                style: KineticTypography.tabular(
                  KineticTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  platform: platform,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
