import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_text_field_frame.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_text_selection_delegate.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticTextField extends StatefulWidget {
  const KineticTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.placeholder,
    this.label,
    this.errorText,
    this.helperText,
    this.prefix,
    this.suffix,
    this.clearable = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.style,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.borderRadius = KineticTokens.radiusMD,
    this.contentPadding,
    this.semanticsLabel,
  }) : assert(controller == null || initialValue == null);

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? initialValue;
  final String? placeholder;
  final String? label;
  final String? errorText;
  final String? helperText;
  final Widget? prefix;
  final Widget? suffix;
  final bool clearable;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final TextAlign textAlign;
  final TextStyle? style;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final double borderRadius;
  final EdgeInsetsGeometry? contentPadding;
  final String? semanticsLabel;

  @override
  State<KineticTextField> createState() => _KineticTextFieldState();
}

class _KineticTextFieldState extends State<KineticTextField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  static const EdgeInsets _defaultPadding = EdgeInsets.symmetric(
    horizontal: 14.0,
    vertical: 12.0,
  );

  final GlobalKey<EditableTextState> _editableKey =
      GlobalKey<EditableTextState>();
  late final KineticTextSelectionGestureBuilder _selectionGestureBuilder;
  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;
  bool _hasText = false;
  bool _focused = false;

  TextEditingController get _controller =>
      widget.controller ?? _internalController!;

  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableKey;

  @override
  bool get forcePressEnabled =>
      Theme.of(context).platform == TargetPlatform.iOS;

  @override
  bool get selectionEnabled => widget.enabled;

  @override
  void initState() {
    super.initState();
    _selectionGestureBuilder = KineticTextSelectionGestureBuilder(
      delegate: this,
      onRequestKeyboard: _requestKeyboard,
      getOnTap: () => widget.onTap,
    );
    if (widget.controller == null) {
      _internalController = TextEditingController(text: widget.initialValue);
    }
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    }
    _hasText = _controller.text.isNotEmpty;
    _focused = _focusNode.hasFocus;
    _controller.addListener(_syncTextState);
    _focusNode.addListener(_syncFocusState);
  }

  @override
  void didUpdateWidget(covariant KineticTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reconcileController(oldWidget.controller);
    _reconcileFocusNode(oldWidget.focusNode);
  }

  void _reconcileController(TextEditingController? oldController) {
    if (oldController == widget.controller) {
      return;
    }
    (oldController ?? _internalController)?.removeListener(_syncTextState);
    if (widget.controller == null) {
      _internalController = TextEditingController(
        text: oldController?.text ?? widget.initialValue,
      );
    } else {
      _internalController?.dispose();
      _internalController = null;
    }
    _controller.addListener(_syncTextState);
    _hasText = _controller.text.isNotEmpty;
  }

  void _reconcileFocusNode(FocusNode? oldFocusNode) {
    if (oldFocusNode == widget.focusNode) {
      return;
    }
    (oldFocusNode ?? _internalFocusNode)?.removeListener(_syncFocusState);
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    } else {
      _internalFocusNode?.dispose();
      _internalFocusNode = null;
    }
    _focusNode.addListener(_syncFocusState);
    _focused = _focusNode.hasFocus;
  }

  @override
  void dispose() {
    _controller.removeListener(_syncTextState);
    _focusNode.removeListener(_syncFocusState);
    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _syncTextState() {
    final next = _controller.text.isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  void _syncFocusState() {
    final next = _focusNode.hasFocus;
    if (next != _focused) {
      setState(() => _focused = next);
    }
  }

  void _requestKeyboard() {
    if (!widget.enabled) {
      return;
    }
    if (!widget.readOnly) {
      final editableState = _editableKey.currentState;
      if (editableState != null) {
        editableState.requestKeyboard();
        return;
      }
    }
    if (!_focusNode.hasFocus) {
      _focusNode.requestFocus();
    }
  }

  void _handleClear() {
    _controller.clear();
    widget.onChanged?.call('');
    _requestKeyboard();
  }

  Widget _wrapSurface(Widget surface) {
    if (!widget.enabled) {
      return surface;
    }
    // Keep the decorated frame, prefix, clear, and suffix inside EditableText's
    // TapRegion group so tapping anywhere on the field never triggers onTapOutside.
    return TextFieldTapRegion(
      child: _selectionGestureBuilder.buildGestureDetector(
        behavior: HitTestBehavior.opaque,
        child: surface,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final resolvedStyle = resolveKineticFieldTextStyle(colors, widget.style);
    final effectiveMaxLines = widget.obscureText ? 1 : widget.maxLines;
    final effectiveMinLines = widget.obscureText ? null : widget.minLines;
    final isMultiline =
        (effectiveMinLines ?? 1) > 1 ||
        effectiveMaxLines == null ||
        effectiveMaxLines > 1;
    final editable = buildKineticEditableText(
      editableKey: _editableKey,
      controller: _controller,
      focusNode: _focusNode,
      colors: colors,
      platform: Theme.of(context).platform,
      style: resolvedStyle,
      hasError: hasError,
      obscureText: widget.obscureText,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      maxLines: effectiveMaxLines,
      minLines: effectiveMinLines,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      inputFormatters: resolveKineticInputFormatters(
        widget.inputFormatters,
        widget.maxLength,
      ),
      autofillHints: widget.autofillHints,
      textAlign: widget.textAlign,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
    );
    final showClear =
        widget.clearable && widget.enabled && !widget.readOnly && _hasText;
    return Semantics(
      container: true,
      label: widget.semanticsLabel ?? widget.label ?? widget.placeholder,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      child: KineticTextFieldFrame(
        focused: _focused,
        enabled: widget.enabled,
        highContrast: NativeLiquidGlass.increaseContrastOf(context),
        reduceMotion: NativeLiquidGlass.reduceMotionOf(context),
        borderRadius: widget.borderRadius,
        contentPadding: widget.contentPadding ?? _defaultPadding,
        isMultiline: isMultiline,
        showClearButton: showClear,
        surfaceWrapper: _wrapSurface,
        onClear: _handleClear,
        label: widget.label,
        errorText: widget.errorText,
        helperText: widget.helperText,
        prefix: widget.prefix,
        suffix: widget.suffix,
        child: buildKineticPlaceholderSlot(
          editable: editable,
          showPlaceholder: !_hasText,
          placeholder: widget.placeholder,
          maxLines: effectiveMaxLines,
          isMultiline: isMultiline,
          textAlign: widget.textAlign,
          style: resolvedStyle,
          mutedColor: colors.textMuted,
        ),
      ),
    );
  }
}
