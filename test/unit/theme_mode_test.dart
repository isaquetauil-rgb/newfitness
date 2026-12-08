import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/app/theme/theme_provider.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LocalPrefs> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return LocalPrefs(await SharedPreferences.getInstance());
}

void main() {
  test('sem escolha fica no claro (como antes)', () async {
    final t = ThemeProvider(localPrefs: await _prefs({}));
    expect(t.themeMode, ThemeMode.light);
    expect(t.isDarkMode, isFalse);
  });

  test('quem tinha ligado o modo escuro continua no escuro', () async {
    expect(
      ThemeProvider(localPrefs: await _prefs({'dark_mode': true})).themeMode,
      ThemeMode.dark,
    );
    expect(
      ThemeProvider(localPrefs: await _prefs({'dark_mode': false})).themeMode,
      ThemeMode.light,
    );
  });

  test('a escolha nova é salva e vale na próxima abertura', () async {
    final prefs = await _prefs({'dark_mode': true});
    await ThemeProvider(localPrefs: prefs).setThemeMode(ThemeMode.system);
    expect(ThemeProvider(localPrefs: prefs).themeMode, ThemeMode.system);
    await ThemeProvider(localPrefs: prefs).setDarkMode(false);
    expect(ThemeProvider(localPrefs: prefs).themeMode, ThemeMode.light);
  });

  test('rótulos', () {
    expect(themeModeLabel(ThemeMode.system), 'Igual ao celular');
    expect(themeModeLabel(ThemeMode.dark), 'Escuro');
    expect(themeModeLabel(ThemeMode.light), 'Claro');
  });
}
