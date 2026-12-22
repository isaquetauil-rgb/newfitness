import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:newfitness/app/routes/app_router.dart';
import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/auth/presentation/register_screen.dart';
import 'package:newfitness/features/health/presentation/parq_screen.dart';
import 'package:newfitness/features/legal/logic/legal.dart';
import 'package:newfitness/features/legal/presentation/legal_accept_screen.dart';
import 'package:newfitness/features/legal/presentation/legal_document_screen.dart';
import 'package:newfitness/shared/models/parq.dart';
import 'package:newfitness/shared/models/user_profile.dart';

import '../helpers/mocks.dart';

class _MockAuth extends Mock implements AuthProvider {}

/// LGPD: aceite dos Termos/Política no cadastro, reaceite obrigatório para
/// contas antigas e consentimento específico do PAR-Q.
void main() {
  late MockAuthService authService;
  late MockFirestoreService db;

  setUpAll(() {
    registerTestFallbackValues();
    registerFallbackValue(const ParQ(answers: [false], answeredAt: 0));
  });

  setUp(() {
    authService = MockAuthService();
    db = MockFirestoreService();
  });

  /// [AuthProvider] real já logado com [profile].
  Future<AuthProvider> loggedIn(
    WidgetTester tester,
    UserProfile profile,
  ) async {
    final user = MockUser();
    when(() => user.uid).thenReturn(profile.uid);
    when(() => user.email).thenReturn(profile.email);
    when(() => user.emailVerified).thenReturn(true);
    when(() => authService.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
    when(() => db.getUserProfile(profile.uid)).thenAnswer((_) async => profile);
    final auth = AuthProvider(authService: authService, firestoreService: db);
    await tester.pump();
    await tester.pump();
    return auth;
  }

  Future<void> tapCheckbox(WidgetTester tester, String key) async {
    final box = find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    await tester.pump();
  }

  group('Textos legais', () {
    test('assets existem, são versão 1 e têm os marcadores do dono', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final doc in LegalDocument.values) {
        final text = await rootBundle.loadString(doc.assetPath);
        expect(text, contains('Versão 1 — rascunho, precisa de revisão'));
        expect(text, contains('[NOME/RAZÃO SOCIAL DO RESPONSÁVEL]'));
        expect(text, contains('[E-MAIL DE CONTATO DO ENCARREGADO]'));
      }
      expect(kLegalVersion, 1);
    });

    test('interpreta títulos, parágrafos e listas', () {
      final blocks = parseLegalMarkdown(
        '# Título\n\nLinha um\nlinha dois\n\n## Seção\n- item a\n- item b\n',
      );
      expect(blocks, hasLength(5));
      expect(blocks[0], isA<LegalHeading>());
      expect((blocks[0] as LegalHeading).level, 1);
      expect(blocks[1].text, 'Linha um linha dois');
      expect((blocks[2] as LegalHeading).level, 2);
      expect(blocks[3], isA<LegalBullet>());
      expect(blocks[4].text, 'item b');
    });

    testWidgets('tela mostra o documento', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LegalDocumentScreen(
            document: LegalDocument.privacy,
            source: '# Política\n\nTexto.\n\n- Item',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Política de privacidade'), findsOneWidget);
      expect(find.text('Texto.'), findsOneWidget);
      expect(find.text('Item'), findsOneWidget);
    });
  });

  group('Cadastro', () {
    late AuthProvider auth;

    Future<void> pumpRegister(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      when(() => authService.authStateChanges)
          .thenAnswer((_) => const Stream.empty());
      final user = MockUser();
      when(() => user.uid).thenReturn('n1');
      when(
        () => authService.signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
          name: any(named: 'name'),
        ),
      ).thenAnswer((_) async => user);
      when(() => db.createUserProfile(any())).thenAnswer((_) async {});
      auth = AuthProvider(authService: authService, firestoreService: db);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RegisterScreen(),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Nome'), 'Ana');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'ana@x.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha'),
        '123456',
      );
    }

    Future<void> tapCreate(WidgetTester tester) async {
      final submit = find.widgetWithText(ElevatedButton, 'Criar conta');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    testWidgets('sem marcar os aceites não cria a conta e mostra o erro', (
      tester,
    ) async {
      await pumpRegister(tester);
      await tapCreate(tester);

      expect(find.byKey(const ValueKey('legal-consent-error')), findsOneWidget);
      verifyNever(
        () => authService.signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
          name: any(named: 'name'),
        ),
      );

      // Só um dos dois também não basta.
      await tapCheckbox(tester, 'legal-accept-terms');
      await tapCreate(tester);
      verifyNever(
        () => authService.signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
          name: any(named: 'name'),
        ),
      );
    });

    testWidgets('marcando os dois cria a conta com o aceite gravado', (
      tester,
    ) async {
      await pumpRegister(tester);
      await tapCheckbox(tester, 'legal-accept-terms');
      await tapCheckbox(tester, 'legal-accept-age');
      await tapCreate(tester);

      verify(
        () => authService.signUp(
          email: 'ana@x.com',
          password: '123456',
          name: 'Ana',
        ),
      ).called(1);
      final created =
          verify(() => db.createUserProfile(captureAny())).captured.single
              as UserProfile;
      expect(created.legalVersion, kLegalVersion);
      expect(created.legalAcceptedAt, isNotNull);
      expect(created.toMap()['legalVersion'], kLegalVersion);
      expect(auth.needsLegalAcceptance, isFalse);
    });

    testWidgets('os nomes abrem os textos', (tester) async {
      await pumpRegister(tester);
      final link = find.byKey(const ValueKey('legal-link-terms'));
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.byType(LegalDocumentScreen), findsOneWidget);
      expect(find.text('Termos de uso'), findsWidgets);
    });
  });

  group('Conta antiga (reaceite)', () {
    const antigo = UserProfile(uid: 'u1', name: 'Ana', email: 'a@x.com');

    testWidgets('AuthProvider pede aceite sem legalVersion e não pede com a '
        'versão atual', (tester) async {
      final semAceite = await loggedIn(tester, antigo);
      expect(semAceite.needsLegalAcceptance, isTrue);

      final atual = await loggedIn(
        tester,
        antigo.copyWith(legalVersion: kLegalVersion, legalAcceptedAt: 1),
      );
      expect(atual.needsLegalAcceptance, isFalse);

      final velho = await loggedIn(
        tester,
        antigo.copyWith(legalVersion: kLegalVersion - 1, legalAcceptedAt: 1),
      );
      expect(velho.needsLegalAcceptance, isTrue);
    });

    testWidgets('tela de aceite: sem marcar não grava; marcando grava os dois '
        'campos', (tester) async {
      when(() => db.acceptLegalTerms(any(), any(), any()))
          .thenAnswer((_) async {});
      final auth = await loggedIn(tester, antigo);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const MaterialApp(home: LegalAcceptScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Não dá para voltar: só aceitar ou sair.
      expect(find.byType(BackButton), findsNothing);
      expect(find.text('Sair da conta'), findsOneWidget);

      final submit = find.byKey(const ValueKey('legal-accept-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('legal-consent-error')), findsOneWidget);
      verifyNever(() => db.acceptLegalTerms(any(), any(), any()));

      await tapCheckbox(tester, 'legal-accept-terms');
      await tapCheckbox(tester, 'legal-accept-age');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      verify(() => db.acceptLegalTerms('u1', any(), kLegalVersion)).called(1);
      expect(auth.profile!.legalVersion, kLegalVersion);
      expect(auth.profile!.legalAcceptedAt, isNotNull);
      expect(auth.needsLegalAcceptance, isFalse);
    });

    group('redirect do router', () {
      late _MockAuth auth;
      late GoRouter router;

      setUp(() async {
        SharedPreferences.setMockInitialValues({'onboarding_seen': true});
        final prefs = LocalPrefs(await SharedPreferences.getInstance());
        getIt.registerSingleton<LocalPrefs>(prefs);
        auth = _MockAuth();
        when(() => auth.isLoggedIn).thenReturn(true);
        when(() => auth.isAdmin).thenReturn(false);
        router = buildAppRouter(auth);
      });

      tearDown(() => getIt.unregister<LocalPrefs>());

      Future<String> destination(WidgetTester tester, String path) async {
        late BuildContext context;
        await tester.pumpWidget(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        );
        final config = router.configuration;
        final matches = await config.redirect(
          context,
          config.findMatch(Uri.parse(path)),
          redirectHistory: [],
        );
        return matches.uri.path;
      }

      testWidgets('sem aceite: qualquer tela leva à tela de aceite', (
        tester,
      ) async {
        when(() => auth.needsLegalAcceptance).thenReturn(true);
        expect(
          await destination(tester, AppRoutes.home),
          AppRoutes.legalAccept,
        );
        expect(
          await destination(tester, AppRoutes.profile),
          AppRoutes.legalAccept,
        );
        // Os textos continuam abrindo durante o aceite.
        expect(
          await destination(tester, AppRoutes.termsOfUse),
          AppRoutes.termsOfUse,
        );
      });

      testWidgets('com a versão atual: não aparece', (tester) async {
        when(() => auth.needsLegalAcceptance).thenReturn(false);
        expect(await destination(tester, AppRoutes.home), AppRoutes.home);
        expect(
          await destination(tester, AppRoutes.legalAccept),
          AppRoutes.home,
        );
      });

      testWidgets('deslogado: abre os textos, mas não o resto', (tester) async {
        when(() => auth.isLoggedIn).thenReturn(false);
        when(() => auth.needsLegalAcceptance).thenReturn(false);
        expect(
          await destination(tester, AppRoutes.privacyPolicy),
          AppRoutes.privacyPolicy,
        );
        expect(await destination(tester, AppRoutes.home), AppRoutes.login);
      });
    });
  });

  group('PAR-Q', () {
    Future<AuthProvider> pumpParq(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      when(() => db.saveParq(any(), any())).thenAnswer((_) async {});
      final auth = await loggedIn(
        tester,
        const UserProfile(uid: 'a1', name: 'Ana', email: 'a@x.com'),
      );
      final router = GoRouter(
        initialLocation: AppRoutes.parq,
        routes: [
          GoRoute(
            path: AppRoutes.parq,
            builder: (context, state) => const ParqScreen(),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const Text('início'),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < parqQuestions.length; i++) {
        final no = find.descendant(
          of: find.byKey(ValueKey('parq-q$i')),
          matching: find.text('Não'),
        );
        await tester.ensureVisible(no);
        await tester.tap(no);
        await tester.pump();
      }
      return auth;
    }

    Future<void> tapSubmit(WidgetTester tester) async {
      final submit = find.byKey(const ValueKey('parq-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    testWidgets('sem autorizar não salva', (tester) async {
      await pumpParq(tester);
      expect(find.text(parqConsentText), findsOneWidget);
      await tapSubmit(tester);
      expect(find.byKey(const ValueKey('parq-consent-error')), findsOneWidget);
      verifyNever(() => db.saveParq(any(), any()));
    });

    testWidgets('autorizando salva com consentAt e consentVersion', (
      tester,
    ) async {
      final auth = await pumpParq(tester);
      await tapCheckbox(tester, 'parq-consent');
      await tapSubmit(tester);

      final saved =
          verify(() => db.saveParq('a1', captureAny())).captured.single as ParQ;
      expect(saved.consentAt, isNotNull);
      expect(saved.consentVersion, kLegalVersion);
      expect(saved.toMap()['consentVersion'], kLegalVersion);
      expect(auth.profile!.parq!.consentAt, saved.consentAt);
      expect(find.text('início'), findsOneWidget);
    });

    test('PAR-Q antigo (sem consentimento) continua lendo', () {
      final old = ParQ.fromMap({
        'answers': [false, true],
        'answeredAt': 5,
        'version': 1,
      })!;
      expect(old.consentAt, isNull);
      expect(old.consentVersion, isNull);
      expect(old.toMap().containsKey('consentAt'), isFalse);
      final round = ParQ.fromMap(
        const ParQ(
          answers: [false],
          answeredAt: 1,
          consentAt: 2,
          consentVersion: 1,
        ).toMap(),
      )!;
      expect(round.consentAt, 2);
      expect(round.consentVersion, 1);
    });

    test('UserProfile lê e grava legalAcceptedAt/legalVersion', () {
      final p = UserProfile.fromMap('u1', {
        'name': 'Ana',
        'email': 'a@x.com',
        'legalAcceptedAt': 10,
        'legalVersion': 1,
      });
      expect(p.legalAcceptedAt, 10);
      expect(p.legalVersion, 1);
      expect(p.toMap()['legalAcceptedAt'], 10);
      final old = UserProfile.fromMap('u1', {'name': 'Ana'});
      expect(old.legalVersion, isNull);
      // Perfil antigo não grava os campos (merge não apaga nada).
      expect(old.toMap().containsKey('legalVersion'), isFalse);
    });
  });
}
