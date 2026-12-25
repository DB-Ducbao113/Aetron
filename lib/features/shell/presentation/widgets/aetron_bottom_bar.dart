import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class _DockMetrics {
  final double horizontalMargin;
  final double bottomMargin;
  final double height;
  final double maxWidth;
  final double labelFontSize;
  final double iconSize;
  final double centerButtonSize;
  final double centerIconSize;

  const _DockMetrics({
    required this.horizontalMargin,
    required this.bottomMargin,
    required this.height,
    required this.maxWidth,
    required this.labelFontSize,
    required this.iconSize,
    required this.centerButtonSize,
    required this.centerIconSize,
  });
}

_DockMetrics _resolveDockMetrics(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final viewPadding = MediaQuery.viewPaddingOf(context);
  final width = size.width;
  final screenHeight = size.height;

  final double horizontalMargin;
  final double dockHeight;
  final double labelFontSize;
  final double iconSize;
  final double centerButtonSize;
  final double centerIconSize;
  final double maxWidth;

  if (width < 370) {
    // Ultra compact phones (e.g. 320px width)
    horizontalMargin = 10.0;
    dockHeight = 58.0;
    labelFontSize = 9.8;
    iconSize = 20.0;
    centerButtonSize = 44.0;
    centerIconSize = 22.0;
    maxWidth = 360.0;
  } else if (width <= 390) {
    // Compact phones (iPhone SE 375x667, iPhone mini 375x812)
    horizontalMargin = 12.0;
    dockHeight = 60.0;
    labelFontSize = 10.2;
    iconSize = 21.0;
    centerButtonSize = 44.0;
    centerIconSize = 22.0;
    maxWidth = 390.0;
  } else if (width <= 415) {
    // Standard phones (iPhone 15 / 16 / 14 / 13 @ 390-393px)
    horizontalMargin = 14.0;
    dockHeight = 61.0;
    labelFontSize = 10.5;
    iconSize = 21.5;
    centerButtonSize = 44.0;
    centerIconSize = 22.0;
    maxWidth = 420.0;
  } else {
    // Large Plus & Pro Max phones (iPhone 15 Plus, 15 Pro Max @ 430px)
    horizontalMargin = 16.0;
    dockHeight = 62.0;
    labelFontSize = 10.8;
    iconSize = 22.0;
    centerButtonSize = 44.0;
    centerIconSize = 22.0;
    maxWidth = 430.0;
  }

  final double bottomMargin;
  if (Theme.of(context).platform == TargetPlatform.android) {
    // Android system buttons occupy this entire inset, unlike the iOS
    // home indicator. Keep every dock target above that reserved region.
    bottomMargin = viewPadding.bottom + (screenHeight < 700 ? 8.0 : 12.0);
  } else if (viewPadding.bottom >= 20) {
    // On Face ID / Dynamic Island iPhones (34pt safe area), place the floating
    // dock just above the home indicator (~17pt from bottom) instead of
    // SafeArea's 34pt + padding which lifts the bar too high.
    bottomMargin = (viewPadding.bottom - 17.0).clamp(12.0, 19.0);
  } else if (viewPadding.bottom > 0) {
    bottomMargin = (viewPadding.bottom + 2.0).clamp(10.0, 16.0);
  } else {
    bottomMargin = screenHeight < 700 ? 8.0 : 12.0;
  }

  final dockWidth = math.min(
    maxWidth,
    width -
        math.max(horizontalMargin, viewPadding.left) -
        math.max(horizontalMargin, viewPadding.right),
  );
  final labelWidth = math.max(1.0, dockWidth / 5 - 4);
  final labelStyle = KineticTypography.caption.copyWith(
    fontWeight: FontWeight.w700,
    fontSize: labelFontSize,
    letterSpacing: -0.15,
    height: 1.15,
  );
  final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
  var labelHeight = 0.0;
  for (final label in [
    for (final language in AppLanguage.values)
      for (final key in [
        'nav_home',
        'nav_history',
        'nav_analytics',
        'nav_profile',
      ])
        AppTranslations.get(key, language),
  ]) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: largeText ? 1 : null,
    )..layout(maxWidth: labelWidth);
    labelHeight = math.max(labelHeight, painter.height);
    painter.dispose();
  }
  final adaptiveHeight = math.max(dockHeight, iconSize + 2.5 + labelHeight + 8);

  return _DockMetrics(
    horizontalMargin: horizontalMargin,
    bottomMargin: bottomMargin,
    height: adaptiveHeight,
    maxWidth: maxWidth,
    labelFontSize: labelFontSize,
    iconSize: iconSize,
    centerButtonSize: centerButtonSize,
    centerIconSize: centerIconSize,
  );
}

class AetronBottomBar extends ConsumerWidget {
  const AetronBottomBar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    this.changedOnly = false,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;
  final bool changedOnly;

  /// Total vertical footprint of the floating dock from the physical bottom
  /// edge of the screen (dock height + bottom clearance), adapted per phone.
  static double bottomFootprintOf(BuildContext context) {
    final metrics = _resolveDockMetrics(context);
    return metrics.height + metrics.bottomMargin;
  }

  /// Bottom padding for scrollable tab content so items clear the floating dock.
  static double scrollBottomPaddingOf(BuildContext context) {
    return bottomFootprintOf(context) + 28.0;
  }

