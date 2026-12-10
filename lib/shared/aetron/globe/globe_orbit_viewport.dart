import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/aetron/globe/globe_continent_coordinates.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_hud_widgets.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_orbit_painter.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_progress_section.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class GlobeOrbitViewport extends StatelessWidget {
  const GlobeOrbitViewport({
    super.key,
    required this.layout,
    required this.colors,
    required this.highContrast,
    required this.isVi,
    required this.reduceMotion,
    required this.showClose,
    required this.showTelemetryChips,
    required this.forceDarkPalette,
    required this.isDeterminate,
    required this.statusLabel,
    required this.progressLabel,
    required this.customTitle,
    required this.controller,
    required this.userRotation,
    required this.globeMotion,
    required this.onClose,
    required this.onHorizontalDrag,
  });

  final KineticLayoutMetrics layout;
  final KineticColors colors;
  final bool highContrast;
  final bool isVi;
  final bool reduceMotion;
  final bool showClose;
  final bool showTelemetryChips;
  final bool forceDarkPalette;
  final bool isDeterminate;
  final String statusLabel;
  final String progressLabel;
  final String? customTitle;
  final Animation<double> controller;
  final ValueListenable<double> userRotation;
  final Listenable globeMotion;
  final VoidCallback onClose;
  final GestureDragUpdateCallback onHorizontalDrag;

  Widget _buildGlobeCanvas() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawWidth = constraints.maxWidth.isInfinite
            ? globeCanonicalSize
            : constraints.maxWidth - 24.0;
        final maxW = globeClampExtent(rawWidth, 0.0, globeCanonicalSize);
        final maxH = globeClampExtent(
          constraints.maxHeight,
          0.0,
          globeCanonicalSize,
        );
        final globeSize = math.min(maxW, maxH);
        return Center(
          heightFactor: 1.0,
          child: Semantics(
            image: true,
            label: isVi
                ? 'Địa cầu GPS đang đồng bộ'
                : 'GPS globe synchronizing',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: onHorizontalDrag,
              child: SizedBox.square(
                key: const ValueKey('aetron-globe-canvas'),
                dimension: globeSize,
                child: ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final layer in GlobeLayer.values)
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: GlobeOrbitPainter(
                              progress: controller,
                              userRotation: userRotation,
                              colors: colors,
                              layer: layer,
                              motion: globeMotion,
                            ),
                            isComplex: true,
                            willChange: layer.animated,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTitle(bool compactHeight) => GlobeBrandTitle(
    customTitle: customTitle,
    compactHeight: compactHeight,
    highContrast: highContrast,
    forceDarkPalette: forceDarkPalette,
    colors: colors,
  );

  Widget _buildProgress(double barWidth) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => GlobeProgressSection(
          progress: controller.value,
          isDeterminate: isDeterminate,
          reduceMotion: reduceMotion,
          colors: colors,
          highContrast: highContrast,
          label: progressLabel,
          barWidth: barWidth,
        ),
      ),
    );
  }

  Widget _buildStacked(BoxConstraints constraints) {
    final compactWidth = constraints.maxWidth <= 360.0;
    final compactHeight = constraints.maxHeight < 650.0;
    final barWidth = math.min(
      math.max(0.0, constraints.maxWidth - 32.0),
      compactWidth ? 260.0 : 310.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlobeTopBar(
          showClose: showClose,
          onClose: onClose,
          statusLabel: statusLabel,
          colors: colors,
          highContrast: highContrast,
          isVi: isVi,
          centerPill: true,
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: _buildGlobeCanvas()),
              SizedBox(height: compactHeight ? 6.0 : 20.0),
              _buildTitle(compactHeight),
              if (showTelemetryChips) ...[
                SizedBox(height: compactHeight ? 8.0 : 20.0),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: GlobeCapabilityRow(
                    compactWidth: compactWidth,
                    isVi: isVi,
                    colors: colors,
                    highContrast: highContrast,
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: compactHeight ? 10.0 : 28.0),
          child: Center(child: _buildProgress(barWidth)),
        ),
      ],
    );
  }

  Widget _buildSplit(BoxConstraints constraints, double leftInset) {
    final bounds = resolveAetronSplitBounds(
      layout: layout,
      availableWidth: constraints.maxWidth,
      leftInset: leftInset,
    );
    final barWidth = math.min(
      310.0,
      math.max(0.0, bounds.secondaryWidth - KineticTokens.spaceXL * 2.0),
    );
    return Column(
      children: [
        if (showClose)
          GlobeTopBar(
            showClose: true,
            onClose: onClose,
            statusLabel: statusLabel,
            colors: colors,
            highContrast: highContrast,
            isVi: isVi,
            centerPill: false,
          ),
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: bounds.primaryWidth,
                child: Center(child: _buildGlobeCanvas()),
              ),
              SizedBox(width: bounds.gap),
              SizedBox(
                width: bounds.secondaryWidth,
                child: Center(
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.all(KineticTokens.spaceXL),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlobeStatusPill(
                          label: statusLabel,
                          colors: colors,
                          highContrast: highContrast,
                        ),
                        const SizedBox(height: KineticTokens.spaceLG),
                        _buildTitle(false),
                        if (showTelemetryChips) ...[
                          const SizedBox(height: KineticTokens.spaceLG),
                          SizedBox(
                            width: barWidth,
                            child: GlobeCapabilityRow(
                              compactWidth: false,
                              isVi: isVi,
                              colors: colors,
                              highContrast: highContrast,
                            ),
                          ),
                        ],
                        const SizedBox(height: KineticTokens.spaceXL),
                        _buildProgress(barWidth),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final leftInset = resolveLeftSafeInset(context);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => shouldUseAetronSplitLayout(layout)
            ? _buildSplit(constraints, leftInset)
            : _buildStacked(constraints),
      ),
    );
  }
}
