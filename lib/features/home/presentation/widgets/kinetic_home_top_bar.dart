import 'package:fitness_exercise_application/features/home/presentation/widgets/home_top_bar_actions.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

const List<String> _weekdaysVi = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];
const List<String> _weekdaysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const List<String> _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

class KineticHomeTopBar extends StatelessWidget {
  final ImageProvider? avatarImage;
  final String? initials;
  final String displayName;
  final String greeting;
  final int streakCount;
  final bool isVi;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onStreakTap;
  final VoidCallback? onNotificationTap;
  final bool showGreeting;
  final bool showActions;

  const KineticHomeTopBar({
    super.key,
    this.avatarImage,
    this.initials,
    required this.displayName,
    required this.greeting,
    required this.streakCount,
    this.isVi = true,
    this.onAvatarTap,
    this.onStreakTap,
    this.onNotificationTap,
    this.showGreeting = true,
    this.showActions = true,
  });

  String _formatDateEyebrow(DateTime date) {
    final weekday = isVi
        ? _weekdaysVi[date.weekday - 1]
        : _weekdaysEn[date.weekday - 1];
    if (!isVi) {
      return '$weekday, ${_monthsEn[date.month - 1]} ${date.day}';
    }
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$weekday · $day/$month';
  }

  String _profileLabel() {
    final trimmedName = displayName.trim();
    final trimmedInitials = (initials ?? '').trim();
    final resolved = trimmedName.isNotEmpty ? trimmedName : trimmedInitials;
    if (resolved.isEmpty) {
      return isVi ? 'Hồ sơ' : 'Profile';
    }
    return isVi ? 'Hồ sơ, $resolved' : 'Profile, $resolved';
  }

  double _resolveTitleSize(double screenWidth) {
    if (screenWidth < 360) return 23.0;
    if (screenWidth < 375) return 25.0;
    return 28.0;
  }

  Widget _buildGreetingColumn(
    BuildContext context,
    KineticColors colors,
    double screenWidth,
  ) {
    final platform = Theme.of(context).platform;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final fallback = isVi ? 'Chào buổi sáng' : 'Good morning';
    final resolvedGreeting = greeting.isNotEmpty ? greeting : fallback;
    final titleStyle = KineticTypography.tabTitleOf(
      colors,
    ).copyWith(fontSize: _resolveTitleSize(screenWidth));
    final titleWidget = textScale >= 1.4
        ? Text(
            resolvedGreeting,
            style: titleStyle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(resolvedGreeting, style: titleStyle, maxLines: 1),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _formatDateEyebrow(DateTime.now()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.tabular(
            KineticTypography.tabEyebrow.copyWith(
              color: colors.textSecondary,
              fontSize: 11.5,
            ),
            platform: platform,
          ),
        ),
        const SizedBox(height: 3),
        Semantics(header: true, child: titleWidget),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!showGreeting && !showActions) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final vPad = screenWidth < 375 ? 10.0 : 12.0;
    final stackOnLargeText = showGreeting && showActions && textScale >= 1.65;
    final compactStreak =
        screenWidth < 360 || (!showGreeting && screenWidth < 768);
    final actions = HomeTopBarActions(
      avatarImage: avatarImage,
      profileLabel: _profileLabel(),
      streakCount: streakCount,
      isVi: isVi,
      compactStreak: compactStreak,
      onAvatarTap: onAvatarTap,
      onStreakTap: onStreakTap,
      onNotificationTap: onNotificationTap,
    );

    final Widget child;
    if (stackOnLargeText) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildGreetingColumn(context, colors, screenWidth),
          const SizedBox(height: KineticTokens.spaceXXS),
          Align(alignment: Alignment.centerRight, child: actions),
        ],
      );
    } else if (!showGreeting) {
      child = Align(alignment: Alignment.centerRight, child: actions);
    } else {
      child = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: _buildGreetingColumn(context, colors, screenWidth)),
          if (showActions) ...[const SizedBox(width: 4), actions],
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      child: child,
    );
  }
}
