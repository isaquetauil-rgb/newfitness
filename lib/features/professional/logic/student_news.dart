/// "Novidades dos alunos" no painel do personal: os treinos que os alunos
/// terminaram nos últimos dias, com a comparação com a última vez.
/// Lógica pura: sem Flutter e sem Firebase.
library;

import '../../../shared/models/workout.dart';
import '../../../shared/utils/format.dart';
import '../../progress/logic/volume_series.dart';
import '../../workout/logic/workout_summary.dart';
import 'student_activity.dart';
import 'workout_deviations.dart';

class StudentNews {
  const StudentNews({
    required this.uid,
    required this.name,
    required this.workout,
    required this.comparison,
    this.changeNotice,
  });

  final String uid;
  final String name;
  final Workout workout;

  /// `null` quando é a primeira vez do aluno com esse treino.
  final LastTimeComparison? comparison;

  /// Aviso do que o aluno mudou do prescrito ("Mudou 2 exercícios", "Fez
  /// 60% do treino"); `null` quando não pulou, não trocou nem parou antes.
  final String? changeNotice;

  /// Evoluiu bem (5% ou mais de peso movido que na última vez)?
  bool get isHighlight => (comparison?.percent ?? 0) >= 5;

  /// "Ana terminou Segunda".
  String get title {
    final label = shortSeriesLabel(workoutSeriesKey(workout));
    final generic = label.isEmpty || label.toLowerCase() == 'treino';
    return '$name terminou ${generic ? 'um treino' : label}';
  }

  /// "hoje · 6.600 kg · +10% 📈".
  String subtitle(DateTime now) {
    final parts = [relativeDayLabel(workout.date, now)];
    final kg = workout.totalVolume;
    if (kg > 0) parts.add(formatKgCompact(kg));
    final c = comparison;
    if (c == null) {
      parts.add('primeira vez');
    } else if (c.percent >= 1) {
      parts.add('+${c.percent}% 📈');
    } else if (c.percent <= -1) {
      parts.add('${c.percent}%');
    } else {
      parts.add('igual à última');
    }
    return parts.join(' · ');
  }
}

/// Treinos dos últimos [days] dias (hoje conta), do mais novo para o mais
/// antigo, no máximo [max].
List<StudentNews> recentStudentNews({
  required Map<String, List<Workout>> workoutsByStudent,
  required Map<String, String> names,
  required DateTime now,
  int days = 3,
  int max = 6,
}) {
  final news = <StudentNews>[];
  workoutsByStudent.forEach((uid, workouts) {
    for (final w in workouts) {
      if (w.date.isAfter(now)) continue;
      if (daysSince(w.date, now) >= days) continue;
      final name = names[uid]?.trim();
      news.add(
        StudentNews(
          uid: uid,
          name: name == null || name.isEmpty ? 'Aluno' : name.split(' ').first,
          workout: w,
          comparison: compareWithLastTime(w, workouts),
          changeNotice: workoutDeviations(w).panelText,
        ),
      );
    }
  });
  news.sort((a, b) => b.workout.date.compareTo(a.workout.date));
  return news.take(max).toList();
}
