import 'package:flutter/material.dart';
import 'package:newfitness/shared/utils/format.dart';

import 'package:newfitness/app/widgets/friendly_widgets.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/app/widgets/rename_dialog.dart';

import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/instructor/logic/plan_template_provider.dart';
import 'package:newfitness/features/instructor/presentation/bulk_plan_sheet.dart';
import 'package:newfitness/shared/models/plan_template.dart';

/// Lista dos modelos de plano salvos pelo instrutor: enviar para vários
/// alunos de uma vez, renomear e apagar. Escolher um modelo pra usar num plano novo acontece
/// direto em [PlanEditorScreen], via o botão "Usar modelo".
class PlanTemplatesScreen extends StatelessWidget {
  const PlanTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final instructorUid = context.watch<AuthProvider>().profile?.uid;
    final provider = context.watch<PlanTemplateProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Modelos de treino')),
      body: instructorUid == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<List<PlanTemplate>>(
              stream: provider.watchTemplates(instructorUid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final templates = snapshot.data ?? [];
                if (templates.isEmpty) {
                  return const FriendlyEmpty(
                    icon: Icons.copy_all_outlined,
                    color: AppPalette.purple,
                    title: 'Nenhum modelo salvo ainda',
                    message:
                        'Ao montar um plano, use "Salvar como modelo". Depois '
                        'é só enviar para vários alunos de uma vez.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  itemCount: templates.length,
                  itemBuilder: (context, i) {
                    final template = templates[i];
                    final exerciseCount = template.workouts.fold<int>(
                      0,
                      (sum, w) => sum + w.exercises.length,
                    );
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.fitness_center),
                        title: Text(template.title),
                        subtitle: Text(
                          '${countOf(template.workouts.length, 'treino', 'treinos')} · '
                          '${countOf(exerciseCount, 'exercício', 'exercícios')}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: ValueKey('send-template-${template.id}'),
                              icon: const Icon(Icons.group_add_outlined),
                              tooltip: 'Enviar para alunos',
                              onPressed: () => showBulkPlanSheet(
                                context,
                                template: template,
                                instructorUid: instructorUid,
                              ),
                            ),
                            IconButton(
                              key: ValueKey('rename-template-${template.id}'),
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Renomear modelo',
                              onPressed: () =>
                                  _rename(context, provider, template),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Apagar modelo',
                              onPressed: () => _confirmDelete(
                                context,
                                provider,
                                instructorUid,
                                template,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    PlanTemplateProvider provider,
    PlanTemplate template,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = await showRenameDialog(
      context,
      title: 'Nome do modelo',
      initial: template.title,
    );
    if (name == null) return;
    try {
      await provider.saveTemplate(
        PlanTemplate(
          id: template.id,
          instructorUid: template.instructorUid,
          title: name,
          instructions: template.instructions,
          workouts: template.workouts,
          createdAt: template.createdAt,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível renomear o modelo.')),
      );
    }
  }

  void _confirmDelete(
    BuildContext context,
    PlanTemplateProvider provider,
    String instructorUid,
    PlanTemplate template,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar modelo?'),
        content: Text('"${template.title}" será removido definitivamente.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              provider.deleteTemplate(instructorUid, template.id);
              Navigator.pop(ctx);
            },
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
  }
}
