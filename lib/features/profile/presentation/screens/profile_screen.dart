import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_athlete_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_biometrics_bento.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_profile_top_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_account_actions.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_actions_section.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_scroll_header_frame.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_security_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final ScrollController _scrollController =
      widget.scrollController ?? ScrollController();
  bool _scrolled = false;
  bool _isAccountActionBusy = false;

  Future<void> _runAccountAction(Future<void> Function() action) async {
    if (_isAccountActionBusy) return;
    _isAccountActionBusy = true;
    try {
      await action();
    } finally {
      _isAccountActionBusy = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final next = _scrollController.offset > 4.0;
    if (next != _scrolled) {
      setState(() => _scrolled = next);
    }
  }

  Future<void> _handleRefresh(String? userId) async {
    try {
      if (userId != null) {
        final repository = ref.read(userProfileRepositoryProvider);
        final remote = await repository.fetchRemote(userId);
        if (remote != null) await repository.cacheLocal(remote);
        if (!mounted) return;
        ref.invalidate(userProfileProvider(userId));
        await ref.read(userProfileProvider(userId).future);
        if (!mounted) {
          return;
        }
      }
      await ref.read(userGoalProvider.notifier).refresh();
      if (!mounted) {
        return;
      }
      await ref.read(workoutListProvider.notifier).refresh();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Profile refresh failed: ${error.runtimeType}');
      }
    }
  }

  void _handleRetry(String? userId) {
    if (userId != null) {
      ref.invalidate(userProfileProvider(userId));
    }
    ref.invalidate(currentUserProfileProvider);
    ref.invalidate(userGoalProvider);
    ref.invalidate(workoutListProvider);
  }

  Widget _buildErrorBody({
    required Object error,
    required AppLanguage currentLang,
    required String? userId,
    required double hPad,
    required double bottomPad,
  }) {
    if (kDebugMode) {
      debugPrint('Profile load failed: ${error.runtimeType}');
    }
    final isVi = currentLang == AppLanguage.vi;
    return ListView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        hPad,
        KineticTokens.spaceMD,
        hPad,
        bottomPad,
      ),
      children: [
        KineticStatePanel(
          tone: KineticStateTone.error,
          language: currentLang,
          title: isVi ? 'Không thể tải hồ sơ' : 'Could not load profile',
          message: isVi
              ? 'Không thể tải hồ sơ. Vui lòng thử lại.'
              : 'Could not load profile. Please try again.',
          onRetry: () => _handleRetry(userId),
        ),
      ],
    );
  }

  Widget _buildLoadedBody({
    required BuildContext context,
    required User? user,
    required String? userId,
    required UserProfile? profile,
    required AvatarState avatar,
    required int currentStreak,
    required bool useMetricUnits,
    required AppLanguage currentLang,
    required double hPad,
    required double bottomPad,
  }) {
    final identityPane = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KineticAthleteCard(
          user: user,
          profile: profile,
          avatarState: avatar,
          currentStreak: currentStreak,
          currentLang: currentLang,
          onCameraTap: () => openProfileAvatarSourceSheet(context, ref),
        ),
        const SizedBox(height: KineticTokens.spaceSM),
        KineticBiometricsBento(
          profile: profile,
          useMetricUnits: useMetricUnits,
          currentLang: currentLang,
          onEdit: () => openProfileBiometricsEditor(
            context,
            ref,
            profile: profile,
            userId: userId,
          ),
        ),
      ],
    );
    final actionsPane = ProfileActionsSection(
      currentLang: currentLang,
      onOpenSecurity: () => unawaited(
        showProfileSecuritySheet(
          context,
          accountUsername: resolveProfileAccountUsername(user),
          currentLang: currentLang,
          onDeleteAccount: () => _runAccountAction(
            () => confirmProfileDeleteAccount(context, ref, lang: currentLang),
          ),
        ),
      ),
      onLogout: () => unawaited(
        _runAccountAction(
          () => confirmProfileLogout(context, ref, lang: currentLang),
        ),
      ),
    );

    return SingleChildScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        hPad,
        KineticTokens.spaceXS,
        hPad,
        bottomPad,
      ),
      child: ProfileCreaseAwareSplit(
        horizontalPadding: hPad,
        primary: identityPane,
        secondary: actionsPane,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final user = getSafeProfileUser();
    final userId = user?.id;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final avatar = ref.watch(avatarUploadProvider);
    final currentStreak = ref.watch(
      streakProvider.select((state) => state.currentStreak),
    );
    final useMetricUnits = ref.watch(
      metricUnitsPreferenceProvider.select(
        (async) => async.valueOrNull ?? true,
      ),
    );
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final bottomPad = AetronBottomBar.scrollBottomPaddingOf(context);
    final refreshLabel = currentLang == AppLanguage.vi
        ? 'Đang làm mới hồ sơ'
        : 'Refreshing profile';

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        child: Column(
          children: [
            ProfileScrollHeaderFrame(
              scrolled: _scrolled,
              horizontalPadding: hPad,
              child: KineticProfileTopBar(
                currentLang: currentLang,
                onSettingsTap: () => openProfileSettings(context),
              ),
            ),
            Expanded(
              child: KineticPullToRefresh(
                semanticsLabel: refreshLabel,
                onRefresh: () => _handleRefresh(userId),
                refreshingOverlayBuilder: (_) => KineticSkeleton.profile(),
                child: profileAsync.when(
                  skipLoadingOnReload: true,
                  skipLoadingOnRefresh: true,
                  loading: KineticSkeleton.profile,
                  error: (error, _) => _buildErrorBody(
                    error: error,
                    currentLang: currentLang,
                    userId: userId,
                    hPad: hPad,
                    bottomPad: bottomPad,
                  ),
                  data: (profile) => _buildLoadedBody(
                    context: context,
                    user: user,
                    userId: userId,
                    profile: profile,
                    avatar: avatar,
                    currentStreak: currentStreak,
                    useMetricUnits: useMetricUnits,
                    currentLang: currentLang,
                    hPad: hPad,
                    bottomPad: bottomPad,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
