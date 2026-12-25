import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/foundation.dart';

@immutable
class DockTabSpec {
  const DockTabSpec({
    required this.tabIndex,
    required this.visualSlot,
    required this.labelKey,
    required this.icon,
    this.isRecordAction = false,
  });

  final int tabIndex;
  final int visualSlot;
  final String labelKey;
  final BladeIconName icon;
  final bool isRecordAction;

  bool get isAnalytics => tabIndex == analyticsTabIndex;

  String label(AppLanguage lang) => AppTranslations.get(labelKey, lang);

  String sfSymbol({bool active = false}) =>
      BladeIcon.sfSymbolFor(icon, active: active);

  String positionHint(AppLanguage lang) {
    final slot = visualSlot + 1;
    final total = kDockTabSpecs.length;
    return lang == AppLanguage.vi
        ? 'Thẻ $slot trên $total'
        : 'Tab $slot of $total';
  }
}

const List<DockTabSpec> kDockTabSpecs = [
  DockTabSpec(
    tabIndex: homeTabIndex,
    visualSlot: 0,
    labelKey: 'nav_home',
    icon: BladeIconName.home,
  ),
  DockTabSpec(
    tabIndex: historyTabIndex,
    visualSlot: 1,
    labelKey: 'nav_history',
    icon: BladeIconName.hist,
  ),
  DockTabSpec(
    tabIndex: activityTabIndex,
    visualSlot: 2,
    labelKey: 'nav_activity',
    icon: BladeIconName.plus,
    isRecordAction: true,
  ),
  DockTabSpec(
    tabIndex: analyticsTabIndex,
    visualSlot: 3,
    labelKey: 'nav_analytics',
    icon: BladeIconName.chart,
  ),
  DockTabSpec(
    tabIndex: profileTabIndex,
    visualSlot: 4,
    labelKey: 'nav_profile',
    icon: BladeIconName.user,
  ),
];

const List<int> _kLogicalToVisualSlot = [0, 2, 1, 3, 4];

const double kDockMaxTextScaleFactor = 1.35;

int dockVisualSlotFor(int tabIndex) =>
    _kLogicalToVisualSlot[tabIndex.clamp(0, _kLogicalToVisualSlot.length - 1)];

List<String> dockLabelsFor(AppLanguage lang) => List<String>.unmodifiable([
  for (final spec in kDockTabSpecs) spec.label(lang),
]);

List<String> dockSymbolsFor(int selectedTabIndex) => List<String>.unmodifiable([
  for (final spec in kDockTabSpecs)
    spec.sfSymbol(active: spec.tabIndex == selectedTabIndex),
]);

String dockNavigationSemanticLabel(AppLanguage lang) =>
    lang == AppLanguage.vi ? 'Thanh điều hướng chính' : 'Main navigation';
