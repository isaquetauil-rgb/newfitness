/// "O que o aluno mudou no treino": compara o que o personal prescreveu
/// (`LoggedExercise.prescription`, cópia congelada ao iniciar pelo plano)
/// com o que o aluno fez. Só para a tela do personal.
/// Lógica pura: sem Flutter e sem Firebase.
library;

import '../../../shared/models/logged_exercise.dart';
import '../../../shared/models/workout.dart';
import '../../../shared/models/workout_set.dart';
import '../../../shared/models/workout_templates.dart';
import '../../../shared/utils/format.dart';

/// Carga média 10% ou mais longe da prescrita vira desvio.
const double kWeightDeviationRatio = 0.10;

/// Menos de 70% das séries prescritas feitas: "treino encerrado antes".
const double kEndedEarlyRatio = 0.70;

/// Pulou o descanso 2 vezes ou mais no mesmo exercício.
const int kRestSkipsLimit = 2;

/// Cortou 40% ou mais do descanso previsto (estimativa, somando os
/// descansos do exercício).
const double kRestCutRatio = 0.40;

enum DeviationKind {
  endedEarly,
  skipped,
  replaced,
  fewerSets,
  moreSets,
  weight,
  reps,
  restSkipped,
  restCut,
}

class Deviation {
  const Deviation(this.kind, this.exerciseName, this.text);

  final DeviationKind kind;

  /// Exercício do plano (o original, numa troca). Vazio em [endedEarly].
  final String exerciseName;

  /// Linha pronta, na voz do personal.
  final String text;

  /// Pulou, trocou ou encerrou antes: entra no aviso do painel.
  bool get isStrong =>
      kind == DeviationKind.skipped ||
      kind == DeviationKind.replaced ||
      kind == DeviationKind.endedEarly;
}

class WorkoutDeviations {
  const WorkoutDeviations({
    required this.items,
    required this.hasPrescription,
    this.percentDone,
    this.doneSets = 0,
    this.plannedSets = 0,
  });

  final List<Deviation> items;

  /// Algum exercício veio do plano? Sem isso (treino livre, antigo) não há
  /// o que comparar e o cartão não aparece.
  final bool hasPrescription;

  /// % das séries prescritas que foram feitas; `null` sem séries definidas.
  final int? percentDone;

  /// Séries feitas e prescritas (só as com número definido).
  final int doneSets;
  final int plannedSets;

  bool get isEmpty => items.isEmpty;

  bool get hasStrong => items.any((d) => d.isStrong);

  /// Quantos exercícios diferentes tiveram alguma mudança.
  int get changedExercises => {
    for (final d in items)
      if (d.kind != DeviationKind.endedEarly) d.exerciseName,
  }.length;

  /// Aviso curto do painel; `null` quando não há nada forte.
  String? get panelText {
    if (!hasStrong) return null;
    if (items.any((d) => d.kind == DeviationKind.endedEarly)) {
      return 'Fez $percentDone% do treino ($doneSets de $plannedSets séries)';
    }
    return 'Mudou ${countOf(changedExercises, 'exercício', 'exercícios')}';
  }
}

final _repsRange = RegExp(r'^\s*(\d+)\s*(?:[-–a]\s*(\d+))?\s*$');

/// "8-12" → (8, 12); "10" → (10, 10); texto livre ou tempo → `null`.
(int, int)? parseRepsRange(String raw) {
  final m = _repsRange.firstMatch(raw.toLowerCase());
  if (m == null) return null;
  final a = int.parse(m.group(1)!);
  final b = m.group(2) == null ? a : int.parse(m.group(2)!);
  if (a <= 0 || b <= 0) return null;
  return a <= b ? (a, b) : (b, a);
}

/// "40/50/60 kg" → [40, 50, 60]; "22,5" → [22.5]; "corporal" → [].
List<double> parseWeights(String raw) {
  final out = <double>[];
  for (final part in raw.toLowerCase().replaceAll('kg', '').split('/')) {
    final v = double.tryParse(part.trim().replaceAll(',', '.'));
    if (v != null && v > 0) out.add(v);
  }
  return out;
}

int _workSets(LoggedExercise e) => e.sets.where((s) => !s.isWarmup).length;

/// Séries normais com repetições (sem aquecimento, drop, falha nem tempo).
List<WorkoutSet> _normalSets(LoggedExercise e) => [
  for (final s in e.sets)
    if (s.type == SetType.normal && !s.isTimed) s,
];

/// O treino veio de um treino pronto do catálogo (não do personal)?
bool isTemplateWorkout(Workout workout) =>
    workout.source?.planId.startsWith(templatePlanPrefix) ?? false;

