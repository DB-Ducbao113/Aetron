import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_map_layer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class RecordTabletopTopDeck extends StatelessWidget {
  const RecordTabletopTopDeck({
    super.key,
    required this.config,
    required this.distance,
    required this.elapsed,
    required this.paceOrSpeed,
  });

  final RecordLayoutConfig config;
  final FormattedLiveDistance distance;
  final String elapsed;
  final String paceOrSpeed;

  Widget _buildHeroDistance(KineticColors colors, TargetPlatform platform) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              distance.valueText,
              style: KineticTypography.tabular(
                KineticTypography.metricMega.copyWith(
                  fontSize: 60,
                  color: colors.textPrimary,
                ),
                platform: platform,
              ),
            ),
            if (distance.unitText.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                distance.unitText,
                style: KineticTypography.metricUnit.copyWith(
                  color: colors.primary,
                ),
              ),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: Row(
          children: [
            Expanded(
              flex: 54,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(KineticTokens.radiusXL),
                child: RecordMapLayer(
                  activityType: config.activityType,
                  currentLang: config.currentLang,
                  topControlOffset: 10,
                  showControls: false,
                  onTileErrorChanged: config.onTileErrorChanged,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 46,
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RecordTopBarLayer(
                      activityType: config.activityType,
                      isLargeMetricsMode: false,
                      isVi: config.isVi,
                      showMetricsToggle: false,
                      onToggleMetricsMode: config.onToggleMetricsMode,
                    ),
                    const SizedBox(height: 12),
                    _buildHeroDistance(colors, platform),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$elapsed · $paceOrSpeed',
                        style: KineticTypography.tabular(
                          KineticTypography.headlineMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                          platform: platform,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RecordTabletopStatCard extends StatelessWidget {
  const RecordTabletopStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.highContrast,
  });

  final String label;
  final String value;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surface1,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusLG),
          side: BorderSide(
            color: highContrast ? colors.borderControl : colors.borderSubtle,
            width: highContrast ? 1.4 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: KineticTypography.tabular(
                  KineticTypography.metricSmall.copyWith(
                    color: colors.textPrimary,
                  ),
                  platform: platform,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
