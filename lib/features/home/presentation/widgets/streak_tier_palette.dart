import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

@immutable
class StreakTierSpec {
  final Color fillColor;
  final Color onFillColor;
  final Color textColor;
  final String title;
  final bool isDormant;

  const StreakTierSpec({
    required this.fillColor,
    required this.onFillColor,
    required this.textColor,
    required this.title,
    this.isDormant = false,
  });
}

int calculateNextStreakTarget(int days) {
  if (days < 3) return 3;
  if (days < 7) return 7;
  if (days < 14) return 14;
  if (days < 30) return 30;
  if (days < 100) return 100;
  return days + 50;
}

StreakTierSpec _buildTier(
  Color fill,
  Color onFill,
  Color text,
  String titleVi,
  String titleEn,
  bool isVi, {
  bool isDormant = false,
}) => StreakTierSpec(
  fillColor: fill,
  onFillColor: onFill,
  textColor: text,
  title: isVi ? titleVi : titleEn,
  isDormant: isDormant,
);

StreakTierSpec resolveStreakTierSpec(
  int days,
  bool isVi,
  KineticColors colors,
) {
  final onFill = colors.isDark ? colors.onPrimary : Colors.white;
  if (days <= 0) {
    return _buildTier(
      colors.surface3,
      colors.textSecondary,
      colors.textMutedOnGlass,
      'Chưa bắt đầu chuỗi',
      'No active streak',
      isVi,
      isDormant: true,
    );
  }
  if (days < 3) {
    return _buildTier(
      colors.streakSparkFill,
      onFill,
      colors.streakSpark,
      'Tia lửa khởi động',
      'Spark Initiator',
      isVi,
    );
  }
  if (days < 7) {
    return _buildTier(
      colors.primary,
      colors.onPrimary,
      colors.isDark ? colors.primary : colors.splitFastest,
      'Ngọn lửa rực cháy',
      'Blaze Runner',
      isVi,
    );
  }
  if (days < 14) {
    return _buildTier(
      colors.streakInfernoFill,
      onFill,
      colors.streakInferno,
      'Hỏa tiễn bền bỉ',
      'Inferno Streak',
      isVi,
    );
  }
  if (days < 30) {
    return _buildTier(
      colors.streakTitan,
      onFill,
      colors.streakTitan,
      'Chiến binh Titan',
      'Titan Flame',
      isVi,
    );
  }
  return _buildTier(
    colors.streakSupernova,
    onFill,
    colors.streakSupernova,
    'Huyền thoại vũ trụ',
    'Supernova Legend',
    isVi,
  );
}

(Color, String) getStreakTierInfo(int days, bool isVi, KineticColors colors) {
  final spec = resolveStreakTierSpec(days, isVi, colors);
  return (spec.textColor, spec.title);
}

Future<void> openHomeStreakSheet(BuildContext context, StreakData streak) {
  return showKineticGlassSheet<void>(
    context: context,
    builder: (_) =>
        KineticStreakDetailsSheet(streak: streak, syncWithProvider: true),
  );
}