  /// Responsive horizontal page padding across narrow SE and wide Pro Max phones.
  static double horizontalPagePaddingOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width < 370 ? 16.0 : KineticTokens.page;
  }

  Widget _wrapDockContainer(
    BuildContext context,
    _DockMetrics metrics,
    Widget child,
  ) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final left = math.max(metrics.horizontalMargin, viewPadding.left);
    final right = math.max(metrics.horizontalMargin, viewPadding.right);
    return Padding(
      padding: EdgeInsets.fromLTRB(left, 0, right, metrics.bottomMargin),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: metrics.maxWidth),
          child: SizedBox(height: metrics.height, child: child),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final colors = context.kinetic;
    final metrics = _resolveDockMetrics(context);

    final highContrast = MediaQuery.highContrastOf(context);
    final isDark = colors.isDark;
    final capsuleRadius = metrics.height / 2;
    final tabs = Container(
      decoration: BoxDecoration(
        color: highContrast ? colors.surface1 : null,
        gradient: !highContrast
            ? (isDark
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0x3671A1D4),
                        Color(0x33142C4B),
                        Color(0x78162A44),
                      ],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xE6FFFFFF), Color(0xCBF0F6FF)],
                    ))
            : null,
        borderRadius: BorderRadius.circular(capsuleRadius),
        border: Border.all(
          color: isDark
              ? const Color(0x4DB2D8F9)
              : Colors.white.withValues(alpha: .85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF1F406E).withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const order = [0, 2, 1, 3, 4];
          final labels = [
            'nav_home',
            'nav_activity',
            'nav_history',
            'nav_analytics',
            'nav_profile',
          ].map((key) => AppTranslations.get(key, currentLang)).toList();
          final width = constraints.maxWidth / order.length;
          return KineticDragSelection<int>(
            snapshot: SelectionSnapshot(
              items: [
                for (final id in order)
                  SelectionItem(id: id, label: labels[id]),
              ],
              visualMatchIds: {if (order.contains(currentIndex)) currentIndex},
              lensAnchorId: order.contains(currentIndex) ? currentIndex : null,
            ),
            onCommit: onChanged,
            feedback: HapticFeedback.selectionClick,
            notifySameValue: !changedOnly,
            isSameValue: (id) => id == currentIndex,
            commitFeedback: changedOnly,
            itemBuilder: (context, view) {
              final id = view.id;
              return SizedBox(
                key: view.layoutKey,
                width: width,
                height: metrics.height,
                child: id == 1
                    ? _CenterRecordButton(
                        selected: currentIndex == id,
                        size: metrics.centerButtonSize,
                        iconSize: metrics.centerIconSize,
                      )
                    : _NavTabItem(
                        bladeIcon: switch (id) {
                          0 => BladeIconName.home,
                          2 => BladeIconName.hist,
                          3 => BladeIconName.chart,
                          _ => BladeIconName.user,
                        },
                        label: labels[id],
                        selected: currentIndex == id,
                        height: metrics.height - 6,
                        fontSize: metrics.labelFontSize,
                        iconSize: metrics.iconSize,
                      ),
              );
            },
          );
        },
      ),
    );
    return _wrapDockContainer(
      context,
      metrics,
      ClipRRect(
        borderRadius: BorderRadius.circular(capsuleRadius),
        child: highContrast
            ? tabs
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: tabs,
              ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.bladeIcon,
    required this.label,
    required this.selected,
    required this.height,
    required this.fontSize,
    required this.iconSize,
  });
  final BladeIconName bladeIcon;
  final String label;
  final bool selected;
  final double height;
  final double fontSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isDark = colors.isDark;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final itemColor = selected
        ? (isDark ? const Color(0xFFA5CFFF) : colors.primary)
        : (isDark ? const Color(0xFF91A7BF) : colors.textMuted);
    return Container(
      margin: isIOS
          ? const EdgeInsets.symmetric(horizontal: 2, vertical: 1)
          : EdgeInsets.zero,
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.scale(
            scale: isIOS && selected ? 1.05 : 1,
            child: BladeIcon(
              bladeIcon,
              size: iconSize,
              color: itemColor,
              strokeWidth: 1.7,
            ),
          ),
          const SizedBox(height: 2.5),
          if (MediaQuery.textScalerOf(context).scale(14) > 18)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: KineticTypography.caption.copyWith(
                  color: itemColor,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: fontSize,
                  letterSpacing: -0.15,
                  height: 1.15,
                ),
              ),
            )
          else
            Text(
              label,
              textAlign: TextAlign.center,
              style: KineticTypography.caption.copyWith(
                color: itemColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                fontSize: fontSize,
                letterSpacing: -0.15,
                height: 1.15,
              ),
            ),
        ],
      ),
    );
  }
}

class _CenterRecordButton extends StatelessWidget {
  const _CenterRecordButton({
    required this.selected,
    required this.size,
    required this.iconSize,
  });
  final bool selected;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isDark = colors.isDark;
    return Center(
      child: AnimatedContainer(
        duration: KineticTokens.respectingReduceMotion(
          context,
          KineticTokens.motionTab,
        ),
        constraints: BoxConstraints.tightFor(width: size, height: size),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: isDark
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: selected
                      ? const [Color(0x738CC4F9), Color(0x4D2460A8)]
                      : const [Color(0x526BAAF5), Color(0x3D193C71)],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: selected
                      ? const [Color(0xFFE8F4FF), Color(0xFFC5E2FF)]
                      : [
                          Colors.white.withValues(alpha: .96),
                          const Color(0xFFCCE4FF).withValues(alpha: .55),
                        ],
                ),
          border: Border.all(
            color: isDark
                ? const Color(0x6BC6E1FF)
                : Colors.white.withValues(alpha: .95),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? const Color(0x4D020C1A)
                  : const Color(0xFF1F66BB).withValues(alpha: .18),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: BladeIcon(
            BladeIconName.plus,
            color: isDark ? const Color(0xFFB6D8FF) : colors.primary,
            size: iconSize,
            strokeWidth: 2.2,
          ),
        ),
      ),
    );
  }
}
