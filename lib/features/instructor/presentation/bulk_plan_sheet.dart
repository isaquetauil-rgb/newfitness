import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/instructor/logic/bulk_plan.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/shared/models/plan_template.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

/// Envia um modelo de treino como plano novo para vários alunos de uma vez.
/// Não mexe nos planos que o aluno já tem: cria um a mais.
/// [excludeStudentUid]: aluno de quem o plano está sendo copiado.
Future<void> showBulkPlanSheet(
  BuildContext context, {
  required PlanTemplate template,
  required String instructorUid,
  String? excludeStudentUid,
  Stream<List<Map<String, dynamic>>>? students,
}) {
  final stream =
      students ?? getIt<FirestoreService>().watchStudents(instructorUid);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<TrainingPlanProvider>(),
      child: _BulkPlanSheet(
        template: template,
        instructorUid: instructorUid,
        excludeStudentUid: excludeStudentUid,
        students: stream,
        messenger: ScaffoldMessenger.of(context),
      ),
    ),
  );
}

class _BulkPlanSheet extends StatefulWidget {
  const _BulkPlanSheet({
    required this.template,
    required this.instructorUid,
    this.excludeStudentUid,
    required this.students,
    required this.messenger,
  });

  final PlanTemplate template;
  final String instructorUid;
  final String? excludeStudentUid;
  final Stream<List<Map<String, dynamic>>> students;
  final ScaffoldMessengerState messenger;

  @override
  State<_BulkPlanSheet> createState() => _BulkPlanSheetState();
}

class _BulkPlanSheetState extends State<_BulkPlanSheet> {
  late final _stream = widget.students;
  final _selected = <String>{};
  bool _sending = false;

  Future<void> _send(Map<String, String> names) async {
    final provider = context.read<TrainingPlanProvider>();
    final navigator = Navigator.of(context);
    setState(() => _sending = true);
    final plans = plansFromTemplate(
      widget.template,
      _selected,
      instructorUid: widget.instructorUid,
      now: DateTime.now(),
    );
    var sent = 0;
    var failed = 0;
    for (final p in plans) {
      try {
        await provider.savePlan(p);
        sent++;
      } catch (_) {
        failed++;
      }
    }
    navigator.pop();
    widget.messenger.showSnackBar(
      SnackBar(
        content: Text(
          bulkPlanMessage(
            sent: sent,
            failed: failed,
            singleName: plans.length == 1
                ? names[plans.first.studentUid]
                : null,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final students = [
              for (final s in snapshot.data!)
                if (s['uid'] != widget.excludeStudentUid) s,
            ];
            final names = {
              for (final s in students)
                s['uid'] as String: (s['name'] as String?)?.trim() ?? '',
            };
            final allSelected =
                students.isNotEmpty && _selected.length == students.length;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Enviar "${widget.template.title}"',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Cada aluno marcado ganha um plano novo igual a este. '
                  'Os planos que ele já tem continuam como estão.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (students.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      widget.excludeStudentUid == null
                          ? 'Você ainda não tem alunos vinculados.'
                          : 'Você ainda não tem outros alunos vinculados.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else ...[
                  CheckboxListTile(
                    key: const ValueKey('bulk-select-all'),
                    title: const Text('Marcar todos'),
                    value: allSelected,
                    onChanged: _sending
                        ? null
                        : (v) => setState(() {
                            _selected.clear();
                            if (v == true) _selected.addAll(names.keys);
                          }),
                  ),
                  const Divider(height: 1),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.45,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final e in names.entries)
                          CheckboxListTile(
                            key: ValueKey('bulk-student-${e.key}'),
                            title: Text(e.value.isEmpty ? 'Aluno' : e.value),
                            value: _selected.contains(e.key),
                            onChanged: _sending
                                ? null
                                : (v) => setState(
                                    () => v == true
                                        ? _selected.add(e.key)
                                        : _selected.remove(e.key),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('bulk-send'),
                  onPressed: _selected.isEmpty || _sending
                      ? null
                      : () => _send(names),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(
                    _selected.isEmpty
                        ? 'Escolha os alunos'
                        : 'Enviar para ${_selected.length} '
                              '${_selected.length == 1 ? 'aluno' : 'alunos'}',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
