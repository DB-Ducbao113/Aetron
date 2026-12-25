import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_recent_activity_section.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_recoverable_workout_banner.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_top_bar_section.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/home_weekly_goal_section.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_explore_routes.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final bool showMapTiles;

  const HomeScreen({super.key, this.showMapTiles = true});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hasActiveToast = false;

  void _markToastShown() => _hasActiveToast = true;

  @override
  void dispose() {
    if (_hasActiveToast) {
      KineticToast.dismiss();
    }
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    await ref.read(workoutListProvider.notifier).refresh();
    if (!mounted) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId != null) {
      ref.invalidate(userProfileProvider(userId));
    }
    ref.invalidate(recoverableInterruptedSessionProvider);
    await Future.wait([
      if (userId != null) ref.read(userProfileProvider(userId).future),
      ref.read(userGoalProvider.notifier).refresh(),
    ]);
    if (!mounted) return;
  }

  List<Widget> _buildCompactSlivers(BuildContext context) {
    return [
      const SliverToBoxAdapter(child: HomeTopBarSection()),
      SliverToBoxAdapter(
        child: HomeRecoverableWorkoutSection(onToastShown: _markToastShown),
      ),
      const SliverToBoxAdapter(child: _HomeOfflineBannerSection()),
      const SliverToBoxAdapter(
        child: KineticEntrance(index: 0, child: HomeWeeklyGoalSection()),
      ),
      SliverToBoxAdapter(
        child: KineticEntrance(
          index: 1,
          child: HomeRecentActivitySection(showMapTiles: widget.showMapTiles),
        ),
      ),
      const SliverToBoxAdapter(
        child: KineticEntrance(
          index: 2,
          child: _HomeExploreSection(useGrid: false),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: AetronBottomBar.scrollBottomPaddingOf(context)),
      ),
    ];
  }

  Widget _buildCreaseSplit(
    KineticLayoutMetrics metrics,
    double maxWidth,
    double rightInset,
    Widget leftPane,
    Widget rightPane,
  ) {
    final leftOffset = math.max(
      0.0,
      metrics.size.width - maxWidth - rightInset,
    );
    final gap = math.min(metrics.creaseGap, maxWidth);
    final maxLeft = math.max(0.0, maxWidth - gap);
    final leftWidth = (metrics.primaryPaneExtent - leftOffset).clamp(
      0.0,
      maxLeft,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: leftWidth, child: leftPane),
        SizedBox(width: gap),
        Expanded(child: rightPane),
      ],
    );
  }

  List<Widget> _buildSplitSlivers(
    BuildContext context,
    KineticLayoutMetrics metrics,
    double maxWidth,
    double rightInset,
  ) {
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    final leftPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (honorCrease) const HomeTopBarSection(showActions: false),
        const KineticEntrance(index: 0, child: HomeWeeklyGoalSection()),
        const SizedBox(height: KineticTokens.spaceSM),
        const KineticEntrance(
          index: 2,
          child: _HomeExploreSection(useGrid: true),
        ),
      ],
    );
    final rightPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (honorCrease) const HomeTopBarSection(showGreeting: false),
        HomeRecoverableWorkoutSection(onToastShown: _markToastShown),
        const _HomeOfflineBannerSection(),
        KineticEntrance(
          index: 1,
          child: HomeRecentActivitySection(
            showMapTiles: widget.showMapTiles,
            mapHeight: 180.0,
          ),
        ),
      ],
    );
    final splitBody = honorCrease
        ? _buildCreaseSplit(metrics, maxWidth, rightInset, leftPane, rightPane)
        : KineticAdaptiveSplitPane(
            spacing: KineticTokens.spaceSM,
            primary: leftPane,
            secondary: rightPane,
          );

    return [
      if (!honorCrease) const SliverToBoxAdapter(child: HomeTopBarSection()),
      SliverToBoxAdapter(child: splitBody),
      SliverToBoxAdapter(
        child: SizedBox(height: AetronBottomBar.scrollBottomPaddingOf(context)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final metrics = KineticAdaptiveLayout.of(context);
    final rightInset = MediaQuery.paddingOf(context).right;

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        child: KineticPullToRefresh(
          onRefresh: _handleRefresh,
          refreshingOverlayBuilder: (_) => KineticSkeleton.home(),
          child: LayoutBuilder(
            builder: (context, constraints) => CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: metrics.isSplitHorizontal
                  ? _buildSplitSlivers(
                      context,
                      metrics,
                      constraints.maxWidth,
                      rightInset,
                    )
                  : _buildCompactSlivers(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeOfflineBannerSection extends ConsumerWidget {
  const _HomeOfflineBannerSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(
      appConnectionProvider.select((async) => async.valueOrNull == false),
    );
    if (!isOffline) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AetronBottomBar.horizontalPagePaddingOf(context),
        vertical: KineticTokens.spaceXXS,
      ),
      child: const KineticOfflineBanner(),
    );
  }
}

class _HomeExploreSection extends ConsumerWidget {
  final bool useGrid;

  const _HomeExploreSection({required this.useGrid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    return KineticExploreRoutes(isVi: isVi, useGrid: useGrid);
  }
}
