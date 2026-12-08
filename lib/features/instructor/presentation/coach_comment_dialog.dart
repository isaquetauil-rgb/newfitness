import 'package:flutter/material.dart';

import 'package:newfitness/shared/models/workout.dart';

/// Resultado da janela de comentário: [text] vazio = apagar o comentário.
class CoachCommentResult {
  const CoachCommentResult(this.text);
  final String text;
}

/// Abre a janela para o personal escrever (ou editar/apagar) o comentário
/// de um treino. Devolve `null` se cancelar.
Future<CoachCommentResult?> showCoachCommentDialog(
  BuildContext context, {
  required String workoutName,
  CoachComment? current,
}) {
  return showDialog<CoachCommentResult>(
    context: context,
    builder: (_) =>
        _CoachCommentDialog(workoutName: workoutName, current: current),
  );
}

/// Sugestões rápidas para o personal não precisar digitar tudo.
const coachCommentSuggestions = [
  'Mandou bem! 💪',
  'Na próxima, tenta subir a carga.',
  'Capricha na execução, sem pressa.',
  'Ótima constância, continua assim!',
];

class _CoachCommentDialog extends StatefulWidget {
  const _CoachCommentDialog({required this.workoutName, this.current});

  final String workoutName;
  final CoachComment? current;

  @override
  State<_CoachCommentDialog> createState() => _CoachCommentDialogState();
}

class _CoachCommentDialogState extends State<_CoachCommentDialog> {
  late final _ctrl = TextEditingController(text: widget.current?.text ?? '');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Comentar "${widget.workoutName}"'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in coachCommentSuggestions)
                  ActionChip(
                    label: Text(s),
                    onPressed: () => setState(() => _ctrl.text = s),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('coach-comment-field'),
              controller: _ctrl,
              maxLength: CoachComment.maxLength,
              maxLines: 4,
              minLines: 2,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Escreva um recado para o aluno',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, const CoachCommentResult('')),
            child: const Text('Apagar'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('coach-comment-save'),
          onPressed: () {
            final text = _ctrl.text.trim();
            if (text.isEmpty) return;
            Navigator.pop(context, CoachCommentResult(text));
          },
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
