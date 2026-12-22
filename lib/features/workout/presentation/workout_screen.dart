import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:newfitness/features/workout/presentation/coach_sees_notice.dart';
import 'package:newfitness/features/workout/presentation/rest_notice_prompt.dart';
import 'package:newfitness/app/theme/muted_color.dart';
import 'package:newfitness/app/widgets/rename_dialog.dart';

import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/app/widgets/drawer_menu_button.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/home/data/home_widget_updater.dart';
import 'package:newfitness/features/achievements/presentation/achievements_screen.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/body_map/presentation/body_map_screen.dart';
import 'package:newfitness/features/exercises/logic/exercise_pool.dart';
import 'package:newfitness/features/exercises/logic/exercise_provider.dart';
import 'package:newfitness/features/exercises/presentation/exercise_alternatives_sheet.dart';
import 'package:newfitness/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:newfitness/features/health/presentation/free_workout_gate.dart';
import 'package:newfitness/features/instructor/logic/custom_exercise_provider.dart';
import 'package:newfitness/features/notifications/data/come_back_scheduler.dart';
import 'package:newfitness/features/progress/logic/progress_record_provider.dart';
import 'package:newfitness/features/stats/presentation/share_screens.dart';
import 'package:newfitness/features/stats/presentation/workout_photo_screen.dart';
import 'package:newfitness/features/exercises/logic/youtube_search.dart';
import 'package:newfitness/features/workout/logic/plan_share_text.dart';
import 'package:newfitness/features/workout/logic/prescription_format.dart';
import 'package:newfitness/features/workout/logic/today_workout.dart';
import 'package:newfitness/shared/utils/one_rep_max.dart';
import 'package:newfitness/features/workout/logic/progression/suggest_next.dart';
import 'package:newfitness/features/workout/logic/progression/workout_suggestion.dart';
import 'package:newfitness/features/workout/logic/training_plan_provider.dart';
import 'package:newfitness/features/workout/logic/plate_calculator.dart';
import 'package:newfitness/features/workout/logic/warmup.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/exercise.dart';
import 'package:newfitness/shared/models/exercise_progress_record.dart';
import 'package:newfitness/shared/models/logged_exercise.dart';
import 'package:newfitness/shared/models/plan_exercise_order.dart';
import 'package:newfitness/shared/models/plan_set_adjustments.dart';
import 'package:newfitness/shared/models/plate_setup.dart';
import 'package:newfitness/shared/models/sample_exercises.dart';
import 'package:newfitness/shared/models/training_plan.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/shared/models/workout_set.dart';
import 'package:newfitness/shared/models/workout_templates.dart';
import 'package:newfitness/app/widgets/effects.dart';

import 'plate_calculator_sheet.dart';
import 'workout_summary_dialog.dart';
import 'rest_timer_sheet.dart';

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final workout = context.watch<WorkoutProvider>();

    return Scaffold(
      appBar: AppBar(
        leading: const DrawerMenuButton(),
        title: workout.hasActiveWorkout
            ? InkWell(
                key: const ValueKey('rename-workout'),
                onTap: () async {
                  final name = await showRenameDialog(
                    context,
                    title: 'Nome do treino',
                    initial: workout.activeWorkout!.name,
                  );
                  if (name != null) {
                    workout.renameWorkout(name);
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        workout.activeWorkout!.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.edit_outlined, size: 18),
                  ],
                ),
              )
            : const Text('Treino'),
        actions: workout.hasActiveWorkout
            ? [
                IconButton(
                  icon: const Icon(Icons.timer_outlined),
                  tooltip: 'Cronômetro de descanso',
                  onPressed: () => showRestTimerSheet(context),
                ),
                TextButton(
                  onPressed: () => _confirmCancel(context),
                  child: const Text('Cancelar'),
                ),
              ]
            : null,
      ),
      body: ScreenWatermark(
        icon: Icons.timer_outlined,
        child: workout.hasActiveWorkout
            ? Column(
                children: [
                  // Fica fixo no topo enquanto a lista rola.
                  RestTimerBar(controller: workout.restTimer),
                  const Expanded(child: _ActiveWorkoutBody()),
                ],
              )
            : const _StartWorkoutBody(),
      ),
      floatingActionButton: workout.hasActiveWorkout
          ? FloatingActionButton.extended(
              onPressed: workout.isSaving
                  ? null
                  : () => finishActiveWorkout(context),
              icon: workout.isSaving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check),
              label: const Text('Finalizar treino'),
            )
          : null,
    );
  }

  void _confirmCancel(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar treino?'),
        content: const Text('O progresso deste treino será perdido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Voltar'),
          ),
          TextButton(
            onPressed: () {
              context.read<WorkoutProvider>().cancelWorkout();
              Navigator.pop(ctx);
            },
            child: const Text('Cancelar treino'),
          ),
        ],
      ),
    );
  }
}

class _StartWorkoutBody extends StatefulWidget {
  const _StartWorkoutBody();

  @override
  State<_StartWorkoutBody> createState() => _StartWorkoutBodyState();
}

class _StartWorkoutBodyState extends State<_StartWorkoutBody> {
  // Um stream só por aluno: recriá-lo a cada build fazia a tela piscar.
  Stream<List<TrainingPlan>>? _plans;
  String? _plansUid;

  Stream<List<TrainingPlan>> _plansFor(String uid) {
    if (_plans == null || _plansUid != uid) {
      _plansUid = uid;
      _plans = context.read<TrainingPlanProvider>().watchPlans(uid);
    }
    return _plans!;
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user?.uid ?? '';
    if (uid.isEmpty) return _buildBody(context, uid, const []);
    return StreamBuilder<List<TrainingPlan>>(
      stream: _plansFor(uid),
      builder: (context, snapshot) =>
          _buildBody(context, uid, snapshot.data ?? const []),
    );
  }

