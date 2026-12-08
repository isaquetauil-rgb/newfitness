import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:newfitness/features/instructor/logic/bulk_plan.dart';
import 'package:newfitness/features/instructor/presentation/bulk_plan_sheet.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/shared/models/plan_template.dart';
import 'package:newfitness/shared/models/training_plan.dart';

class _MockPlans extends Mock implements TrainingPlanProvider {}

void main() {
  final now = DateTime(2026, 12, 8);
  final template = PlanTemplate(
    id: 't1',
    instructorUid: 'p1',
    title: 'Hipertrofia ABC',
    instructions: 'Descanso de 90 s',
    workouts: const [],
    createdAt: DateTime(2026, 1, 1),
  );

  setUpAll(() {
    registerFallbackValue(
      TrainingPlan(
        id: '',
        studentUid: '',
        instructorUid: '',
        title: '',
        createdAt: now,
      ),
    );
  });

  test('um plano novo por aluno, sem repetir', () {
    final plans = plansFromTemplate(
      template,
      ['a', 'b', 'a', ' '],
      instructorUid: 'p1',
      now: now,
    );
    expect(plans.map((p) => p.studentUid), ['a', 'b']);
    expect(plans.every((p) => p.id.isEmpty), isTrue);
    expect(plans.first.title, 'Hipertrofia ABC');
    expect(plans.first.instructions, 'Descanso de 90 s');
    expect(plans.first.instructorUid, 'p1');
    expect(plans.first.createdAt, now);
  });

  test('mensagens', () {
    expect(bulkPlanMessage(sent: 3, failed: 0), 'Plano enviado para 3 alunos.');
    expect(
      bulkPlanMessage(sent: 1, failed: 0, singleName: 'Ana'),
      'Plano enviado para Ana.',
    );
    expect(
      bulkPlanMessage(sent: 2, failed: 1),
      'Plano enviado para 2 alunos. 1 não foi enviado — tente de novo.',
    );
    expect(
      bulkPlanMessage(sent: 0, failed: 2),
      'Não foi possível enviar o plano.',
    );
  });

  testWidgets('marca todos e envia um plano para cada aluno', (tester) async {
    final plans = _MockPlans();
    when(() => plans.savePlan(any())).thenAnswer((_) async {});
    await tester.pumpWidget(
      ChangeNotifierProvider<TrainingPlanProvider>.value(
        value: plans,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showBulkPlanSheet(
                  context,
                  template: template,
                  instructorUid: 'p1',
                  students: Stream.value([
                    {'uid': 'a', 'name': 'Ana'},
                    {'uid': 'b', 'name': 'Bruno'},
                  ]),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha os alunos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bulk-select-all')));
    await tester.pump();
    expect(find.text('Enviar para 2 alunos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bulk-send')));
    await tester.pumpAndSettle();
    final saved = verify(() => plans.savePlan(captureAny())).captured;
    expect(saved.map((p) => (p as TrainingPlan).studentUid), ['a', 'b']);
    expect(find.text('Plano enviado para 2 alunos.'), findsOneWidget);
  });
}
