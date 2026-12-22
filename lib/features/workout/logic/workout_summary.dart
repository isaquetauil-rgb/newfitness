import '../../../shared/models/workout.dart';
import '../../progress/logic/volume_series.dart';

/// Comparação do treino que acabou com a última vez que o aluno fez o
/// MESMO treino (mesma "Segunda", "Treino A"...).
class LastTimeComparison {
  const LastTimeComparison({
    required this.previousKg,
    required this.currentKg,
    required this.previousDate,
  });

  final double previousKg;
  final double currentKg;
  final DateTime previousDate;

  /// Variação em % (arredondada). 0 quando a última vez não teve peso.
  int get percent => previousKg <= 0
      ? 0
      : (((currentKg - previousKg) / previousKg) * 100).round();
}

/// A última vez (antes de [saved]) que o aluno fez o mesmo treino, com
/// peso movido. `null` se é a primeira vez.
LastTimeComparison? compareWithLastTime(Workout saved, List<Workout> history) {
  final key = workoutSeriesKey(saved);
  Workout? previous;
  for (final w in history) {
    if (w.id == saved.id) continue;
    if (!w.date.isBefore(saved.date)) continue;
    if (w.totalVolume <= 0) continue;
    if (workoutSeriesKey(w) != key) continue;
    if (previous == null || w.date.isAfter(previous.date)) previous = w;
  }
  if (previous == null) return null;
  return LastTimeComparison(
    previousKg: previous.totalVolume,
    currentKg: saved.totalVolume,
    previousDate: previous.date,
  );
}

/// Frase curta para o resumo, em português simples.
String lastTimeMessage(LastTimeComparison? c) {
  if (c == null) {
    return 'Primeira vez com este treino: agora você tem uma marca para bater!';
  }
  final p = c.percent;
  if (p >= 1) return 'Você moveu $p% a mais que na última vez. Evoluindo! 📈';
  // Queda grande quase sempre é treino mais curto (menos séries), não
  // fraqueza: "um pouco menos (80%)" soava errado e desanimava.
  if (p <= -30) {
    return 'Hoje foi mais curto que da última vez. Tudo bem: '
        'constância vale mais que um dia.';
  }
  if (p <= -1) {
    return 'Um pouco menos que da última vez (${-p}%). Tudo bem: '
        'constância vale mais que um dia.';
  }
  return 'Igual à última vez. Na próxima, tenta subir um pouquinho!';
}

/// Quantos treinos o aluno já fez na semana (segunda a domingo) de [saved],
/// contando ele.
int workoutsThisWeek(Workout saved, List<Workout> history) {
  final d = saved.date;
  final monday = DateTime(d.year, d.month, d.day - (d.weekday - 1));
  final next = monday.add(const Duration(days: 7));
  return [
    ...history.where((w) => w.id != saved.id),
    saved,
  ].where((w) => !w.date.isBefore(monday) && w.date.isBefore(next)).length;
}

/// "52 min", "1 h 05 min". Zero/negativo vira `null` (não mostra).
String? formatWorkoutDuration(int seconds) {
  if (seconds <= 0) return null;
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '$h h ${m.toString().padLeft(2, '0')} min';
}