  Widget _buildBody(
    BuildContext context,
    String uid,
    List<TrainingPlan> plans,
  ) {
    // Séries que o aluno decidiu manter num treino anterior.
    final adjustments =
        context.select<AuthProvider, PlanSetAdjustments?>(
          (a) => a.profile?.planSetAdjustments,
        ) ??
        PlanSetAdjustments.empty;
    final order =
        context.select<AuthProvider, PlanExerciseOrder?>(
          (a) => a.profile?.planExerciseOrder,
        ) ??
        PlanExerciseOrder.empty;
    final studentName = context.select<AuthProvider, String?>(
      (a) => a.profile?.name,
    );
    final today = workoutsOfDay(plans, DateTime.now());

    void start(TrainingPlan plan, int index) =>
        context.read<WorkoutProvider>().startFromPlan(
          uid,
          plan,
          index,
          adjustments: adjustments,
          order: order,
        );

    return ListView(
      padding: today.isEmpty
          ? const EdgeInsets.all(32)
          : const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        for (final (plan, index) in today)
          TodayWorkoutCard(
            plan: plan,
            workoutIndex: index,
            adjustments: adjustments,
            order: order,
            onStart: () => start(plan, index),
          ),
        if (today.isEmpty) ...[
          const Icon(Icons.fitness_center, size: 72, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Nenhum treino em andamento',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          today.isEmpty
              ? 'Escolha um treino pronto, siga o plano do seu personal ou '
                    'monte um treino livre.'
              : 'Quer fazer outro treino hoje?',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.mutedColor),
        ),
        const SizedBox(height: 24),
        Center(
          child: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.workoutTemplates),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('Ver treinos prontos'),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: OutlinedButton.icon(
            key: const ValueKey('start-free-workout'),
            onPressed: () async {
              // Bloqueio do personal e aviso de responsabilidade (uma vez).
              if (!await ensureFreeWorkoutAllowed(context)) return;
              if (context.mounted) {
                context.read<WorkoutProvider>().startWorkout(uid);
              }
            },
            icon: const Icon(Icons.play_arrow),
            label: const Text('Iniciar treino livre'),
          ),
        ),
        if (plans.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Plano do seu personal',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final plan in plans)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  plan.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                key: ValueKey('share-plan-${plan.id}'),
                                tooltip: 'Enviar ficha no WhatsApp',
                                icon: const Icon(Icons.share_outlined),
                                onPressed: () => SharePlus.instance.share(
                                  ShareParams(
                                    text: planShareText(
                                      plan,
                                      studentName: studentName,
                                      adjustments: adjustments,
                                      order: order,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (plan.instructions != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              plan.instructions!,
                              style: TextStyle(color: context.mutedStrongColor),
                            ),
                          ],
                          for (int w = 0; w < plan.workouts.length; w++) ...[
                            const SizedBox(height: 12),
                            const Divider(height: 1),
                            const SizedBox(height: 8),
                            Text(
                              plan.workouts[w].label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            for (final e in order.apply(
                              plan.id,
                              plan.workouts[w].label,
                              plan.workouts[w].exercises,
                              (e) => e.exerciseId,
                            ))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Text(
                                  prescriptionSummaryLine(
                                    e,
                                    adjustedSets: adjustments.setsFor(
                                      plan.id,
                                      plan.workouts[w].label,
                                      e,
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => start(plan, w),
                                icon: const Icon(Icons.play_arrow, size: 18),
                                label: Text(
                                  'Iniciar ${plan.workouts[w].label}',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Treino do dia, já aberto no topo da aba Treino: é só tocar e começar.
class TodayWorkoutCard extends StatelessWidget {
  const TodayWorkoutCard({
    super.key,
    required this.plan,
    required this.workoutIndex,
    required this.onStart,
    this.adjustments = PlanSetAdjustments.empty,
    this.order = PlanExerciseOrder.empty,
  });

  final TrainingPlan plan;
  final int workoutIndex;
  final VoidCallback onStart;
  final PlanSetAdjustments adjustments;
  final PlanExerciseOrder order;

  @override
  Widget build(BuildContext context) {
    final workout = plan.workouts[workoutIndex];
    final colors = Theme.of(context).colorScheme;
    final exercises = order.apply(
      plan.id,
      workout.label,
      workout.exercises,
      (e) => e.exerciseId,
    );
    return Card(
      key: const ValueKey('today-workout'),
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.primary, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'TREINO DE HOJE',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              workout.label,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final (i, e) in exercises.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '${i + 1}. ${prescriptionSummaryLine(e, adjustedSets: adjustments.setsFor(plan.id, workout.label, e))}',
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('start-today-workout'),
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Começar treino de hoje'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveWorkoutBody extends StatefulWidget {
  const _ActiveWorkoutBody();

  @override
  State<_ActiveWorkoutBody> createState() => _ActiveWorkoutBodyState();
}

class _ActiveWorkoutBodyState extends State<_ActiveWorkoutBody> {
  @override
  void initState() {
    super.initState();
    // Antes da primeira série: explica e pede a permissão dos avisos.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askRestNoticePermission(context);
    });
  }

  // Biblioteca privada do instrutor (a própria, se instrutor; a do
  // instrutor vinculado, se aluno) — só para saber se um exercício é
  // unilateral e mostrar "(cada lado)" na prescrição.
  Stream<List<Exercise>>? _customStream;
  String? _customStreamUid;

  Stream<List<Exercise>> _customFor(String uid) {
    if (_customStream == null || _customStreamUid != uid) {
      _customStreamUid = uid;
      _customStream = context.read<CustomExerciseProvider>().watchExercises(
        uid,
      );
    }
    return _customStream!;
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider>().profile;
    final customLibraryUid = profile == null
        ? null
        : profile.role == UserRole.instructor
        ? profile.uid
        : profile.instructorId;
    if (customLibraryUid == null) return _buildList(context, const []);
    return StreamBuilder<List<Exercise>>(
      stream: _customFor(customLibraryUid),
      builder: (context, snapshot) =>
          _buildList(context, snapshot.data ?? const []),
    );
  }

  // Última carga e recorde de cada exercício, para mostrar durante o treino.
  Stream<List<ExerciseProgressRecord>>? _records;
  String? _recordsUid;

  Stream<List<ExerciseProgressRecord>> _recordsFor(String uid) {
    if (_records == null || _recordsUid != uid) {
      _recordsUid = uid;
      try {
        _records = context.read<ProgressRecordProvider>().watchRecords(uid);
      } on ProviderNotFoundException {
        _records = const Stream.empty();
      }
    }
    return _records!;
  }

  /// Texto do bi-set/tri-set no card do exercício, ou `null` se sozinho.
  String? _supersetText(WorkoutProvider provider, int index) {
    final group = provider.supersetGroupOf(index);
    if (group == null) return null;
    final members = provider.supersetMembers(index);
    if (members.length < 2) return null;
    final pos = members.indexOf(index) + 1;
    final last = pos == members.length;
    return '${supersetLabel(group, members.length)} · $pos de '
        '${members.length} — '
        '${last ? 'depois deste, descanse' : 'sem descanso, vá para o próximo'}';
  }

  // Treinos já salvos, para a sugestão de carga.
  Stream<List<Workout>>? _history;
  String? _historyUid;

  Stream<List<Workout>> _historyFor(String uid) {
    if (_history == null || _historyUid != uid) {
      _historyUid = uid;
      try {
        _history = context.read<WorkoutProvider>().watchHistory(uid);
      } catch (_) {
        _history = const Stream.empty();
      }
    }
    return _history!;
  }

  Widget _buildList(BuildContext context, List<Exercise> custom) {
    final uid = context.read<AuthProvider>().user?.uid;
    if (uid == null) {
      return _buildExercises(context, custom, const {}, const []);
    }
    return StreamBuilder<List<ExerciseProgressRecord>>(
      stream: _recordsFor(uid),
      builder: (context, records) => StreamBuilder<List<Workout>>(
        stream: _historyFor(uid),
        builder: (context, history) => _buildExercises(context, custom, {
          for (final record in records.data ?? const <ExerciseProgressRecord>[])
            record.exerciseId: record,
        }, history.data ?? const []),
      ),
    );
  }

  Widget _buildExercises(
    BuildContext context,
    List<Exercise> custom,
    Map<String, ExerciseProgressRecord> records,
    List<Workout> history,
  ) {
    final provider = context.watch<WorkoutProvider>();
    final exercises = provider.activeWorkout!.exercises;
    // Marcas de antes do treino, para comemorar recordes (não notifica).
    provider.setRecordBaselines({
      for (final r in records.values) r.exerciseId: r.baseline,
    });
    final global = context.watch<ExerciseProvider>().exercises;
    final library = <String, Exercise>{
      for (final e in [
        ...(global.isNotEmpty ? global : sampleExercises),
        ...custom,
      ])
        e.id: e,
    };
    // Exercícios com barra e anilhas: ganham a calculadora no campo de peso.
    final barbellIds = {
      for (final e in library.values)
        if (e.equipment.trim().toLowerCase() == 'barra' &&
            e.loadUnit != 'peso do corpo' &&
            !e.tracksDuration &&
            !e.tracksDistance)
          e.id,
    };
    final unilateralIds = {
      for (final e in library.values)
        if (e.isUnilateral) e.id,
    };

    // Sugestão de carga por exercício; preenche os campos uma vez.
    final suggestions = <int, ProgressionSuggestion>{};
    if (history.isNotEmpty) {
      final plateSetup =
          context.read<AuthProvider>().profile?.plateSetup ??
          const PlateSetup();
      for (int i = 0; i < exercises.length; i++) {
        final s = suggestionForLogged(
          exercises[i],
          history,
          library: library[exercises[i].exerciseId],
        );
        if (s == null) continue;
        // Barra: carga que fecha com as anilhas (sem passar da sugestão).
        suggestions[i] = barbellIds.contains(exercises[i].exerciseId)
            ? fitSuggestionToPlates(s, plateSetup)
            : s;
      }
      if (suggestions.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final p = context.read<WorkoutProvider>();
          if (!p.hasActiveWorkout) return;
          suggestions.forEach(
            (i, s) => p.prefillSuggestion(i, s.weightKg, s.targetReps),
          );
        });
      }
    }

    final profile = context.read<AuthProvider>().profile;
    final followsCoachPlan =
        profile?.role == UserRole.student &&
        (profile?.instructorId ?? '').isNotEmpty &&
        exercises.any((e) => e.prescription != null) &&
        !(provider.activeWorkout!.source?.planId.startsWith(
              templatePlanPrefix,
            ) ??
            false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        if (followsCoachPlan) const CoachSeesNotice(),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Preencha cada série e toque em Finalizar treino para salvar.',
            style: TextStyle(color: context.mutedColor),
          ),
        ),
        if (provider.isOrderChanged)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('restore-teacher-order'),
              onPressed: () {
                FocusScope.of(context).unfocus();
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                provider.restoreTeacherOrder();
                _saveExerciseOrder(context, null);
              },
              icon: const Icon(Icons.restart_alt, size: 18),
              label: Text(
                provider.activeWorkout!.source!.planId.startsWith(
                      templatePlanPrefix,
                    )
                    ? 'Voltar à ordem original'
                    : 'Voltar à ordem do professor',
              ),
            ),
          ),
        for (int i = 0; i < exercises.length; i++)
          // A chave amarra cada card (e os campos de texto dentro dele) ao
          // exercício, não à posição — sem ela, remover um exercício fazia
          // os cards seguintes exibirem os valores digitados no anterior.
          _ExerciseCard(
            key: ObjectKey(exercises[i]),
            exerciseIndex: i,
            exercise: exercises[i],
            record: records[exercises[i].exerciseId],
            libraryExercise: library[exercises[i].exerciseId],
            suggestion: suggestions[i],
            superset: _supersetText(provider, i),
            isUnilateral: unilateralIds.contains(exercises[i].exerciseId),
            isBarbell: barbellIds.contains(exercises[i].exerciseId),
            isTimed: isTimedExercise(
              exercises[i],
              library: library[exercises[i].exerciseId],
            ),
            isTemplate:
                provider.activeWorkout!.source?.planId.startsWith(
                  templatePlanPrefix,
                ) ??
                false,
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final exercise = await context.push<Exercise>(
              AppRoutes.workoutExercisePicker,
            );
            if (exercise != null && context.mounted) {
              context.read<WorkoutProvider>().addExercise(exercise);
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Adicionar exercício'),
        ),
      ],
    );
  }
}

/// Guarda a ordem dos exercícios para os próximos treinos ([ids] `null` =
/// ordem do professor). Treino livre não tem o que guardar.
Future<void> _saveExerciseOrder(BuildContext context, List<String>? ids) async {
  final source = context.read<WorkoutProvider>().activeWorkout?.source;
  if (source == null || source.planId.isEmpty) return;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await context.read<AuthProvider>().savePlanExerciseOrder(
    source.planId,
    source.subWorkoutLabel,
    ids,
  );
  if (!ok) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'A ordem vale para o treino de hoje, mas não foi possível '
          'guardá-la para os próximos.',
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final int exerciseIndex;
  final LoggedExercise exercise;

  /// O exercício na biblioteca (vídeo e instruções), se existir.
  final Exercise? libraryExercise;

  /// O exercício REALIZADO é unilateral (mostra "(cada lado)" na
  /// prescrição; o modelo da série não muda).
  final bool isUnilateral;

  /// Veio de um treino pronto: a meta é sugestão, não prescrição.
  final bool isTemplate;

  /// Histórico deste exercício, para mostrar a última carga.
  final ExerciseProgressRecord? record;

  /// Sugestão de carga para hoje (já preenchida nos campos).
  final ProgressionSuggestion? suggestion;

  /// "Bi-set A · 1 de 2 — alterne; descanso depois do último", ou `null`.
  final String? superset;

  /// Exercício com barra: mostra a calculadora de anilhas no peso.
  final bool isBarbell;

  /// Exercício medido em segundos: a coluna "Reps" vira "Seg".
  final bool isTimed;

  const _ExerciseCard({
    super.key,
    required this.exerciseIndex,
    required this.exercise,
    this.libraryExercise,
    this.isUnilateral = false,
    this.isTemplate = false,
    this.record,
    this.suggestion,
    this.superset,
    this.isBarbell = false,
    this.isTimed = false,
  });

  /// Sobe/desce o exercício e guarda a ordem para os próximos treinos.
  void _move(BuildContext context, {required bool up}) {
    FocusScope.of(context).unfocus();
    // O "Desfazer" de uma série usa a posição do exercício, que muda agora.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final provider = context.read<WorkoutProvider>();
    provider.moveExercise(exerciseIndex, up: up);
    _saveExerciseOrder(
      context,
      provider.isOrderChanged ? provider.planOrderNow : null,
    );
  }

  /// "Como fazer": a ficha do exercício (vídeo e instruções) ou, se ela não
  /// tem vídeo nem instruções, a busca no YouTube.
  Future<void> _howTo(BuildContext context) async {
    final e = libraryExercise;
    if (e != null && (e.videoUrl.isNotEmpty || e.instructions.isNotEmpty)) {
      // Por cima do treino (a rota da biblioteca trocaria de aba).
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => ExerciseDetailScreen(exercise: e),
        ),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(
      youtubeSearchUri(exercise.exerciseName),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o YouTube.')),
      );
    }
  }

  Future<void> _generateWarmup(BuildContext context) async {
    // Fecha o teclado antes de mexer na lista: o campo em foco muda de
    // posição quando as séries de aquecimento entram.
    FocusScope.of(context).unfocus();
    final provider = context.read<WorkoutProvider>();
    final messenger = ScaffoldMessenger.of(context);
    void notify(String text) => messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), content: Text(text)),
      );

    final work = provider.workWeight(exerciseIndex);
    if (work == null) {
      notify('Preencha a carga da série de trabalho para gerar o aquecimento.');
      return;
    }
    final options = warmupOptions(work);
    if (options.isEmpty) {
      notify('Carga leve: não precisa de série de aquecimento.');
      return;
    }
    final count = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Quantas séries de aquecimento?',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'São séries leves, marcadas com "A", para preparar o corpo. '
                  'Não contam no total do treino.',
                ),
              ),
              for (final sets in options)
                ListTile(
                  key: ValueKey('warmup-option-${sets.length}'),
                  leading: CircleAvatar(child: Text('${sets.length}')),
                  title: Text(
                    sets.length == 1 ? '1 série' : '${sets.length} séries',
                  ),
                  subtitle: Text(_warmupText(sets)),
                  onTap: () => Navigator.pop(ctx, sets.length),
                ),
            ],
          ),
        ),
      ),
    );
    if (count == null) return;
    final added = provider.generateWarmup(exerciseIndex, count: count).count;
    if (added == 0) return;
    notify(
      added == 1
          ? '1 série de aquecimento adicionada.'
          : '$added séries de aquecimento adicionadas.',
    );
  }

  static String _warmupText(List<WorkoutSet> sets) =>
      sets.map((s) => '${formatKg(s.weightKg)} × ${s.reps}').join(' · ');

  Future<void> _removeWarmup(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final last = exercise.sets.lastIndexWhere((s) => s.isWarmup);
    final warmups = exercise.sets.where((s) => s.isWarmup).toList();
    if (warmups.length <= 1) {
      if (last >= 0) deleteSet(context, exerciseIndex, last);
      return;
    }
    final all = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('remove-one-warmup'),
              leading: const Icon(Icons.remove),
              title: const Text('Tirar uma'),
              subtitle: Text('Sai a de ${_warmupText([warmups.last])}'),
              onTap: () => Navigator.pop(ctx, false),
            ),
            ListTile(
              key: const ValueKey('remove-all-warmup'),
              leading: const Icon(Icons.close),
              title: Text('Tirar as ${warmups.length}'),
              onTap: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (all == null || !context.mounted) return;
    if (!all) {
      deleteSet(context, exerciseIndex, last);
      return;
    }
    final provider = context.read<WorkoutProvider>();
    final removed = provider.removeWarmup(exerciseIndex);
    if (removed.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text('${removed.length} séries de aquecimento retiradas.'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => provider.restoreSets(exerciseIndex, removed),
          ),
        ),
      );
  }

  /// Apaga a série [setIndex] e oferece "Desfazer".
  static void deleteSet(BuildContext context, int exerciseIndex, int setIndex) {
    FocusScope.of(context).unfocus();
    final provider = context.read<WorkoutProvider>();
    final removed = provider.removeSet(exerciseIndex, setIndex);
    if (removed == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          // Com botão, o Flutter deixa o aviso aberto para sempre.
          persist: false,
          content: Text(
            removed.isWarmup
                ? 'Série de aquecimento excluída.'
                : 'Série excluída.',
          ),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () =>
                provider.insertSet(exerciseIndex, setIndex, removed),
          ),
        ),
      );
  }

  Future<void> _renameExercise(BuildContext context) async {
    final provider = context.read<WorkoutProvider>();
    final name = await showRenameDialog(
      context,
      title: 'Nome do exercício neste treino',
      initial: exercise.exerciseName,
    );
    if (name != null) provider.renameExercise(exerciseIndex, name);
  }

  void _explainSuggestion(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Por que essa carga?'),
        content: Text(
          '${suggestion!.reason}\n\nÉ só uma sugestão: ajuste peso e reps '
          'como fizer sentido para você hoje.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  Future<void> _swapExercise(BuildContext context) async {
    final provider = context.read<WorkoutProvider>();
    // Para achar o exercício atual, a lista completa; para as opções, sem
    // as versões gerais que o personal dono já tem como próprias.
    final all = await loadExercisePool(context);
    if (!context.mounted) return;
    final pool = await loadExercisePool(context, hideOwnerDuplicates: true);
    if (!context.mounted) return;
    final current = all.firstWhere(
      (e) => e.id == exercise.exerciseId,
      orElse: () => Exercise(
        id: exercise.exerciseId,
        name: exercise.exerciseName,
        muscleGroup: '',
        equipment: '',
        description: '',
        videoUrl: '',
      ),
    );
    final chosen = await showExerciseAlternativesSheet(
      context,
      current: current,
      pool: pool,
    );
    if (chosen != null && context.mounted) {
      provider.substituteExercise(exerciseIndex, chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<WorkoutProvider>();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    exercise.exerciseName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('rename-exercise-$exerciseIndex'),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Renomear exercício',
                  onPressed: () => _renameExercise(context),
                ),
                IconButton(
                  icon: const Icon(Icons.swap_horiz, size: 20),
                  tooltip: 'Trocar exercício',
                  onPressed: () => _swapExercise(context),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => provider.removeExercise(exerciseIndex),
                ),
              ],
            ),
            Row(
              children: [
                TextButton.icon(
                  key: ValueKey('how-to-$exerciseIndex'),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _howTo(context),
                  icon: const Icon(Icons.play_circle_outline, size: 20),
                  label: const Text('Como fazer'),
                ),
                const Spacer(),
                IconButton(
                  key: ValueKey('move-up-$exerciseIndex'),
                  tooltip: 'Subir exercício',
                  icon: const Icon(Icons.keyboard_arrow_up, size: 24),
                  onPressed: provider.canMoveExercise(exerciseIndex, up: true)
                      ? () => _move(context, up: true)
                      : null,
                ),
                IconButton(
                  key: ValueKey('move-down-$exerciseIndex'),
                  tooltip: 'Descer exercício',
                  icon: const Icon(Icons.keyboard_arrow_down, size: 24),
                  onPressed: provider.canMoveExercise(exerciseIndex, up: false)
                      ? () => _move(context, up: false)
                      : null,
                ),
              ],
            ),
            if (superset != null)
              Padding(
                key: const ValueKey('superset-label'),
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  superset!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                ),
              ),
            if (exercise.replacedExerciseName != null)
              Text(
                'No lugar de ${exercise.replacedExerciseName}',
                style: TextStyle(fontSize: 12, color: context.mutedColor),
              ),
            if (isTimed && (record?.bestSeconds ?? 0) > 0)
              Text(
                'Recorde de tempo: ${formatSeconds(record!.bestSeconds!)}',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else if (record != null && record!.lastLoadKg > 0)
              Text(
                'Última vez: ${formatKg(record!.lastLoadKg)} · '
                'recorde: ${formatKg(record!.bestLoadKg)}',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (suggestion != null)
              Row(
                key: const ValueKey('load-suggestion'),
                children: [
                  Expanded(
                    child: Text(
                      'Sugestão de hoje: ${formatKg(suggestion!.weightKg)} × '
                      '${suggestion!.targetReps}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.info_outline, size: 20),
                    tooltip: 'Por que essa carga?',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _explainSuggestion(context),
                  ),
                ],
              ),
            if (exercise.prescription != null) ...[
              const SizedBox(height: 8),
              _PrescriptionBlock(
                exercise: exercise,
                isUnilateral: isUnilateral,
                isTemplate: isTemplate,
              ),
              const SizedBox(height: 12),
              Text(
                'Realizado',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.mutedStrongColor,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(
                  width: 32,
                  child: Text('Nº', style: TextStyle(color: Colors.grey)),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      isTimed ? 'Kg (opcional)' : 'Kg',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
                if (isBarbell) const SizedBox(width: _plateButtonWidth),
                const SizedBox(width: 8),
                Expanded(
                  child: Center(
                    child: Text(
                      isTimed ? 'Segundos' : 'Reps',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
            for (int s = 0; s < exercise.sets.length; s++)
              Dismissible(
                key: ObjectKey(exercise.sets[s]),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                onDismissed: (_) =>
                    _ExerciseCard.deleteSet(context, exerciseIndex, s),
                child: _SetRow(
                  exerciseIndex: exerciseIndex,
                  setIndex: s,
                  isBarbell: isBarbell,
                  isTimed: isTimed,
                  repsHint: exercise.prescription?.targetReps.trim() ?? '',
                  // Numera só as séries de trabalho (aquecimento mostra "A").
                  setNumber: exercise.sets
                      .take(s + 1)
                      .where((x) => !x.isWarmup)
                      .length,
                ),
              ),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => provider.addSet(exerciseIndex),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Adicionar série'),
                ),
                if (exercise.sets.isNotEmpty)
                  TextButton.icon(
                    key: const ValueKey('remove-last-set'),
                    onPressed: () => _ExerciseCard.deleteSet(
                      context,
                      exerciseIndex,
                      exercise.sets.length - 1,
                    ),
                    icon: const Icon(Icons.remove, size: 18),
                    label: const Text('Excluir série'),
                  ),
                // Aquecimento por carga não se aplica a exercício por tempo.
                if (!isTimed && exercise.sets.any((x) => x.isWarmup))
                  TextButton.icon(
                    key: const ValueKey('remove-warmup'),
                    onPressed: () => _removeWarmup(context),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Tirar aquecimento'),
                  )
                else if (!isTimed)
                  TextButton.icon(
                    key: const ValueKey('generate-warmup'),
                    onPressed: () => _generateWarmup(context),
                    icon: const Icon(
                      Icons.local_fire_department_outlined,
                      size: 18,
                    ),
                    label: const Text('Gerar aquecimento'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Meta do plano para este exercício — só apresentação do que o instrutor
/// prescreveu. Não preenche os campos de execução e não compara com o
/// realizado.
class _PrescriptionBlock extends StatelessWidget {
  const _PrescriptionBlock({
    required this.exercise,
    required this.isUnilateral,
    this.isTemplate = false,
  });

  final LoggedExercise exercise;
  final bool isUnilateral;
  final bool isTemplate;

  @override
  Widget build(BuildContext context) {
    final p = exercise.prescription!;
    final load = prescriptionLoad(p);
    final notes = p.notes?.trim();
    final label = isTemplate ? 'Sugerido' : 'Prescrito';
    final title = exercise.prescriptionMatchesExercise
        ? label
        : '$label para ${p.exerciseName}';
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Container(
      key: const ValueKey('prescription-block'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(prescriptionSetsReps(p, unilateral: isUnilateral)),
          if (load != null) Text(load),
          Row(
            children: [
              Expanded(child: Text(prescriptionRest(p))),
              TextButton.icon(
                onPressed: () =>
                    showRestTimerSheet(context, initialSeconds: p.restSeconds),
                icon: const Icon(Icons.timer_outlined, size: 18),
                label: const Text('Descansar'),
              ),
            ],
          ),
          if (notes != null && notes.isNotEmpty)
            Text(
              notes,
              style: TextStyle(fontStyle: FontStyle.italic, color: muted),
            ),
        ],
      ),
    );
  }
}

/// Comemora um recorde: banner "Novo recorde!" no topo por alguns segundos
/// e uma vibração leve.
@visibleForTesting
void showRecordBanner(
  BuildContext context,
  WorkoutSet set,
  List<PersonalRecordKind> kinds,
) {
  HapticFeedback.lightImpact();
  final messenger = ScaffoldMessenger.of(context);
  final e1rm = epley1rm(set.weightKg, set.reps);
  final parts = [
    if (kinds.contains(PersonalRecordKind.load))
      'maior carga: ${formatKg(set.weightKg)}',
    if (kinds.contains(PersonalRecordKind.duration))
      'maior tempo: ${formatSeconds(set.seconds)}',
    if (kinds.contains(PersonalRecordKind.e1rm) && e1rm != null)
      '1RM estimado: ${formatKg(roundKg(e1rm))}',
  ];
  messenger
    ..hideCurrentMaterialBanner()
    ..showMaterialBanner(
      MaterialBanner(
        key: const ValueKey('record-banner'),
        leading: const Icon(Icons.emoji_events_outlined),
        content: Text('Novo recorde! ${parts.join(' · ')}'),
        actions: [
          TextButton(
            onPressed: messenger.hideCurrentMaterialBanner,
            child: const Text('OK'),
          ),
        ],
      ),
    );
  // Só esconde se nenhum recorde mais novo tomou o lugar deste banner.
  final shown = ++_recordBannerSeq;
  Timer(const Duration(seconds: 4), () {
    if (shown != _recordBannerSeq) return;
    try {
      messenger.hideCurrentMaterialBanner();
    } catch (_) {}
  });
}

int _recordBannerSeq = 0;

/// Largura do botão da calculadora de anilhas na linha da série.
const double _plateButtonWidth = 40;

class _SetRow extends StatelessWidget {
  final int exerciseIndex;
  final int setIndex;
  final int setNumber;
  final bool isBarbell;
  final bool isTimed;

  /// Meta de reps do plano (ex.: "10-12"), mostrada no campo vazio. A pessoa
  /// digita quantas fez.
  final String repsHint;

  const _SetRow({
    required this.exerciseIndex,
    required this.setIndex,
    required this.setNumber,
    this.isBarbell = false,
    this.isTimed = false,
    this.repsHint = '',
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final set = context
        .watch<WorkoutProvider>()
        .activeWorkout!
        .exercises[exerciseIndex]
        .sets[setIndex];

    // Barra: se o peso digitado não fecha com as anilhas da academia, só
    // avisa o mais perto (o peso não muda sozinho).
    PlateLoad? plates;
    if (isBarbell && set.weightKg > 0) {
      final setup =
          context.watch<AuthProvider>().profile?.plateSetup ??
          const PlateSetup();
      final load = loadPlates(set.weightKg, setup);
      if (!load.exact && !load.belowBar) plates = load;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 32,
                child: PopupMenuButton<SetType>(
                  key: ValueKey('set-type-$exerciseIndex-$setIndex'),
                  tooltip: 'Tipo da série',
                  initialValue: set.type,
                  padding: EdgeInsets.zero,
                  onSelected: (t) =>
                      provider.setSetType(exerciseIndex, setIndex, t),
                  itemBuilder: (_) => [
                    for (final t in SetType.values)
                      PopupMenuItem(value: t, child: Text(t.label)),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      onTap: () => _ExerciseCard.deleteSet(
                        context,
                        exerciseIndex,
                        setIndex,
                      ),
                      child: const Text('Excluir esta série'),
                    ),
                  ],
                  child: Text(
                    set.type == SetType.normal
                        ? '$setNumber'
                        : set.isWarmup
                        ? 'A'
                        : '$setNumber${set.type.letter}',
                    style: TextStyle(
                      fontWeight: set.type == SetType.normal
                          ? null
                          : FontWeight.w700,
                      color: set.isWarmup
                          ? Theme.of(context).colorScheme.onSurfaceVariant
                          : set.type == SetType.normal
                          ? null
                          : Theme.of(context).colorScheme.tertiary,
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.dotted,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _NumberField(
                  suggested: set.suggested,
                  decimal: true,
                  initialValue: set.weightKg == 0
                      ? ''
                      : set.weightKg
                            .toString()
                            .replaceFirst(RegExp(r'\.0$'), '')
                            .replaceAll('.', ','),
                  onChanged: (v) => provider.updateSet(
                    exerciseIndex,
                    setIndex,
                    // aceita vírgula (teclado pt-BR): "22,5" → 22.5
                    weightKg:
                        double.tryParse(v.trim().replaceAll(',', '.')) ?? 0,
                  ),
                ),
              ),
              // Calculadora de anilhas: botão próprio, fora do campo, para o
              // toque não ir para o texto. Só lê o peso; ele só muda se o aluno
              // tocar em "Usar X kg" na folha.
              if (isBarbell)
                SizedBox(
                  width: _plateButtonWidth,
                  child: IconButton(
                    key: ValueKey('plates-$exerciseIndex-$setIndex'),
                    tooltip: 'Anilhas de cada lado',
                    icon: const Icon(Icons.calculate_outlined, size: 20),
                    onPressed: set.weightKg > 0
                        ? () {
                            FocusScope.of(context).unfocus();
                            showPlateCalculator(
                              context,
                              weightKg: set.weightKg,
                              onUse: (kg) => provider.updateSet(
                                exerciseIndex,
                                setIndex,
                                weightKg: kg,
                              ),
                            );
                          }
                        : null,
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                // Exercício por tempo: o número é a duração em segundos.
                child: isTimed
                    ? _NumberField(
                        initialValue: set.seconds == 0 ? '' : '${set.seconds}',
                        onChanged: (v) => provider.updateSet(
                          exerciseIndex,
                          setIndex,
                          seconds: int.tryParse(v.trim()) ?? 0,
                        ),
                      )
                    : _NumberField(
                        suggested: set.suggested,
                        hint: set.isWarmup ? '' : repsHint,
                        initialValue: set.reps == 0 ? '' : set.reps.toString(),
                        onChanged: (v) => provider.updateSet(
                          exerciseIndex,
                          setIndex,
                          reps: int.tryParse(v.trim()) ?? 0,
                        ),
                      ),
              ),
              SizedBox(
                width: 40,
                child: Checkbox(
                  value: set.completed,
                  onChanged: (v) {
                    if (v == true && !WorkoutProvider.canComplete(set)) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            duration: const Duration(seconds: 2),
                            content: Text(
                              isTimed
                                  ? 'Preencha os segundos antes de marcar.'
                                  : 'Preencha as repetições antes de marcar.',
                            ),
                          ),
                        );
                      return;
                    }
                    final records = provider.updateSet(
                      exerciseIndex,
                      setIndex,
                      completed: v ?? false,
                    );
                    if (records.isNotEmpty) {
                      showRecordBanner(context, set, records);
                    }
                  },
                ),
              ),
            ],
          ),
          if (plates != null)
            Padding(
              key: ValueKey('plates-hint-$exerciseIndex-$setIndex'),
              padding: const EdgeInsets.only(left: 32, top: 2),
              child: Text(
                'Não fecha com suas anilhas. O mais perto é '
                '${formatKg(plates.achievedKg)} (toque na calculadora para '
                'usar).',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Campo numérico de uma série. Acompanha o valor do modelo quando ele muda
/// por fora (ex.: a sugestão de carga chega depois de a tela abrir), sem
/// atrapalhar quem está digitando ("22," continua "22,").
class _NumberField extends StatefulWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;

  /// Valor ainda é só a sugestão: aparece mais apagado.
  final bool suggested;

  /// Aceita casas decimais (peso). Reps e segundos são inteiros.
  final bool decimal;

  /// Texto apagado no campo vazio (ex.: meta "10-12").
  final String hint;

  const _NumberField({
    required this.initialValue,
    required this.onChanged,
    this.suggested = false,
    this.decimal = false,
    this.hint = '',
  });

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final _controller = TextEditingController(text: widget.initialValue);

  static double? _parse(String v) =>
      double.tryParse(v.trim().replaceAll(',', '.'));

  @override
  void didUpdateWidget(covariant _NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = widget.initialValue;
    // Vazio e 0 são o mesmo valor no modelo: sem isso, digitar "0,5"
    // apagaria o "0" no meio.
    if ((_parse(_controller.text) ?? 0) != (_parse(incoming) ?? 0)) {
      _controller.text = incoming;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      textAlign: TextAlign.center,
      style: widget.suggested
          ? TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)
          : null,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        hintText: widget.hint.isEmpty ? null : widget.hint,
      ),
      onChanged: widget.onChanged,
    );
  }
}

/// Finaliza o treino em andamento: valida, salva (com o fim real do treino),
/// envia ao Health Connect/Apple Saúde, avisa conquistas e mostra o resumo.
/// Usado pelo botão "Finalizar treino" e pelo aviso de treino esquecido.
Future<void> finishActiveWorkout(BuildContext context) async {
  final provider = context.read<WorkoutProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final exercises = provider.activeWorkout!.exercises;
  if (exercises.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Adicione ao menos um exercício antes de finalizar.'),
      ),
    );
    return;
  }

  // Sem séries o treino não é salvo: avisa antes de ele sumir.
  if (!WorkoutProvider.hasRealizedSets(exercises)) {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nenhuma série preenchida'),
        content: const Text(
          'Para salvar, preencha o peso ou as repetições, ou marque a '
          'série como feita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sair sem salvar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar treino'),
          ),
        ],
      ),
    );
    if (discard != true) return;
    await provider.finishWorkout();
    return;
  }

  // Séries sugeridas e não marcadas não entram no histórico: avisa, para o
  // personal não receber um treino quase vazio por esquecimento.
  final unmarked = WorkoutProvider.unmarkedSuggestedSets(exercises);
  if (unmarked > 0) {
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('unmarked-sets-dialog'),
        title: Text(
          unmarked == 1
              ? '1 série não foi marcada'
              : '$unmarked séries não foram marcadas',
        ),
        content: Text(
          '${unmarked == 1 ? 'Ela não vai' : 'Elas não vão'} para o '
          'histórico nem para o seu personal. Se você fez, volte e toque no '
          'quadradinho de cada série.',
        ),
        actions: [
          TextButton(
            key: const Key('unmarked-save-anyway'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar só as marcadas'),
          ),
          FilledButton(
            key: const Key('unmarked-back'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar ao treino'),
          ),
        ],
      ),
    );
    if (save != true || !context.mounted) return;
  }

  // Biblioteca (com arquivados) para gravar o retrato dos músculos. Se não
  // carregar a tempo, o treino é salvo sem retrato (o mapa usa a
  // biblioteca, como nos treinos antigos).
  Exercise? Function(String)? lookup;
  try {
    lookup = await loadExerciseLookup(context)
        .timeout(const Duration(seconds: 5));
  } catch (_) {}
  if (!context.mounted) return;
  await _askToKeepSetChanges(context);
  if (!context.mounted) return;
  final result = await provider.finishWorkout(lookup: lookup);
  if (!context.mounted) return;
  if (result == WorkoutFinishResult.saved) {
    final saved = provider.lastSaved!;
    final records = provider.lastSavedRecords;
    if (provider.lastSavedOffline) {
      messenger.showSnackBar(
        const SnackBar(
          key: Key('workout-saved-offline'),
          content: Text(
            'Sem internet: o treino ficou salvo no celular e vai para a '
            'nuvem sozinho quando a conexão voltar.',
          ),
        ),
      );
    }
    // Health Connect / Apple Saúde (se ligado): cópia, não bloqueia.
    unawaited(healthSyncOrNull?.onWorkoutFinished(saved));
    // Conquistas novas: grava no perfil e avisa antes do resumo.
    final earned = await syncAchievementsAfterWorkout(context, saved);
    if (!context.mounted) return;
    if (earned.isNotEmpty) await showAchievementsEarned(context, earned);
    if (!context.mounted) return;
    // Histórico (do cache, funciona sem internet) para comparar com a
    // última vez. Se não vier a tempo, o resumo sai sem a comparação.
    var history = const <Workout>[];
    try {
      history = await provider
          .watchHistory(saved.userId)
          .first
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (!context.mounted) return;
    final profile = context.read<AuthProvider>().profile;
    final updated = [...history.where((w) => w.id != saved.id), saved];
    unawaited(
      rescheduleComeBack(
        updated,
        weeklyGoal: profile?.effectiveWeeklyGoal ?? defaultWeeklyGoal,
        goalForWeek: profile?.goalSchedule.goalFor,
      ),
    );
    unawaited(
      updateHomeWidget(
        updated,
        weeklyGoal: profile?.effectiveWeeklyGoal ?? defaultWeeklyGoal,
        goalForWeek: profile?.goalSchedule.goalFor,
      ),
    );
    _showSavedSummary(context, saved, records, history);
  } else if (result == WorkoutFinishResult.failed) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível salvar o treino. Verifique a conexão e tente '
          'de novo. Nada foi perdido.',
        ),
      ),
    );
  }
}

