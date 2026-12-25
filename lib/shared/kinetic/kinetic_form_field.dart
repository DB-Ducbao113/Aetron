import 'package:fitness_exercise_application/shared/kinetic/kinetic_text_field_base.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticFormField extends FormField<String> {
  KineticFormField({
    super.key,
    this.controller,
    FocusNode? focusNode,
    String? initialValue,
    String? placeholder,
    String? label,
    String? helperText,
    Widget? prefix,
    Widget? suffix,
    bool clearable = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    Iterable<String>? autofillHints,
    bool obscureText = false,
    int? maxLines = 1,
    int? minLines,
    int? maxLength,
    super.enabled = true,
    bool readOnly = false,
    bool autofocus = false,
    TextAlign textAlign = TextAlign.start,
    TextStyle? style,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    VoidCallback? onTap,
    double borderRadius = KineticTokens.radiusMD,
    EdgeInsetsGeometry? contentPadding,
    String? semanticsLabel,
    super.onSaved,
    super.validator,
    super.autovalidateMode,
    super.forceErrorText,
  }) : assert(controller == null || initialValue == null),
       super(
         initialValue: controller != null
             ? controller.text
             : (initialValue ?? ''),
         builder: (FormFieldState<String> rawState) {
           final state = rawState as _KineticFormFieldState;
           return KineticTextField(
             controller: state._effectiveController,
             focusNode: focusNode,
             placeholder: placeholder,
             label: label,
             errorText: state.errorText,
             helperText: helperText,
             prefix: prefix,
             suffix: suffix,
             clearable: clearable,
             keyboardType: keyboardType,
             textInputAction: textInputAction,
             textCapitalization: textCapitalization,
             inputFormatters: inputFormatters,
             autofillHints: autofillHints,
             obscureText: obscureText,
             maxLines: maxLines,
             minLines: minLines,
             maxLength: maxLength,
             enabled: enabled,
             readOnly: readOnly,
             autofocus: autofocus,
             textAlign: textAlign,
             style: style,
             onChanged: (value) {
               if (state.value != value) {
                 state.didChange(value);
               }
               onChanged?.call(value);
             },
             onSubmitted: onSubmitted,
             onTap: onTap,
             borderRadius: borderRadius,
             contentPadding: contentPadding,
             semanticsLabel: semanticsLabel,
           );
         },
       );

  final TextEditingController? controller;

  @override
  FormFieldState<String> createState() => _KineticFormFieldState();
}

class _KineticFormFieldState extends FormFieldState<String> {
  TextEditingController? _internalController;

  KineticFormField get _field => widget as KineticFormField;

  TextEditingController get _effectiveController =>
      _field.controller ?? _internalController!;

  @override
  void initState() {
    super.initState();
    if (_field.controller == null) {
      _internalController = TextEditingController(text: widget.initialValue);
    } else {
      _field.controller!.addListener(_handleControllerChanged);
    }
  }

  @override
  void didUpdateWidget(covariant KineticFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_field.controller == oldWidget.controller) {
      return;
    }
    oldWidget.controller?.removeListener(_handleControllerChanged);
    _field.controller?.addListener(_handleControllerChanged);
    if (oldWidget.controller != null && _field.controller == null) {
      _internalController = TextEditingController.fromValue(
        oldWidget.controller!.value,
      );
    }
    if (_field.controller != null) {
      setValue(_field.controller!.text);
      _internalController?.dispose();
      _internalController = null;
    }
  }

  @override
  void dispose() {
    _field.controller?.removeListener(_handleControllerChanged);
    _internalController?.dispose();
    super.dispose();
  }

  @override
  void reset() {
    final initial = widget.initialValue ?? '';
    super.reset();
    _effectiveController.text = initial;
  }

  void _handleControllerChanged() {
    if (_effectiveController.text != value) {
      didChange(_effectiveController.text);
    }
  }
}
