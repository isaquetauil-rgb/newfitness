import 'package:flutter/services.dart';

import 'package:newfitness/features/notifications/data/notification_service.dart';
import 'package:newfitness/features/workout/logic/rest_timer_controller.dart';

/// Avisos reais do fim do descanso: notificação local agendada (chega com o
/// app fechado) e vibração do aparelho com o app aberto. A permissão é
/// pedida ao abrir o treino, com explicação (`askRestNoticePermission`), e
/// não mais no meio do primeiro descanso.
class LocalRestAlerts implements RestAlerts {
  LocalRestAlerts(this._notifications);

  final NotificationService _notifications;

  @override
  Future<void> scheduleEnd(DateTime at, RestTimerSettings settings) async {
    await _notifications.scheduleRestEnd(
      at,
      sound: settings.sound,
      vibration: settings.vibration,
    );
  }

  @override
  Future<void> cancelEnd() => _notifications.cancelRestEnd();

  @override
  void vibrate() {
    HapticFeedback.vibrate();
  }
}
