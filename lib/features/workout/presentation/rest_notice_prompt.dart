import 'package:flutter/material.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';
import 'package:newfitness/features/notifications/data/notification_service.dart';

/// Na primeira vez que um treino abre, explica para que servem os avisos e
/// só então pede a permissão do celular. Antes o pedido aparecia sozinho no
/// meio do primeiro descanso, em cima da série.
Future<void> askRestNoticePermission(BuildContext context) async {
  if (!getIt.isRegistered<LocalPrefs>() ||
      !getIt.isRegistered<NotificationService>()) {
    return;
  }
  final LocalPrefs prefs;
  try {
    prefs = getIt<LocalPrefs>();
  } catch (_) {
    return;
  }
  if (prefs.restNoticeAsked) return;
  await prefs.setRestNoticeAsked();
  final notifications = getIt<NotificationService>();
  if (await notifications.areEnabled()) return;
  if (!context.mounted) return;
  final allow = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.timer_outlined, size: 40),
            const SizedBox(height: 12),
            Text(
              'Avisar quando o descanso acabar?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Assim você pode bloquear a tela entre as séries e o celular '
              'avisa a hora de voltar. Na próxima tela, toque em "Permitir".',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('rest-notice-allow'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Quero os avisos'),
            ),
            TextButton(
              key: const Key('rest-notice-later'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Agora não'),
            ),
          ],
        ),
      ),
    ),
  );
  if (allow == true) await notifications.requestPermission();
}
