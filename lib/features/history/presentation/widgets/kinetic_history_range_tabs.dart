import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_segmented_strip.dart';
import 'package:flutter/widgets.dart';

class KineticHistoryRangeTabs extends StatelessWidget {
  final HistoryRange selected;
  final AppLanguage currentLang;
  final ValueChanged<HistoryRange> onChanged;

  const KineticHistoryRangeTabs({
    super.key,
    required this.selected,
    required this.currentLang,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    final labels = HistoryRange.values
        .map((range) => range.getLabel(currentLang))
        .toList(growable: false);
    final selectedIndex = HistoryRange.values.indexOf(selected);

    return HistorySegmentedStrip(
      labels: labels,
      selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
      semanticLabel: isVi ? 'Khoảng thời gian' : 'Time range',
      onChanged: (index) {
        if (index < 0 || index >= HistoryRange.values.length) {
          return;
        }
        onChanged(HistoryRange.values[index]);
      },
    );
  }
}
