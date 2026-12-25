import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_sensor_indicator.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_ui_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

String formatIodGnssText(double? cn0, double? accuracy) {
  if (cn0 != null && cn0.isFinite) {
    return '${cn0.round()}dB';
  }
  if (accuracy != null && accuracy.isFinite && accuracy >= 0.0) {
    return '${accuracy.round()}m';
  }
  return 'GNSS';
}

IodSignalStrength resolveIodGnssStrength(bool active, double? cn0) {
  if (!active) {
    return IodSignalStrength.inactive;
  }
  final isStrong = cn0 != null && cn0.isFinite && cn0 >= 28.0;
  return isStrong ? IodSignalStrength.strong : IodSignalStrength.weak;
}

String formatIodLuxText(double? lux) {
  if (lux != null && lux.isFinite && lux >= 0.0) {
    return '${lux.round()}lx';
  }
  return 'LUX';
}

IodSignalStrength resolveIodLuxStrength(bool active, double? lux) {
  if (!active) {
    return IodSignalStrength.inactive;
  }
  final isStrong = lux != null && lux.isFinite && lux >= 1000.0;
  return isStrong ? IodSignalStrength.strong : IodSignalStrength.weak;
}

class IodDebugPillCompactBody extends StatelessWidget {
  const IodDebugPillCompactBody({
    super.key,
    required this.tone,
    required this.confidenceText,
    required this.platform,
  });

  final IodToneSpec tone;
  final String confidenceText;
  final TargetPlatform platform;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final baseStyle = KineticTypography.caption.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(tone.icon, size: 13, color: tone.accent),
        const SizedBox(width: 5),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: baseStyle,
              children: <InlineSpan>[
                const TextSpan(text: 'IOD · '),
                TextSpan(
                  text: confidenceText,
                  style: KineticTypography.tabular(
                    baseStyle,
                    platform: platform,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class IodDebugPillExpandedBody extends StatelessWidget {
  const IodDebugPillExpandedBody({
    super.key,
    required this.tone,
    required this.stateLabel,
    required this.confidenceText,
    required this.gnssText,
    required this.luxText,
    required this.gnssStrength,
    required this.luxStrength,
    required this.groundTruth,
    required this.highContrast,
    required this.platform,
  });

  final IodToneSpec tone;
  final String stateLabel;
  final String confidenceText;
  final String gnssText;
  final String luxText;
  final IodSignalStrength gnssStrength;
  final IodSignalStrength luxStrength;
  final GroundTruthEnvironment? groundTruth;
  final bool highContrast;
  final TargetPlatform platform;

  Widget _buildStateSummary(KineticColors colors) {
    final baseStyle = KineticTypography.label.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: tone.surface,
            shape: BoxShape.circle,
          ),
          child: BladeIcon(tone.icon, size: 13, color: tone.accent),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: baseStyle,
              children: <InlineSpan>[
                TextSpan(text: '$stateLabel '),
                TextSpan(
                  text: confidenceText,
                  style: KineticTypography.tabular(
                    baseStyle,
                    platform: platform,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildGroundTruthBadge(
    KineticColors colors,
    GroundTruthEnvironment gtTag,
  ) {
    final gtTone = iodGroundTruthTagTone(colors, highContrast: highContrast);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gtTone.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: gtTone.border,
          width: highContrast ? 1.2 : 0.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'GT: ${gtTag.code}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final gtTag = groundTruth;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildStateSummary(colors),
        IodSensorIndicator(
          text: gnssText,
          strength: gnssStrength,
          strongColor: colors.successText,
          weakColor: colors.tertiaryText,
          platform: platform,
        ),
        IodSensorIndicator(
          text: luxText,
          strength: luxStrength,
          strongColor: colors.successText,
          weakColor: colors.primary,
          platform: platform,
        ),
        if (gtTag != null) _buildGroundTruthBadge(colors, gtTag),
      ],
    );
  }
}
