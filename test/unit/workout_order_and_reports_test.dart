import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:newfitness/features/exercises/logic/youtube_search.dart';
import 'package:newfitness/features/instructor/logic/student_set_changes.dart';
import 'package:newfitness/features/workout/logic/plan_share_text.dart';
import 'package:newfitness/features/workout/logic/rest_timer_controller.dart';
import 'package:newfitness/features/workout/logic/today_workout.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/plan_exercise_order.dart';
import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/utils/weekdays.dart';

import '../helpers/mocks.dart';

/// Ordem dos exercícios, treino do dia, séries alteradas, relatório de
/// descanso e ficha para o WhatsApp.
void main() {
  setUpAll(registerTestFallbackValues);

  PlanExercise ex(String id, {int sets = 3, int rest = 60, String? group}) =>
      PlanExercise(
        exerciseId: id,
        exerciseName: id.toUpperCase(),
        targetSets: sets,
        targetReps: '10',
        restSeconds: rest,
        supersetGroup: group,
      );
  TrainingPlan planOf(
    List<PlanExercise> exercises, {
    String label = 'Quarta – Peito',
    List<int>? weekdays,
  }) => TrainingPlan(
    id: 'p1',
    studentUid: 'u1',
    instructorUid: 'i1',
    title: 'Plano',
    createdAt: DateTime(2026),
    workouts: [
      TrainingSubWorkout(
        label: label,
        exercises: exercises,
        weekdays: weekdays,
      ),
    ],
  );

  late MockFirestoreService db;
  late DateTime now;
  late WorkoutProvider provider;
  setUp(() {
    db = MockFirestoreService();
    now = DateTime(2026, 12, 16, 10);
    provider = WorkoutProvider(
      firestoreService: db,
      restTimer: RestTimerController(now: () => now),
      keepScreenOn: (_) async {},
      clock: () => now,
    );
  });
  tearDown(() => provider.dispose());

  List<String> ids() => [
    for (final e in provider.activeWorkout!.exercises) e.exerciseId,
  ];

  group('ordem dos exercícios', () {
    test('mover leva séries e carga junto, e dá para voltar', () {
      provider.startFromPlan('u1', planOf([ex('a'), ex('b', sets: 2)]), 0);
      provider.updateSet(1, 0, weightKg: 12, reps: 10);
      expect(provider.isOrderChanged, isFalse);

      provider.moveExercise(1, up: true);
      expect(ids(), ['b', 'a']);
      final b = provider.activeWorkout!.exercises.first;
      expect((b.sets.length, b.sets.first.weightKg), (2, 12.0));
      expect(provider.isOrderChanged, isTrue);
      expect(provider.planOrderNow, ['b', 'a']);

      provider.restoreTeacherOrder();
      expect(ids(), ['a', 'b']);
      expect(provider.isOrderChanged, isFalse);
    });

    test('não passa das pontas', () {
      provider.startFromPlan('u1', planOf([ex('a'), ex('b')]), 0);
      provider.moveExercise(0, up: true);
      provider.moveExercise(1, up: false);
      expect(ids(), ['a', 'b']);
    });

    test('bi-set anda em bloco', () {
      provider.startFromPlan(
        'u1',
        planOf([ex('a'), ex('b', group: 'A'), ex('c', group: 'A'), ex('d')]),
        0,
      );
      provider.moveExercise(2, up: true);
      expect(ids(), ['b', 'c', 'a', 'd']);
      provider.moveExercise(3, up: true);
      expect(ids(), ['b', 'c', 'd', 'a']);
      provider.moveExercise(2, up: true);
      expect(ids(), ['d', 'b', 'c', 'a']);
      provider.moveExercise(1, up: false);
      expect(ids(), ['d', 'a', 'b', 'c']);
    });

    test('a ordem guardada vale no próximo treino', () {
      final order = PlanExerciseOrder.empty.withOrder('p1', 'Quarta – Peito', [
        'c',
        'a',
        'b',
      ]);
      provider.startFromPlan(
        'u1',
        planOf([ex('a'), ex('b'), ex('c')]),
        0,
        order: order,
      );
      expect(ids(), ['c', 'a', 'b']);
      expect(provider.isOrderChanged, isTrue);
      provider.restoreTeacherOrder();
      expect(ids(), ['a', 'b', 'c']);
    });

    test('plano mudou: novo entra no lugar, apagado sai', () {
      final result = applyExerciseOrder(
        ['a', 'novo', 'b', 'c'],
        ['c', 'sumiu', 'b', 'a'],
        (s) => s,
      );
      expect(result, ['c', 'b', 'a', 'novo']);
    });

    test('exercício repetido não se perde', () {
      expect(applyExerciseOrder(['a', 'b', 'a'], ['b', 'a', 'a'], (s) => s), [
        'b',
        'a',
        'a',
      ]);
    });

    test('mapa do Firestore; apagar volta à do professor', () {
      final order = PlanExerciseOrder.fromMap({
        'p1': {
          'A': ['b', 'a'],
        },
        'lixo': 3,
      });
      expect(order.of('p1', 'A'), ['b', 'a']);
      expect(order.withOrder('p1', 'A', null).of('p1', 'A'), isNull);
    });
  });

  group('treino do dia', () {
    test('lê o dia no nome do treino', () {
      expect(weekdaysFromLabel('Segunda – Costas e bíceps'), [1]);
      expect(weekdaysFromLabel('Terça – Posterior'), [2]);
      expect(weekdaysFromLabel('Sábado – Quadríceps'), [6]);
      expect(weekdaysFromLabel('Seg/Qui'), [1, 4]);
      expect(weekdaysFromLabel('Treino A'), isEmpty);
    });

    test('dia escolhido vale mais que o nome; vazio = sem dia', () {
      expect(planOf([ex('a')], weekdays: [5]).workouts.first.days, [5]);
      expect(planOf([ex('a')], weekdays: []).workouts.first.days, isEmpty);
    });

    test('acha o treino de hoje; dias só são gravados se escolhidos', () {
      final plan = planOf([ex('a')]);
      expect(workoutsOfDay([plan], DateTime(2026, 12, 16)), hasLength(1));
      expect(workoutsOfDay([plan], DateTime(2026, 12, 17)), isEmpty);
      expect(plan.workouts.first.toMap().containsKey('weekdays'), isFalse);
      final back = TrainingSubWorkout.fromMap(
        planOf([ex('a')], weekdays: [1, 3]).workouts.first.toMap(),
      );
      expect(back.weekdays, [1, 3]);
    });
  });

  test('aceitar a mudança muda só as séries daquele exercício', () {
    final plan = planOf([ex('a'), ex('b', sets: 4), ex('aberto', sets: 0)]);
    final adjustments = PlanSetAdjustments.fromMap({
      'p1': {
        'Quarta – Peito': {
          'a': {'base': 3, 'sets': 5},
          'aberto': {'base': 0, 'sets': 2},
          // Base antiga: o personal já mudou, não vale mais.
          'b': {'base': 2, 'sets': 3},
        },
      },
    });
    final changes = studentSetChanges([plan], adjustments);
    expect(changes.map((c) => (c.exercise.exerciseId, c.sets, c.difference)), [
      ('a', 5, 2),
    ]);
    final accepted = acceptSetChange(changes.single);
    expect(
      [for (final e in accepted.workouts.first.exercises) e.targetSets],
      [5, 4, 0],
    );
    expect((accepted.id, accepted.createdAt), (plan.id, plan.createdAt));
    expect(studentSetChanges([accepted], adjustments), isEmpty);
  });

  group('relatório de descanso', () {
    void done(int exercise, int set) =>
        provider.updateSet(exercise, set, reps: 10, completed: true);

    test('soma o que aumentou, diminuiu e pulou, e salva no treino', () async {
      when(() => db.saveWorkout(any())).thenAnswer((_) async => 'w1');
      when(() => db.recordExerciseProgress(any())).thenAnswer((_) async {});
      provider.startFromPlan('u1', planOf([ex('a'), ex('b', rest: 90)]), 0);

      done(0, 0);
      provider.restTimer.adjust(15);
      provider.restTimer.adjust(15);
      done(0, 1); // o novo descanso fecha o anterior com +30
      now = now.add(const Duration(seconds: 20));
      provider.skipRest(); // faltavam 40
      done(1, 0);
      provider.restTimer.adjust(-15); // ainda contando ao finalizar

      await provider.finishWorkout();
      final saved =
          verify(() => db.saveWorkout(captureAny())).captured.single as Workout;
      final back = Workout.fromMap('w1', saved.toMap());
      expect(
        back.restAdjustments.map(
          (r) => (
            r.exerciseId,
            r.plannedSeconds,
            r.addedSeconds,
            r.removedSeconds,
            r.skips,
            r.skippedSeconds,
          ),
        ),
        [('a', 60, 30, 0, 1, 40), ('b', 90, 0, 15, 0, 0)],
      );
      expect(
        back.restAdjustments.first.describe(),
        '+30 s · pulou 1x (faltavam 40 s)',
      );
    });

    test('+15 e −15 no mesmo descanso se anulam', () {
      provider.startFromPlan('u1', planOf([ex('a')]), 0);
      done(0, 0);
      provider.restTimer.adjust(15);
      provider.restTimer.adjust(-15);
      done(0, 1);
      expect(provider.activeWorkout!.restAdjustments, isEmpty);
    });

    test('tirar mais do que falta conta só o que faltava', () {
      provider.startFromPlan('u1', planOf([ex('a', rest: 10)]), 0);
      done(0, 0);
      provider.restTimer.adjust(-15);
      expect(provider.activeWorkout!.restAdjustments.single.removedSeconds, 10);
    });

    test('cronômetro aberto na mão não entra', () {
      provider.startFromPlan('u1', planOf([ex('a')]), 0);
      provider.restTimer.start(60);
      provider.skipRest();
      expect(provider.activeWorkout!.restAdjustments, isEmpty);
    });
  });

  test('ficha para o WhatsApp usa a ordem e as séries do aluno', () {
    final text = planShareText(
      planOf([ex('a'), ex('b')], label: 'Treino A', weekdays: [1, 3]),
      studentName: 'Ana',
      order: PlanExerciseOrder.empty.withOrder('p1', 'Treino A', ['b', 'a']),
      adjustments: PlanSetAdjustments.fromMap({
        'p1': {
          'Treino A': {
            'a': {'base': 3, 'sets': 4},
          },
        },
      }),
    );
    expect(text, contains('Aluno: Ana'));
    expect(text, contains('*Treino A* (Seg, Qua)'));
    expect(text, contains('1. B — 3x10 · 60s descanso'));
    expect(text, contains('2. A — 4x10 · 60s descanso'));
  });

  test('busca no YouTube pelo nome', () {
    final uri = youtubeSearchUri('Tríceps testa');
    expect(uri.host, 'www.youtube.com');
    expect(uri.queryParameters['search_query'], contains('Tríceps testa'));
  });
}
