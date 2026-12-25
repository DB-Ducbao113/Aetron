import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/field_trial_export_button.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_delete_dialog.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_route_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class WorkoutDetailsScreen extends ConsumerStatefulWidget {
  final String workoutId;
  final bool showMapTiles;
  final WorkoutSession? initialWorkout;

  const WorkoutDetailsScreen({
    super.key,
    required this.workoutId,
    this.initialWorkout,
    this.showMapTiles = true,
  });

  @override
  ConsumerState<WorkoutDetailsScreen> createState() =>
      _WorkoutDetailsScreenState();
}

class _WorkoutDetailsScreenState extends ConsumerState<WorkoutDetailsScreen> {
  bool _deleteFlowActive = false;
  bool _openingCaptured = false;
  bool _openingRejected = false;
  DataView? _openingView;
  int? _openingGeneration;

  bool _isOpeningViewCurrent() {
    String? owner;
    try {
      // Avoid instantiating auth providers before Supabase is ready.
      final auth = Supabase.instance.client.auth;
      owner = ref.watch(currentUserIdProvider) ?? auth.currentUser?.id;
    } catch (_) {
      // Details can also be opened in an unauthenticated local test harness.
    }
    if (!_openingCaptured) {
      _openingCaptured = true;
      if (owner != null) {
        _openingView = ref.read(refreshDataViewSamplerProvider).sample(owner);
        _openingRejected = _openingView == null;
        _openingGeneration = ref
            .read(refreshOwnerDomainLaneProvider)
            .mutationGeneration(owner, RefreshDomain.workouts);
      }
    }
    final view = _openingView;
    if (view == null) return !_openingRejected && owner == null;
    return owner == view.ownerId &&
        ref.read(refreshDataViewSamplerProvider).accepts(view, owner!) &&
        ref
                .read(refreshOwnerDomainLaneProvider)
                .mutationGeneration(owner, RefreshDomain.workouts) ==
            _openingGeneration;
  }

