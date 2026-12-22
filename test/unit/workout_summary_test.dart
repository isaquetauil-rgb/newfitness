import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/workout/logic/workout_summary.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

Workout _w(String id, String name, DateTime date, double kg) => Workout(
  id: id,
  userId: 'u1',
  date: date,
  name: name,
  exercises: [
    LoggedExercise(
      exerciseId: 'e1',
      exerciseName: 'Supino',
      sets: [WorkoutSet(reps: 10, weightKg: kg / 10, completed: true)],
    ),
  ],
);

void main() {
  final today = DateTime(2026, 12, 10, 18); // quinta-feira

  group('compareWithLastTime', () {
    test('primeira vez: null e frase de marca para bater', () {
      final saved = _w('n', 'Segunda', today, 1000);
      final c = compareWithLastTime(saved, [_w('a', 'Terça', today, 500)]);
      expect(c, isNull);
      expect(lastTimeMessage(c), contains('Primeira vez'));
    });

    test('pega a última vez do MESMO treino', () {
      final saved = _w('n', 'Segunda', today, 1100);
      final history = [
        _w('a', 'Segunda', today.subtract(const Duration(days: 14)), 500),
        _w('b', 'Segunda', today.subtract(const Duration(days: 7)), 1000),
        _w('c', 'Terça', today.subtract(const Duration(days: 1)), 3000),
        saved,
      ];
      final c = compareWithLastTime(saved, history)!;
      expect(c.previousKg, 1000);
      expect(c.percent, 10);
      expect(lastTimeMessage(c), contains('10% a mais'));
    });

    test('menos peso: frase de incentivo', () {
      final saved = _w('n', 'Segunda', today, 800);
      final c = compareWithLastTime(saved, [
        _w('b', 'Segunda', today.subtract(const Duration(days: 7)), 1000),
      ]);
      expect(lastTimeMessage(c), contains('20%'));
    });

    test('bem menos peso: fala em treino mais curto, sem porcentagem', () {
      final saved = _w('n', 'Segunda', today, 200);
      final c = compareWithLastTime(saved, [
        _w('b', 'Segunda', today.subtract(const Duration(days: 7)), 1000),
      ]);
      expect(lastTimeMessage(c), contains('mais curto'));
      expect(lastTimeMessage(c), isNot(contains('%')));
    });
  });

  test('workoutsThisWeek conta de segunda a domingo', () {
    final saved = _w('n', 'Quinta', today, 100);
    final history = [
      _w('a', 'Segunda', DateTime(2026, 12, 7, 7), 100), // segunda
      _w('b', 'Domingo', DateTime(2026, 12, 6, 7), 100), // semana anterior
      saved,
    ];
    expect(workoutsThisWeek(saved, history), 2);
  });

  test('formatWorkoutDuration', () {
    expect(formatWorkoutDuration(0), isNull);
    expect(formatWorkoutDuration(52 * 60), '52 min');
    expect(formatWorkoutDuration(65 * 60), '1 h 05 min');
  });
}
