import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:newfitness/app/theme/muted_color.dart';
import 'package:newfitness/app/routes/app_router.dart';
import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/body_map/presentation/body_map_screen.dart';
import 'package:newfitness/features/instructor/logic/student_set_changes.dart';
import 'package:newfitness/features/instructor/presentation/ai_suggestion_sheet.dart';
import 'package:newfitness/features/instructor/presentation/bulk_plan_sheet.dart';
import 'package:newfitness/features/instructor/presentation/coach_comment_dialog.dart';
import 'package:newfitness/features/instructor/presentation/copy_plan_dialog.dart';
import 'package:newfitness/features/instructor/presentation/plan_editor_screen.dart';
import 'package:newfitness/features/instructor/presentation/student_reports.dart';
import 'package:newfitness/features/progress/presentation/exercise_progress_list.dart';
import 'package:newfitness/features/progress/presentation/workout_details.dart';
import 'package:newfitness/features/progress/presentation/physical_assessment_screen.dart';
import 'package:newfitness/features/stats/logic/period_stats.dart';
import 'package:newfitness/features/stats/presentation/monthly_report_share.dart';
import 'package:newfitness/features/workout/data/health_screening_service.dart';
import 'package:newfitness/features/workout/logic/plan_share_text.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/shared/models/health_screening.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/utils/format.dart';
import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

/// Visão do instrutor sobre um aluno: notas, assistente de IA, planos de
/// treino atribuídos e histórico de treinos executados.
///
/// Importante: para isso funcionar, as regras do Firestore precisam
/// permitir que o instrutor leia a subcoleção `workouts` do aluno vinculado
/// (veja README.md, seção de regras de segurança).
class StudentDetailScreen extends StatefulWidget {
  final String studentUid;
  final String studentName;
  final String? initialNotes;

  const StudentDetailScreen({
    super.key,
    required this.studentUid,
    required this.studentName,
    this.initialNotes,
  });

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  final _firestoreService = getIt<FirestoreService>();
  late final _notesCtrl = TextEditingController(
    text: widget.initialNotes ?? '',
  );
  bool _savingNotes = false;

  // Streams criados uma vez só: recriá-los a cada build reabria a consulta
  // no Firestore e fazia a lista piscar com o spinner.
  late final _plansStream = context.read<TrainingPlanProvider>().watchPlans(
    widget.studentUid,
  );
  late final _workoutsStream = _firestoreService.watchWorkouts(
    widget.studentUid,
  );
  late final _screeningStream = HealthScreeningService().watchLatest(
    widget.studentUid,
  );
  // Perfil do aluno ao vivo: PAR-Q e treino livre liberado ou não.
  late final _studentStream = _firestoreService.watchUserProfile(
    widget.studentUid,
  );

  // Outro stream do mesmo perfil (o de cima já tem quem escute): séries que
  // o aluno mudou, junto dos planos.
  late final _adjustmentsStream = _firestoreService.watchUserProfile(
    widget.studentUid,
  );

