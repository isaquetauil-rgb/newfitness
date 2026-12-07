import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/app/routes/app_router.dart';
import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/app/widgets/drawer_menu_button.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/instructor/presentation/ai_suggestion_sheet.dart';
import 'package:newfitness/features/professional/logic/student_activity.dart';
import 'package:newfitness/features/professional/logic/student_news.dart';
import 'package:newfitness/shared/models/workout.dart';
import 'package:newfitness/features/professional/presentation/professional_dashboard_widgets.dart';
import 'package:newfitness/features/professional/presentation/professional_student_list.dart';
import 'package:newfitness/shared/models/appointment.dart';
import 'package:newfitness/shared/services/firestore_service.dart';
import 'package:newfitness/app/widgets/effects.dart';

/// Painel do personal: resumo dos alunos (quem treinou, quem precisa de
/// atenção), agenda de hoje, atalhos, código de convite e a lista de alunos
/// com a situação de cada um.
class InstructorDashboardScreen extends StatefulWidget {
  const InstructorDashboardScreen({
    super.key,
    this.firestoreService,
    this.clock,
  });

  /// Para testes; no app vem do injetor.
  final FirestoreService? firestoreService;

  /// Para testes: "agora".
  final DateTime Function()? clock;

  @override
  State<InstructorDashboardScreen> createState() =>
      _InstructorDashboardScreenState();
}

class _InstructorDashboardScreenState extends State<InstructorDashboardScreen> {
  late final FirestoreService _db =
      widget.firestoreService ?? getIt<FirestoreService>();

  Stream<List<Map<String, dynamic>>>? _studentsStream;
  Stream<List<Appointment>>? _agendaStream;
  String? _streamsUid;

  // Situação de cada aluno, recalculada quando a lista de alunos muda ou ao
  // puxar para atualizar.
  Future<Map<String, StudentActivity?>>? _activity;
  String _activityKey = '';

  String _query = '';
  StudentListFilter _filter = StudentListFilter.all;

  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  void _ensureStreams(String uid) {
    if (_streamsUid == uid) return;
    _streamsUid = uid;
    _studentsStream = _db.watchStudents(uid);
    _agendaStream = _db.watchAppointmentsForInstructor(uid);
  }

  // Treinos de cada aluno (do último carregamento), para as novidades.
  final Map<String, List<Workout>> _workouts = {};

  Future<Map<String, StudentActivity?>> _loadActivity(List<String> uids) =>
      loadStudentsActivity(uids, (uid) async {
        final workouts = await _db.watchWorkouts(uid).first;
        _workouts[uid] = workouts;
        final plans = await _db.watchTrainingPlans(uid).first;
        return ([for (final w in workouts) w.date], plans.isNotEmpty);
      }, _now);

  Future<Map<String, StudentActivity?>> _activityFor(List<String> uids) {
    final key = (uids.toList()..sort()).join(',');
    if (_activity == null || key != _activityKey) {
      _activityKey = key;
      _activity = _loadActivity(uids);
    }
    return _activity!;
  }

