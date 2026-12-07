/// Lembrete "volta a treinar": se o aluno passar [comeBackAfterDays] dias
/// sem treinar, o celular avisa às 18h — lembrando a sequência de semanas,
/// quando houver. Cada treino terminado empurra o aviso para frente.
/// Lógica pura: sem Flutter e sem plugin.
library;

/// Dias sem treinar até o aviso.
const int comeBackAfterDays = 3;

/// Hora do aviso (relógio do aparelho).
const int comeBackHour = 18;

class ComeBackNudge {
  const ComeBackNudge({
    required this.at,
    required this.title,
    required this.body,
  });

  final DateTime at;
  final String title;
  final String body;
}

/// O aviso para quem treinou por último em [lastWorkout]. `null` se o
/// horário já passou (não avisa atrasado).
ComeBackNudge? comeBackNudge({
  required DateTime lastWorkout,
  required int weekStreak,
  required DateTime now,
}) {
  final day = DateTime(
    lastWorkout.year,
    lastWorkout.month,
    lastWorkout.day + comeBackAfterDays,
    comeBackHour,
  );
  if (!day.isAfter(now)) return null;
  if (weekStreak >= 2) {
    return ComeBackNudge(
      at: day,
      title: '🔥 Sua sequência de $weekStreak semanas está em jogo',
      body:
          'Faz $comeBackAfterDays dias sem treinar. '
          'Um treino hoje mantém tudo de pé!',
    );
  }
  return ComeBackNudge(
    at: day,
    title: '💪 Bora voltar?',
    body:
        'Faz $comeBackAfterDays dias que você não treina. '
        'Um treino curto já conta!',
  );
}
