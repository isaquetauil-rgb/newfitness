import 'package:newfitness/shared/models/plan_template.dart';
import 'package:newfitness/shared/models/training_plan.dart';

/// Um plano novo (id vazio = documento novo) por aluno, copiado do
/// [template]. Alunos repetidos ou vazios são ignorados.
List<TrainingPlan> plansFromTemplate(
  PlanTemplate template,
  Iterable<String> studentUids, {
  required String instructorUid,
  required DateTime now,
}) {
  final seen = <String>{};
  return [
    for (final uid in studentUids)
      if (uid.trim().isNotEmpty && seen.add(uid))
        TrainingPlan(
          id: '',
          studentUid: uid,
          instructorUid: instructorUid,
          title: template.title,
          instructions: template.instructions,
          workouts: template.workouts,
          createdAt: now,
        ),
  ];
}

/// "Plano enviado para 3 alunos" / "... para Ana" / com falhas.
String bulkPlanMessage({
  required int sent,
  required int failed,
  String? singleName,
}) {
  final who = sent == 1 && singleName != null && singleName.isNotEmpty
      ? singleName
      : '$sent ${sent == 1 ? 'aluno' : 'alunos'}';
  if (sent == 0) return 'Não foi possível enviar o plano.';
  final base = 'Plano enviado para $who.';
  return failed == 0
      ? base
      : '$base $failed não ${failed == 1 ? 'foi enviado' : 'foram enviados'} — tente de novo.';
}
