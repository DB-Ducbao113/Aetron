import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthLanguageToggle extends ConsumerWidget {
  const AuthLanguageToggle({super.key});

  static const List<String> _labels = ['VI', 'EN'];
  static const double _baseFontSize = 12.0;
  static const double _baseWidth = 98.0;
  static const double _maxWidth = 156.0;
  static const double _maxHeight = 56.0;

  double _resolveWidth(double scale) {
    final extraScale = (scale - 1.0).clamp(0.0, 1.5);
    return (_baseWidth + extraScale * 36.0).clamp(_baseWidth, _maxWidth);
  }

  double _resolveHeight(double scale) {
    final factor = scale * 0.78;
    final clampedFactor = factor < 1.0 ? 1.0 : factor;
    return (KineticTokens.minTouchTarget * clampedFactor).clamp(
      KineticTokens.minTouchTarget,
      _maxHeight,
    );
  }

  Future<void> _setLanguage(WidgetRef ref, int index) async {
    final target = index == 0 ? AppLanguage.vi : AppLanguage.en;
    if (ref.read(appLanguageProvider) == target) {
      return;
    }
    try {
      await ref.read(appLanguageProvider.notifier).setLanguage(target);
    } catch (_) {
      return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appLanguageProvider);
    final isVi = current == AppLanguage.vi;
    final scale =
        MediaQuery.textScalerOf(context).scale(_baseFontSize) / _baseFontSize;
    final resolvedHeight = _resolveHeight(scale);
    final label = isVi
        ? 'Chọn ngôn ngữ. Hiện tại: Tiếng Việt'
        : 'Choose language. Current: English';

    return SizedBox(
      width: _resolveWidth(scale),
      height: resolvedHeight,
      child: KineticSegmentedControl(
        labels: _labels,
        selectedIndex: isVi ? 0 : 1,
        height: resolvedHeight,
        semanticLabel: label,
        onChanged: (index) => _setLanguage(ref, index),
      ),
    );
  }
}
