import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/training_plan.dart';

/// Um exercício em que o aluno está fazendo mais (ou menos) séries do que o
/// plano pede.
class StudentSetChange {
  const StudentSetChange({
    required this.plan,
    required this.workoutLabel,
    required this.exercise,
    required this.sets,
  });

  final TrainingPlan plan;
  final String workoutLabel;
  final PlanExercise exercise;

  /// Séries que o aluno está fazendo.
  final int sets;

  int get difference => sets - exercise.targetSets;
}

/// Mudanças de séries ainda valendo nos [plans]. Exercício "em aberto" fica
/// de fora: ali quem escolhe as séries é o aluno mesmo.
List<StudentSetChange> studentSetChanges(
  List<TrainingPlan> plans,
  PlanSetAdjustments adjustments,
) => [
  for (final plan in plans)
    for (final w in plan.workouts)
      for (final e in w.exercises)
        if (adjustments.setsFor(plan.id, w.label, e) case final sets
            when e.targetSets > 0 && sets != e.targetSets)
          StudentSetChange(
            plan: plan,
            workoutLabel: w.label,
            exercise: e,
            sets: sets,
          ),
];

/// O plano com a mudança aceita: só a quantidade de séries daquele exercício
/// muda; o resto (ordem, carga, descanso...) fica igual.
TrainingPlan acceptSetChange(StudentSetChange change) {
  final plan = change.plan;
  return TrainingPlan(
    id: plan.id,
    studentUid: plan.studentUid,
    instructorUid: plan.instructorUid,
    title: plan.title,
    instructions: plan.instructions,
    createdAt: plan.createdAt,
    workouts: [
      for (final w in plan.workouts)
        w.label != change.workoutLabel
            ? w
            : w.copyWith(
                exercises: [
                  for (final e in w.exercises)
                    e.exerciseId == change.exercise.exerciseId &&
                            e.targetSets == change.exercise.targetSets
                        ? e.copyWith(targetSets: change.sets)
                        : e,
                ],
              ),
    ],
  );
}
