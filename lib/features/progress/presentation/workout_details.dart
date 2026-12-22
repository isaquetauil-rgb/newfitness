import 'package:flutter/material.dart';

import 'package:newfitness/features/professional/logic/workout_deviations.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';
import 'package:newfitness/shared/utils/format.dart';

/// Uma série em texto: "8 × 62,5 kg · RPE 8", "40 m · 1 min · 24 kg",
/// "Aquecimento: 12 × 20 kg".
String describeSet(WorkoutSet s) {
  final parts = <String>[];
  if (s.reps > 0 && s.weightKg > 0) {
    parts.add('${s.reps} × ${formatKg(s.weightKg)}');
  } else if (s.reps > 0) {
    parts.add('${s.reps} reps');
  } else if (s.weightKg > 0) {
    parts.add(formatKg(s.weightKg));
  }
  if (s.distanceMeters > 0) parts.add(formatDistance(s.distanceMeters));
  if (s.seconds > 0) parts.add(formatSeconds(s.seconds));
  if (s.rpe != null) parts.add(formatRpe(s.rpe!));
  final text = parts.isEmpty ? '—' : parts.join(' · ');
  return s.type == SetType.normal ? text : '${s.type.label}: $text';
}

/// Detalhes de um treino do histórico: exercícios, séries (com distância,
/// tempo, RPE) e anotações.
class WorkoutDetails extends StatelessWidget {
  const WorkoutDetails({
    super.key,
    required this.workout,
    this.onComment,
    this.showDeviations = false,
  });

  final Workout workout;

  /// Tela do personal: mostra no topo o cartão "O que o aluno mudou no
  /// treino" (prescrito x realizado). O aluno não vê.
  final bool showDeviations;

  /// Quando informado (tela do personal), mostra o botão "Comentar".
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showDeviations) WorkoutDeviationsCard(workout: workout),
          for (final e in workout.exercises) ...[
            const SizedBox(height: 8),
            Text(
              e.exerciseName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            for (var i = 0; i < e.sets.length; i++) ...[
              Text('${i + 1}. ${describeSet(e.sets[i])}'),
              if ((e.sets[i].notes ?? '').trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Text('“${e.sets[i].notes!.trim()}”', style: muted),
                ),
            ],
          ],
          if (workout.restAdjustments.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Descansos alterados', style: muted),
            for (final r in workout.restAdjustments)
              Text('${r.exerciseName}: ${r.describe()}'),
          ],
          if ((workout.notes ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Anotação do treino', style: muted),
            Text(workout.notes!.trim()),
          ],
          if (workout.coachComment != null) ...[
            const SizedBox(height: 10),
            CoachCommentCard(comment: workout.coachComment!),
          ],
          if (onComment != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: ValueKey('comment-workout-${workout.id}'),
                onPressed: onComment,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: Text(
                  workout.coachComment == null
                      ? 'Comentar'
                      : 'Editar comentário',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Balão com o comentário do personal sobre o treino.
class CoachCommentCard extends StatelessWidget {
  const CoachCommentCard({super.key, required this.comment});

  final CoachComment comment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('coach-comment-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sports, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Comentário de ${comment.authorName}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.text),
        ],
      ),
    );
  }
}

/// "O que o aluno mudou no treino": as diferenças entre o prescrito e o
/// realizado, no máximo 5 linhas (com "Ver todas"). Não aparece em treino
/// sem prescrição (livre ou antigo).
class WorkoutDeviationsCard extends StatefulWidget {
  const WorkoutDeviationsCard({super.key, required this.workout});

  final Workout workout;

  @override
  State<WorkoutDeviationsCard> createState() => _WorkoutDeviationsCardState();
}

class _WorkoutDeviationsCardState extends State<WorkoutDeviationsCard> {
  static const _max = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final d = workoutDeviations(widget.workout);
    if (!d.hasPrescription) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    if (d.isEmpty) {
      return Padding(
        key: const ValueKey('deviations-none'),
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, size: 18, color: scheme.primary),
            const SizedBox(width: 6),
            const Expanded(child: Text('Fez tudo como você passou')),
          ],
        ),
      );
    }
    final shown = _all ? d.items : d.items.take(_max).toList();
    return Card(
      key: const ValueKey('deviations-card'),
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.compare_arrows,
                  size: 18,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'O que o aluno mudou no treino',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final item in shown)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• ${item.text}',
                  style: TextStyle(color: scheme.onTertiaryContainer),
                ),
              ),
            if (d.items.length > _max)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('deviations-toggle'),
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(
                    _all ? 'Ver menos' : 'Ver todas (${d.items.length})',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
