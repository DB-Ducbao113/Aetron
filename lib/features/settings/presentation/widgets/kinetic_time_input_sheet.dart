import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_keypad_editor.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_presets.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_wheel_editor.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show TargetPlatform, Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

Future<String?> showKineticTimeInputSheet(
  BuildContext context, {
  required String initialTime,
  required bool isVi,
}) {
  HapticFeedback.selectionClick();
  return showKineticGlassSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => KineticTimeInputSheet(initialTime: initialTime, isVi: isVi),
  );
}

class KineticTimeInputSheet extends StatefulWidget {
  const KineticTimeInputSheet({
    super.key,
    required this.initialTime,
    required this.isVi,
  });

  final String initialTime;
  final bool isVi;

  @override
  State<KineticTimeInputSheet> createState() => _KineticTimeInputSheetState();
}

class _KineticTimeInputSheetState extends State<KineticTimeInputSheet> {
  late int _hour;
  late int _minute;
  late final TextEditingController _hourController;
  late final TextEditingController _minuteController;
  late final FocusNode _hourFocus;
  late final FocusNode _minuteFocus;
  late final FixedExtentScrollController _hourWheel;
  late final FixedExtentScrollController _minuteWheel;
  late final VoidCallback _hourFocusListener;
  late final VoidCallback _minuteFocusListener;
  bool _initializedMode = false;
  bool _isWheelMode = false;
  bool _isClosing = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final initial = parseInitialKineticTime(widget.initialTime);
    _hour = initial.hour;
    _minute = initial.minute;
    _hourController = TextEditingController(text: formatTwoDigits(_hour));
    _minuteController = TextEditingController(text: formatTwoDigits(_minute));
    _hourWheel = FixedExtentScrollController(initialItem: _hour);
    _minuteWheel = FixedExtentScrollController(initialItem: _minute);
    _hourFocus = FocusNode();
    _minuteFocus = FocusNode();
    _hourFocusListener = () =>
        selectAllControllerText(_hourFocus, _hourController);
    _minuteFocusListener = () =>
        selectAllControllerText(_minuteFocus, _minuteController);
    _hourFocus.addListener(_hourFocusListener);
    _minuteFocus.addListener(_minuteFocusListener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedMode) {
      _initializedMode = true;
      _isWheelMode = Theme.of(context).platform == TargetPlatform.iOS;
    }
  }

  @override
  void dispose() {
    _hourFocus
      ..removeListener(_hourFocusListener)
      ..dispose();
    _minuteFocus
      ..removeListener(_minuteFocusListener)
      ..dispose();
    _hourController.dispose();
    _minuteController.dispose();
    _hourWheel.dispose();
    _minuteWheel.dispose();
    super.dispose();
  }

  void _syncWheels({required bool animate}) {
    final runAnim = animate && !NativeLiquidGlass.reduceMotionOf(context);
    moveKineticTimeWheel(_hourWheel, _hour, animate: runAnim);
    moveKineticTimeWheel(_minuteWheel, _minute, animate: runAnim);
  }

  void _setUnit(bool isHour, int value) {
    if (isHour) {
      _hour = value;
      _hourController.text = formatTwoDigits(value);
    } else {
      _minute = value;
      _minuteController.text = formatTwoDigits(value);
    }
    setState(() => _errorText = null);
  }

  void _switchMode(int index) {
    final nextWheel = index == 0;
    if (nextWheel == _isWheelMode) {
      return;
    }
    if (nextWheel) {
      final parsed = parseStrictKineticTime(
        _hourController.text,
        _minuteController.text,
      );
      if (parsed != null) {
        _hour = parsed.hour;
        _minute = parsed.minute;
      }
      _hourFocus.unfocus();
      _minuteFocus.unfocus();
      setState(() {
        _isWheelMode = true;
        _errorText = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncWheels(animate: false);
        }
      });
      return;
    }
    _hourController.text = formatTwoDigits(_hour);
    _minuteController.text = formatTwoDigits(_minute);
    setState(() {
      _isWheelMode = false;
      _errorText = null;
    });
  }

  void _adjustUnit(bool isHour, int delta) {
    final mod = isHour ? 24 : 60;
    final ctrl = isHour ? _hourController : _minuteController;
    final fallback = isHour ? _hour : _minute;
    final base = parseStrictTimeUnit(ctrl.text, max: mod - 1) ?? fallback;
    _setUnit(isHour, wrapTimeUnit(base, delta, mod));
    _syncWheels(animate: false);
  }

  void _applyPreset(KineticTimePreset preset) {
    _hour = preset.hour;
    _minute = preset.minute;
    _hourController.text = formatTwoDigits(_hour);
    _minuteController.text = formatTwoDigits(_minute);
    setState(() => _errorText = null);
    _syncWheels(animate: true);
  }

  void _handleText(bool isHour, String value) {
    final limit = isHour ? 23 : 59;
    final parsed = parseStrictTimeUnit(value, max: limit);
    final valid = parsed != null;
    setState(() {
      if (valid && isHour) {
        _hour = parsed;
      } else if (valid) {
        _minute = parsed;
      }
      _errorText = null;
    });
    if (value.length >= 2 && valid) {
      if (isHour) {
        _minuteFocus.requestFocus();
      } else {
        _minuteFocus.unfocus();
      }
    }
  }

  void _cancel() {
    if (!_isClosing) {
      _isClosing = safePopSettingsRoute<String>(context);
    }
  }

  void _confirm() {
    if (_isClosing) {
      return;
    }
    if (!_isWheelMode) {
      final parsed = parseStrictKineticTime(
        _hourController.text,
        _minuteController.text,
      );
      if (parsed == null) {
        final invalidMessage = widget.isVi
            ? 'Vui lòng nhập giờ 00–23 và phút 00–59'
            : 'Enter hour 00–23 and minute 00–59';
        setState(() => _errorText = invalidMessage);
        return;
      }
      _hour = parsed.hour;
      _minute = parsed.minute;
    }
    final didPop = safePopSettingsRoute<String>(
      context,
      formatKineticTime(_hour, _minute),
    );
    _isClosing = didPop;
    if (didPop) {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final title = isVi ? 'Cài đặt thời gian' : 'Set time';
    final modeLabels = isVi
        ? const ['Bánh xe', 'Nhập số']
        : const ['Wheel', 'Keypad'];
    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      onClose: _cancel,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 14.0),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KineticTimeSheetHeader(title: title),
            const SizedBox(height: 10.0),
            KineticSegmentedControl(
              preferNativeGlass: false,
              labels: modeLabels,
              selectedIndex: _isWheelMode ? 0 : 1,
              semanticLabel: title,
              onChanged: _switchMode,
            ),
            const SizedBox(height: 10.0),
            if (_isWheelMode)
              KineticTimeWheelEditor(
                hourController: _hourWheel,
                minuteController: _minuteWheel,
                hour: _hour,
                minute: _minute,
                isVi: isVi,
                onHourSelected: (v) => _setUnit(true, v),
                onMinuteSelected: (v) => _setUnit(false, v),
              )
            else
              KineticTimeKeypadEditor(
                hourController: _hourController,
                minuteController: _minuteController,
                hourFocus: _hourFocus,
                minuteFocus: _minuteFocus,
                isVi: isVi,
                errorText: _errorText,
                onAdjustHour: (d) => _adjustUnit(true, d),
                onAdjustMinute: (d) => _adjustUnit(false, d),
                onHourChanged: (v) => _handleText(true, v),
                onMinuteChanged: (v) => _handleText(false, v),
                onSubmitted: _confirm,
              ),
            const SizedBox(height: 10.0),
            KineticTimePresetStrip(
              selectedHour: _hour,
              selectedMinute: _minute,
              isVi: isVi,
              onSelect: _applyPreset,
            ),
            const SizedBox(height: 12.0),
            KineticTimeSheetActions(
              isVi: isVi,
              onCancel: _cancel,
              onConfirm: _confirm,
            ),
          ],
        ),
      ),
    );
  }
}
