import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF4CC98A); // verde claro
  static const Color secondary = Color(0xFF8A94A6); // cinza neutro
  static const Color background = Color(0xFFF5F6F7);
  static const Color surface = Colors.white;
  static const Color textDark = Color(0xFF1A1D1F);

  static const Color darkBackground = Color(0xFF14171A);
  static const Color darkSurface = Color(0xFF1E2226);
  static const Color textLight = Color(0xFFF5F6F7);

  /// Acento de módulo: Treino e Painel do instrutor — ação/foco, não usado
  /// pra status (verde/laranja/vermelho já são reservados pra isso em
  /// `finance_screen.dart`). Fixo entre claro/escuro pra continuar
  /// reconhecível como "essa é a cor do treino" em qualquer tema.
  static const Color trainingAccent = Color(0xFF3D5AFE);

  /// Acento de módulo: Progresso (evoluções/avaliação física) e Nutrição.
  static const Color progressAccent = Color(0xFFD98C4A);

  /// Verde mais forte, para texto/ícone em cima de fundo claro (o [primary]
  /// sozinho fica fraco em letras).
  static const Color primaryStrong = Color(0xFF1F9D61);

  /// Abas no estilo "pílula": a selecionada fica preenchida e em negrito.
  static TabBarThemeData _tabs({required bool dark}) => TabBarThemeData(
    indicatorSize: TabBarIndicatorSize.tab,
    dividerColor: Colors.transparent,
    labelColor: dark ? Colors.white : primaryStrong,
    unselectedLabelColor: dark ? Colors.grey.shade400 : const Color(0xFF6B7480),
    labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    unselectedLabelStyle: const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
    ),
    indicator: BoxDecoration(
      color: primary.withValues(alpha: dark ? 0.28 : 0.18),
      borderRadius: BorderRadius.circular(14),
    ),
    splashBorderRadius: BorderRadius.circular(14),
    overlayColor: WidgetStatePropertyAll(primary.withValues(alpha: 0.08)),
  );

  /// Botões preenchidos: verde claro com texto escuro (ver [_fab]).
  static final _filled = FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: primary,
      foregroundColor: textDark,
      disabledBackgroundColor: primary.withValues(alpha: 0.35),
    ),
  );

  /// Links e botões de texto no tema claro: verde forte, legível no branco.
  static final _textLight = TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: primaryStrong),
  );
  static final _outlinedLight = OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(foregroundColor: primaryStrong),
  );

  // Texto escuro em cima do verde claro: branco dava contraste de ~2:1
  // (o mínimo para leitura é 4,5:1); escuro dá ~9:1.
  static const _fab = FloatingActionButtonThemeData(
    backgroundColor: primary,
    foregroundColor: textDark,
    elevation: 3,
  );

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      // Cor principal das letras e ícones no claro: o verde forte (o claro
      // some no fundo branco). Os botões continuam verde claro (abaixo).
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primaryStrong,
        secondary: secondary,
        surface: surface,
      ),
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textDark,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textDark,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: textDark,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade100),
        ),
        margin: EdgeInsets.zero,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: Color(0xFFAEB4BB),
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        selectedColor: textDark,
        selectedTileColor: primary.withValues(alpha: 0.12),
        iconColor: primaryStrong,
      ),
      tabBarTheme: _tabs(dark: false),
      filledButtonTheme: _filled,
      textButtonTheme: _textLight,
      outlinedButtonTheme: _outlinedLight,
      floatingActionButtonTheme: _fab,
    );
  }

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: primary,
        secondary: secondary,
        surface: darkSurface,
      ),
      scaffoldBackgroundColor: darkBackground,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: textLight,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textLight,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: textDark,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade800),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade800),
        ),
        margin: EdgeInsets.zero,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: darkSurface,
        selectedItemColor: primary,
        unselectedItemColor: Colors.grey.shade600,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        selectedColor: textLight,
        selectedTileColor: primary.withValues(alpha: 0.16),
        iconColor: primary,
      ),
      tabBarTheme: _tabs(dark: true),
      filledButtonTheme: _filled,
      floatingActionButtonTheme: _fab,
    );
  }
}
