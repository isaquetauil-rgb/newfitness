import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/professional/logic/student_news.dart';
import 'package:newfitness/features/professional/presentation/professional_dashboard_widgets.dart';
import 'package:newfitness/features/progress/presentation/workout_details.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

PlanExercise _p(String id, String name, {String kg = ''}) => PlanExercise(
  exerciseId: id,
  exerciseName: name,
  targetSets: 3,
  targetReps: '8-12',
  targetWeightsKg: kg,
);

WorkoutSet _s(int reps, double kg) =>
    WorkoutSet(reps: reps, weightKg: kg, completed: true);

Workout _changed(DateTime date) => Workout(
  id: 'w1',
  userId: 'u',
  date: date,
  name: 'Treino A',
  exercises: [
    LoggedExercise(
      exerciseId: 'sup',
      exerciseName: 'Supino reto',
      sets: [_s(10, 32), _s(10, 32), _s(10, 32)],
      prescription: _p('sup', 'Supino reto', kg: '40'),
    ),
    LoggedExercise(
      exerciseId: 'pra',
      exerciseName: 'Prancha',
      sets: [],
      prescription: _p('pra', 'Prancha'),
    ),
  ],
);

Workout _same() => Workout(
  id: 'w2',
  userId: 'u',
  date: DateTime(2026, 12, 20),
  exercises: [
    LoggedExercise(
      exerciseId: 'sup',
      exerciseName: 'Supino reto',
      sets: [_s(10, 40), _s(10, 40), _s(10, 40)],
      prescription: _p('sup', 'Supino reto', kg: '40'),
    ),
  ],
);

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('personal vê o cartão com o que mudou', (tester) async {
    await tester.pumpWidget(
      _app(
        WorkoutDetails(
          workout: _changed(DateTime(2026, 12, 20)),
          showDeviations: true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('deviations-card')), findsOneWidget);
    expect(find.text('O que o aluno mudou no treino'), findsOneWidget);
    expect(find.text('• Prancha: pulou'), findsOneWidget);
    expect(
      find.text('• Supino reto: 32 kg (você passou 40 kg)'),
      findsOneWidget,
    );
  });

  testWidgets('seguiu tudo: "Fez tudo como você passou"', (tester) async {
    await tester.pumpWidget(
      _app(WorkoutDetails(workout: _same(), showDeviations: true)),
    );
    expect(find.byKey(const ValueKey('deviations-card')), findsNothing);
    expect(find.text('Fez tudo como você passou'), findsOneWidget);
  });

  testWidgets('aluno não vê o cartão', (tester) async {
    await tester.pumpWidget(
      _app(WorkoutDetails(workout: _changed(DateTime(2026, 12, 20)))),
    );
    expect(find.byKey(const ValueKey('deviations-card')), findsNothing);
    expect(find.text('O que o aluno mudou no treino'), findsNothing);
  });

  testWidgets('painel avisa quando o aluno parou antes', (tester) async {
    final now = DateTime(2026, 12, 20, 20);
    final news = recentStudentNews(
      workoutsByStudent: {
        'ana': [_changed(now.subtract(const Duration(hours: 2)))],
      },
      names: {'ana': 'Ana Souza'},
      now: now,
    );
    expect(news.single.changeNotice, 'Fez 50% do treino (3 de 6 séries)');
    await tester.pumpWidget(
      _app(StudentNewsPanel(news: news, now: now, onOpen: (_) {})),
    );
    expect(find.byKey(const ValueKey('change-notice-w1')), findsOneWidget);
    expect(find.text('Fez 50% do treino (3 de 6 séries)'), findsOneWidget);
  });
}