  Future<void> _showDeleteDialog() async {
    // Keep one confirmation/mutation in flight for this screen, even after
    // the dialog has started dismissing.
    if (_deleteFlowActive) return;
    final route = ModalRoute.of(context);
    if (route?.isCurrent != true) return;
    _deleteFlowActive = true;
    final lang = ref.read(appLanguageProvider);
    final colors = context.kinetic;
    final messenger = ScaffoldMessenger.of(context);
    var confirmed = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => KineticDetailsDeleteDialog(
          currentLang: lang,
          onConfirm: () => confirmed = true,
        ),
      );
      if (!confirmed || !mounted || route?.isCurrent != true) return;
      await ref
          .read(workoutListProvider.notifier)
          .deleteWorkout(widget.workoutId);
      if (!mounted) return;
      // Do not pop a different screen if the user navigated while deleting.
      if (route?.isCurrent == true) Navigator.of(context).pop();
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              lang == AppLanguage.vi ? 'Đã xóa buổi tập' : 'Workout deleted',
              style: KineticTypography.label.copyWith(color: colors.background),
            ),
            backgroundColor: colors.primary,
          ),
        );
      }
    } on WorkoutMutationCancelled {
      if (mounted && route?.isCurrent == true && messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              lang == AppLanguage.vi
                  ? 'Đã hủy xóa do tài khoản thay đổi.'
                  : 'Deletion cancelled because the account changed.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted && messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              lang == AppLanguage.vi ? 'Lỗi: $e' : 'Error: $e',
              style: KineticTypography.label.copyWith(color: Colors.white),
            ),
            backgroundColor: colors.error,
          ),
        );
      }
    } finally {
      _deleteFlowActive = false;
    }
  }

  Widget _buildContent(
    BuildContext context,
    WorkoutSession workout,
    WorkoutRoutePresentation? routePresentation,
    AppLanguage currentLang,
    bool useMetricUnits,
    double hPad,
  ) {
    final routePoints = routePresentation?.routePoints ?? const [];
    final routeSegments = routePresentation?.routeSegments ?? const [];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        MediaQuery.viewPaddingOf(context).bottom + 28,
      ),
      children: [
        // 1. Activity Header
        KineticDetailsHeader(
          workout: workout,
          dateLabel: DateFormat(
            'dd/MM/yyyy · HH:mm',
          ).format(workout.startedAt.toLocal()),
          currentLang: currentLang,
        ),
        WorkoutEligibilityNotice(
          metadata: workout.routeMatchMetricsJson,
          recordedDistanceKm: workout.distanceKm,
          workout: workout,
        ),
        if (kFieldBenchmarkMode) FieldTrialExportButton(workoutId: workout.id),
        const SizedBox(height: 14),

        // 2. Route Map Card
        KineticDetailsRouteCard(
          routePoints: routePoints,
          routeSegments: routeSegments,
          activityType: workout.activityType,
          currentLang: currentLang,
          showMapTiles: widget.showMapTiles,
          onViewFullMap: routePoints.isEmpty
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => WorkoutRouteFullMapScreen(
                        routePoints: routePoints,
                        routeSegments: routeSegments,
                        activityType: workout.activityType,
                        currentLang: currentLang,
                      ),
                    ),
                  );
                },
        ),
        const SizedBox(height: 14),

        // 3. Toàn bộ thông số gộp chung thành một list thông tin duy nhất ở dưới màn hình route
        KineticDetailsTelemetryListCard(
          workout: workout,
          useMetricUnits: useMetricUnits,
          currentLang: currentLang,
        ),

        // 4. Lap Splits Card (Km-by-Km laps if present)
        if (workout.lapSplits.isNotEmpty) ...[
          const SizedBox(height: 14),
          KineticDetailsSplitsCard(
            lapSplits: workout.lapSplits,
            useMetricUnits: useMetricUnits,
            showSpeed: workout.activityType.toLowerCase() == 'cycling',
            currentLang: currentLang,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    if (!_isOpeningViewCurrent()) {
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BackButton(color: colors.textPrimary),
              Expanded(
                child: Center(
                  child: Text(
                    currentLang == AppLanguage.vi
                        ? 'Không thể tải buổi tập'
                        : 'Workout unavailable',
                    style: KineticTypography.bodyMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final workoutAsync = ref.watch(workoutProvider(widget.workoutId));
    final routeAsync = ref.watch(
      workoutRoutePresentationProvider(widget.workoutId),
    );
    final useMetricUnits =
        ref.watch(metricUnitsPreferenceProvider).value ?? true;

    // Fast-path: use in-memory workout immediately to prevent skeleton jank on push
    final resolvedWorkout = workoutAsync.valueOrNull ?? widget.initialWorkout;
    final routePresentation =
        routeAsync.valueOrNull ??
        (resolvedWorkout != null
            ? WorkoutRoutePresentation.fromWorkout(resolvedWorkout)
            : null);

    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: Column(
          children: [
            // Top Bar
            KineticDetailsTopBar(
              currentLang: currentLang,
              onBack: () => Navigator.of(context).pop(),
              onDelete: _showDeleteDialog,
            ),

            // Content
            Expanded(
              child: resolvedWorkout != null
                  ? _buildContent(
                      context,
                      resolvedWorkout,
                      routePresentation,
                      currentLang,
                      useMetricUnits,
                      hPad,
                    )
                  : workoutAsync.when(
                      skipLoadingOnReload: true,
                      loading: () => KineticSkeleton.workoutDetails(),
                      error: (error, _) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            currentLang == AppLanguage.vi
                                ? 'Lỗi: $error'
                                : 'Error: $error',
                            style: KineticTypography.bodyMedium.copyWith(
                              color: colors.error,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      data: (workout) {
                        if (workout == null) {
                          return Center(
                            child: Text(
                              currentLang == AppLanguage.vi
                                  ? 'Không tìm thấy buổi tập'
                                  : 'Workout not found',
                              style: KineticTypography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          );
                        }

                        return _buildContent(
                          context,
                          workout,
                          routePresentation,
                          currentLang,
                          useMetricUnits,
                          hPad,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
