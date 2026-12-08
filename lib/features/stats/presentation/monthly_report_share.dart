import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/features/stats/logic/monthly_report_pdf.dart';
import 'package:newfitness/features/stats/logic/period_stats.dart';
import 'package:newfitness/shared/models/workout.dart';

/// Monta o PDF do mês e abre o "Compartilhar" do celular.
Future<void> shareMonthlyReport(
  BuildContext context, {
  required String studentName,
  required List<Workout> history,
  required Period period,
  int weeklyGoal = 1,
  GoalForWeek? goalForWeek,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Gerando o relatório em PDF...')),
  );
  try {
    final stats = PeriodStats.from(
      history,
      period,
      weeklyGoal: weeklyGoal,
      goalForWeek: goalForWeek,
    );
    final bytes = await buildMonthlyReportPdf(
      studentName: studentName,
      history: history,
      stats: stats,
      generatedAt: DateTime.now(),
    );
    final name = monthlyReportFileName(period.start);
    messenger.hideCurrentSnackBar();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
        subject: 'Relatório de ${monthLabel(period.start)}',
      ),
    );
  } catch (_) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(content: Text('Não foi possível gerar o relatório.')),
    );
  }
}
