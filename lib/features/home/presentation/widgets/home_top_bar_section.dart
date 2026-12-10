import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_home_top_bar.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

User? _getSafeUser() {
  try {
    return Supabase.instance.client.auth.currentUser;
  } catch (_) {
    return null;
  }
}

String _greetingForHour(int hour, bool isVi) {
  if (hour >= 5 && hour < 12) {
    return isVi ? 'Chào buổi sáng' : 'Good morning';
  }
  if (hour >= 12 && hour < 18) {
    return isVi ? 'Chào buổi chiều' : 'Good afternoon';
  }
  return isVi ? 'Chào buổi tối' : 'Good evening';
}

String _initialsFromEmail(String? email) {
  final source = (email ?? 'User').split('@').first.trim();
  if (source.isEmpty) {
    return 'A';
  }
  final parts = source
      .split(RegExp(r'[._\-\s]+'))
      .where((element) => element.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return 'A';
  }
  if (parts.length == 1) {
    return parts.first
        .substring(0, math.min(2, parts.first.length))
        .toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String? _nonEmptyString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _homeDisplayName(User? user) {
  final meta = user?.userMetadata;
  final candidate =
      _nonEmptyString(meta?['display_name']) ??
      _nonEmptyString(meta?['full_name']) ??
      _nonEmptyString(meta?['name']) ??
      _nonEmptyString(meta?['username']);
  if (candidate != null) {
    return candidate;
  }
  return (user?.email ?? 'Athlete').split('@').first;
}

class HomeTopBarSection extends ConsumerWidget {
  final bool showGreeting;
  final bool showActions;

  const HomeTopBarSection({
    super.key,
    this.showGreeting = true,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final (currentStreak, longestStreak) = ref.watch(
      streakProvider.select((data) => (data.currentStreak, data.longestStreak)),
    );
    final (remoteUrl, localPath, localBytes) = ref.watch(
      currentAvatarDisplayProvider.select(
        (avatar) => (avatar.remoteUrl, avatar.localPath, avatar.localBytes),
      ),
    );
    final avatarImage = AvatarDisplayState(
      remoteUrl: remoteUrl,
      localPath: localPath,
      localBytes: localBytes,
    ).imageProvider;
    final user = _getSafeUser();
    final streak = StreakData(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
    );

    return KineticHomeTopBar(
      avatarImage: avatarImage,
      initials: _initialsFromEmail(user?.email),
      displayName: _homeDisplayName(user),
      greeting: _greetingForHour(DateTime.now().hour, isVi),
      streakCount: currentStreak,
      isVi: isVi,
      showGreeting: showGreeting,
      showActions: showActions,
      onAvatarTap: () {
        HapticFeedback.selectionClick();
        ref.read(mainTabControllerProvider.notifier).state = profileTabIndex;
      },
      onStreakTap: () => openHomeStreakSheet(context, streak),
      onNotificationTap: () => Navigator.of(context).push(
        buildKineticAdaptiveRoute<void>(
          context,
          (_) => const NotificationSettingsScreen(),
        ),
      ),
    );
  }
}
