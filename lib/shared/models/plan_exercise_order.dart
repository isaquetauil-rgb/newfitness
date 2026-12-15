/// Ordem dos exercícios que o aluno escolheu, por plano → treino (A, B...).
///
/// Fica no perfil do aluno (`users/{uid}.planExerciseOrder`), que o próprio
/// aluno pode gravar — o plano continua com a ordem do personal, e apagar o
/// ajuste é o "Voltar à ordem do professor".
class PlanExerciseOrder {
  const PlanExerciseOrder([this._data = const {}]);

  static const empty = PlanExerciseOrder();

  /// Nome do campo no perfil.
  static const field = 'planExerciseOrder';

  final Map<String, Map<String, List<String>>> _data;

  factory PlanExerciseOrder.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    return PlanExerciseOrder({
      for (final plan in raw.entries)
        if (plan.value is Map)
          '${plan.key}': {
            for (final w in (plan.value as Map).entries)
              if (w.value is List)
                '${w.key}': [
                  for (final id in w.value as List)
                    if (id is String) id,
                ],
          },
    });
  }

  /// Ids na ordem do aluno, ou `null` (vale a ordem do professor).
  List<String>? of(String planId, String workoutLabel) =>
      _data[planId]?[workoutLabel];

  /// [items] na ordem do aluno (ou como vieram, sem ajuste).
  List<T> apply<T>(
    String planId,
    String workoutLabel,
    List<T> items,
    String Function(T) idOf,
  ) {
    final order = of(planId, workoutLabel);
    return order == null ? items : applyExerciseOrder(items, order, idOf);
  }

  /// Cópia com a ordem [ids]; `null` apaga (volta à do professor).
  PlanExerciseOrder withOrder(
    String planId,
    String workoutLabel,
    List<String>? ids,
  ) {
    final data = {
      for (final p in _data.entries) p.key: {...p.value},
    };
    if (ids == null) {
      data[planId]?.remove(workoutLabel);
    } else {
      data.putIfAbsent(planId, () => {})[workoutLabel] = [...ids];
    }
    return PlanExerciseOrder(data);
  }
}

/// Põe [items] na ordem de [order]. Id que não existe mais é ignorado; item
/// novo (que o professor incluiu depois) entra logo depois do exercício que
/// vem antes dele no plano. Exercício repetido usa uma posição por vez.
List<T> applyExerciseOrder<T>(
  List<T> items,
  List<String> order,
  String Function(T) idOf,
) {
  final left = [for (var i = 0; i < items.length; i++) i];
  final result = <int>[];
  for (final id in order) {
    final at = left.indexWhere((i) => idOf(items[i]) == id);
    if (at >= 0) result.add(left.removeAt(at));
  }
  for (final i in left) {
    result.insert(i == 0 ? 0 : result.indexOf(i - 1) + 1, i);
  }
  return [for (final i in result) items[i]];
}
