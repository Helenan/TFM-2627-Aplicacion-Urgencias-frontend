import 'package:flutter/material.dart';

class ReadOnlyFieldTheme extends ThemeExtension<ReadOnlyFieldTheme> {
  final Color fillColor;
  final Color textColor;
  final InputBorder border;

  const ReadOnlyFieldTheme({
    required this.fillColor,
    required this.textColor,
    required this.border,
  });

  InputDecoration applyTo(InputDecoration decoration) => decoration.copyWith(
    fillColor: fillColor,
    focusedBorder: border,
  );

  @override
  ReadOnlyFieldTheme copyWith({
    Color? fillColor,
    Color? textColor,
    InputBorder? border,
  }) => ReadOnlyFieldTheme(
    fillColor: fillColor ?? this.fillColor,
    textColor: textColor ?? this.textColor,
    border: border ?? this.border,
  );

  @override
  ReadOnlyFieldTheme lerp(ReadOnlyFieldTheme? other, double t) {
    if (other == null) return this;

    return ReadOnlyFieldTheme(
      fillColor: Color.lerp(fillColor, other.fillColor, t)!,
      textColor: Color.lerp(textColor, other.textColor, t)!,
      border: t < 0.5 ? border : other.border,
    );
  }
}
