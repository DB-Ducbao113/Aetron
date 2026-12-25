import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the published pending cycle still belongs to this owner segment.
bool hasCurrentPendingRefresh(WidgetRef ref) {
  final result = ref.read(appRefreshStateProvider);
  if (result?.outcome != CycleOutcome.pending) return false;
  String? owner;
  try {
    owner = ref.read(currentUserIdProvider);
  } catch (_) {
    return false;
  }
  final key = result?.key;
  final view = result?.view;
  return owner != null &&
      key != null &&
      view != null &&
      key.ownerId == owner &&
      view.ownerId == owner &&
      key.ownerSegment == view.ownerSegment &&
      ref.read(refreshDataViewSamplerProvider).accepts(view, owner);
}

/// Presents one app-wide refresh without covering page skeletons with a spinner.
class KineticPullToRefresh extends ConsumerWidget {
  const KineticPullToRefresh({
    super.key,
    required this.child,
    required this.hasData,
    required this.isSkeleton,
    required this.hasError,
    this.onRefreshLocal,
  });

  final Widget child;
  final bool hasData;
  final bool isSkeleton;
  final bool hasError;
  final VoidCallback? onRefreshLocal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? owner;
    try {
      owner = ref.watch(currentUserIdProvider);
    } catch (_) {
      // Screens can also render before authentication is initialized.
    }
    final result = ref.watch(appRefreshStateProvider);
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final matches =
        owner != null &&
        result?.key?.ownerId == owner &&
        result?.view != null &&
        ref.read(refreshDataViewSamplerProvider).accepts(result!.view!, owner);
    final failed =
        (!hasData && hasError) ||
        matches &&
            (result.outcome == CycleOutcome.partial ||
                result.outcome == CycleOutcome.unavailable);

    Future<void> refresh() async {
      onRefreshLocal?.call();
      if (owner != null) {
        await ref.read(appRefreshCoordinatorProvider).refresh(owner);
      }
    }

    final page = isSkeleton
        ? IgnorePointer(
            child: ExcludeSemantics(
              child: TickerMode(
                enabled: !MediaQuery.disableAnimationsOf(context),
                child: child,
              ),
            ),
          )
        : child;
    return Column(
      children: [
        if (failed && hasData) _RecoveryBanner(isVi: isVi, onRetry: refresh),
        Expanded(
          child: failed && !hasData
              ? Center(
                  child: _RecoveryBanner(isVi: isVi, onRetry: refresh),
                )
              : RefreshIndicator.noSpinner(onRefresh: refresh, child: page),
        ),
      ],
    );
  }
}

class _RecoveryBanner extends StatelessWidget {
  const _RecoveryBanner({required this.isVi, required this.onRetry});
  final bool isVi;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface1,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            isVi ? 'Không thể cập nhật dữ liệu.' : 'Could not update data.',
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: colors.primary,
            ),
            onPressed: onRetry,
            child: Text(isVi ? 'Thử lại' : 'Retry'),
          ),
        ],
      ),
    );
  }
}
