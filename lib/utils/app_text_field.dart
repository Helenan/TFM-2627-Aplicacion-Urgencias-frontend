import 'package:flutter/material.dart';

import '../app/theme/read_only_field_theme.dart';

class AppTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? initialValue;
  final bool readOnly;
  final InputDecoration decoration;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;
  final int? minLines;
  final int? maxLines;

  const AppTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.readOnly = false,
    this.decoration = const InputDecoration(),
    this.textInputAction,
    this.onFieldSubmitted,
    this.validator,
    this.minLines,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final readOnlyTheme = Theme.of(context).extension<ReadOnlyFieldTheme>()!;

    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      readOnly: readOnly,
      style: readOnly ? TextStyle(color: readOnlyTheme.textColor) : null,
      decoration: readOnly ? readOnlyTheme.applyTo(decoration) : decoration,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      minLines: minLines,
      maxLines: maxLines,
    );
  }
}
