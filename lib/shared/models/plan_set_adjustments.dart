import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/workout.dart';

/// Quantas séries o aluno decidiu fazer num exercício do plano, no lugar do
/// que o personal prescreveu.
///
/// [base] é a prescrição do plano quando o ajuste foi salvo: se o personal
/// mudar a prescrição depois, o ajuste deixa de valer e vale o plano.
class SetAdjustment {
  const SetAdjustment({required this.base, required this.sets});

  final int base;
  final int sets;

  static SetAdjustment? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final base = raw['base'];
    final sets = raw['sets'];
    if (base is! num || sets is! num) return null;
    if (sets < 1 || sets > 20) return null;
    return SetAdjustment(base: base.toInt(), sets: sets.toInt());
  }

  Map<String, int> toMap() => {'base': base, 'sets': sets};

  @override
  bool operator ==(Object other) =>
      other is SetAdjustment && other.base == base && other.sets == sets;

  @override
  int get hashCode => Object.hash(base, sets);
}

/// Mudança na quantidade de séries de um exercício, vista no fim do treino.
class SetCountChange {
  const SetCountChange({
    required this.exerciseId,
    required this.exerciseName,
    required this.planned,
    required this.before,
    required this.after,
  });

  /// Exercício da PRESCRIÇÃO (o original, mesmo se o aluno trocou).
  final String exerciseId;
  final String exerciseName;

  /// Séries da prescrição do plano.
  final int planned;

  /// Séries com que o treino começou (a prescrição ou o ajuste salvo).
  final int before;

  /// Séries de trabalho no fim do treino.
  final int after;

  /// Voltou ao que o plano pede: o ajuste salvo é apagado.
  bool get backToPlan => after == planned;
}

/// Ajustes de séries do aluno, por plano → treino (A, B...) → exercício.
///
/// Fica no perfil do aluno (`users/{uid}.planSetAdjustments`), que o
/// próprio aluno pode gravar — o plano em si continua sendo do personal.
class PlanSetAdjustments {
  const PlanSetAdjustments([this._data = const {}]);

  static const empty = PlanSetAdjustments();

  /// Nome do campo no perfil.
  static const field = 'planSetAdjustments';

  final Map<String, Map<String, Map<String, SetAdjustment>>> _data;

  bool get isEmpty => _data.isEmpty;

  factory PlanSetAdjustments.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    final data = <String, Map<String, Map<String, SetAdjustment>>>{};
    for (final plan in raw.entries) {
      if (plan.value is! Map) continue;
      final workouts = <String, Map<String, SetAdjustment>>{};
      for (final workout in (plan.value as Map).entries) {
        if (workout.value is! Map) continue;
        final exercises = <String, SetAdjustment>{
          for (final e in (workout.value as Map).entries)
            '${e.key}': ?SetAdjustment.fromMap(e.value),
        };
        if (exercises.isNotEmpty) workouts['${workout.key}'] = exercises;
      }
      if (workouts.isNotEmpty) data['${plan.key}'] = workouts;
    }
    return PlanSetAdjustments(data);
  }

  /// Ajuste salvo para o exercício, ou `null`.
  SetAdjustment? of(String planId, String workoutLabel, String exerciseId) =>
      _data[planId]?[workoutLabel]?[exerciseId];

  /// Séries para começar o exercício: o ajuste do aluno, se a prescrição
  /// ainda é a mesma de quando ele ajustou; senão, a do plano.
  int setsFor(String planId, String workoutLabel, PlanExercise exercise) {
    final adj = of(planId, workoutLabel, exercise.exerciseId);
    if (adj != null && adj.base == exercise.targetSets) return adj.sets;
    return exercise.targetSets;
  }

  /// Cópia com as [changes] aplicadas (as que voltam ao plano saem).
  PlanSetAdjustments withChanges(
    String planId,
    String workoutLabel,
    List<SetCountChange> changes,
  ) {
    final data = {
      for (final p in _data.entries)
        p.key: {
          for (final w in p.value.entries) w.key: {...w.value},
        },
    };
    final exercises = data
        .putIfAbsent(planId, () => {})
        .putIfAbsent(workoutLabel, () => {});
    for (final c in changes) {
      if (c.backToPlan) {
        exercises.remove(c.exerciseId);
      } else {
        exercises[c.exerciseId] = SetAdjustment(base: c.planned, sets: c.after);
      }
    }
    if (exercises.isEmpty) data[planId]!.remove(workoutLabel);
    if (data[planId]!.isEmpty) data.remove(planId);
    return PlanSetAdjustments(data);
  }

  @override
  bool operator ==(Object other) {
    if (other is! PlanSetAdjustments) return false;
    if (other._data.length != _data.length) return false;
    for (final p in _data.entries) {
      final op = other._data[p.key];
      if (op == null || op.length != p.value.length) return false;
      for (final w in p.value.entries) {
        final ow = op[w.key];
        if (ow == null || ow.length != w.value.length) return false;
        for (final e in w.value.entries) {
          if (ow[e.key] != e.value) return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => _data.length;
}

/// Séries de trabalho (sem aquecimento) do exercício.
int workSetCount(LoggedExercise exercise) =>
    exercise.sets.where((s) => !s.isWarmup).length;

/// Exercícios do treino de plano em que o aluno acrescentou ou tirou séries
/// em relação ao que começou ([adjustments] = os ajustes já salvos).
///
/// Ficam de fora: treino livre, exercícios que o aluno acrescentou na mão,
/// exercícios sem nenhuma série e exercícios repetidos no mesmo treino
/// (não dá para saber a qual deles o ajuste se refere).
List<SetCountChange> setCountChanges(
  Workout workout,
  PlanSetAdjustments adjustments,
) {
  final source = workout.source;
  if (source == null || source.planId.isEmpty) return const [];
  final counts = <String, int>{};
  for (final e in workout.exercises) {
    final id = e.prescription?.exerciseId;
    if (id != null) counts[id] = (counts[id] ?? 0) + 1;
  }
  final changes = <SetCountChange>[];
  for (final e in workout.exercises) {
    final p = e.prescription;
    if (p == null || counts[p.exerciseId] != 1) continue;
    final after = workSetCount(e);
    if (after < 1 || after > 20) continue;
    final before = adjustments.setsFor(
      source.planId,
      source.subWorkoutLabel,
      p,
    );
    if (after == before) continue;
    changes.add(
      SetCountChange(
        exerciseId: p.exerciseId,
        exerciseName: e.exerciseName,
        planned: p.targetSets,
        before: before,
        after: after,
      ),
    );
  }
  return changes;
}
