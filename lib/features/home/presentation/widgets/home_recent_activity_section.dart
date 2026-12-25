import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_recent_skeleton.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_recent_activity_card.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeRecentActivitySection extends ConsumerWidget {
  final bool showMapTiles;
  final double mapHeight;

  const HomeRecentActivitySection({
    super.key,
    required this.showMapTiles,
    this.mapHeight = 140.0,
  });

  void _openWorkoutDetails(
    BuildContext context,
    List<WorkoutSession> workouts,
    String id,
  ) {
    final selected = workouts.cast<WorkoutSession?>().firstWhere(
      (workout) => workout?.id == id,
      orElse: () => null,
    );
    Navigator.of(context).push(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => WorkoutDetailsScreen(workoutId: id, initialWorkout: selected),
      ),
    );
  }

  void _switchTab(WidgetRef ref, int tabIndex) {
    HapticFeedback.selectionClick();
    ref.read(mainTabControllerProvider.notifier).state = tabIndex;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select((async) => async.value ?? true),
    );
    final workoutsAsync = ref.watch(workoutListProvider);
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);

    return workoutsAsync.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      loading: () => HomeRecentSkeleton(mapHeight: mapHeight, isVi: isVi),
      error: (_, _) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: KineticTokens.spaceXS,
        ),
        child: KineticStatePanel(
          tone: KineticStateTone.error,
          language: currentLang,
          borderRadius: KineticTokens.radiusHero,
          title: isVi ? 'Không thể tải dữ liệu' : 'Unable to load data',
          message: isVi
              ? 'Đã xảy ra lỗi khi đồng bộ buổi tập gần đây.'
              : 'An error occurred while syncing recent workouts.',
          onRetry: () => ref.read(workoutListProvider.notifier).refresh(),
        ),
      ),
      data: (workouts) => KineticRecentActivityCard(
        workouts: workouts,
        useMetricUnits: useMetricUnits,
        isVi: isVi,
        showMapTiles: showMapTiles,
        mapHeight: mapHeight,
        onSeeAllTap: () => _switchTab(ref, historyTabIndex),
        onWorkoutTap: (id) => _openWorkoutDetails(context, workouts, id),
        onStartFirstWorkoutTap: () => _switchTab(ref, activityTabIndex),
      ),
    );
  }
}
