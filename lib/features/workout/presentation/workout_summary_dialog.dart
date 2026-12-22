import 'package:flutter/material.dart';

import '../../../shared/utils/one_rep_max.dart';
import '../../../shared/models/workout.dart';
import '../../progress/logic/volume_comparison.dart';
import '../logic/workout_summary.dart';

const _gradient = [Color(0xFF43A047), Color(0xFF1E88E5)];

/// Resumo de comemoração depois de salvar o treino: peso total (com a
/// comparação em carros), tempo, séries, recordes e como foi em relação à
/// última vez que o aluno fez o mesmo treino.
Future<void> showWorkoutSummary(
  BuildContext context, {
  required Workout saved,
  required List<PersonalRecord> records,
  required List<Workout> history,
  required VoidCallback onShare,
  VoidCallback? onPhoto,
  required VoidCallback onOpenHistory,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => WorkoutSummaryDialog(
      saved: saved,
      records: records,
      history: history,
      onShare: () {
        Navigator.pop(ctx);
        onShare();
      },
      onPhoto: onPhoto == null
          ? null
          : () {
              Navigator.pop(ctx);
              onPhoto();
            },
      onOpenHistory: () {
        Navigator.pop(ctx);
        onOpenHistory();
      },
    ),
  );
}

class WorkoutSummaryDialog extends StatelessWidget {
  const WorkoutSummaryDialog({
    super.key,
    required this.saved,
    required this.records,
    required this.history,
    required this.onShare,
    this.onPhoto,
    required this.onOpenHistory,
  });

  final Workout saved;
  final List<PersonalRecord> records;
  final List<Workout> history;
  final VoidCallback onShare;

  /// Oferece tirar a foto do treino para postar.
  final VoidCallback? onPhoto;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final volume = saved.totalVolume;
    final done = saved.exercises.where((e) => e.sets.isNotEmpty).length;
    final duration = formatWorkoutDuration(saved.durationSeconds);
    final car = volume > 0 ? carPhrase(volume) : null;
    final week = workoutsThisWeek(saved, history);
    final comparison = compareWithLastTime(saved, history);

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: _gradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.emoji_events, color: Colors.white, size: 44),
                  const SizedBox(height: 6),
                  Text(
                    'Treino salvo!',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (volume > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      formatKgCompact(volume),
                      key: const Key('summary-volume'),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      car == null
                          ? 'de peso movido'
                          : 'movidos · $car ${carPhraseEmoji(volume)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (duration != null)
                    _Stat(Icons.timer_outlined, duration, Colors.blue),
                  _Stat(
                    Icons.fitness_center,
                    '$done exercício${done == 1 ? '' : 's'}',
                    Colors.orange,
                  ),
                  _Stat(
                    Icons.repeat,
                    '${saved.totalSets} série${saved.totalSets == 1 ? '' : 's'}',
                    Colors.purple,
                  ),
                  if (week > 0)
                    _Stat(
                      Icons.calendar_month,
                      '$weekº na semana',
                      Colors.teal,
                    ),
                ],
              ),
            ),
            if (volume > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Container(
                  key: const Key('summary-last-time'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _comparisonColor(comparison).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(lastTimeMessage(comparison)),
                ),
              ),
            if (records.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      records.length == 1
                          ? 'Recorde de hoje'
                          : 'Recordes de hoje (${records.length})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    for (final r in records)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.emoji_events,
                              size: 18,
                              color: Color(0xFFFFB300),
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: Text(r.label)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            if (onPhoto != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: FilledButton.icon(
                  key: const ValueKey('summary-photo'),
                  onPressed: onPhoto,
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Tirar foto e postar'),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Fechar'),
                  ),
                  TextButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.share, size: 18),
                    label: const Text('Compartilhar'),
                  ),
                  TextButton(
                    onPressed: onOpenHistory,
                    child: const Text('Ver no histórico'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _comparisonColor(LastTimeComparison? c) {
    if (c == null) return Colors.blue;
    if (c.percent >= 1) return Colors.green;
    if (c.percent <= -1) return Colors.orange;
    return Colors.blueGrey;
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.text, this.color);

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