  Future<void> _acceptSetChange(StudentSetChange change) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<TrainingPlanProvider>().savePlan(
        acceptSetChange(change),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${change.exercise.exerciseName}: o plano agora pede '
            '${change.sets} ${change.sets == 1 ? 'série' : 'séries'}.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível atualizar o plano.')),
      );
    }
  }

  Future<void> _copyPlan(TrainingPlan plan, String instructorUid) async {
    final template = await showCopyPlanDialog(context, plan);
    if (template == null || !mounted) return;
    await showBulkPlanSheet(
      context,
      template: template,
      instructorUid: instructorUid,
      excludeStudentUid: widget.studentUid,
    );
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _editComment(Workout w) async {
    final messenger = ScaffoldMessenger.of(context);
    final author = context.read<AuthProvider>().profile?.name ?? 'Personal';
    final result = await showCoachCommentDialog(
      context,
      workoutName: w.name,
      current: w.coachComment,
    );
    if (result == null) return;
    try {
      await _firestoreService.setCoachComment(
        widget.studentUid,
        w.id,
        result.text.isEmpty
            ? null
            : CoachComment(
                text: result.text,
                authorName: author.trim().isEmpty ? 'Personal' : author.trim(),
                at: DateTime.now(),
              ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.text.isEmpty
                ? 'Comentário apagado.'
                : 'Comentário enviado para ${widget.studentName}.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar o comentário.')),
      );
    }
  }

  Future<void> _saveNotes(String instructorUid) async {
    setState(() => _savingNotes = true);
    final messenger = ScaffoldMessenger.of(context);
    var ok = true;
    try {
      await _firestoreService.updateStudentNote(
        instructorUid,
        widget.studentUid,
        _notesCtrl.text.trim(),
      );
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _savingNotes = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? 'Nota salva' : 'Não foi possível salvar a nota.'),
      ),
    );
  }

  void _openAiSheet(String instructorUid) {
    showAiSuggestionSheet(
      context,
      studentName: widget.studentName,
      studentUid: widget.studentUid,
      instructorUid: instructorUid,
      initialContext: _notesCtrl.text,
      onCreatePlan: (suggestion) =>
          _openPlanEditor(instructorUid, prefill: suggestion),
    );
  }

  void _openPlanEditor(
    String instructorUid, {
    String? prefill,
    TrainingPlan? existing,
  }) {
    context.push(
      AppRoutes.instructorPlanEditor,
      extra: PlanEditorArgs(
        studentUid: widget.studentUid,
        studentName: widget.studentName,
        instructorUid: instructorUid,
        prefillInstructions: prefill,
        existingPlan: existing,
      ),
    );
  }

  Future<void> _confirmDeletePlan(
    TrainingPlanProvider planProvider,
    TrainingPlan plan,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar plano?'),
        content: Text(
          '"${plan.title}" deixará de aparecer para o aluno. Esta ação não '
          'pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await planProvider.deletePlan(widget.studentUid, plan.id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível apagar o plano.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final instructorUid = context.read<AuthProvider>().user?.uid ?? '';
    final planProvider = context.watch<TrainingPlanProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(widget.studentName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StudentSafetyCard(
            stream: _studentStream,
            onToggleFreeWorkout: (allowed) async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await _firestoreService.setFreeWorkoutDisabled(
                  widget.studentUid,
                  !allowed,
                );
              } catch (_) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Não foi possível mudar o treino livre.'),
                  ),
                );
              }
            },
          ),
          _HealthScreeningCard(stream: _screeningStream),
          const Text(
            'Notas sobre o aluno',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _notesCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Ex: dor lombar crônica, quer focar em pernas...',
              suffixIcon: IconButton(
                icon: _savingNotes
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                onPressed: _savingNotes
                    ? null
                    : () => _saveNotes(instructorUid),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _openAiSheet(instructorUid),
            icon: const Icon(Icons.smart_toy_outlined),
            label: const Text('Pedir sugestão de treino com IA'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push(
              AppRoutes.bodyMap,
              extra: BodyMapArgs(
                studentUid: widget.studentUid,
                studentName: widget.studentName,
              ),
            ),
            icon: const Icon(Icons.accessibility_new),
            label: const Text('Ver mapa muscular do aluno'),
          ),
          const SizedBox(height: 8),
          EvolutionOverviewCard(
            studentUid: widget.studentUid,
            onOpen: () => context.push(
              AppRoutes.physicalAssessment,
              extra: PhysicalAssessmentArgs(
                studentUid: widget.studentUid,
                studentName: widget.studentName,
              ),
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Text(
                'Planos deste aluno',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _openPlanEditor(instructorUid),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo plano'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          StreamBuilder<List<TrainingPlan>>(
            stream: _plansStream,
            builder: (context, snapshot) {
              final plans = snapshot.data ?? [];
              if (plans.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Nenhum plano criado ainda.',
                    style: TextStyle(color: context.mutedColor),
                  ),
                );
              }
              return Column(
                children: [
                  StreamBuilder<UserProfile?>(
                    stream: _adjustmentsStream,
                    builder: (context, student) => SetChangesCard(
                      changes: studentSetChanges(
                        plans,
                        student.data?.planSetAdjustments ??
                            PlanSetAdjustments.empty,
                      ),
                      onAccept: _acceptSetChange,
                    ),
                  ),
                  for (final plan in plans)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(plan.title),
                        subtitle: Text(
                          '${countOf(plan.workouts.length, 'treino', 'treinos')} · '
                          'toque para editar',
                        ),
                        onTap: () =>
                            _openPlanEditor(instructorUid, existing: plan),
                        trailing: PopupMenuButton<VoidCallback>(
                          key: ValueKey('plan-menu-${plan.id}'),
                          tooltip: 'Opções do plano',
                          onSelected: (action) => action(),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: () => SharePlus.instance.share(
                                ShareParams(
                                  text: planShareText(
                                    plan,
                                    studentName: widget.studentName,
                                  ),
                                ),
                              ),
                              child: const ListTile(
                                leading: Icon(Icons.share_outlined),
                                title: Text('Enviar ficha no WhatsApp'),
                              ),
                            ),
                            PopupMenuItem(
                              value: () => _copyPlan(plan, instructorUid),
                              child: const ListTile(
                                leading: Icon(Icons.group_add_outlined),
                                title: Text('Copiar para outro aluno'),
                              ),
                            ),
                            PopupMenuItem(
                              value: () =>
                                  _confirmDeletePlan(planProvider, plan),
                              child: const ListTile(
                                leading: Icon(Icons.delete_outline),
                                title: Text('Apagar plano'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          const Text(
            'Histórico de treinos',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          StreamBuilder<List<Workout>>(
            stream: _workoutsStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Não foi possível carregar os treinos deste aluno. '
                    'Verifique as regras de segurança do Firestore.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.mutedColor),
                  ),
                );
              }

              final workouts = snapshot.data ?? [];
              if (workouts.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Este aluno ainda não registrou treinos.'),
                );
              }

              final totalVolume = workouts.fold<double>(
                0,
                (sum, w) => sum + w.totalVolume,
              );

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Treinos',
                          value: '${workouts.length}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Volume total',
                          value: formatKg(totalVolume),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      key: const ValueKey('student-month-report'),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Relatório do mês (PDF)'),
                      onPressed: () => shareMonthlyReport(
                        context,
                        studentName: widget.studentName,
                        history: workouts,
                        period: Period.containing(
                          PeriodKind.month,
                          DateTime.now(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  RestReportCard(workouts: workouts),
                  for (final w in workouts)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        shape: const Border(),
                        title: Text(w.name),
                        subtitle: Text(
                          '${DateFormat('dd/MM/yyyy').format(w.date)} · ${w.totalSets} séries'
                          '${w.importLabel == null ? '' : ' · ${w.importLabel}'}',
                        ),
                        trailing: Text(formatKg(w.totalVolume)),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          WorkoutDetails(
                            workout: w,
                            onComment: () => _editComment(w),
                            showDeviations: true,
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          const Text(
            'Evolução por exercício',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          ExerciseProgressList(uid: widget.studentUid),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;

  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: context.mutedColor)),
          ],
        ),
      ),
    );
  }
}

/// Última resposta do aluno ao questionário de saúde, quando houver. Com
/// algum "sim", destaca o que ele marcou para o personal levar em conta.
class _HealthScreeningCard extends StatelessWidget {
  const _HealthScreeningCard({required this.stream});

  final Stream<HealthScreening?> stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<HealthScreening?>(
      stream: stream,
      builder: (context, snapshot) {
        final s = snapshot.data;
        if (s == null) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        final date = DateFormat('dd/MM/yyyy')
            .format(DateTime.fromMillisecondsSinceEpoch(s.createdAt));
        return Card(
          color: s.cleared ? null : colors.errorContainer,
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.cleared
                      ? 'Questionário de saúde: sem restrições ($date)'
                      : 'Questionário de saúde: precisa de atenção ($date)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: s.cleared ? null : colors.onErrorContainer,
                  ),
                ),
                for (final q in s.flaggedQuestions)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '• Sim: $q',
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Para o personal: PAR-Q do aluno (com data e o que marcou "sim") e a chave
/// do treino livre.
class _StudentSafetyCard extends StatelessWidget {
  const _StudentSafetyCard({
    required this.stream,
    required this.onToggleFreeWorkout,
  });

  final Stream<UserProfile?> stream;
  final ValueChanged<bool> onToggleFreeWorkout;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: stream,
      builder: (context, snapshot) {
        final student = snapshot.data;
        if (student == null) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        final parq = student.parq;
        final flagged = parq?.needsMedicalClearance ?? false;
        return Card(
          key: const ValueKey('student-safety-card'),
          color: flagged ? colors.errorContainer : null,
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parq == null
                      ? 'PAR-Q: ainda não respondido'
                      : flagged
                      ? 'PAR-Q: recomendar liberação médica '
                            '(${DateFormat('dd/MM/yyyy').format(parq.answeredDate)})'
                      : 'PAR-Q: sem restrições '
                            '(${DateFormat('dd/MM/yyyy').format(parq.answeredDate)})',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: flagged ? colors.onErrorContainer : null,
                  ),
                ),
                for (final q in parq?.flaggedQuestions ?? const <String>[])
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Text(
                      '• Sim: $q',
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                SwitchListTile(
                  key: const ValueKey('free-workout-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Permitir treino livre',
                    style: TextStyle(
                      color: flagged ? colors.onErrorContainer : null,
                    ),
                  ),
                  subtitle: Text(
                    'Desligado, o aluno só treina pelo seu plano e pelos '
                    'treinos prontos.',
                    style: TextStyle(
                      color: flagged ? colors.onErrorContainer : null,
                    ),
                  ),
                  value: student.freeWorkoutDisabled != true,
                  onChanged: onToggleFreeWorkout,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
