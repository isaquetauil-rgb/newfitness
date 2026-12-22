import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/professional/logic/workout_deviations.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/rest_adjustment.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';
import 'package:newfitness/shared/models/workout_templates.dart';

PlanExercise _p(
  String id,
  String name, {
  int sets = 3,
  String reps = '8-12',
  String kg = '',
  int rest = 90,
  String? superset,
}) => PlanExercise(
  exerciseId: id,
  exerciseName: name,
  targetSets: sets,
  targetReps: reps,
  targetWeightsKg: kg,
  restSeconds: rest,
  supersetGroup: superset,
);

WorkoutSet _s(int reps, double kg, {SetType type = SetType.normal}) =>
    WorkoutSet(reps: reps, weightKg: kg, completed: true, type: type);

LoggedExercise _e(
  String id,
  String name,
  List<WorkoutSet> sets, {
  PlanExercise? p,
  String? replaced,
}) => LoggedExercise(
  exerciseId: id,
  exerciseName: name,
  sets: sets,
  prescription: p,
  replacedExerciseName: replaced,
);

Workout _w(List<LoggedExercise> ex, {List<RestAdjustment>? rest}) => Workout(
  id: 'w',
  userId: 'u',
  date: DateTime(2026, 12, 20),
  exercises: ex,
  restAdjustments: rest,
);

List<String> _texts(Workout w) =>
    workoutDeviations(w).items.map((d) => d.text).toList();