WorkoutDeviations workoutDeviations(Workout workout) {
  // Treino pronto do catálogo: não foi o personal que passou.
  if (isTemplateWorkout(workout)) {
    return const WorkoutDeviations(items: [], hasPrescription: false);
  }
  final items = <Deviation>[];
  var plannedSets = 0;
  var doneSets = 0;
  var hasPrescription = false;

  for (final e in workout.exercises) {
    final p = e.prescription;
    if (p == null) continue;
    hasPrescription = true;
    final name = p.exerciseName.isEmpty ? e.exerciseName : p.exerciseName;
    final work = _workSets(e);
    if (p.targetSets > 0) {
      plannedSets += p.targetSets;
      doneSets += work < p.targetSets ? work : p.targetSets;
    }

    if (work == 0) {
      items.add(Deviation(DeviationKind.skipped, name, '$name: pulou'));
      continue;
    }

    final replaced = e.replacedExerciseName;
    if (replaced != null || !e.prescriptionMatchesExercise) {
      items.add(
        Deviation(
          DeviationKind.replaced,
          name,
          '$name: trocou por ${e.exerciseName}',
        ),
      );
      continue;
    }

    if (p.targetSets > 0 && work != p.targetSets) {
      final fewer = work < p.targetSets;
      items.add(
        Deviation(
          fewer ? DeviationKind.fewerSets : DeviationKind.moreSets,
          name,
          fewer
              ? '$name: $work de ${p.targetSets} séries'
              : '$name: ${countOf(work, 'série', 'séries')} '
                    '(você passou ${p.targetSets})',
        ),
      );
    }

    final normal = _normalSets(e);

    final weights = parseWeights(p.targetWeightsKg);
    if (weights.isNotEmpty) {
      var done = 0.0;
      var planned = 0.0;
      var n = 0;
      for (var i = 0; i < normal.length; i++) {
        if (normal[i].weightKg <= 0) continue;
        done += normal[i].weightKg;
        planned += weights[i < weights.length ? i : weights.length - 1];
        n++;
      }
      if (n > 0) {
        final avgDone = done / n;
        final avgPlanned = planned / n;
        if ((avgDone - avgPlanned).abs() / avgPlanned >=
            kWeightDeviationRatio) {
          items.add(
            Deviation(
              DeviationKind.weight,
              name,
              '$name: ${formatKg(_half(avgDone))} '
              '(você passou ${formatKg(_half(avgPlanned))})',
            ),
          );
        }
      }
    }

    final range = parseRepsRange(p.targetReps);
    final withReps = [
      for (final s in normal)
        if (s.reps > 0) s.reps,
    ];
    if (range != null && withReps.isNotEmpty) {
      final avg = withReps.reduce((a, b) => a + b) / withReps.length;
      final (min, max) = range;
      if (avg < min || avg > max) {
        final target = min == max ? '$min' : '$min–$max';
        items.add(
          Deviation(
            DeviationKind.reps,
            name,
            '$name: ${avg.round()} repetições em média '
            '(você passou $target)',
          ),
        );
      }
    }

    // Descanso: em bi-set/tri-set o descanso é do grupo, não do exercício.
    if (p.supersetGroup == null) {
      for (final r in workout.restAdjustments) {
        if (r.exerciseId != e.exerciseId) continue;
        final planned = p.restSeconds > 0 ? p.restSeconds : r.plannedSeconds;
        if (planned <= 0) continue;
        if (r.skips >= kRestSkipsLimit) {
          items.add(
            Deviation(
              DeviationKind.restSkipped,
              name,
              '$name: pulou o descanso ${r.skips}x '
              '(você pediu ${formatSeconds(planned)})',
            ),
          );
        } else {
          // Descansos = séries - 1 (depois da última não há descanso).
          final rests = e.sets.length > 1 ? e.sets.length - 1 : 1;
          final total = planned * rests;
          final cut = r.removedSeconds + r.skippedSeconds - r.addedSeconds;
          if (total > 0 && cut / total >= kRestCutRatio) {
            items.add(
              Deviation(
                DeviationKind.restCut,
                name,
                '$name: descansou ${(cut * 100 / total).round()}% menos '
                '(você pediu ${formatSeconds(planned)})',
              ),
            );
          }
        }
        break;
      }
    }
  }

  final percent = plannedSets == 0
      ? null
      : (doneSets * 100 / plannedSets).round();
  if (percent != null && percent < kEndedEarlyRatio * 100) {
    items.insert(
      0,
      Deviation(
        DeviationKind.endedEarly,
        '',
        'Fez $percent% das séries ($doneSets de $plannedSets)',
      ),
    );
  }
  return WorkoutDeviations(
    items: items,
    hasPrescription: hasPrescription,
    percentDone: percent,
    doneSets: doneSets,
    plannedSets: plannedSets,
  );
}

/// Arredonda para 0,5 kg (média de cargas).
double _half(double kg) => (kg * 2).round() / 2;
