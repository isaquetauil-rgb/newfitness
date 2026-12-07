import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/logging/app_logger.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/features/notifications/data/notification_service.dart';
import 'package:newfitness/features/notifications/logic/come_back_nudge.dart';
import 'package:newfitness/shared/models/workout.dart';

final _log = AppLogger.of('ComeBackScheduler');

/// Reagenda o lembrete "volta a treinar" a partir do histórico [workouts]
/// (ver [comeBackNudge]). Chamado ao abrir a tela inicial e ao terminar um
/// treino. Nunca lança erro: lembrete é extra, não pode travar nada.
Future<void> rescheduleComeBack(
  List<Workout> workouts, {
  required int weeklyGoal,
  GoalForWeek? goalForWeek,
  DateTime? now,
}) async {
  try {
    if (!getIt.isRegistered<NotificationService>() ||
        !getIt.isRegistered<LocalPrefs>() ||
        !getIt.isReadySync<LocalPrefs>()) {
      return;
    }
    final service = getIt<NotificationService>();
    await service.cancelComeBack();
    if (!getIt<LocalPrefs>().comeBackReminder || workouts.isEmpty) return;
    final clock = now ?? DateTime.now();
    final last = workouts
        .map((w) => w.date)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final week = WeekSummary.from(
      workouts,
      clock,
      weeklyGoal: weeklyGoal,
      goalForWeek: goalForWeek,
    );
    final nudge = comeBackNudge(
      lastWorkout: last,
      weekStreak: week.weekStreak,
      now: clock,
    );
    if (nudge == null) return;
    await service.scheduleComeBack(
      nudge.at,
      title: nudge.title,
      body: nudge.body,
    );
  } catch (e, st) {
    _log.warning('Não foi possível agendar o lembrete de volta', e, st);
  }
}
