import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar_fallback.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AetronBottomBar extends ConsumerWidget {
  const AetronBottomBar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    this.onNativeChanged,
    this.minimized = false,
    this.onExpand,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;
  final ValueChanged<int>? onNativeChanged;
  final bool minimized;
  final VoidCallback? onExpand;

  static double bottomFootprintOf(BuildContext context) =>
      KineticTokens.bottomFootprintOf(context);

  static double scrollBottomPaddingOf(BuildContext context) =>
      KineticTokens.scrollBottomPaddingOf(context);

  static double horizontalPagePaddingOf(BuildContext context) =>
      KineticTokens.horizontalPagePaddingOf(context);

  Widget _wrapDockContainer(
    BuildContext context,
    KineticDockMetrics metrics,
    AppLanguage lang,
    Widget child,
  ) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final left = math.max(metrics.horizontalMargin, viewPadding.left);
    final right = math.max(metrics.horizontalMargin, viewPadding.right);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: dockNavigationSemanticLabel(lang),
      child: Padding(
        padding: EdgeInsets.fromLTRB(left, 0.0, right, metrics.bottomMargin),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.maxWidth),
            child: SizedBox(
              width: double.infinity,
              height: metrics.height,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNativeDock(
    BuildContext context,
    AppLanguage lang,
    KineticColors colors,
  ) {
    final labels = dockLabelsFor(lang);
    final safeSelected = currentIndex.clamp(0, kDockTabSpecs.length - 1);
    final symbols = dockSymbolsFor(safeSelected);
    return NativeGlassControl(
      properties: {
        'kind': 'dock',
        'labelList': labels,
        'symbolList': symbols,
        'labels': labels.join('|'),
        'symbols': symbols.join('|'),
        'selected': safeSelected,
        'minimized': minimized && currentIndex != 1,
        'accent': colors.primary.toARGB32(),
        'recordFill': colors.accentFill.toARGB32(),
        'foreground': colors.textPrimary.toARGB32(),
        'dark': colors.isDark,
        'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
      },
      onTap: (index) {
        if (index == -1) {
          onExpand?.call();
          return;
        }
        if (index >= 0 && index < kDockTabSpecs.length) {
          (onNativeChanged ?? onChanged)(index);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(appLanguageProvider);
    final colors = context.kinetic;
    final size = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final metrics = KineticTokens.dockMetricsFor(
      size,
      viewPadding,
      Theme.of(context).platform,
    );
    final content = NativeLiquidGlass.enabledOf(context)
        ? _buildNativeDock(context, currentLang, colors)
        : AetronBottomBarFallback(
            currentIndex: currentIndex,
            lang: currentLang,
            metrics: metrics,
            viewportWidth: size.width,
            minimized: minimized,
            onChanged: onChanged,
            onExpand: onExpand,
          );
    return _wrapDockContainer(context, metrics, currentLang, content);
  }
}
