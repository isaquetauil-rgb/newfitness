import 'package:flutter/material.dart';

import 'package:newfitness/shared/models/plan_template.dart';
import 'package:newfitness/shared/models/training_plan.dart';

/// Escolhe o que copiar de [plan] (o plano todo ou um treino só) e com que
/// nome o outro aluno vai ver. Devolve `null` se cancelar.
Future<PlanTemplate?> showCopyPlanDialog(
  BuildContext context,
  TrainingPlan plan,
) => showDialog<PlanTemplate>(
  context: context,
  builder: (_) => CopyPlanDialog(plan: plan),
);

class CopyPlanDialog extends StatefulWidget {
  const CopyPlanDialog({super.key, required this.plan});

  final TrainingPlan plan;

  @override
  State<CopyPlanDialog> createState() => _CopyPlanDialogState();
}

class _CopyPlanDialogState extends State<CopyPlanDialog> {
  late final _name = TextEditingController(text: widget.plan.title);

  /// Posição do treino escolhido; -1 = plano inteiro.
  int _choice = -1;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _choose(int? value) {
    if (value == null) return;
    setState(() {
      _choice = value;
      _name.text = value < 0
          ? widget.plan.title
          : widget.plan.workouts[value].label;
    });
  }

  @override
  Widget build(BuildContext context) {
    final workouts = widget.plan.workouts;
    return AlertDialog(
      title: const Text('Copiar para outro aluno'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (workouts.length > 1)
              RadioGroup<int>(
                groupValue: _choice,
                onChanged: _choose,
                child: Column(
                  children: [
                    const RadioListTile(
                      contentPadding: EdgeInsets.zero,
                      value: -1,
                      title: Text('Plano inteiro'),
                    ),
                    for (final (i, w) in workouts.indexed)
                      RadioListTile(
                        contentPadding: EdgeInsets.zero,
                        value: i,
                        title: Text('Só ${w.label}'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('copy-plan-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nome do plano para o outro aluno',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Séries, cargas e descansos vão iguais; depois é só ajustar no '
              'plano de cada um.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('copy-plan-next'),
          onPressed: () => Navigator.pop(
            context,
            PlanTemplate(
              id: '',
              instructorUid: widget.plan.instructorUid,
              title: _name.text.trim().isEmpty
                  ? 'Plano de treino'
                  : _name.text.trim(),
              instructions: widget.plan.instructions,
              workouts: _choice < 0 ? workouts : [workouts[_choice]],
              createdAt: DateTime.now(),
            ),
          ),
          child: const Text('Escolher alunos'),
        ),
      ],
    );
  }
}
