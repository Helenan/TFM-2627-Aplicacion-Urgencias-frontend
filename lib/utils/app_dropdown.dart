import 'package:flutter/material.dart';

import '../app/theme/read_only_field_theme.dart';

class AppDropdown<T> extends StatelessWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final FormFieldValidator<T>? validator;

  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      key: ValueKey(value),
      initialValue: value,
      items: items,
      onChanged: onChanged,
      validator: validator,
      decoration: onChanged == null
          ? Theme.of(context)
                .extension<ReadOnlyFieldTheme>()!
                .applyTo(const InputDecoration())
          : const InputDecoration(),
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
    );
  }
}
