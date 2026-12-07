import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/professional/logic/student_news.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

Workout _w(String id, String name, DateTime date, double kg) => Workout(
  id: id,
  userId: 'u',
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
  final now = DateTime(2026, 12, 10, 20);

  test('treinos dos últimos 3 dias, mais novo primeiro, com evolução', () {
    final news = recentStudentNews(
      workoutsByStudent: {
        'ana': [
          _w(
            'a1',
            'Segunda - Peito',
            now.subtract(const Duration(days: 7)),
            1000,
          ),
          _w(
            'a2',
            'Segunda - Peito',
            now.subtract(const Duration(hours: 2)),
            1100,
          ),
        ],
        'bia': [
          _w('b1', 'Treino A', now.subtract(const Duration(days: 1)), 500),
          _w('b0', 'Treino A', now.subtract(const Duration(days: 5)), 500),
        ],
      },
      names: {'ana': 'Ana Souza', 'bia': ''},
      now: now,
    );

    expect(news.map((n) => n.workout.id), ['a2', 'b1']);
    expect(news[0].title, 'Ana terminou Segunda');
    expect(news[0].subtitle(now), 'hoje · 1.100 kg · +10% 📈');
    expect(news[0].isHighlight, isTrue);
    expect(news[1].title, 'Aluno terminou Treino A');
    expect(news[1].subtitle(now), 'ontem · 500 kg · igual à última');
  });

  test('sem treino recente: lista vazia', () {
    final news = recentStudentNews(
      workoutsByStudent: {
        'ana': [
          _w('a1', 'Segunda', now.subtract(const Duration(days: 4)), 1000),
        ],
      },
      names: const {},
      now: now,
    );
    expect(news, isEmpty);
  });
}
