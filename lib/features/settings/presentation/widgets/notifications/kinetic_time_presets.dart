import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

typedef KineticTimePair = ({int hour, int minute});
typedef KineticTimePreset = ({int hour, int minute, String label});

final RegExp _kAsciiTimeUnitPattern = RegExp(r'^[0-9]{1,2}$');

const List<KineticTimePreset> kKineticTimePresets = [
  (hour: 6, minute: 0, label: '06:00'),
  (hour: 7, minute: 0, label: '07:00'),
  (hour: 8, minute: 0, label: '08:00'),
  (hour: 17, minute: 30, label: '17:30'),
  (hour: 18, minute: 0, label: '18:00'),
  (hour: 20, minute: 0, label: '20:00'),
  (hour: 22, minute: 0, label: '22:00'),
];

String formatTwoDigits(int value) => value.toString().padLeft(2, '0');

String formatKineticTime(int hour, int minute) =>
    '${formatTwoDigits(hour)}:${formatTwoDigits(minute)}';

int? parseStrictTimeUnit(String raw, {required int max}) {
  if (!_kAsciiTimeUnitPattern.hasMatch(raw)) {
    return null;
  }
  final parsed = int.tryParse(raw, radix: 10);
  if (parsed == null || parsed < 0 || parsed > max) {
    return null;
  }
  return parsed;
}

KineticTimePair parseInitialKineticTime(String raw) {
  final parts = raw.split(':');
  if (parts.length != 2) {
    return (hour: 8, minute: 0);
  }
  final hour = parseStrictTimeUnit(parts[0], max: 23);
  final minute = parseStrictTimeUnit(parts[1], max: 59);
  if (hour == null || minute == null) {
    return (hour: 8, minute: 0);
  }
  return (hour: hour, minute: minute);
}

KineticTimePair? parseStrictKineticTime(String hourRaw, String minuteRaw) {
  final hour = parseStrictTimeUnit(hourRaw, max: 23);
  final minute = parseStrictTimeUnit(minuteRaw, max: 59);
  if (hour == null || minute == null) {
    return null;
  }
  return (hour: hour, minute: minute);
}

int wrapTimeUnit(int current, int delta, int modulo) {
  if (modulo <= 0) {
    return 0;
  }
  final updated = (current + delta) % modulo;
  return updated < 0 ? updated + modulo : updated;
}

void moveKineticTimeWheel(
  FixedExtentScrollController controller,
  int item, {
  required bool animate,
}) {
  if (!controller.hasClients) {
    return;
  }
  if (!animate) {
    controller.jumpToItem(item);
    return;
  }
  unawaited(
    controller.animateToItem(
      item,
      duration: KineticTokens.animNormal,
      curve: Curves.easeOutCubic,
    ),
  );
}

void selectAllControllerText(FocusNode node, TextEditingController controller) {
  if (node.hasFocus) {
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }
}

class KineticTimePresetStrip extends StatelessWidget {
  const KineticTimePresetStrip({
    super.key,
    required this.selectedHour,
    required this.selectedMinute,
    required this.isVi,
    required this.onSelect,
  });

  final int selectedHour;
  final int selectedMinute;
  final bool isVi;
  final ValueChanged<KineticTimePreset> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final headerText = isVi ? 'Gợi ý nhanh' : 'Quick presets';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          headerText,
          style: KineticTypography.sectionEyebrow.copyWith(
            color: colors.textMutedOnGlass,
          ),
        ),
        const SizedBox(height: 8.0),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final preset in kKineticTimePresets)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8.0),
                  child: _PresetCapsule(
                    preset: preset,
                    selected:
                        selectedHour == preset.hour &&
                        selectedMinute == preset.minute,
                    highContrast: highContrast,
                    platform: platform,
                    onTap: () => onSelect(preset),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresetCapsule extends StatelessWidget {
  const _PresetCapsule({
    required this.preset,
    required this.selected,
    required this.highContrast,
    required this.platform,
    required this.onTap,
  });

  final KineticTimePreset preset;
  final bool selected;
  final bool highContrast;
  final TargetPlatform platform;
  final VoidCallback onTap;

  Border? _resolveBorder(BuildContext context, KineticColors colors) {
    if (highContrast) {
      return Border.all(
        color: selected ? colors.primary : colors.borderControl,
        width: 1.5,
      );
    }
    if (selected) {
      return Border.all(
        color: colors.primary.withValues(alpha: colors.isDark ? 0.42 : 0.28),
        width: 0.75,
      );
    }
    return Border.all(color: colors.glassInnerBorder(context), width: 0.5);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final bg = selected
        ? colors.glassInnerTint(
            context,
            colors.primary,
            opaqueFallback: colors.primaryTint,
          )
        : colors.glassInnerSurface(context, subtle: true);
    final fg = selected ? colors.primary : colors.textPrimary;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);

    return Semantics(
      button: true,
      selected: selected,
      label: preset.label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        pressedOpacity: 0.72,
        pressedScale: 0.96,
        minWidth: 64.0,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(2.5),
        borderRadius: pillRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: pillRadius,
            border: _resolveBorder(context, colors),
          ),
          alignment: Alignment.center,
          child: Text(
            preset.label,
            maxLines: 1,
            style: KineticTypography.tabular(
              KineticTypography.label.copyWith(
                color: fg,
                fontSize: 13.0,
                fontWeight: FontWeight.w600,
              ),
              platform: platform,
            ),
          ),
        ),
      ),
    );
  }
}
