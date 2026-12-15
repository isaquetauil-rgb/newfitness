import 'package:newfitness/features/workout/logic/prescription_format.dart';
import 'package:newfitness/shared/models/plan_exercise_order.dart';
import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/utils/weekdays.dart';

/// Ficha completa em texto, pronta para o WhatsApp (*negrito*), com a ordem
/// e as séries que o aluno está usando.
String planShareText(
  TrainingPlan plan, {
  String? studentName,
  PlanSetAdjustments adjustments = PlanSetAdjustments.empty,
  PlanExerciseOrder order = PlanExerciseOrder.empty,
}) {
  final name = studentName?.trim() ?? '';
  final instructions = plan.instructions?.trim() ?? '';
  final out = StringBuffer('🏋️ *NEWFITNESS – Ficha de treino*\n');
  if (name.isNotEmpty) out.writeln('Aluno: $name');
  out.writeln('Plano: ${plan.title}');
  if (instructions.isNotEmpty) out.write('\n$instructions\n');
  for (final w in plan.workouts) {
    // O dia só entra se o nome do treino ainda não diz.
    final showDays = w.days.isNotEmpty && weekdaysFromLabel(w.label).isEmpty;
    out.write(
      '\n*${w.label}*${showDays ? ' (${weekdaysText(w.days)})' : ''}\n',
    );
    final exercises = order.apply(
      plan.id,
      w.label,
      w.exercises,
      (e) => e.exerciseId,
    );
    for (final (i, e) in exercises.indexed) {
      final sets = e.targetSets <= 0
          ? e.targetSets
          : adjustments.setsFor(plan.id, w.label, e);
      out.writeln(
        '${i + 1}. ${prescriptionSummaryLine(e.copyWith(targetSets: sets))}',
      );
      final notes = e.notes?.trim() ?? '';
      if (notes.isNotEmpty) out.writeln('   _${notes}_');
    }
  }
  out.write('\n💪 Bom treino!');
  return out.toString();
}
