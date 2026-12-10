import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';

const LinearGradient kDockLightGlassGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0x4FFFFFFF), Color(0x38FFFFFF), Color(0x43F2F6FC)],
  stops: [0.0, 0.55, 1.0],
);

LinearGradient sidebarGlassGradient(KineticColors colors) {
  if (colors.isDark) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        const Color(0xFF3A3A40).withValues(alpha: 0.28),
        const Color(0xFF2C2C32).withValues(alpha: 0.22),
      ],
    );
  }
  return kDockLightGlassGradient;
}

List<BoxShadow> dockOuterShadows(KineticColors colors, {required bool opaque}) {
  if (opaque) {
    return const [];
  }
  return [
    BoxShadow(
      color: colors.isDark
          ? Colors.black.withValues(alpha: 0.36)
          : const Color(0xFF0F172A).withValues(alpha: 0.12),
      blurRadius: 24.0,
      offset: const Offset(0.0, 8.0),
      spreadRadius: -4.0,
    ),
    BoxShadow(
      color: colors.isDark
          ? Colors.black.withValues(alpha: 0.18)
          : const Color(0xFF0F172A).withValues(alpha: 0.05),
      blurRadius: 6.0,
      offset: const Offset(0.0, 2.0),
    ),
  ];
}

BoxDecoration dockSurfaceDecoration(
  KineticColors colors, {
  required BorderRadius radius,
  required bool opaque,
  required bool useGlass,
}) {
  if (opaque) {
    return BoxDecoration(
      color: colors.surface1,
      borderRadius: radius,
      border: Border.all(color: colors.borderControl, width: 1.5),
    );
  }
  if (!useGlass) {
    return BoxDecoration(
      color: colors.isDark
          ? const Color(0xE62C2C30)
          : Colors.white.withValues(alpha: 0.94),
      borderRadius: radius,
      border: Border.all(color: colors.borderSubtle, width: 0.75),
    );
  }
  final border = Border.all(
    color: colors.isDark
        ? Colors.white.withValues(alpha: 0.20)
        : Colors.white.withValues(alpha: 0.34),
    width: 0.75,
  );
  if (colors.isDark) {
    return BoxDecoration(
      gradient: sidebarGlassGradient(colors),
      borderRadius: radius,
      border: border,
    );
  }
  return BoxDecoration(
    gradient: kDockLightGlassGradient,
    borderRadius: radius,
    border: border,
  );
}

BoxDecoration dockActivePillDecoration(
  KineticColors colors, {
  required BorderRadius radius,
  required bool opaque,
  required bool useGlass,
}) {
  if (opaque) {
    return BoxDecoration(
      color: colors.primaryTint,
      borderRadius: radius,
      border: Border.all(color: colors.primary, width: 1.5),
    );
  }
  if (colors.isDark) {
    return BoxDecoration(
      color: const Color(0x700A0F1C),
      borderRadius: radius,
      border: Border.all(
        color: colors.primary.withValues(alpha: 0.28),
        width: 0.5,
      ),
    );
  }
  return BoxDecoration(
    color: Colors.black.withValues(alpha: 0.055),
    borderRadius: radius,
    border: Border.all(color: Colors.white.withValues(alpha: 0.32), width: 0.5),
  );
}

BoxDecoration dockDetachedOrbDecoration(
  KineticColors colors, {
  required bool selected,
  required bool opaque,
  required bool useGlass,
}) {
  if (selected) {
    final activeColor = useGlass
        ? colors.accentFill.withValues(alpha: 0.96)
        : colors.accentFill;
    return BoxDecoration(
      shape: BoxShape.circle,
      color: opaque ? colors.accentFill : activeColor,
      border: Border.all(
        color: opaque
            ? colors.borderControl
            : Colors.white.withValues(alpha: 0.36),
        width: opaque ? 1.5 : 0.75,
      ),
    );
  }
  if (opaque) {
    return BoxDecoration(
      shape: BoxShape.circle,
      color: colors.surface1,
      border: Border.all(color: colors.borderControl, width: 1.5),
    );
  }
  return BoxDecoration(
    shape: BoxShape.circle,
    color: colors.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.38),
    border: Border.all(
      color: colors.isDark
          ? Colors.white.withValues(alpha: 0.24)
          : const Color.fromRGBO(0, 102, 204, 0.22),
      width: 0.75,
    ),
  );
}

ShapeDecoration sidebarSelectedDecoration(
  KineticColors colors, {
  required BorderRadius radius,
  required bool opaque,
  required bool useGlass,
}) {
  final pill = dockActivePillDecoration(
    colors,
    radius: radius,
    opaque: opaque,
    useGlass: useGlass,
  );
  final border = pill.border as Border?;
  return ShapeDecoration(
    color: pill.color,
    shape: RoundedSuperellipseBorder(
      borderRadius: radius,
      side: border?.top ?? BorderSide.none,
    ),
  );
}
