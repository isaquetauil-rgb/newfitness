import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/app/widgets/app_drawer.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/shared/models/user_profile.dart';

class _MockAuth extends Mock implements AuthProvider {}

class _MockShell extends Mock implements StatefulNavigationShell {
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => 'shell';
}

Future<void> _pump(WidgetTester tester, UserRole role) async {
  final auth = _MockAuth();
  when(() => auth.profile).thenReturn(
    UserProfile(uid: 'u', name: 'Ana', email: 'a@a.com', role: role),
  );
  when(() => auth.isAdmin).thenReturn(false);
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: Scaffold(body: AppDrawer(navigationShell: _MockShell())),
      ),
    ),
  );
}

/// Itens à vista (sem abrir nenhum grupo), menos o rodapé.
List<String> _visible(WidgetTester tester) =>
    [
      for (final t in tester.widgetList<ListTile>(find.byType(ListTile)))
        (t.title! as Text).data!,
    ]..removeWhere(
      (l) => const ['Perfil', 'Fale com a equipe', 'Sair'].contains(l),
    );

void main() {
  testWidgets('aluno: 6 itens à vista e o resto em "Mais"', (tester) async {
    await _pump(tester, UserRole.student);
    expect(_visible(tester), [
      'Início',
      'Treino',
      'Minha evolução',
      'Alimentação',
      'Agenda',
      'Linha do tempo',
      'Mais',
    ]);
    expect(find.text('Conquistas'), findsNothing);

    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();
    expect(find.text('Treinos prontos'), findsOneWidget);
    expect(find.text('Financeiro'), findsOneWidget);

    await tester.tap(find.text('Minha evolução'));
    await tester.pumpAndSettle();
    expect(find.text('Mapa muscular'), findsOneWidget);
    expect(find.text('Conquistas'), findsOneWidget);
  });

  testWidgets('personal: alunos em cima e o treino dele em "Meu treino"', (
    tester,
  ) async {
    await _pump(tester, UserRole.instructor);
    expect(_visible(tester), [
      'Início',
      'Alunos',
      'Agenda',
      'Modelos de treino',
      'Financeiro',
      'Linha do tempo',
      'Meu treino',
      'Mais',
    ]);
    await tester.ensureVisible(find.text('Mais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();
    expect(find.text('Meus exercícios'), findsOneWidget);
  });

  testWidgets('nutricionista: pacientes em cima', (tester) async {
    await _pump(tester, UserRole.nutritionist);
    expect(_visible(tester), [
      'Início',
      'Meus pacientes',
      'Agenda',
      'Linha do tempo',
      'Financeiro',
      'Meu treino',
      'Mais',
    ]);
  });
}
