import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_cadence_selector.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_discipline_selector.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_hero_stepper_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_impact_disclosure_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_presets_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class GoalScreenBody extends StatelessWidget {
  const GoalScreenBody({
    super.key,
    required this.primaryScrollController,
    required this.secondaryScrollController,
    required this.selectedType,
    required this.selectedPeriod,
    required this.targetValue,
    required this.minValue,
    required this.maxValue,
    required this.step,
    required this.unit,
    required this.accent,
    required this.useMetricUnits,
    required this.isVi,
    required this.horizontalPadding,
    this.topPadding = KineticTokens.spaceSM,
    this.compactBottomPadding = 28.0,
    required this.splitDock,
    required this.onTypeChanged,
    required this.onPeriodChanged,
    required this.onAdjust,
    required this.onSelectPreset,
    required this.onEditDirect,
  });

  final ScrollController primaryScrollController;
  final ScrollController secondaryScrollController;
  final GoalType selectedType;
  final GoalPeriod selectedPeriod;
  final double targetValue;
  final double minValue;
  final double maxValue;
  final double step;
  final String unit;
  final Color accent;
  final bool useMetricUnits;
  final bool isVi;
  final double horizontalPadding;
  final double topPadding;
  final double compactBottomPadding;
  final Widget splitDock;
  final ValueChanged<GoalType> onTypeChanged;
  final ValueChanged<GoalPeriod> onPeriodChanged;
  final ValueChanged<double> onAdjust;
  final ValueChanged<double> onSelectPreset;
  final VoidCallback onEditDirect;

  List<Widget> _buildConfigurationWidgets() => [
    GoalDisciplineSelector(
      selectedType: selectedType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      onChanged: onTypeChanged,
    ),
    const SizedBox(height: KineticTokens.spaceXS),
    GoalCadenceSelector(
      selectedPeriod: selectedPeriod,
      isVi: isVi,
      onChanged: onPeriodChanged,
    ),
    const SizedBox(height: 14),
    GoalHeroStepperCard(
      goalType: selectedType,
      period: selectedPeriod,
      targetValue: targetValue,
      minValue: minValue,
      maxValue: maxValue,
      step: step,
      unit: unit,
      accent: accent,
      isVi: isVi,
      onAdjust: onAdjust,
      onTargetChanged: onSelectPreset,
      onEditDirect: onEditDirect,
    ),
  ];

  List<Widget> _buildGuidanceWidgets({required bool isSplit}) => [
    GoalPresetsGrid(
      goalType: selectedType,
      period: selectedPeriod,
      targetValue: targetValue,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      forceTwoByTwo: isSplit,
      onSelect: onSelectPreset,
    ),
    const SizedBox(height: KineticTokens.spaceMD),
    GoalImpactDisclosureCard(
      goalType: selectedType,
      period: selectedPeriod,
      targetValue: targetValue,
      useMetricUnits: useMetricUnits,
      accent: accent,
      isVi: isVi,
      initiallyExpanded: isSplit,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final metrics = KineticAdaptiveLayout.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final leftPad = horizontalPadding + mediaPadding.left;
    final rightPad = horizontalPadding + mediaPadding.right;
    final configItems = _buildConfigurationWidgets();
    final isTabletop = metrics.isTabletop;

    final primaryBottomPad = 24.0 + (isTabletop ? 0.0 : viewPadding.bottom);
    final primaryPane = ListView(
      controller: primaryScrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        leftPad,
        topPadding,
        isTabletop ? rightPad : 0,
        primaryBottomPad,
      ),
      children: configItems,
    );

    final secondaryPane = Column(
      children: [
        Expanded(
          child: ListView(
            controller: secondaryScrollController,
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isTabletop ? leftPad : 0,
              isTabletop ? KineticTokens.spaceSM : topPadding,
              rightPad,
              16,
            ),
            children: _buildGuidanceWidgets(isSplit: true),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            left: isTabletop ? leftPad : 0,
            right: rightPad,
          ),
          child: splitDock,
        ),
      ],
    );

    final compactList = ListView(
      controller: primaryScrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        leftPad,
        topPadding,
        rightPad,
        compactBottomPadding,
      ),
      children: [
        ...configItems,
        const SizedBox(height: KineticTokens.spaceMD),
        ..._buildGuidanceWidgets(isSplit: false),
      ],
    );

    return KineticAdaptiveSplitPane(
      spacing: KineticTokens.spaceLG,
      primary: primaryPane,
      secondary: secondaryPane,
      compactChild: compactList,
    );
  }
}