  Future<void> _refresh(List<String> uids) async {
    final next = _loadActivity(uids);
    setState(() => _activity = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider>().profile;
    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _ensureStreams(profile.uid);

    return Scaffold(
      appBar: AppBar(
        leading: const DrawerMenuButton(),
        title: const Text('Painel do personal'),
      ),
      body: ScreenWatermark(
        icon: Icons.groups_outlined,
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _studentsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const _Message(
                'Não foi possível carregar seus alunos. Verifique a conexão e '
                'tente novamente.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final students = snapshot.data!;
            final uids = [for (final s in students) s['uid'] as String];
            return FutureBuilder<Map<String, StudentActivity?>>(
              future: _activityFor(uids),
              builder: (context, activitySnap) => RefreshIndicator(
                onRefresh: () => _refresh(uids),
                child: _body(
                  context,
                  name: profile.name,
                  code: profile.inviteCode ?? '',
                  students: students,
                  activity: activitySnap.data,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context, {
    required String name,
    required String code,
    required List<Map<String, dynamic>> students,
    required Map<String, StudentActivity?>? activity,
  }) {
    final now = _now;
    StudentActivity? activityOf(Map<String, dynamic> s) =>
        activity?[s['uid'] as String];
    final trainedThisWeek = activity?.values
        .where((a) => (a?.countThisWeek ?? 0) > 0)
        .length;
    final trainedToday = activity?.values
        .where(
          (a) =>
              a?.lastActivity != null && daysSince(a!.lastActivity!, now) == 0,
        )
        .length;
    final attention = activity == null
        ? null
        : students
              .where((s) => activityOf(s)?.needsAttentionAt(now) ?? false)
              .length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: staggered([
        DashboardGreeting(
          name: name,
          now: now,
          colors: DashboardColors.instructor,
          icon: Icons.sports_gymnastics,
          message: trainedToday == null
              ? null
              : trainedToday == 0
              ? 'Ninguém treinou hoje ainda'
              : trainedToday == 1
              ? '🔥 1 aluno treinou hoje'
              : '🔥 $trainedToday alunos treinaram hoje',
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DashboardStatTile(
                  key: const ValueKey('stat-students'),
                  value: '${students.length}',
                  label: students.length == 1 ? 'aluno' : 'alunos',
                  icon: Icons.groups_outlined,
                  color: DashboardColors.blue,
                  onTap: () => setState(() => _filter = StudentListFilter.all),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DashboardStatTile(
                  key: const ValueKey('stat-week'),
                  value: trainedThisWeek == null ? '–' : '$trainedThisWeek',
                  label: 'treinaram na semana',
                  icon: Icons.fitness_center,
                  color: DashboardColors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DashboardStatTile(
                  key: const ValueKey('stat-attention'),
                  value: attention == null ? '–' : '$attention',
                  label: 'precisam de atenção',
                  icon: Icons.warning_amber_rounded,
                  color: DashboardColors.orange,
                  highlight: (attention ?? 0) > 0,
                  onTap: () =>
                      setState(() => _filter = StudentListFilter.attention),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _TodayAgendaCard(stream: _agendaStream!, now: now),
        const DashboardSectionTitle('Atalhos'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DashboardQuickAction(
                icon: Icons.copy_all_outlined,
                color: DashboardColors.purple,
                label: 'Modelos de treino',
                onTap: () => context.push(AppRoutes.instructorTemplates),
              ),
            ),
            Expanded(
              child: DashboardQuickAction(
                icon: Icons.video_library_outlined,
                color: DashboardColors.pink,
                label: 'Meus exercícios',
                onTap: () => context.push(AppRoutes.instructorExercises),
              ),
            ),
            Expanded(
              child: DashboardQuickAction(
                icon: Icons.smart_toy_outlined,
                color: DashboardColors.teal,
                label: 'Assistente de IA',
                onTap: () => showAiSuggestionSheet(context),
              ),
            ),
            Expanded(
              child: DashboardQuickAction(
                icon: Icons.event_outlined,
                color: DashboardColors.indigo,
                label: 'Agenda',
                onTap: () => context.push(AppRoutes.agenda),
              ),
            ),
          ],
        ),
        StudentNewsPanel(
          news: activity == null
              ? const []
              : recentStudentNews(
                  workoutsByStudent: {
                    for (final s in students)
                      s['uid'] as String: ?_workouts[s['uid']],
                  },
                  names: {
                    for (final s in students)
                      s['uid'] as String: s['name'] as String? ?? '',
                  },
                  now: now,
                ),
          now: now,
          onOpen: (uid) =>
              _open(context, students.firstWhere((s) => s['uid'] == uid)),
        ),
        ProfessionalHighlights(
          students: students,
          activity: activity,
          now: now,
          one: 'treino',
          many: 'treinos',
          statusLine: studentStatusLine,
          onOpen: (s) => _open(context, s),
        ),
        const SizedBox(height: 16),
        DashboardTipCard(tips: _tips, now: now),
        const SizedBox(height: 12),
        ProfessionalInviteCard(
          code: code,
          shareText:
              'Sou seu personal no NewFitness. Instale o app, entre na sua '
              'conta e, no Perfil, use o meu código de convite: $code',
        ),
        ProfessionalStudentList(
          students: students,
          activity: activity,
          now: now,
          query: _query,
          filter: _filter,
          onQueryChanged: (v) => setState(() => _query = v),
          onFilterChanged: (f) => setState(() => _filter = f),
          statusLine: studentStatusLine,
          onOpen: (s) => _open(context, s),
        ),
      ]),
    );
  }

  void _open(BuildContext context, Map<String, dynamic> s) => context.push(
    AppRoutes.instructorStudent,
    extra: StudentDetailArgs(
      uid: s['uid'] as String,
      name: s['name'] as String? ?? '',
      notes: s['notes'] as String?,
    ),
  );

  static const _tips = [
    'Mande uma mensagem para quem está há mais de uma semana sem treinar: '
        'um "e aí, bora?" faz diferença.',
    'Revise o plano de quem treinou 3 vezes seguidas com a mesma carga: '
        'pode ser hora de progredir.',
    'Use os modelos de treino para montar planos parecidos mais rápido.',
    'Comemore os recordes dos alunos: reconhecimento mantém a constância.',
    'Aluno sem plano não sabe o que fazer: monte um treino simples para '
        'ele começar hoje.',
    'Peça uma avaliação física a cada 6 a 8 semanas para mostrar a '
        'evolução com números.',
    'Vídeo no exercício ajuda o aluno a fazer certo quando você não está '
        'por perto.',
  ];
}

class _TodayAgendaCard extends StatelessWidget {
  const _TodayAgendaCard({required this.stream, required this.now});

  final Stream<List<Appointment>> stream;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<List<Appointment>>(
      stream: stream,
      builder: (context, snapshot) {
        final today = [
          for (final a in snapshot.data ?? const <Appointment>[])
            if (a.status == AppointmentStatus.scheduled &&
                daysSince(a.start, now) == 0)
              a,
        ]..sort((a, b) => a.start.compareTo(b.start));
        String hhmm(DateTime d) =>
            '${d.hour.toString().padLeft(2, '0')}:'
            '${d.minute.toString().padLeft(2, '0')}';
        final text = snapshot.hasError
            ? 'Agenda indisponível agora.'
            : today.isEmpty
            ? 'Nada marcado para hoje.'
            : today.length == 1
            ? '1 compromisso: ${hhmm(today.first.start)} · '
                  '${today.first.studentName}'
            : '${today.length} compromissos · o primeiro às '
                  '${hhmm(today.first.start)}';
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            key: const ValueKey('today-agenda'),
            leading: Icon(Icons.event_available, color: scheme.primary),
            title: const Text('Agenda de hoje'),
            subtitle: Text(text),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.agenda),
          ),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}
