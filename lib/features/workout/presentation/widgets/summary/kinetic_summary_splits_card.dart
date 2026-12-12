import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_split_row.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

typedef _SplitPaceBounds = ({double minPace, double maxPace, int? fastestPos});

class KineticSummarySplitsCard extends StatefulWidget {
  const KineticSummarySplitsCard({
    super.key,
    required this.lapSplits,
    required this.useMetricUnits,
    required this.currentLang,
    this.showSpeed = false,
  });

  final List<WorkoutLapSplit> lapSplits;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool showSpeed;

  @override
  State<KineticSummarySplitsCard> createState() =>
      _KineticSummarySplitsCardState();
}

class _KineticSummarySplitsCardState extends State<KineticSummarySplitsCard> {
  static const int _collapsedLimit = 10;
  bool _expanded = false;

  _SplitPaceBounds _computeBounds() {
    var minPace = double.infinity;
    var maxPace = 0.0;
    int? fastestPos;
    for (var i = 0; i < widget.lapSplits.length; i++) {
      final split = widget.lapSplits[i];
      final pace = WorkoutFormatters.splitOrderingPace(
        split,
        showSpeed: widget.showSpeed,
      );
      if (!pace.isFinite || pace <= 0) {
        continue;
      }
      if (pace < minPace) {
        minPace = pace;
        fastestPos = i;
      }
      if (pace > maxPace) {
        maxPace = pace;
      }
    }
    return (minPace: minPace, maxPace: maxPace, fastestPos: fastestPos);
  }

  double _computeBarRatio(WorkoutLapSplit split, _SplitPaceBounds bounds) {
    final pace = WorkoutFormatters.splitOrderingPace(
      split,
      showSpeed: widget.showSpeed,
    );
    if (!pace.isFinite || pace <= 0) {
      return 0.2;
    }
    final range = bounds.maxPace - bounds.minPace;
    if (!range.isFinite || range <= 0) {
      return 1.0;
    }
    final raw = 1.0 - ((pace - bounds.minPace) / range) * 0.7;
    return raw.isFinite ? raw.clamp(0.3, 1.0).toDouble() : 0.3;
  }

  String _toggleLabel(bool isVi, int totalCount) {
    if (_expanded) {
      return isVi ? 'Thu gọn' : 'Show less';
    }
    return isVi
        ? 'Xem tất cả $totalCount chặng'
        : 'Show all $totalCount splits';
  }

  Widget _buildColumnHeader(
    KineticColors colors,
    bool isVi,
    bool showDurationColumn,
  ) {
    final style = KineticTypography.caption.copyWith(
      color: colors.textSecondary,
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
    );
    final String rateTitle;
    if (widget.showSpeed) {
      rateTitle = isVi ? 'Tốc độ' : 'Speed';
    } else {
      rateTitle = isVi ? 'Nhịp độ' : 'Pace';
    }
    return Row(
      children: [
        SizedBox(
          width: widget.useMetricUnits ? 58 : 68,
          child: Text(
            isVi ? 'Chặng' : 'Split',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            isVi ? 'Phân bổ' : 'Distribution',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (showDurationColumn) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 56,
            child: Text(
              isVi ? 'Thời gian' : 'Time',
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 74, maxWidth: 96),
          child: Text(
            rateTitle,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = widget.lapSplits.length;
    if (totalCount == 0) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isVi = widget.currentLang == AppLanguage.vi;
    final bounds = _computeBounds();
    final hasOverflow = totalCount > _collapsedLimit;
    final visibleCount = hasOverflow && !_expanded
        ? _collapsedLimit
        : totalCount;
    final showDurationColumn =
        MediaQuery.sizeOf(context).width >= 420 &&
        MediaQuery.textScalerOf(context).scale(1.0) < 1.4;
    final countLabel = WorkoutFormatters.formatSplitCount(
      totalCount,
      widget.currentLang,
    );

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    BladeIcon(
                      BladeIconName.chart,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isVi ? 'Phân tách cự ly' : 'Splits',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.sectionTitle.copyWith(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              buildTabularMixedText(
                countLabel,
                baseStyle: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                platform: platform,
                maxLines: 1,
                softWrap: false,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildColumnHeader(colors, isVi, showDurationColumn),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: KineticHairline(),
          ),
          for (var i = 0; i < visibleCount; i++) ...[
            KineticSplitRow(
              split: widget.lapSplits[i],
              isFastest: bounds.fastestPos != null && i == bounds.fastestPos,
              barRatio: _computeBarRatio(widget.lapSplits[i], bounds),
              useMetricUnits: widget.useMetricUnits,
              showSpeed: widget.showSpeed,
              showDurationColumn: showDurationColumn,
              currentLang: widget.currentLang,
            ),
            if (i < visibleCount - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: KineticHairline(),
              ),
          ],
          if (hasOverflow) ...[
            const SizedBox(height: 12),
            Center(
              child: KineticTextAction(
                label: _toggleLabel(isVi, totalCount),
                style: KineticTextActionStyle.tinted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                onPressed: () => setState(() => _expanded = !_expanded),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
