import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/home_weekly_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_discard_workout_dialog.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeRecoverableWorkoutSection extends ConsumerWidget {
  final VoidCallback? onToastShown;

  const HomeRecoverableWorkoutSection({super.key, this.onToastShown});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(
      recoverableInterruptedSessionProvider.select(
        (async) => async.valueOrNull,
      ),
    );
    if (session == null) {
      return const SizedBox.shrink();
    }
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    return HomeRecoverableWorkoutBanner(
      key: ValueKey(session.id),
      session: session,
      isVi: isVi,
      onToastShown: onToastShown,
    );
  }
}

class HomeRecoverableWorkoutBanner extends ConsumerStatefulWidget {
  final WorkoutSession session;
  final bool isVi;
  final VoidCallback? onToastShown;

  const HomeRecoverableWorkoutBanner({
    super.key,
    required this.session,
    required this.isVi,
    this.onToastShown,
  });

  @override
  ConsumerState<HomeRecoverableWorkoutBanner> createState() =>
      _HomeRecoverableWorkoutBannerState();
}

class _HomeRecoverableWorkoutBannerState
    extends ConsumerState<HomeRecoverableWorkoutBanner> {
  bool _isSaving = false;
  bool _isDiscarding = false;
  bool _isDismissed = false;

  bool get _isBusy => _isSaving || _isDiscarding;

  void _showToast(String message, KineticToastVariant variant) {
    KineticToast.show(context, message, variant: variant);
    widget.onToastShown?.call();
  }

  Future<void> _handleDiscard() async {
    if (_isBusy) return;
    final confirmed = await showHomeDiscardWorkoutDialog(
      context,
      isVi: widget.isVi,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDiscarding = true);
    try {
      await ref
          .read(workoutRepositoryProvider)
          .deleteSession(widget.session.id);
      if (!mounted) return;
      ref.invalidate(recoverableInterruptedSessionProvider);
      ref.invalidate(workoutListProvider);
      setState(() => _isDismissed = true);
    } catch (_) {
      if (!mounted) return;
      final message = widget.isVi
          ? 'Không thể xóa buổi tập chưa lưu. Vui lòng thử lại.'
          : 'Could not discard the unsaved workout. Please try again.';
      _showToast(message, KineticToastVariant.error);
    } finally {
      if (mounted) setState(() => _isDiscarding = false);
    }
  }

  Future<void> _handleRecover() async {
    if (_isBusy) return;
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(workoutRepositoryProvider);
      final metadata =
          ScientificResultMetadata.decode(widget.session.routeMatchMetricsJson)
            ..remove('recording_checkpoint')
            ..['recording_recovered'] = true
            ..putIfAbsent(
              'raw_evidence_cutoff',
              () => widget.session.endedAt.toUtc().toIso8601String(),
            )
            ..['scientific_result_version'] = 1;
      final recovered = widget.session.copyWith(
        routeMatchMetricsJson: jsonEncode(metadata),
      );
      await repo.cacheSessionLocal(recovered, isSynced: false);
      if (!mounted) return;
      ref.invalidate(workoutListProvider);
      ref.invalidate(recoverableInterruptedSessionProvider);
      setState(() => _isDismissed = true);
      final message = widget.isVi
          ? 'Đã khôi phục và lưu buổi tập!'
          : 'Workout recovered and saved!';
      _showToast(message, KineticToastVariant.success);
    } catch (_) {
      if (!mounted) return;
      final message = widget.isVi
          ? 'Chưa thể lưu buổi tập. Dữ liệu khôi phục vẫn được giữ.'
          : 'Workout could not be saved. Recovery data is retained.';
      _showToast(message, KineticToastVariant.error);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildActions(double textScale) {
    final discardButton = KineticButton(
      label: widget.isVi ? 'Bỏ qua' : 'Discard',
      variant: KineticButtonVariant.secondary,
      isLoading: _isDiscarding,
      onPressed: _isBusy ? null : _handleDiscard,
    );
    final savingLabel = widget.isVi ? 'Đang lưu...' : 'Saving...';
    final idleLabel = widget.isVi ? 'Lưu lại' : 'Recover & Save';
    final saveButton = KineticButton(
      label: _isSaving ? savingLabel : idleLabel,
      icon: BladeIcon.iconDataFor(BladeIconName.check),
      isLoading: _isSaving,
      onPressed: _isBusy ? null : _handleRecover,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 290 || textScale >= 1.4) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              saveButton,
              const SizedBox(height: KineticTokens.spaceXS),
              discardButton,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: discardButton),
            const SizedBox(width: KineticTokens.spaceXS),
            Expanded(child: saveButton),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isDismissed) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((async) => async.value ?? true),
    );
    final mins = (widget.session.durationSec / 60).round();
    final distance = useMetricUnits
        ? widget.session.distanceKm
        : WorkoutFormatters.kmToMi(widget.session.distanceKm);
    final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetricUnits);
    final sport = localizeHomeActivityType(
      widget.session.activityType,
      widget.isVi,
    );
    final durationUnit = widget.isVi ? 'phút' : 'min';
    final summary =
        '$sport · ${distance.toStringAsFixed(2)} $unit · $mins $durationUnit';
    final accentAlpha = !colors.isDark ? 0.35 : 0.45;
    final borderColor = colors.highContrast
        ? colors.primary
        : colors.primary.withValues(alpha: accentAlpha);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: hPad,
        vertical: KineticTokens.spaceXS,
      ),
      child: KineticCard(
        borderRadius: KineticTokens.radiusHero,
        borderColor: borderColor,
        padding: const EdgeInsets.all(KineticTokens.spaceMD),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(KineticTokens.spaceXS),
                  decoration: BoxDecoration(
                    color: colors.primaryTint,
                    shape: BoxShape.circle,
                  ),
                  child: BladeIcon(
                    BladeIconName.clock,
                    color: colors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: KineticTokens.spaceSM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isVi
                            ? 'Phát hiện buổi tập chưa lưu'
                            : 'Unsaved workout detected',
                        style: KineticTypography.headlineSmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary,
                        style: KineticTypography.tabular(
                          KineticTypography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                          platform: platform,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            _buildActions(textScale),
          ],
        ),
      ),
    );
  }
}
