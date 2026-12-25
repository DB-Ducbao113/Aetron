import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_surface_style.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/sidebar_nav_item.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/sidebar_toggle_header.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AetronFloatingSidebar extends ConsumerStatefulWidget {
  const AetronFloatingSidebar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  static const double outerInset = KineticTokens.spaceSM;
  static const double outerRadius = KineticTokens.radiusCardLarge;
  static const double innerPadding = KineticTokens.spaceXS;

  static double reservedLeftInset(EdgeInsets viewPadding) =>
      math.max(outerInset, viewPadding.left) +
      KineticTokens.sidebarCollapsedWidth +
      outerInset;

  @override
  ConsumerState<AetronFloatingSidebar> createState() =>
      _AetronFloatingSidebarState();
}

class _AetronFloatingSidebarState extends ConsumerState<AetronFloatingSidebar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: KineticTokens.reducedCrossfadeDuration,
      value: 0.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    final next = !_expanded;
    setState(() => _expanded = next);
    final target = next ? 1.0 : 0.0;
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      _controller.animateTo(
        target,
        duration: KineticTokens.reducedCrossfadeDuration,
        curve: Curves.linear,
      );
      return;
    }
    final simulation = SpringSimulation(
      KineticTokens.springSmooth,
      _controller.value,
      target,
      _controller.velocity,
      snapToEnd: true,
    );
    _controller.animateWith(simulation);
  }

  Widget _buildRailBody(
    KineticColors colors,
    AppLanguage lang, {
    required double expandFactor,
    required double innerRadius,
    required bool opaque,
    required bool useGlass,
  }) {
    return NativeLiquidGlassScope(
      enabled: false,
      child: GlassSurfaceScope(
        insideGlass: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SidebarToggleHeader(
              expanded: _expanded,
              lang: lang,
              expandFactor: expandFactor,
              innerRadius: innerRadius,
              onToggle: _toggleExpanded,
            ),
            const SizedBox(height: 6.0),
            SizedBox(
              height: 0.5,
              child: ColoredBox(
                color: colors.textPrimary.withValues(alpha: 0.10),
              ),
            ),
            const SizedBox(height: 6.0),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < kDockTabSpecs.length; i++)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0.0 : 6.0),
                        child: SidebarNavItem(
                          spec: kDockTabSpecs[i],
                          lang: lang,
                          selected:
                              widget.currentIndex == kDockTabSpecs[i].tabIndex,
                          expandFactor: expandFactor,
                          opaque: opaque,
                          useGlass: useGlass,
                          innerRadius: innerRadius,
                          onTap: () =>
                              widget.onChanged(kDockTabSpecs[i].tabIndex),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLanguageProvider);
    final colors = context.kinetic;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final opaque =
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    final useGlass = KineticGlassSurface.canRenderGlass(context);
    final innerRadius = KineticTokens.concentricRadius(
      AetronFloatingSidebar.outerRadius,
      AetronFloatingSidebar.innerPadding,
    );
    final insets = EdgeInsets.fromLTRB(
      math.max(AetronFloatingSidebar.outerInset, viewPadding.left),
      math.max(AetronFloatingSidebar.outerInset, viewPadding.top),
      0.0,
      math.max(AetronFloatingSidebar.outerInset, viewPadding.bottom),
    );
    final backgroundFill = !useGlass && !opaque && colors.isDark
        ? colors.surface2
        : colors.surface1;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: dockNavigationSemanticLabel(lang),
      child: Padding(
        padding: insets,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value.clamp(0.0, 1.0);
            final width =
                KineticTokens.sidebarCollapsedWidth +
                (KineticTokens.sidebarExpandedWidth -
                        KineticTokens.sidebarCollapsedWidth) *
                    t;
            return SizedBox(
              width: width,
              child: KineticGlassSurface(
                borderRadius: AetronFloatingSidebar.outerRadius,
                sigma: KineticTokens.blurPane,
                padding: const EdgeInsets.all(
                  AetronFloatingSidebar.innerPadding,
                ),
                backgroundColor: backgroundFill,
                gradient: useGlass ? sidebarGlassGradient(colors) : null,
                shadows: dockOuterShadows(colors, opaque: opaque),
                child: _buildRailBody(
                  colors,
                  lang,
                  expandFactor: t,
                  innerRadius: innerRadius,
                  opaque: opaque,
                  useGlass: useGlass,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