void main() {
  group('parse', () {
    test('faixa de repetições', () {
      expect(parseRepsRange('8-12'), (8, 12));
      expect(parseRepsRange('8 – 12'), (8, 12));
      expect(parseRepsRange('10'), (10, 10));
      expect(parseRepsRange('30 s'), isNull);
      expect(parseRepsRange('até a falha'), isNull);
    });

    test('cargas', () {
      expect(parseWeights('40/50/60'), [40, 50, 60]);
      expect(parseWeights('22,5 kg'), [22.5]);
      expect(parseWeights('corporal'), isEmpty);
      expect(parseWeights(''), isEmpty);
    });
  });

  test('seguiu o prescrito: nada a mostrar', () {
    final d = workoutDeviations(
      _w([
        _e('sup', 'Supino', [
          _s(12, 20, type: SetType.warmup),
          _s(10, 40),
          _s(10, 40),
          _s(9, 40),
        ], p: _p('sup', 'Supino', kg: '40')),
      ]),
    );
    expect(d.isEmpty, isTrue);
    expect(d.hasPrescription, isTrue);
    expect(d.percentDone, 100);
    expect(d.panelText, isNull);
  });

  test('treino livre ou antigo: sem prescrição', () {
    final d = workoutDeviations(
      _w([
        _e('sup', 'Supino', [_s(5, 10)]),
      ]),
    );
    expect(d.hasPrescription, isFalse);
    expect(d.isEmpty, isTrue);
  });

  test('pulou e trocou: fortes, entram no painel', () {
    final w = _w([
      _e('sup', 'Supino', [
        _s(10, 40),
        _s(10, 40),
        _s(10, 40),
      ], p: _p('sup', 'Supino')),
      _e('pra', 'Prancha', [], p: _p('pra', 'Prancha', sets: 1, reps: '30 s')),
      _e(
        'agach',
        'Agachamento',
        [_s(10, 60), _s(10, 60), _s(10, 60)],
        p: _p('leg', 'Leg press', kg: '120'),
        replaced: 'Leg press',
      ),
    ]);
    expect(_texts(w), ['Prancha: pulou', 'Leg press: trocou por Agachamento']);
    final d = workoutDeviations(w);
    expect(d.hasStrong, isTrue);
    expect(d.panelText, 'Mudou 2 exercícios');
  });

  test('séries a menos e a mais: só no cartão', () {
    final w = _w([
      _e('cru', 'Crucifixo', [
        _s(12, 14),
        _s(12, 14),
      ], p: _p('cru', 'Crucifixo')),
      _e('sup', 'Supino', [
        _s(10, 40),
        _s(10, 40),
        _s(10, 40),
        _s(10, 40),
      ], p: _p('sup', 'Supino')),
    ]);
    expect(_texts(w), [
      'Crucifixo: 2 de 3 séries',
      'Supino: 4 séries (você passou 3)',
    ]);
    expect(workoutDeviations(w).panelText, isNull);
  });

  test('carga comparada série a série, só nas normais', () {
    final w = _w([
      _e('sup', 'Supino', [
        _s(12, 20, type: SetType.warmup),
        _s(10, 32),
        _s(10, 32),
        _s(8, 30, type: SetType.drop),
      ], p: _p('sup', 'Supino', sets: 3, kg: '40')),
      // 40/50/60 com só 2 séries feitas: compara com 40 e 50.
      _e('rem', 'Remada', [
        _s(10, 40),
        _s(10, 50),
      ], p: _p('rem', 'Remada', sets: 2, kg: '40/50/60')),
    ]);
    expect(_texts(w), ['Supino: 32 kg (você passou 40 kg)']);
  });

  test('repetições fora da faixa; falha e tempo não contam', () {
    final w = _w([
      _e('sup', 'Supino', [
        _s(6, 40),
        _s(6, 40),
        _s(3, 40, type: SetType.failure),
      ], p: _p('sup', 'Supino')),
      _e('pra', 'Prancha', [
        WorkoutSet(seconds: 30, completed: true),
      ], p: _p('pra', 'Prancha', sets: 1, reps: '30-45')),
    ]);
    expect(_texts(w), ['Supino: 6 repetições em média (você passou 8–12)']);
  });

  test('séries em aberto não contam como a menos', () {
    final w = _w([
      _e('sup', 'Supino', [_s(10, 40)], p: _p('sup', 'Supino', sets: 0)),
    ]);
    final d = workoutDeviations(w);
    expect(d.isEmpty, isTrue);
    expect(d.percentDone, isNull);
  });

  test('encerrou antes: abaixo de 70% das séries', () {
    final w = _w([
      _e('sup', 'Supino', [
        _s(10, 40),
        _s(10, 40),
        _s(10, 40),
      ], p: _p('sup', 'Supino')),
      _e('cru', 'Crucifixo', [_s(12, 14)], p: _p('cru', 'Crucifixo')),
      _e('tri', 'Tríceps', [], p: _p('tri', 'Tríceps')),
    ]);
    final d = workoutDeviations(w);
    expect(d.percentDone, 44);
    expect(d.items.first.text, 'Fez 44% das séries (4 de 9)');
    expect(d.panelText, 'Fez 44% do treino (4 de 9 séries)');
  });

  group('descanso', () {
    final sets = [_s(10, 40), _s(10, 40), _s(10, 40)];

    test('pulou 2x ou mais', () {
      final w = _w(
        [_e('sup', 'Supino', sets, p: _p('sup', 'Supino'))],
        rest: [
          const RestAdjustment(
            exerciseId: 'sup',
            exerciseName: 'Supino',
            plannedSeconds: 90,
            skips: 3,
            skippedSeconds: 200,
          ),
        ],
      );
      expect(_texts(w), [
        'Supino: pulou o descanso 3x (você pediu 1 min 30 s)',
      ]);
      expect(workoutDeviations(w).panelText, isNull);
    });

    test('cortou 40% ou mais', () {
      final w = _w(
        [_e('sup', 'Supino', sets, p: _p('sup', 'Supino'))],
        rest: [
          const RestAdjustment(
            exerciseId: 'sup',
            exerciseName: 'Supino',
            plannedSeconds: 90,
            removedSeconds: 120,
          ),
        ],
      );
      expect(_texts(w), [
        'Supino: descansou 67% menos (você pediu 1 min 30 s)',
      ]);
    });

    test('mexida pequena e superset não aparecem', () {
      final w = _w(
        [
          _e('sup', 'Supino', sets, p: _p('sup', 'Supino')),
          _e(
            'cru',
            'Crucifixo',
            sets,
            p: _p('cru', 'Crucifixo', superset: 'A'),
          ),
        ],
        rest: [
          const RestAdjustment(
            exerciseId: 'sup',
            exerciseName: 'Supino',
            plannedSeconds: 90,
            removedSeconds: 15,
            skips: 1,
            skippedSeconds: 30,
          ),
          const RestAdjustment(
            exerciseId: 'cru',
            exerciseName: 'Crucifixo',
            plannedSeconds: 90,
            skips: 3,
          ),
        ],
      );
      expect(_texts(w), isEmpty);
    });
  });

  test('treino pronto do catálogo não é comparado', () {
    final w = Workout(
      id: 'w',
      userId: 'u',
      date: DateTime(2026, 12, 20),
      source: WorkoutSource(
        planId: '${templatePlanPrefix}abc',
        planTitle: 'Iniciante',
        subWorkoutLabel: 'A',
      ),
      exercises: [
        _e('cru', 'Crucifixo', [_s(12, 14)], p: _p('cru', 'Crucifixo')),
      ],
    );
    final d = workoutDeviations(w);
    expect(d.hasPrescription, isFalse);
    expect(d.isEmpty, isTrue);
  });
}
