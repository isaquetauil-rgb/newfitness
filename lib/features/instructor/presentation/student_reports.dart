import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:newfitness/features/instructor/logic/student_set_changes.dart';
import 'package:newfitness/shared/models/workout.dart';

/// Para o personal: séries que o aluno aumentou ou tirou e decidiu manter.
/// Aceitar passa o número dele para o plano. Some sem mudanças.
class SetChangesCard extends StatefulWidget {
  const SetChangesCard({
    super.key,
    required this.changes,
    required this.onAccept,
  });

  final List<StudentSetChange> changes;
  final Future<void> Function(StudentSetChange change) onAccept;

  @override
  State<SetChangesCard> createState() => _SetChangesCardState();
}

class _SetChangesCardState extends State<SetChangesCard> {
  // Uma aceitação por vez: cada uma regrava o plano inteiro.
  bool _busy = false;

  Future<void> _accept(StudentSetChange change) async {
    setState(() => _busy = true);
    try {
      await widget.onAccept(change);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final changes = widget.changes;
    if (changes.isEmpty) return const SizedBox.shrink();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      key: const ValueKey('set-changes-card'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Séries alteradas pelo aluno (${changes.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final c in changes) ...[
              const Divider(height: 20),
              Text(
                c.exercise.exerciseName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '${c.plan.title} · ${c.workoutLabel}',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                'Você passou ${c.exercise.targetSets} · o aluno está fazendo '
                '${c.sets} (${c.difference > 0 ? '+' : '−'}${c.difference.abs()})',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: ValueKey(
                    'accept-${c.plan.id}-${c.workoutLabel}-${c.exercise.exerciseId}',
                  ),
                  onPressed: _busy ? null : () => _accept(c),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Aceitar mudança'),
                ),
              ),
            ],
            Text(
              'Para não aceitar, ajuste as séries no plano: vale o que você '
              'prescrever.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Para o personal: descansos que o aluno aumentou, diminuiu ou pulou, do
/// treino mais novo para o mais antigo. Some sem ajustes.
class RestReportCard extends StatelessWidget {
  const RestReportCard({super.key, required this.workouts, this.max = 40});

  final List<Workout> workouts;

  /// Quantas linhas no máximo.
  final int max;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final w in [...workouts]..sort((a, b) => b.date.compareTo(a.date)))
        for (final r in w.restAdjustments) (w.date, r),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final up = rows.where((r) => r.$2.addedSeconds > 0).length;
    final down = rows.where((r) => r.$2.removedSeconds > 0).length;
    final skips = rows.fold<int>(0, (sum, r) => sum + r.$2.skips);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      key: const ValueKey('rest-report-card'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: const Icon(Icons.timer_outlined),
        title: const Text('Relatório de descanso'),
        subtitle: Text(
          'Aumentou em $up · diminuiu em $down · pulou $skips'
          '${skips == 1 ? ' vez' : ' vezes'}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (date, r) in rows.take(max))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      DateFormat('dd/MM').format(date),
                      style: TextStyle(color: muted),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.exerciseName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Previsto ${r.plannedSeconds} s por série',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                        Text(r.describe()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
