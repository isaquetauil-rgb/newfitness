/// Textos do widget da tela inicial do celular. Lógica pura.
library;

import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/shared/models/workout.dart';

class HomeWidgetData {
  const HomeWidgetData({
    required this.title,
    required this.detail,
    required this.progress,
  });

  /// "2 de 3 treinos" / "Meta da semana batida!".
  final String title;

  /// "🔥 4 semanas seguidas" / "Último treino: ontem" / "Bora começar?".
  final String detail;

  /// 0 a 100 (barra de progresso da semana).
  final int progress;

  /// Mostrado sem ninguém logado (ou antes do primeiro carregamento).
  static const empty = HomeWidgetData(
    title: 'NewFitness',
    detail: 'Toque para abrir e treinar',
    progress: 0,
  );

  factory HomeWidgetData.from(
    List<Workout> workouts,
    DateTime now, {
    required int weeklyGoal,
    GoalForWeek? goalForWeek,
  }) {
    final week = WeekSummary.from(
      workouts,
      now,
      weeklyGoal: weeklyGoal,
      goalForWeek: goalForWeek,
    );
    final goal = week.weeklyGoal < 1 ? 1 : week.weeklyGoal;
    final done = week.workoutsThisWeek;
    final title = done >= goal
        ? 'Meta da semana batida! 🎉'
        : '$done de $goal ${goal == 1 ? 'treino' : 'treinos'} na semana';

    String detail;
    if (workouts.isEmpty) {
      detail = 'Bora começar? 💪';
    } else if (week.weekStreak >= 2) {
      detail = '🔥 ${week.weekStreak} semanas seguidas na meta';
    } else {
      final last = workouts
          .map((w) => w.date)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      detail = 'Último treino: ${_daysAgo(last, now)}';
    }
    return HomeWidgetData(
      title: title,
      detail: detail,
      progress: (done * 100 / goal).clamp(0, 100).round(),
    );
  }
}

String _daysAgo(DateTime date, DateTime now) {
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(date.year, date.month, date.day)).inDays;
  if (days <= 0) return 'hoje';
  if (days == 1) return 'ontem';
  return 'há $days dias';
}
