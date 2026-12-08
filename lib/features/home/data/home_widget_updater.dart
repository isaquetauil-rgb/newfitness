import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'package:newfitness/core/logging/app_logger.dart';
import 'package:newfitness/features/home/logic/home_widget_data.dart';
import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/shared/models/workout.dart';

final _log = AppLogger.of('HomeWidget');

/// Nome completo do provider nativo (android/.../TreinoWidgetProvider.kt).
const _androidProvider = 'com.newfitness.newfitness.TreinoWidgetProvider';

bool get _supported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Atualiza o widget da tela inicial com a semana do aluno. Nunca lança
/// erro: o widget é extra, não pode travar nada.
Future<void> updateHomeWidget(
  List<Workout> workouts, {
  required int weeklyGoal,
  GoalForWeek? goalForWeek,
}) => _save(
  HomeWidgetData.from(
    workouts,
    DateTime.now(),
    weeklyGoal: weeklyGoal,
    goalForWeek: goalForWeek,
  ),
);

/// Volta o widget ao texto padrão (ao sair da conta).
Future<void> clearHomeWidget() => _save(HomeWidgetData.empty);

Future<void> _save(HomeWidgetData data) async {
  if (!_supported) return;
  try {
    await HomeWidget.saveWidgetData<String>('nf_title', data.title);
    await HomeWidget.saveWidgetData<String>('nf_detail', data.detail);
    await HomeWidget.saveWidgetData<int>('nf_progress', data.progress);
    await HomeWidget.updateWidget(qualifiedAndroidName: _androidProvider);
  } catch (e, st) {
    _log.warning('Não foi possível atualizar o widget', e, st);
  }
}
