import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:newfitness/features/progress/logic/volume_series.dart';
import 'package:newfitness/features/progress/presentation/volume_by_workout_chart.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

Workout _w(String label, int day, double kg, {bool plan = true}) => Workout(
  id: '$label$day',
  userId: 'u1',
  date: DateTime(2026, 11, day),
  name: plan ? 'Treino Matheus · $label' : label,
  source: plan
      ? WorkoutSource(
          planId: 'p1',
          planTitle: 'Treino Matheus',
          subWorkoutLabel: label,
        )
      : null,
  exercises: [
    LoggedExercise(
      exerciseId: 'a',
      exerciseName: 'A',
      sets: [WorkoutSet(reps: 10, weightKg: kg / 10, completed: true)],
    ),
  ],
);

void main() {
  final semana = [
    _w('Segunda - Costas e bíceps', 23, 5124),
    _w('Sábado - Quadríceps e panturrilha', 28, 5040),
    _w('Segunda - Costas e bíceps', 30, 6054),
    _w('Sexta - Ombros', 27, 2085),
    _w('Sexta - Ombros', 34, 2162),
    _w('Sábado - Quadríceps e panturrilha', 35, 8190),
  ];

  test('uma linha por treino, na ordem em que apareceu', () {
    final series = volumeSeriesByWorkout(semana);
    expect(series.map((s) => s.label), ['Segunda', 'Sexta', 'Sábado']);
    expect(series.last.fullName, 'Sábado - Quadríceps e panturrilha');
    expect(series.last.points.map((p) => p.volumeKg), [5040, 8190]);
  });

  test('mudança da última vez para a anterior', () {
    final s = volumeSeriesByWorkout(semana);
    expect((s[0].lastChange! * 100).round(), 18);
    expect((s[1].lastChange! * 100).round(), 4);
    expect((s[2].lastChange! * 100).round(), 63);
    expect(
      volumeSeriesByWorkout([_w('Terça', 24, 4833)]).single.lastChange,
      isNull,
    );
  });

  test('treino livre agrupa pelo nome; nomes curtos repetidos usam o '
      'nome todo', () {
    final s = volumeSeriesByWorkout([
      _w('Treino', 1, 1000, plan: false),
      _w('Treino', 2, 1200, plan: false),
      _w('Treino A - Peito', 3, 3000),
      _w('Treino A - Costas', 4, 3000),
    ]);
    expect(s.map((e) => e.label), [
      'Treino',
      'Treino A - Peito',
      'Treino A - Costas',
    ]);
    expect(s.first.points.length, 2);
  });

  testWidgets('legenda mostra % e liga/desliga as linhas', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VolumeByWorkoutChart(workouts: semana),
          ),
        ),
      ),
    );
    expect(find.text('Segunda  ▲ 18%', findRichText: true), findsOneWidget);
    expect(find.text('Sábado  ▲ 63%', findRichText: true), findsOneWidget);

    FilterChip chip(String key) => tester.widget<FilterChip>(
      find.descendant(
        of: find.byKey(ValueKey('volume-series-$key')),
        matching: find.byType(FilterChip),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('volume-series-Sexta - Ombros')),
    );
    await tester.pump();
    expect(chip('Sexta - Ombros').selected, isFalse);
    await tester.tap(
      find.byKey(const ValueKey('volume-series-Sexta - Ombros')),
    );
    await tester.pump();
    expect(chip('Sexta - Ombros').selected, isTrue);
    expect(tester.takeException(), isNull);
  });
}
