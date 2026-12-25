import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/cupertino.dart'
    show
        cupertinoDesktopTextSelectionHandleControls,
        cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart' show TapDragEndDetails, TapDragUpDetails;
import 'package:flutter/material.dart'
    show
        AdaptiveTextSelectionToolbar,
        TextMagnifier,
        desktopTextSelectionHandleControls,
        materialTextSelectionHandleControls;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const double kineticTextFieldMinFontSize = 16.0;

class KineticTextSelectionGestureBuilder
    extends TextSelectionGestureDetectorBuilder {
  KineticTextSelectionGestureBuilder({
    required super.delegate,
    required this.onRequestKeyboard,
    required this.getOnTap,
  });

  final VoidCallback onRequestKeyboard;
  final VoidCallback? Function() getOnTap;

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    super.onSingleTapUp(details);
    onRequestKeyboard();
    getOnTap()?.call();
  }

  @override
  void onDragSelectionEnd(TapDragEndDetails details) {
    onRequestKeyboard();
    super.onDragSelectionEnd(details);
  }
}

TextSelectionControls resolveKineticSelectionControls(
  TargetPlatform platform,
) => switch (platform) {
  TargetPlatform.iOS => cupertinoTextSelectionHandleControls,
  TargetPlatform.macOS => cupertinoDesktopTextSelectionHandleControls,
  TargetPlatform.android ||
  TargetPlatform.fuchsia => materialTextSelectionHandleControls,
  TargetPlatform.linux ||
  TargetPlatform.windows => desktopTextSelectionHandleControls,
};

Widget buildKineticTextContextMenu(
  BuildContext context,
  EditableTextState editableTextState,
) => AdaptiveTextSelectionToolbar.editableText(
  editableTextState: editableTextState,
);

TextStyle resolveKineticFieldTextStyle(KineticColors colors, TextStyle? style) {
  final merged = KineticTypography.bodyLarge
      .copyWith(
        color: colors.textPrimary,
        fontSize: kineticTextFieldMinFontSize,
        height: 1.32,
      )
      .merge(style);
  return merged.copyWith(
    fontSize: math.max(
      merged.fontSize ?? kineticTextFieldMinFontSize,
      kineticTextFieldMinFontSize,
    ),
  );
}

List<TextInputFormatter>? resolveKineticInputFormatters(
  List<TextInputFormatter>? provided,
  int? maxLength,
) {
  if (maxLength == null) {
    return provided;
  }
  return [...?provided, LengthLimitingTextInputFormatter(maxLength)];
}

EditableText buildKineticEditableText({
  required GlobalKey<EditableTextState> editableKey,
  required TextEditingController controller,
  required FocusNode focusNode,
  required KineticColors colors,
  required TargetPlatform platform,
  required TextStyle style,
  required bool hasError,
  required bool obscureText,
  required bool enabled,
  required bool readOnly,
  required bool autofocus,
  required int? maxLines,
  required int? minLines,
  required TextInputType? keyboardType,
  required TextInputAction? textInputAction,
  required TextCapitalization textCapitalization,
  required List<TextInputFormatter>? inputFormatters,
  required Iterable<String>? autofillHints,
  required TextAlign textAlign,
  required ValueChanged<String>? onChanged,
  required ValueChanged<String>? onSubmitted,
}) {
  final isApple =
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  final magnifier = platform == TargetPlatform.iOS
      ? TextMagnifier.adaptiveMagnifierConfiguration
      : TextMagnifierConfiguration.disabled;
  return EditableText(
    key: editableKey,
    controller: controller,
    focusNode: focusNode,
    style: style,
    cursorColor: hasError ? colors.dangerText : colors.accentFill,
    backgroundCursorColor: colors.textMuted,
    cursorRadius: isApple ? const Radius.circular(2.0) : null,
    cursorOpacityAnimates: isApple,
    paintCursorAboveText: isApple,
    magnifierConfiguration: magnifier,
    selectionColor: colors.accentFill.withValues(
      alpha: colors.isDark ? 0.34 : 0.22,
    ),
    selectionControls: resolveKineticSelectionControls(platform),
    contextMenuBuilder: enabled ? buildKineticTextContextMenu : null,
    rendererIgnoresPointer: true,
    autocorrect: !obscureText,
    enableSuggestions: !obscureText,
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    textCapitalization: textCapitalization,
    inputFormatters: inputFormatters,
    autofillHints: autofillHints,
    obscureText: obscureText,
    maxLines: maxLines,
    minLines: minLines,
    readOnly: readOnly || !enabled,
    showCursor: enabled && !readOnly,
    enableInteractiveSelection: enabled,
    autofocus: autofocus,
    textAlign: textAlign,
    keyboardAppearance: colors.isDark ? Brightness.dark : Brightness.light,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
  );
}
