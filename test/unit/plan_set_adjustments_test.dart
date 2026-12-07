import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/workout/logic/prescription_format.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/features/workout/presentation/workout_screen.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/models/workout_set.dart';

import '../helpers/mocks.dart';

/// O aluno acrescenta/tira séries num treino do plano e escolhe manter a
/// mudança nos próximos treinos.
void main() {
  setUpAll(registerTestFallbackValues);

  const supino = PlanExercise(
    exerciseId: 'supino_reto',
    exerciseName: 'Supino reto',
    targetSets: 3,
    targetReps: '8-10',
  );
  const inclinado = PlanExercise(
    exerciseId: 'supino_inclinado',
    exerciseName: 'Supino inclinado',
    targetSets: 4,
    targetReps: '10',
  );
  TrainingPlan planWith(List<PlanExercise> exercises) => TrainingPlan(
    id: 'plano1',
    studentUid: 'u1',
    instructorUid: 'i1',
    title: 'Peito',
    createdAt: DateTime(2024),
    workouts: [TrainingSubWorkout(label: 'Treino A', exercises: exercises)],
  );
  final plan = planWith(const [supino, inclinado]);

  late WorkoutProvider provider;
  setUp(
    () => provider = WorkoutProvider(firestoreService: MockFirestoreService()),
  );

  List<int> setCounts() => [
    for (final e in provider.activeWorkout!.exercises) e.sets.length,
  ];

  test('sem mudança nas séries, não pergunta nada', () {
    provider.startFromPlan('u1', plan, 0);
    expect(provider.pendingSetChanges(PlanSetAdjustments.empty), isEmpty);
  });

  test('+1 no supino reto e -1 no inclinado vale no próximo treino', () {
    provider.startFromPlan('u1', plan, 0);
    provider.addSet(0);
    provider.removeSet(1, 0);

    final changes = provider.pendingSetChanges(PlanSetAdjustments.empty);
    expect(changes.map((c) => (c.exerciseId, c.before, c.after)), [
      ('supino_reto', 3, 4),
      ('supino_inclinado', 4, 3),
    ]);

    final saved = PlanSetAdjustments.empty.withChanges(
      'plano1',
      'Treino A',
      changes,
    );
    provider.cancelWorkout();
    provider.startFromPlan('u1', plan, 0, adjustments: saved);
    expect(setCounts(), [4, 3]);
    // A prescrição continua a do plano.
    expect(provider.activeWorkout!.exercises.first.prescription!.targetSets, 3);
    // Começou já com o ajuste: nada mudou, nada a perguntar.
    expect(provider.pendingSetChanges(saved), isEmpty);
  });

  test('séries de aquecimento não contam como mudança', () {
    provider.startFromPlan('u1', plan, 0);
    provider.updateSet(0, 0, weightKg: 60, reps: 8);
    provider.generateWarmup(0);
    expect(provider.pendingSetChanges(PlanSetAdjustments.empty), isEmpty);
  });

  test('voltar ao número do plano apaga o ajuste', () {
    final saved = PlanSetAdjustments.empty.withChanges('plano1', 'Treino A', [
      const SetCountChange(
        exerciseId: 'supino_reto',
        exerciseName: 'Supino reto',
        planned: 3,
        before: 3,
        after: 4,
      ),
    ]);
    provider.startFromPlan('u1', plan, 0, adjustments: saved);
    provider.removeSet(0, 0);
    final changes = provider.pendingSetChanges(saved);
    expect(changes.single.backToPlan, isTrue);
    final after = saved.withChanges('plano1', 'Treino A', changes);
    expect(after.isEmpty, isTrue);
  });

  test('personal mudou a prescrição: vale o plano novo', () {
    final saved = PlanSetAdjustments.fromMap({
      'plano1': {
        'Treino A': {
          'supino_reto': {'base': 3, 'sets': 5},
        },
      },
    });
    final novo = planWith(const [
      PlanExercise(
        exerciseId: 'supino_reto',
        exerciseName: 'Supino reto',
        targetSets: 4,
        targetReps: '8',
      ),
    ]);
    provider.startFromPlan('u1', novo, 0, adjustments: saved);
    expect(setCounts(), [4]);
  });

  test('exercício acrescentado na mão e treino livre ficam de fora', () {
    const extra = Exercise(
      id: 'crucifixo',
      name: 'Crucifixo',
      muscleGroup: '',
      equipment: '',
      description: '',
      videoUrl: '',
    );
    provider.startFromPlan('u1', plan, 0);
    provider.addExercise(extra);
    provider.addSet(2);
    provider.addSet(2);
    expect(provider.pendingSetChanges(PlanSetAdjustments.empty), isEmpty);

    provider.cancelWorkout();
    provider.startWorkout('u1');
    provider.addExercise(extra);
    provider.addSet(0);
    expect(provider.pendingSetChanges(PlanSetAdjustments.empty), isEmpty);
  });

  test('lê do perfil e ignora dados estragados', () {
    final profile = UserProfile.fromMap('u1', {
      'name': 'Aluno',
      'email': 'a@b.c',
      PlanSetAdjustments.field: {
        'plano1': {
          'Treino A': {
            'supino_reto': {'base': 3, 'sets': 4},
            'ruim': {'base': 3, 'sets': 0},
            'texto': 'x',
          },
        },
        'outro': 'x',
      },
    });
    final adj = profile.planSetAdjustments;
    expect(adj.of('plano1', 'Treino A', 'supino_reto')!.sets, 4);
    expect(adj.of('plano1', 'Treino A', 'ruim'), isNull);
    expect(adj.of('plano1', 'Treino A', 'texto'), isNull);
    // Não volta no toMap (gravado campo a campo).
    expect(profile.toMap().containsKey(PlanSetAdjustments.field), isFalse);
  });

  test('a lista do plano mostra o ajuste junto com o que o plano pede', () {
    expect(
      prescriptionSummaryLine(supino, adjustedSets: 4),
      'Supino reto — 4x8-10 (plano: 3) · 60s descanso',
    );
    expect(
      prescriptionSummaryLine(supino, adjustedSets: 3),
      'Supino reto — 3x8-10 · 60s descanso',
    );
  });

  testWidgets('diálogo do fim do treino: Manter e Só hoje', (tester) async {
    const changes = [
      SetCountChange(
        exerciseId: 'supino_reto',
        exerciseName: 'Supino reto',
        planned: 3,
        before: 3,
        after: 4,
      ),
      SetCountChange(
        exerciseId: 'supino_inclinado',
        exerciseName: 'Supino inclinado',
        planned: 4,
        before: 4,
        after: 3,
      ),
    ];
    bool? answer;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answer = await showDialog<bool>(
              context: context,
              builder: (_) => const KeepSetChangesDialog(changes: changes),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Supino reto: 3 → 4 (+1 série)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Supino inclinado: 4 → 3 (1 série a menos)'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('keep-sets-save')));
    await tester.pumpAndSettle();
    expect(answer, isTrue);

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('keep-sets-today')));
    await tester.pumpAndSettle();
    expect(answer, isFalse);
  });

  test('WorkoutSet vazio por padrão (séries do ajuste começam vazias)', () {
    provider.startFromPlan(
      'u1',
      plan,
      0,
      adjustments: PlanSetAdjustments.fromMap({
        'plano1': {
          'Treino A': {
            'supino_reto': {'base': 3, 'sets': 5},
          },
        },
      }),
    );
    final sets = provider.activeWorkout!.exercises.first.sets;
    expect(sets.length, 5);
    expect(
      sets.every(
        (s) => s.reps == 0 && !s.completed && s.type == SetType.normal,
      ),
      isTrue,
    );
  });
}
