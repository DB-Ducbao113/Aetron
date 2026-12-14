import 'dart:async';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_delete_confirm_dialog.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_direct_value_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

double readSingleScrollOffset(ScrollController controller) =>
    controller.positions.length == 1 ? controller.offset : 0.0;

double resolveGoalPairTarget({
  required Map<(GoalType, GoalPeriod), double> drafts,
  required UserGoal? existing,
  required GoalType type,
  required GoalPeriod period,
  required bool useMetric,
}) {
  final draft = drafts[(type, period)];
  if (draft != null && draft.isFinite) {
    final minVal = minGoalTargetFor(type, period, useMetric: useMetric);
    final maxVal = maxGoalTargetFor(type, period, useMetric: useMetric);
    return clampGoalValue(draft, minVal, maxVal);
  }
  if (existing != null &&
      existing.goalType == type &&
      existing.period == period) {
    return existingGoalDisplayTarget(existing, useMetric: useMetric);
  }
  return defaultGoalTargetFor(type, period, useMetric: useMetric);
}

void openGoalDirectValueEditor({
  required BuildContext context,
  required GoalType goalType,
  required GoalPeriod period,
  required double currentValue,
  required bool useMetricUnits,
  required bool isVi,
  required ValueChanged<double> onApply,
}) {
  final colors = context.kinetic;
  final accent = resolveGoalAccent(goalType, colors);
  unawaited(
    showKineticGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GoalDirectValueSheet(
        goalType: goalType,
        initialValue: formatGoalEditableValue(currentValue),
        minValue: minGoalTargetFor(goalType, period, useMetric: useMetricUnits),
        maxValue: maxGoalTargetFor(goalType, period, useMetric: useMetricUnits),
        unitLabel: goalUnitLabel(
          goalType,
          useMetricUnits: useMetricUnits,
          isVi: isVi,
        ),
        accent: accent,
        isVi: isVi,
        onApply: onApply,
      ),
    ),
  );
}

void convertDistanceDraftTargets(
  Map<(GoalType, GoalPeriod), double> drafts, {
  required bool toMetric,
}) {
  final distanceKeys = drafts.keys
      .where((key) => key.$1 == GoalType.distance)
      .toList(growable: false);
  for (final key in distanceKeys) {
    final raw = drafts[key];
    if (raw == null) {
      continue;
    }
    final converted = convertGoalDistanceUnits(raw, toMetric: toMetric);
    final minVal = minGoalTargetFor(key.$1, key.$2, useMetric: toMetric);
    final maxVal = maxGoalTargetFor(key.$1, key.$2, useMetric: toMetric);
    drafts[key] = clampGoalValue(converted, minVal, maxVal);
  }
}

void _showToastOnOverlay(
  OverlayState? overlay,
  String message,
  KineticToastVariant variant,
) {
  if (overlay == null || !overlay.mounted) {
    return;
  }
  KineticToast.showOnOverlay(overlay, message, variant: variant);
}

bool _popRouteIfCurrent({
  required NavigatorState navigator,
  required ModalRoute<dynamic>? route,
  required bool Function() isMounted,
}) {
  final isCurrent = route?.isCurrent ?? false;
  if (!isMounted() || !navigator.mounted || !isCurrent || !navigator.canPop()) {
    return false;
  }
  navigator.pop();
  return true;
}

String _resolveGoalUserId() {
  try {
    return Supabase.instance.client.auth.currentUser?.id ?? 'guest-user';
  } catch (_) {
    return 'guest-user';
  }
}

Future<bool> persistUserGoal({
  required BuildContext context,
  required WidgetRef ref,
  required GoalType goalType,
  required GoalPeriod period,
  required double targetValue,
  required bool useMetricUnits,
  required bool isVi,
  required bool Function() isMounted,
}) async {
  final goalState = ref.read(userGoalProvider);
  if (goalState.isLoading || goalState.hasError) return false;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final navigator = Navigator.of(context);
  final route = ModalRoute.of(context);
  final normalized = normalizeGoalTargetForSave(
    displayValue: targetValue,
    type: goalType,
    useMetricUnits: useMetricUnits,
  );
  if (!targetValue.isFinite ||
      targetValue <= 0 ||
      !normalized.isFinite ||
      normalized <= 0) {
    _showToastOnOverlay(
      overlay,
      isVi
          ? 'Vui lòng chọn hoặc nhập giá trị mục tiêu hợp lệ lớn hơn 0.'
          : 'Please set a valid target value greater than zero.',
      KineticToastVariant.error,
    );
    return false;
  }
  final existing = ref.read(userGoalProvider).valueOrNull;
  final goal = UserGoal(
    id: existing?.id ?? '',
    userId: _resolveGoalUserId(),
    goalType: goalType,
    targetValue: normalized,
    period: period,
    createdAt: existing?.createdAt ?? DateTime.now(),
    updatedAt: DateTime.now(),
  );
  var saved = false;
  try {
    await ref.read(userGoalProvider.notifier).saveGoal(goal);
    saved = true;
  } catch (_) {
    saved = false;
  }
  if (!saved) {
    _showToastOnOverlay(
      overlay,
      isVi
          ? 'Không thể lưu mục tiêu. Vui lòng thử lại.'
          : 'Could not save goal. Please try again.',
      KineticToastVariant.error,
    );
    return false;
  }
  HapticFeedback.mediumImpact();
  final didPop = _popRouteIfCurrent(
    navigator: navigator,
    route: route,
    isMounted: isMounted,
  );
  _showToastOnOverlay(
    overlay,
    isVi ? 'Đã lưu mục tiêu' : 'Goal saved',
    KineticToastVariant.success,
  );
  return didPop;
}

Future<bool> confirmAndDeleteUserGoal({
  required BuildContext context,
  required WidgetRef ref,
  required bool isVi,
  required bool Function() isMounted,
}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final navigator = Navigator.of(context);
  final route = ModalRoute.of(context);
  final confirmed = await showGoalDeleteConfirmDialog(context, isVi: isVi);
  if (confirmed != true || !isMounted()) {
    return false;
  }
  var deleted = false;
  try {
    await ref.read(userGoalProvider.notifier).deleteGoal();
    deleted = true;
  } catch (_) {
    deleted = false;
  }
  if (!deleted) {
    _showToastOnOverlay(
      overlay,
      isVi ? 'Không thể xóa mục tiêu.' : 'Could not delete goal.',
      KineticToastVariant.error,
    );
    return false;
  }
  final didPop = _popRouteIfCurrent(
    navigator: navigator,
    route: route,
    isMounted: isMounted,
  );
  _showToastOnOverlay(
    overlay,
    isVi ? 'Đã xóa mục tiêu' : 'Goal removed',
    KineticToastVariant.success,
  );
  return didPop;
}
