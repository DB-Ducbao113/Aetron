import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class _SportFilterOption {
  final String id;
  final String label;

  const _SportFilterOption({required this.id, required this.label});
}

class KineticHistorySportFilter extends StatelessWidget {
  final String selected;
  final AppLanguage currentLang;
  final ValueChanged<String> onSelected;

  const KineticHistorySportFilter({
    super.key,
    required this.selected,
    required this.currentLang,
    required this.onSelected,
  });

  List<_SportFilterOption> _buildOptions(bool isVi) => [
    _SportFilterOption(id: 'all', label: isVi ? 'Tất cả' : 'All'),
    _SportFilterOption(id: 'running', label: isVi ? 'Chạy bộ' : 'Running'),
    _SportFilterOption(id: 'cycling', label: isVi ? 'Đạp xe' : 'Cycling'),
    _SportFilterOption(id: 'walking', label: isVi ? 'Đi bộ' : 'Walking'),
  ];

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    final options = _buildOptions(isVi);
    final normalized = selected.toLowerCase();
    final hasMatch = options.any((item) => item.id == normalized);
    final activeId = hasMatch ? normalized : 'all';

    return Semantics(
      container: true,
      label: isVi ? 'Lọc theo môn' : 'Filter by sport',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: KineticTokens.spaceXS),
              KineticChip(
                label: options[i].label,
                isSelected: options[i].id == activeId,
                onTap: () => onSelected(options[i].id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
