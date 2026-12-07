import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/account/logic/account_deletion.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/profile/presentation/privacy_screen.dart';
import 'package:newfitness/shared/models/user_profile.dart';

import '../helpers/mocks.dart';

/// "Excluir minha conta" (exigido pelas lojas): confirmação clara e pedido
/// enviado ao admin pelo canal de apoio.
void main() {
  group('texto do pedido', () {
    test('começa com a marca, tem a conta e o motivo', () {
      final t = accountDeletionRequestText(
        email: 'ana@x.com',
        reason: '  não uso   mais  ',
      );
      expect(isAccountDeletionRequest(t), isTrue);
      expect(t, contains('Conta: ana@x.com.'));
      expect(t, endsWith('Motivo: não uso mais'));
      expect(
        accountDeletionRequestText(email: 'a@x'),
        isNot(contains('Motivo')),
      );
      expect(isAccountDeletionRequest('Oi, tudo bem?'), isFalse);
      expect(
        accountDeletionRequestText(email: 'a@x', reason: 'x' * 2000).length,
        lessThanOrEqualTo(1000),
      );
    });
  });

  testWidgets('confirma, exige o "entendo" e envia o pedido', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final db = MockFirestoreService();
    final authService = MockAuthService();
    const profile = UserProfile(uid: 'u1', name: 'Ana', email: 'ana@x.com');
    final user = MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => user.email).thenReturn('ana@x.com');
    when(() => user.emailVerified).thenReturn(true);
    when(() => authService.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
    when(() => db.getUserProfile('u1')).thenAnswer((_) async => profile);
    final auth = AuthProvider(authService: authService, firestoreService: db);
    await tester.pump();
    await tester.pump();

    final sent = <(String, String)>[];
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: PrivacyScreen(
            deletionRequester: (p, reason) async => sent.add((p.uid, reason)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('delete-account')));
    await tester.pumpAndSettle();
    expect(find.text('Excluir a conta?'), findsOneWidget);

    // Sem marcar "entendo", não dá para pedir.
    final confirm = find.byKey(const ValueKey('delete-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('delete-reason')),
      'Parei de treinar',
    );
    await tester.tap(find.byKey(const ValueKey('delete-understood')));
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(sent, [('u1', 'Parei de treinar')]);
    expect(find.textContaining('Pedido enviado'), findsOneWidget);
  });

  testWidgets('cancelar não envia nada', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final db = MockFirestoreService();
    final authService = MockAuthService();
    const profile = UserProfile(uid: 'u1', name: 'Ana', email: 'ana@x.com');
    final user = MockUser();
    when(() => user.uid).thenReturn('u1');
    when(() => user.email).thenReturn('ana@x.com');
    when(() => user.emailVerified).thenReturn(true);
    when(() => authService.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
    when(() => db.getUserProfile('u1')).thenAnswer((_) async => profile);
    final auth = AuthProvider(authService: authService, firestoreService: db);
    await tester.pump();
    await tester.pump();

    var calls = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: PrivacyScreen(deletionRequester: (_, _) async => calls++),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
}
