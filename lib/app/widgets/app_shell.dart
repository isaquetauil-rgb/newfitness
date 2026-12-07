import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'app_drawer.dart';

import 'package:newfitness/app/widgets/effects.dart';

/// Chave do `Scaffold` que hospeda o [Drawer] do app — usada por
/// [DrawerMenuButton] (em `drawer_menu_button.dart`) pra abrir o menu a
/// partir de qualquer tela de aba, já que cada uma tem seu próprio
/// `Scaffold`/`AppBar` e `Scaffold.of(context)` dentro delas não alcança
/// este aqui.
final appShellScaffoldKey = GlobalKey<ScaffoldState>();

/// Casca de navegação montada sobre o [StatefulShellRoute] do go_router —
/// cada aba mantém sua própria pilha de navegação. A navegação em si é
/// feita pelo [AppDrawer] (menu lateral); esta tela só hospeda o `body`
/// (a aba atual) e o `drawer`.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Fecha o app (trocável nos testes).
  @visibleForTesting
  static Future<void> Function() closeApp = SystemNavigator.pop;

  static bool _closing = false;

  /// "Voltar" sem mais nada para voltar: menu aberto fecha o menu; senão,
  /// a despedida aparece e o app fecha.
  static Future<void> _onBackAtRoot(BuildContext context) async {
    final scaffold = appShellScaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      scaffold!.closeDrawer();
      return;
    }
    if (_closing) return;
    _closing = true;
    try {
      await showAppFarewell(context);
      await closeApp();
    } finally {
      _closing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackAtRoot(context);
      },
      child: Scaffold(
        key: appShellScaffoldKey,
        drawer: AppDrawer(navigationShell: navigationShell),
        body: TabFade(
          index: navigationShell.currentIndex,
          child: navigationShell,
        ),
      ),
    );
  }
}
