import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

String streakDayStatusSemantic({
  required bool isVi,
  required bool isActive,
  required bool isToday,
  required bool isFuture,
}) {
  if (isActive && isToday) {
    return isVi ? 'hôm nay, đã hoàn thành' : 'today, completed';
  }
  if (isActive) {
    return isVi ? 'đã hoàn thành' : 'completed';
  }
  if (isToday) {
    return isVi ? 'hôm nay, chưa tập' : 'today, not completed';
  }
  if (isFuture) {
    return isVi ? 'sắp tới' : 'upcoming';
  }
  return isVi ? 'chưa tập' : 'rest day';
}

Widget streakTodayDot(KineticColors colors) => Container(
  width: 5,
  height: 5,
  decoration: BoxDecoration(shape: BoxShape.circle, color: colors.accentFill),
);

Widget streakEmptyDayGlyph(KineticColors colors, {required bool isFuture}) {
  if (isFuture) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.textMuted.withValues(alpha: 0.48),
      ),
    );
  }
  return Container(
    width: 7,
    height: 1.5,
    decoration: BoxDecoration(
      color: colors.textMuted.withValues(alpha: 0.64),
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
    ),
  );
}

class CompactStreakDayCell extends StatelessWidget {
  final String label;
  final String fullName;
  final bool isActive;
  final bool isToday;
  final bool isFuture;
  final bool isVi;

  const CompactStreakDayCell({
    super.key,
    required this.label,
    required this.fullName,
    required this.isActive,
    required this.isToday,
    required this.isFuture,
    required this.isVi,
  });

  Widget _buildGlyph(KineticColors colors) {
    if (isActive) {
      return const BladeIcon(
        BladeIconName.check,
        size: 12,
        color: Colors.white,
      );
    }
    if (isToday) {
      return streakTodayDot(colors);
    }
    return streakEmptyDayGlyph(colors, isFuture: isFuture);
  }

  BoxBorder? _resolveRingBorder(KineticColors colors, bool highContrast) {
    if (isToday && !isActive) {
      return Border.all(color: colors.accentFill, width: 1.75);
    }
    if (highContrast) {
      return Border.all(
        color: isActive ? colors.accentFill : colors.borderControl,
        width: 1.25,
      );
    }
    if (!isActive) {
      return Border.all(
        color: colors.isDark
            ? Colors.white.withValues(alpha: isFuture ? 0.14 : 0.20)
            : Color.fromRGBO(60, 60, 67, isFuture ? 0.16 : 0.22),
        width: 0.75,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final status = streakDayStatusSemantic(
      isVi: isVi,
      isActive: isActive,
      isToday: isToday,
      isFuture: isFuture,
    );
    final restFill = colors.isDark
        ? Color(isFuture ? 0x36787880 : 0x4A787880)
        : Color(isFuture ? 0x1F787880 : 0x2E787880);
    final idleFill = isToday
        ? colors.accentFill.withValues(alpha: colors.isDark ? 0.22 : 0.12)
        : restFill;

    return Semantics(
      label: '$fullName, $status',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Text(
                label,
                style: KineticTypography.caption.copyWith(
                  color: isToday ? colors.textPrimary : colors.textSecondary,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive ? colors.accentFill : idleFill,
                border: _resolveRingBorder(colors, highContrast),
              ),
              child: _buildGlyph(colors),
            ),
          ],
        ),
      ),
    );
  }
}
