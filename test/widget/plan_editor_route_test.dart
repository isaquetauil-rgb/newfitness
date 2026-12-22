import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:newfitness/app/routes/app_router.dart';
import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/instructor/presentation/plan_editor_screen.dart';
import 'package:newfitness/features/nutrition/presentation/nutrition_plan_editor_screen.dart';

class _MockAuth extends Mock implements AuthProvider {}

class _FakeNutritionArgs extends Fake implements NutritionPlanEditorArgs {}

/// Abrir o editor de plano pela tela do aluno caía de volta no painel: a
/// proteção da rota do aluno também valia para o editor, que leva outros
/// argumentos.
void main() {
  late GoRouter router;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'onboarding_seen': true});
    final prefs = LocalPrefs(await SharedPreferences.getInstance());
    getIt.registerSingleton<LocalPrefs>(prefs);
    final auth = _MockAuth();
    when(() => auth.isLoggedIn).thenReturn(true);
    when(() => auth.isAdmin).thenReturn(false);
    when(() => auth.needsLegalAcceptance).thenReturn(false);
    router = buildAppRouter(auth);
  });

  tearDown(() => getIt.unregister<LocalPrefs>());

  Future<String> destination(
    WidgetTester tester,
    String path,
    Object? extra,
  ) async {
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
      config.findMatch(Uri.parse(path), extra: extra),
      redirectHistory: [],
    );
    return matches.uri.path;
  }

  const editor = PlanEditorArgs(
    studentUid: 'u1',
    studentName: 'Ana',
    instructorUid: 'i1',
  );

  testWidgets('personal abre o editor do plano do aluno', (tester) async {
    expect(
      await destination(tester, AppRoutes.instructorPlanEditor, editor),
      AppRoutes.instructorPlanEditor,
    );
  });

  testWidgets('nutricionista abre o editor do plano alimentar', (tester) async {
    expect(
      await destination(
        tester,
        AppRoutes.nutritionistPlanEditor,
        _FakeNutritionArgs(),
      ),
      AppRoutes.nutritionistPlanEditor,
    );
  });

  testWidgets('sem aluno escolhido volta para o painel', (tester) async {
    for (final path in [
      AppRoutes.instructorStudent,
      AppRoutes.instructorPlanEditor,
    ]) {
      expect(await destination(tester, path, null), AppRoutes.instructor);
    }
    for (final path in [
      AppRoutes.nutritionistStudent,
      AppRoutes.nutritionistPlanEditor,
    ]) {
      expect(await destination(tester, path, null), AppRoutes.nutritionist);
    }
  });
}
