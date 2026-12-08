import 'package:flutter/material.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';

/// Tema do app: claro, escuro ou igual ao do celular. Persistido
/// localmente (não é dado de conta — por isso fica em [LocalPrefs], não no
/// Firestore).
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({LocalPrefs? localPrefs})
    : _localPrefs = localPrefs ?? getIt<LocalPrefs>(),
      _themeMode = themeModeFromName(
        (localPrefs ?? getIt<LocalPrefs>()).themeMode,
      );

  final LocalPrefs _localPrefs;
  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  /// Escuro escolhido à mão (o modo "igual ao celular" conta como falso).
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _localPrefs.setThemeMode(mode.name);
  }

  Future<void> setDarkMode(bool value) =>
      setThemeMode(value ? ThemeMode.dark : ThemeMode.light);
}

ThemeMode themeModeFromName(String name) => switch (name) {
  'dark' => ThemeMode.dark,
  'light' => ThemeMode.light,
  _ => ThemeMode.system,
};

/// "Claro" / "Escuro" / "Igual ao celular".
String themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'Claro',
  ThemeMode.dark => 'Escuro',
  ThemeMode.system => 'Igual ao celular',
};
