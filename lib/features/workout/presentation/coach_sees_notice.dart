import 'package:flutter/material.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/core/storage/local_prefs.dart';

/// Aviso, uma vez só, no topo do treino do aluno que segue o plano do
/// personal: o personal vê o que ele mudou (cartão "O que o aluno mudou no
/// treino"). Transparência, sem tom de cobrança.
class CoachSeesNotice extends StatefulWidget {
  const CoachSeesNotice({super.key});

  @override
  State<CoachSeesNotice> createState() => _CoachSeesNoticeState();
}

class _CoachSeesNoticeState extends State<CoachSeesNotice> {
  late bool _visible = _shouldShow();

  static bool _shouldShow() {
    if (!getIt.isRegistered<LocalPrefs>()) return false;
    try {
      return !getIt<LocalPrefs>().coachSeesNoticeShown;
    } catch (_) {
      return false;
    }
  }

  Future<void> _dismiss() async {
    setState(() => _visible = false);
    try {
      await getIt<LocalPrefs>().setCoachSeesNoticeShown();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('coach-sees-notice'),
      margin: const EdgeInsets.only(bottom: 12),
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.handshake_outlined,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pode ajustar o treino à vontade: seu personal vê o que '
                    'você mudou (carga, séries, descanso) para ajustar o '
                    'plano pra você.',
                    style: TextStyle(color: scheme.onSecondaryContainer),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('coach-sees-ok'),
                onPressed: _dismiss,
                child: const Text('Entendi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
