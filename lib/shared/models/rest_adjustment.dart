/// O que o aluno fez com o descanso de um exercício durante um treino:
/// quanto aumentou, quanto diminuiu e quantas vezes pulou. Vai junto com o
/// treino salvo (`workouts/{id}.restAdjustments`), para o personal ver.
class RestAdjustment {
  const RestAdjustment({
    required this.exerciseId,
    required this.exerciseName,
    required this.plannedSeconds,
    this.addedSeconds = 0,
    this.removedSeconds = 0,
    this.skips = 0,
    this.skippedSeconds = 0,
  });

  final String exerciseId;
  final String exerciseName;

  /// Descanso previsto (do plano, ou 60 s).
  final int plannedSeconds;

  /// Total acrescentado / tirado com +15 s e -15 s, somando os descansos.
  final int addedSeconds;
  final int removedSeconds;

  /// Quantas vezes tocou em Pular, e quantos segundos faltavam no total.
  final int skips;
  final int skippedSeconds;

  static RestAdjustment? fromMap(Object? raw) {
    if (raw is! Map) return null;
    int n(String key) => (raw[key] as num?)?.toInt() ?? 0;
    return RestAdjustment(
      exerciseId: raw['exerciseId'] as String? ?? '',
      exerciseName: raw['exerciseName'] as String? ?? '',
      plannedSeconds: n('plannedSeconds'),
      addedSeconds: n('addedSeconds'),
      removedSeconds: n('removedSeconds'),
      skips: n('skips'),
      skippedSeconds: n('skippedSeconds'),
    );
  }

  Map<String, dynamic> toMap() => {
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'plannedSeconds': plannedSeconds,
    'addedSeconds': addedSeconds,
    'removedSeconds': removedSeconds,
    'skips': skips,
    'skippedSeconds': skippedSeconds,
  };

  /// Soma mais um descanso: [delta] segundos ajustados e, se pulou, quantos
  /// faltavam.
  RestAdjustment plus({required int delta, int? skippedWith}) => RestAdjustment(
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    plannedSeconds: plannedSeconds,
    addedSeconds: addedSeconds + (delta > 0 ? delta : 0),
    removedSeconds: removedSeconds + (delta < 0 ? -delta : 0),
    skips: skips + (skippedWith == null ? 0 : 1),
    skippedSeconds: skippedSeconds + (skippedWith ?? 0),
  );

  /// "+30 s · −15 s · pulou 2x (faltavam 40 s)".
  String describe() => [
    if (addedSeconds > 0) '+${_time(addedSeconds)}',
    if (removedSeconds > 0) '−${_time(removedSeconds)}',
    if (skips > 0) 'pulou ${skips}x (faltavam ${_time(skippedSeconds)})',
  ].join(' · ');

  static String _time(int s) => s < 60
      ? '$s s'
      : s % 60 == 0
      ? '${s ~/ 60} min'
      : '${s ~/ 60} min ${s % 60} s';
}
