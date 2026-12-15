import 'package:flutter/material.dart';

/// Cinzas de texto secundário que continuam legíveis no modo escuro.
extension MutedColor on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;

  Color get mutedColor => _dark ? Colors.grey.shade400 : Colors.grey.shade600;

  Color get mutedStrongColor =>
      _dark ? Colors.grey.shade300 : Colors.grey.shade700;

  /// Fundo cinza suave (balões, caixas de aviso).
  Color get softFill => _dark
      ? Theme.of(this).colorScheme.surfaceContainerHighest
      : Colors.grey.shade100;
}
