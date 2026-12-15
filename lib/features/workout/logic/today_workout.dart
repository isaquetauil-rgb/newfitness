import 'package:newfitness/shared/models/training_plan.dart';

/// Treinos dos [plans] marcados para o dia da semana de [date], como
/// (plano, posição do treino no plano). Treino sem exercício fica de fora.
List<(TrainingPlan, int)> workoutsOfDay(
  List<TrainingPlan> plans,
  DateTime date,
) => [
  for (final plan in plans)
    for (final (i, w) in plan.workouts.indexed)
      if (w.exercises.isNotEmpty && w.days.contains(date.weekday)) (plan, i),
];
