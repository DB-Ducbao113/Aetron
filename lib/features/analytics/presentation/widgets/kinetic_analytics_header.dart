import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticAnalyticsHeader extends StatelessWidget {
  final TimePeriod selectedPeriod;
  final ValueChanged<TimePeriod> onPeriodChanged;
  final bool isOffline;
  final bool isVi;

  const KineticAnalyticsHeader({
    super.key,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    required this.isOffline,
    required this.isVi,
  });

  String _periodLabel(TimePeriod period) {
    switch (period) {
      case TimePeriod.week:
        return isVi ? '7 ngày qua' : 'Last 7 days';
      case TimePeriod.month:
        return isVi ? '30 ngày qua' : 'Last 30 days';
      case TimePeriod.year:
        return isVi ? 'Năm nay' : 'This Year';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    return Padding(
      padding: const EdgeInsets.only(bottom: KineticTokens.spaceXS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + Sync Status Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isVi ? 'Hiệu suất' : 'Performance',
                      style: KineticTypography.tabEyebrowOf(colors),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        isVi ? 'Phân tích' : 'Analytics',
                        style: KineticTypography.tabTitleOf(colors),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceMD),

          // Period Filter — pill segmented control (Concept A)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / TimePeriod.values.length;
                return KineticDragSelection<TimePeriod>(
                  snapshot: SelectionSnapshot(
                    items: [
                      for (final period in TimePeriod.values)
                        SelectionItem(id: period, label: _periodLabel(period)),
                    ],
                    visualMatchIds: {selectedPeriod},
                    lensAnchorId: selectedPeriod,
                  ),
                  onCommit: onPeriodChanged,
                  feedback: HapticFeedback.selectionClick,
                  notifySameValue: true,
                  commitFeedback: true,
                  itemBuilder: (context, view) => SizedBox(
                    key: view.layoutKey,
                    width: width,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: KineticTokens.minTouchTarget,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 5,
                        ),
                        child: Center(
                          child: Text(
                            _periodLabel(view.id),
                            textAlign: TextAlign.center,
                            style: KineticTypography.segmentedLabel.copyWith(
                              color: view.isCommittedMatch
                                  ? colors.primary
                                  : colors.textSecondary,
                              fontWeight: view.isCommittedMatch
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
