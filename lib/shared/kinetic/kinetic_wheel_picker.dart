import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_wheel_stepper.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticWheelPicker extends StatefulWidget {
  const KineticWheelPicker({
    super.key,
    required this.itemCount,
    required this.initialItem,
    required this.labelBuilder,
    required this.onSelectedItemChanged,
    this.controller,
    this.itemExtent = 40.0,
    this.height = 176.0,
    this.looping = false,
    this.semanticsLabel,
    this.showSteppers = false,
    this.showSelectionOverlay = true,
  }) : assert(itemExtent > 0.0);

  final int itemCount;
  final int initialItem;
  final String Function(int index) labelBuilder;
  final ValueChanged<int> onSelectedItemChanged;
  final FixedExtentScrollController? controller;
  final double itemExtent;
  final double height;
  final bool looping;
  final String? semanticsLabel;
  final bool showSteppers;
  final bool showSelectionOverlay;

  @override
  State<KineticWheelPicker> createState() => _KineticWheelPickerState();
}

class _KineticWheelPickerState extends State<KineticWheelPicker> {
  FixedExtentScrollController? _internalController;
  int _selectedIndex = 0;

  FixedExtentScrollController get _controller =>
      widget.controller ?? _internalController!;

  int _clampIndex(int raw) {
    if (widget.itemCount <= 0) {
      return 0;
    }
    return widget.looping
        ? raw % widget.itemCount
        : raw.clamp(0, widget.itemCount - 1);
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _clampIndex(
      widget.controller?.initialItem ?? widget.initialItem,
    );
    if (widget.controller == null) {
      _internalController = FixedExtentScrollController(
        initialItem: _selectedIndex,
      );
    }
  }

  void _reconcileController(FixedExtentScrollController? oldController) {
    if (oldController == widget.controller) {
      return;
    }
    final external = widget.controller;
    if (external == null) {
      final hasOldClients = oldController != null && oldController.hasClients;
      final seed = hasOldClients ? oldController.selectedItem : _selectedIndex;
      _selectedIndex = _clampIndex(seed);
      _internalController = FixedExtentScrollController(
        initialItem: _selectedIndex,
      );
      return;
    }
    _internalController?.dispose();
    _internalController = null;
    final seed = external.hasClients
        ? external.selectedItem
        : external.initialItem;
    _selectedIndex = _clampIndex(seed);
  }

  @override
  void didUpdateWidget(covariant KineticWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reconcileController(oldWidget.controller);
    final clamped = _clampIndex(_selectedIndex);
    if (clamped != _selectedIndex) {
      _selectedIndex = clamped;
    }
  }

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  void _handleSelectionChanged(int rawIndex) {
    if (widget.itemCount <= 0) {
      return;
    }
    final normalized = _clampIndex(rawIndex);
    if (normalized == _selectedIndex) {
      return;
    }
    setState(() => _selectedIndex = normalized);
    HapticFeedback.selectionClick();
    widget.onSelectedItemChanged(normalized);
  }

  void _stepBy(int delta) {
    if (widget.itemCount <= 0 || !_controller.hasClients) {
      return;
    }
    final current = _controller.selectedItem;
    final target = widget.looping
        ? current + delta
        : (current + delta).clamp(0, widget.itemCount - 1);
    if (target == current) {
      return;
    }
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      _controller.jumpToItem(target);
      return;
    }
    unawaited(
      _controller.animateToItem(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Widget _buildItem(KineticColors colors, int index) {
    final normalized = _clampIndex(index);
    final selected = normalized == _selectedIndex;
    return Center(
      child: Text(
        widget.labelBuilder(normalized),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KineticTypography.headlineMedium.copyWith(
          fontSize: selected ? 20.0 : 17.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? colors.textPrimary : colors.textSecondary,
          fontFeatures: KineticTypography.tabularFigures,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount <= 0) {
      return SizedBox(height: widget.height);
    }
    final colors = context.kinetic;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final delegate = widget.looping
        ? ListWheelChildLoopingListDelegate(
            children: List<Widget>.generate(
              widget.itemCount,
              (index) => _buildItem(colors, index),
            ),
          )
        : ListWheelChildBuilderDelegate(
            childCount: widget.itemCount,
            builder: (_, index) => _buildItem(colors, index),
          );
    final wheel = SizedBox(
      height: widget.height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.showSelectionOverlay)
            buildKineticWheelLoupe(
              colors: colors,
              itemExtent: widget.itemExtent,
              highContrast: highContrast,
            ),
          ShaderMask(
            shaderCallback: buildKineticWheelFadeShader,
            blendMode: BlendMode.dstIn,
            child: ExcludeSemantics(
              child: ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: widget.itemExtent,
                diameterRatio: 1.35,
                perspective: 0.0025,
                squeeze: 1.08,
                overAndUnderCenterOpacity: 0.48,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: _handleSelectionChanged,
                childDelegate: delegate,
              ),
            ),
          ),
        ],
      ),
    );
    final canDecrease = widget.looping || _selectedIndex > 0;
    final canIncrease = widget.looping || _selectedIndex < widget.itemCount - 1;
    final content = widget.showSteppers
        ? Row(
            children: [
              KineticWheelStepper(
                increment: false,
                enabled: canDecrease,
                highContrast: highContrast,
                onTap: () => _stepBy(-1),
              ),
              const SizedBox(width: 6.0),
              Expanded(child: wheel),
              const SizedBox(width: 6.0),
              KineticWheelStepper(
                increment: true,
                enabled: canIncrease,
                highContrast: highContrast,
                onTap: () => _stepBy(1),
              ),
            ],
          )
        : wheel;
    return Semantics(
      label: widget.semanticsLabel,
      value: widget.labelBuilder(_selectedIndex),
      onIncrease: canIncrease ? () => _stepBy(1) : null,
      onDecrease: canDecrease ? () => _stepBy(-1) : null,
      child: content,
    );
  }
}