/// Treino do plano em que o aluno acrescentou ou tirou séries: pergunta se
/// a mudança vale também para os próximos treinos. "Só hoje" (ou fechar)
/// não grava nada.
Future<void> _askToKeepSetChanges(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final provider = context.read<WorkoutProvider>();
  final source = provider.activeWorkout?.source;
  if (source == null || auth.profile == null) return;
  final changes = provider.pendingSetChanges(auth.profile!.planSetAdjustments);
  if (changes.isEmpty) return;
  final keep = await showDialog<bool>(
    context: context,
    builder: (ctx) => KeepSetChangesDialog(changes: changes),
  );
  if (keep != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await auth.savePlanSetAdjustments(
    source.planId,
    source.subWorkoutLabel,
    changes,
  );
  if (!ok) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível guardar as séries para o próximo treino. '
          'O treino de hoje é salvo normalmente.',
        ),
      ),
    );
  }
}

/// Lista as mudanças de séries e pergunta se valem para os próximos
/// treinos. Devolve `true` (manter) ou `false` (só hoje).
class KeepSetChangesDialog extends StatelessWidget {
  const KeepSetChangesDialog({super.key, required this.changes});

  final List<SetCountChange> changes;

  static String describe(SetCountChange c) {
    final diff = c.after - c.before;
    final what = diff > 0
        ? '+$diff série${diff == 1 ? '' : 's'}'
        : '${diff.abs()} série${diff == -1 ? '' : 's'} a menos';
    final plan = c.backToPlan ? ' (volta ao plano)' : '';
    return '${c.exerciseName}: ${c.before} → ${c.after} ($what)$plan';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.tune_rounded),
      title: const Text('Manter as séries no próximo treino?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Você mudou a quantidade de séries:'),
            const SizedBox(height: 8),
            for (final c in changes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• ${describe(c)}'),
              ),
            const SizedBox(height: 12),
            Text(
              'Se o personal mudar o plano, vale o que ele prescrever.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('keep-sets-today'),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Só hoje'),
        ),
        FilledButton(
          key: const Key('keep-sets-save'),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Manter'),
        ),
      ],
    );
  }
}

void _showSavedSummary(
  BuildContext context,
  Workout saved,
  List<PersonalRecord> records,
  List<Workout> history,
) {
  // O resumo entra primeiro; o confete cai por cima dele.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) {
      showConfetti(context, pieces: records.isEmpty ? 60 : 110);
    }
  });
  showWorkoutSummary(
    context,
    saved: saved,
    records: records,
    history: history,
    onShare: () => openWorkoutShare(context, saved, records),
    onPhoto: () => openWorkoutPhoto(context, saved),
    onOpenHistory: () => context.go(AppRoutes.progress),
  );
}
