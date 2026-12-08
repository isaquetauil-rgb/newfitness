/// Relatório do mês em PDF (aluno ou personal compartilham pelo WhatsApp,
/// e-mail etc.). Sem Flutter de tela: só monta os bytes do PDF.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:newfitness/features/stats/logic/period_stats.dart';
import 'package:newfitness/features/workout/logic/workout_summary.dart';
import 'package:newfitness/features/workout/logic/workout_timing.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/utils/format.dart';

const _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// "dezembro de 2026".
String monthLabel(DateTime d) => '${_months[d.month - 1]} de ${d.year}';

/// "relatorio-dezembro-2026.pdf" (sem acento, para não dar problema).
String monthlyReportFileName(DateTime d) {
  const plain = {'ç': 'c'};
  final month = _months[d.month - 1].split('').map((c) => plain[c] ?? c).join();
  return 'relatorio-$month-${d.year}.pdf';
}

/// A fonte do PDF só tem letras latinas: tira emojis e símbolos fora dela
/// (ex.: "Peito 💪" vira "Peito").
String pdfSafe(String text) {
  const keep = {0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022};
  final out = String.fromCharCodes(
    text.runes.where((r) => r <= 0xFF || keep.contains(r)),
  );
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Linhas da tabela de treinos do mês, do mais antigo para o mais novo:
/// [data, nome, duração, volume].
List<List<String>> monthlyReportRows(Iterable<Workout> history, Period period) {
  final inPeriod = history.where((w) => period.contains(w.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return [
    for (final w in inPeriod)
      [
        '${_two(w.date.day)}/${_two(w.date.month)}',
        pdfSafe(w.name).isEmpty ? 'Treino' : pdfSafe(w.name),
        formatWorkoutDuration(effectiveDurationSeconds(w)) ?? '-',
        w.totalVolume > 0 ? formatKgCompact(w.totalVolume) : '-',
      ],
  ];
}

Future<Uint8List> buildMonthlyReportPdf({
  required String studentName,
  required Iterable<Workout> history,
  required PeriodStats stats,
  required DateTime generatedAt,
}) {
  final period = stats.period;
  final rows = monthlyReportRows(history, period);
  const green = PdfColor.fromInt(0xFF2E7D32);
  const grey = PdfColor.fromInt(0xFF666666);

  pw.Widget stat(String label, String value) => pw.Expanded(
    child: pw.Container(
      margin: const pw.EdgeInsets.only(right: 8),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFF1F8E9),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: grey)),
        ],
      ),
    ),
  );

  final doc = pw.Document(
    title: 'Relatório de ${monthLabel(period.start)}',
    author: 'NewFitness',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Gerado pelo NewFitness em ${_two(generatedAt.day)}/'
            '${_two(generatedAt.month)}/${generatedAt.year}',
            style: const pw.TextStyle(fontSize: 8, color: grey),
          ),
          pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: grey),
          ),
        ],
      ),
      build: (ctx) => [
        pw.Text(
          'Relatório do mês',
          style: pw.TextStyle(
            fontSize: 22,
            fontWeight: pw.FontWeight.bold,
            color: green,
          ),
        ),
        pw.Text(
          '${pdfSafe(studentName)} - ${monthLabel(period.start)}',
          style: const pw.TextStyle(fontSize: 12, color: grey),
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          children: [
            stat('treinos', '${stats.workouts}'),
            stat(
              'tempo treinando',
              formatWorkoutDuration(stats.totalSeconds) ?? '0 min',
            ),
            stat('volume levantado', formatKgCompact(stats.volumeKg)),
            stat('semanas na meta', '${stats.consecutiveWeeks}'),
          ],
        ),
        if (stats.topExercise != null) ...[
          pw.SizedBox(height: 12),
          pw.Text(
            'Exercício mais feito: ${pdfSafe(stats.topExercise!.name)} '
            '(${stats.topExercise!.workouts} treinos, '
            '${stats.topExercise!.sets} séries)',
          ),
        ],
        pw.SizedBox(height: 18),
        pw.Text(
          'Recordes do mês',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (stats.records.isEmpty)
          pw.Text(
            'Nenhum recorde novo neste mês.',
            style: const pw.TextStyle(color: grey),
          )
        else
          for (final r in stats.records) pw.Bullet(text: pdfSafe(r.label)),
        pw.SizedBox(height: 18),
        pw.Text(
          'Treinos',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (rows.isEmpty)
          pw.Text(
            'Nenhum treino registrado neste mês.',
            style: const pw.TextStyle(color: grey),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: ['Data', 'Treino', 'Duração', 'Volume'],
            data: rows,
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: green),
            cellStyle: const pw.TextStyle(fontSize: 10),
            oddRowDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF5F5F5),
            ),
            columnWidths: {
              0: const pw.FixedColumnWidth(50),
              1: const pw.FlexColumnWidth(),
              2: const pw.FixedColumnWidth(80),
              3: const pw.FixedColumnWidth(80),
            },
          ),
      ],
    ),
  );
  return doc.save();
}
