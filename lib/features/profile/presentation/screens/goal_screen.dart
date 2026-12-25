import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_actions_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_screen_body.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_sticky_action_dock.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_top_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key});

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  final ScrollController _primaryScrollController = ScrollController();
  final ScrollController _secondaryScrollController = ScrollController();
  final Map<(GoalType, GoalPeriod), double> _draftTargets = {};

  GoalType _selectedType = GoalType.distance;
  GoalPeriod _selectedPeriod = GoalPeriod.weekly;
  double _targetValue = 35.0;
  bool _isSaving = false;
  bool _isDeleting = false;
  bool _lastMetricUnits = true;
  bool _scrolled = false;
  bool _dirty = false;
  bool _hydrated = false;

  bool get _isBusy => _isSaving || _isDeleting;

  @override
  void initState() {
    super.initState();
    _primaryScrollController.addListener(_handleScroll);
    _secondaryScrollController.addListener(_handleScroll);
    final initial = ref.read(userGoalProvider);
    _hydrated = initial is AsyncData<UserGoal?>;
    final existing = initial.valueOrNull;
    _lastMetricUnits =
        ref.read(metricUnitsPreferenceProvider).valueOrNull ?? true;
    if (existing != null) {
      _selectedType = existing.goalType;
      _selectedPeriod = existing.period;
      _targetValue = existingGoalDisplayTarget(
        existing,
        useMetric: _lastMetricUnits,
      );
      return;
    }
    _targetValue = defaultGoalTargetFor(
      _selectedType,
      _selectedPeriod,
      useMetric: _lastMetricUnits,
    );
  }

  @override
  void dispose() {
    _primaryScrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _secondaryScrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  void _handleScroll() {
    final primaryOffset = readSingleScrollOffset(_primaryScrollController);
    final secondaryOffset = readSingleScrollOffset(_secondaryScrollController);
    final next = primaryOffset > 4.0 || secondaryOffset > 4.0;
    if (mounted && next != _scrolled) {
      setState(() => _scrolled = next);
    }
  }

  double _targetFor(GoalType type, GoalPeriod period, bool useMetric) =>
      resolveGoalPairTarget(
        drafts: _draftTargets,
        existing: ref.read(userGoalProvider).valueOrNull,
        type: type,
        period: period,
        useMetric: useMetric,
      );

  void _reconcileMetricUnits(bool isMetric) {
    if (isMetric == _lastMetricUnits) {
      return;
    }
    setState(() {
      _lastMetricUnits = isMetric;
      convertDistanceDraftTargets(_draftTargets, toMetric: isMetric);
      if (_selectedType == GoalType.distance) {
        _targetValue = _targetFor(_selectedType, _selectedPeriod, isMetric);
      }
    });
  }

  void _selectPair(GoalType type, GoalPeriod period) {
    if (_selectedType == type && _selectedPeriod == period) {
      return;
    }
    setState(() {
      _dirty = true;
      _selectedType = type;
      _selectedPeriod = period;
      _targetValue = _targetFor(type, period, _lastMetricUnits);
    });
  }

  void _updateTarget(double value) {
    if (!mounted) {
      return;
    }
    final minVal = minGoalTargetFor(
      _selectedType,
      _selectedPeriod,
      useMetric: _lastMetricUnits,
    );
    final maxVal = maxGoalTargetFor(
      _selectedType,
      _selectedPeriod,
      useMetric: _lastMetricUnits,
    );
    final clamped = clampGoalValue(value, minVal, maxVal);
    setState(() {
      _dirty = true;
      _targetValue = clamped;
      _draftTargets[(_selectedType, _selectedPeriod)] = clamped;
    });
  }

  void _adjustTarget(double delta) {
    HapticFeedback.selectionClick();
    _updateTarget(_targetValue + delta);
  }

  Future<void> _runBusy({
    required ValueChanged<bool> setFlag,
    required Future<bool> Function() action,
  }) async {
    final goalState = ref.read(userGoalProvider);
    if (_isBusy || goalState.isLoading || goalState.hasError) {
      return;
    }
    setState(() => setFlag(true));
    var didPop = false;
    try {
      didPop = await action();
    } finally {
      if (!didPop && mounted) {
        setState(() => setFlag(false));
      }
    }
  }

  Future<void> _save() => _runBusy(
    setFlag: (value) => _isSaving = value,
    action: () => persistUserGoal(
      context: context,
      ref: ref,
      goalType: _selectedType,
      period: _selectedPeriod,
      targetValue: _targetValue,
      useMetricUnits: _lastMetricUnits,
      isVi: ref.read(appLanguageProvider) == AppLanguage.vi,
      isMounted: () => mounted,
    ),
  );

  Future<void> _delete(bool isVi) => _runBusy(
    setFlag: (value) => _isDeleting = value,
    action: () => confirmAndDeleteUserGoal(
      context: context,
      ref: ref,
      isVi: isVi,
      isMounted: () => mounted,
    ),
  );

  void _openDirectEditor(bool isVi) => openGoalDirectValueEditor(
    context: context,
    goalType: _selectedType,
    period: _selectedPeriod,
    currentValue: _targetValue,
    useMetricUnits: _lastMetricUnits,
    isVi: isVi,
    onApply: _updateTarget,
  );

  @override
  Widget build(BuildContext context) {
    ref.listen<bool?>(
      metricUnitsPreferenceProvider.select((async) => async.valueOrNull),
      (_, next) {
        if (next != null) {
          _reconcileMetricUnits(next);
        }
      },
    );
    ref.listen<AsyncValue<UserGoal?>>(userGoalProvider, (_, next) {
      if (_hydrated || next is! AsyncData<UserGoal?>) return;
      setState(() {
        _hydrated = true;
        final goal = next.value;
        if (_dirty || goal == null) return;
        _selectedType = goal.goalType;
        _selectedPeriod = goal.period;
        _targetValue = existingGoalDisplayTarget(
          goal,
          useMetric: _lastMetricUnits,
        );
      });
    });
    final goalState = ref.watch(userGoalProvider);
    final colors = context.kinetic;
    final isVi = ref.watch(
      appLanguageProvider.select((lang) => lang == AppLanguage.vi),
    );
    final hasGoal = ref.watch(
      userGoalProvider.select((async) => async.valueOrNull != null),
    );
    final useMetricUnits = _lastMetricUnits;
    final metrics = KineticAdaptiveLayout.of(context);
    final isSplit = metrics.isSplitHorizontal || metrics.isTabletop;
    final unit = goalUnitLabel(
      _selectedType,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );
    final accent = resolveGoalAccent(_selectedType, colors);
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final headerInset = estimateProfileHeaderInset(context);
    final compactBottom = estimateGoalDockBottomClearance(context);
    final minVal = minGoalTargetFor(
      _selectedType,
      _selectedPeriod,
      useMetric: useMetricUnits,
    );
    final maxVal = maxGoalTargetFor(
      _selectedType,
      _selectedPeriod,
      useMetric: useMetricUnits,
    );
    final dock = GoalStickyActionDock(
      goalType: _selectedType,
      period: _selectedPeriod,
      targetValue: _targetValue,
      unit: unit,
      accent: accent,
      isVi: isVi,
      hasGoal: hasGoal,
      isSaving: _isSaving,
      isBusy: _isBusy || goalState.isLoading || goalState.hasError,
      horizontalPadding: hPad,
      includeHorizontalMargin: !isSplit,
      onSave: _save,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        showBottomScrim: false,
        child: Stack(
          children: [
            if (goalState.hasError)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  headerInset + KineticTokens.spaceMD,
                  hPad,
                  compactBottom,
                ),
                child: KineticStatePanel(
                  tone: KineticStateTone.error,
                  language: isVi ? AppLanguage.vi : AppLanguage.en,
                  title: isVi
                      ? 'Không thể tải mục tiêu'
                      : 'Could not load goal',
                  message: isVi ? 'Vui lòng thử lại.' : 'Please try again.',
                  onRetry: () =>
                      unawaited(ref.read(userGoalProvider.notifier).refresh()),
                ),
              )
            else if (goalState.isLoading && !goalState.hasValue)
              Center(
                child: Semantics(
                  label: isVi ? 'Đang tải mục tiêu' : 'Loading goal',
                  child: KineticActivitySpinner(
                    color: colors.primary,
                    size: 28,
                  ),
                ),
              )
            else
              GoalScreenBody(
                primaryScrollController: _primaryScrollController,
                secondaryScrollController: _secondaryScrollController,
                selectedType: _selectedType,
                selectedPeriod: _selectedPeriod,
                targetValue: _targetValue,
                minValue: minVal,
                maxValue: maxVal,
                step: stepSizeForGoal(_selectedType),
                unit: unit,
                accent: accent,
                useMetricUnits: useMetricUnits,
                isVi: isVi,
                horizontalPadding: hPad,
                topPadding: headerInset + KineticTokens.spaceSM,
                compactBottomPadding: compactBottom,
                splitDock: dock,
                onTypeChanged: (type) => _selectPair(type, _selectedPeriod),
                onPeriodChanged: (period) => _selectPair(_selectedType, period),
                onAdjust: _adjustTarget,
                onSelectPreset: _updateTarget,
                onEditDirect: () => _openDirectEditor(isVi),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: GoalTopBar(
                isVi: isVi,
                hasGoal: hasGoal,
                scrolled: _scrolled,
                horizontalPadding: hPad,
                onBack: () => Navigator.of(context).maybePop(),
                onDelete: _isBusy || goalState.isLoading || goalState.hasError
                    ? null
                    : () => unawaited(_delete(isVi)),
              ),
            ),
            if (!isSplit) Positioned(left: 0, right: 0, bottom: 0, child: dock),
          ],
        ),
      ),
    );
  }
}
