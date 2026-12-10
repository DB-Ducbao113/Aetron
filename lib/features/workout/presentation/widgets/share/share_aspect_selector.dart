import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

enum ShareCardAspect {
  square(1.0, '1:1'),
  portrait(4 / 5, '4:5'),
  story(9 / 16, '9:16');

  const ShareCardAspect(this.ratio, this.label);

  final double ratio;
  final String label;
}

class ShareAspectSelector extends StatelessWidget {
  const ShareAspectSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.isVi,
    this.enabled = true,
  });

  final ShareCardAspect selected;
  final ValueChanged<ShareCardAspect> onChanged;
  final bool isVi;
  final bool enabled;

  void _handleIndexChanged(int index) {
    if (!enabled) {
      return;
    }
    onChanged(ShareCardAspect.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    final semanticLabel = isVi ? 'Tỷ lệ khung hình ảnh' : 'Poster aspect ratio';
    final labels = ShareCardAspect.values
        .map((aspect) => aspect.label)
        .toList(growable: false);
    final control = KineticSegmentedControl(
      labels: labels,
      selectedIndex: ShareCardAspect.values.indexOf(selected),
      onChanged: _handleIndexChanged,
      height: KineticTokens.minTouchTarget,
      semanticLabel: semanticLabel,
    );

    if (!enabled) {
      return Semantics(
        container: true,
        label: semanticLabel,
        value: selected.label,
        enabled: false,
        excludeSemantics: true,
        child: ExcludeFocus(
          excluding: true,
          child: Opacity(
            opacity: 0.55,
            child: AbsorbPointer(absorbing: true, child: control),
          ),
        ),
      );
    }

    return control;
  }
}
