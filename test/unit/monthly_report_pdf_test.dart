import 'package:flutter_test/flutter_test.dart';
import 'package:newfitness/features/stats/logic/monthly_report_pdf.dart';
import 'package:newfitness/features/stats/logic/period_stats.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';

Workout _w(String id, DateTime d, String name, double kg) => Workout(
  id: id,
  userId: 'u',
  date: d,
  name: name,
  durationSeconds: 3600,
  exercises: [
    LoggedExercise(
      exerciseId: 'supino',
      exerciseName: 'Supino reto',
      sets: [WorkoutSet(reps: 10, weightKg: kg)],
    ),
  ],
);

void main() {
  final dec = Period.containing(PeriodKind.month, DateTime(2026, 12, 8));
  final history = [
    _w('3', DateTime(2026, 12, 7), 'Peito', 60),
    _w('2', DateTime(2026, 12, 2), '', 50),
    _w('1', DateTime(2026, 11, 28), 'Costas', 40),
  ];

  test('nome do mês e do arquivo', () {
    expect(monthLabel(DateTime(2026, 3)), 'março de 2026');
    expect(
      monthlyReportFileName(DateTime(2026, 3)),
      'relatorio-marco-2026.pdf',
    );
    expect(
      monthlyReportFileName(DateTime(2026, 12)),
      'relatorio-dezembro-2026.pdf',
    );
  });

  test('tira emojis para a fonte do PDF', () {
    expect(pdfSafe('Peito 💪  e ombro'), 'Peito e ombro');
    expect(pdfSafe('Ação – março'), 'Ação – março');
  });

  test('linhas só do mês, da mais antiga para a mais nova', () {
    final rows = monthlyReportRows(history, dec);
    expect(rows.length, 2);
    expect(rows.first, ['02/12', 'Treino', '1 h 00 min', '500 kg']);
    expect(rows.last[1], 'Peito');
  });

  test('gera um PDF válido (com e sem treinos)', () async {
    for (final h in [history, <Workout>[]]) {
      final bytes = await buildMonthlyReportPdf(
        studentName: 'Ana Souza',
        history: h,
        stats: PeriodStats.from(h, dec),
        generatedAt: DateTime(2026, 12, 8),
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    }
  });
}
