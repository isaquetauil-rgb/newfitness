import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/features/achievements/logic/achievements.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/home/logic/week_summary.dart';
import 'package:newfitness/features/stats/logic/record_history.dart';
import 'package:newfitness/features/workout/logic/workout_provider.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/models/workout.dart';

IconData achievementIcon(Achievement a) => switch (a.kind) {
  AchievementKind.workouts => Icons.fitness_center,
  AchievementKind.record => Icons.emoji_events,
  AchievementKind.weekStreak => Icons.local_fire_department,
};

/// Escolher a meta semanal (1 a 7 treinos). Salva no perfil.
Future<void> showWeeklyGoalDialog(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  var selected = auth.profile?.effectiveWeeklyGoal ?? defaultWeeklyGoal;
  final chosen = await showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Meta semanal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quantos treinos por semana você quer fazer? A sequência '
              'conta as semanas em que você bate a meta; dias de descanso '
              'não quebram nada.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var n = 1; n <= 7; n++)
                  ChoiceChip(
                    label: Text('$n'),
                    selected: selected == n,
                    onSelected: (_) => setState(() => selected = n),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, selected),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (chosen == null) return;
  final ok = await auth.saveWeeklyGoal(chosen);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não foi possível salvar a meta.')),
    );
  }
}

/// Aviso de conquista nova (depois de salvar um treino).
Future<void> showAchievementsEarned(
  BuildContext context,
  List<Achievement> earned,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.military_tech, size: 48, color: Color(0xFFF5C451)),
      title: Text(
        earned.length == 1
            ? 'Conquista desbloqueada!'
            : 'Conquistas desbloqueadas!',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in earned)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(achievementIcon(a)),
              title: Text(a.title),
              subtitle: Text(a.description),
            ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Boa!'),
        ),
      ],
    ),
  );
}

/// Depois de salvar [saved]: calcula as conquistas que ele trouxe, grava o
/// resumo no perfil e devolve as novas (para o aviso). Falha de rede não
/// atrapalha o treino: devolve lista vazia.
Future<List<Achievement>> syncAchievementsAfterWorkout(
  BuildContext context,
  Workout saved,
) async {
  final auth = context.read<AuthProvider>();
  final profile = auth.profile;
  if (profile == null) return const [];
  try {
    final history = await context
        .read<WorkoutProvider>()
        .watchHistory(profile.uid)
        .first
        .timeout(const Duration(seconds: 5));
    final goal = profile.effectiveWeeklyGoal;
    final perWeek = profile.goalSchedule.goalFor;
    final all = [...history.where((w) => w.id != saved.id), saved];
    final fresh = newlyEarned(
      all,
      saved,
      weeklyGoal: goal,
      goalForWeek: perWeek,
    );
    final merged = mergeAchievements(
      computeAchievements(all, weeklyGoal: goal, goalForWeek: perWeek),
      profile.achievements,
    );
    await auth.saveAchievements(achievementsToMap(merged));
    // Já estava no perfil (ex.: ganha antes com outra meta)? Não avisa de novo.
    final stored = profile.achievements ?? const {};
    return [
      for (final a in fresh)
        if (!stored.containsKey(a.name)) a,
    ];
  } catch (_) {
    return const [];
  }
}

/// Conquistas ganhas e bloqueadas, sequência atual e meta semanal.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final Stream<List<Workout>> _history;
  bool _synced = false;

  @override
  void initState() {
    super.initState();
    final uid = context.read<AuthProvider>().user?.uid;
    _history = uid == null
        ? const Stream.empty()
        : context.read<WorkoutProvider>().watchHistory(uid);
  }

  /// Primeira vez (ou histórico antigo): grava no perfil, sem aviso.
  void _syncOnce(Map<Achievement, DateTime> earned) {
    if (_synced) return;
    _synced = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().saveAchievements(achievementsToMap(earned));
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider>().profile;
    final goal = profile?.effectiveWeeklyGoal ?? defaultWeeklyGoal;
    return Scaffold(
      appBar: AppBar(title: const Text('Conquistas')),
      body: StreamBuilder<List<Workout>>(
        stream: _history,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Text('Não foi possível carregar os treinos.'),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final workouts = snap.data!;
          final now = DateTime.now();
          // Cada semana pela meta que valia nela.
          final perWeek = profile?.goalSchedule.goalFor;
          final earned = mergeAchievements(
            computeAchievements(
              workouts,
              weeklyGoal: goal,
              goalForWeek: perWeek,
            ),
            profile?.achievements,
          );
          _syncOnce(earned);
          final week = WeekSummary.from(
            workouts,
            now,
            weeklyGoal: goal,
            goalForWeek: perWeek,
          );
          final weeks = WeekSummary.goalWeeks(
            workouts,
            goal: goal,
            goalForWeek: perWeek,
          );
          final best = WeekSummary.longestStreak(
            weeks,
            DateTime(1970),
            WeekSummary.nextWeek(WeekSummary.weekStartOf(now)),
          );
          final hasRecord = recordsFromHistory(workouts).isNotEmpty;

          String progress(Achievement a) => switch (a.kind) {
            AchievementKind.workouts =>
              '${workouts.length.clamp(0, a.target)} de ${a.target} treinos',
            AchievementKind.record =>
              hasRecord ? '' : 'Supere sua melhor marca num exercício',
            AchievementKind.weekStreak =>
              '${best.clamp(0, a.target)} de ${a.target} semanas (melhor sequência)',
          };

          double fraction(Achievement a) => switch (a.kind) {
            AchievementKind.workouts => workouts.length / a.target,
            AchievementKind.record => hasRecord ? 1 : 0,
            AchievementKind.weekStreak => best / a.target,
          }.clamp(0.0, 1.0).toDouble();

          final date = DateFormat("d 'de' MMM 'de' y", 'pt_BR');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF8A3D), Color(0xFFE8445A)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE8445A).withValues(alpha: 0.3),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.local_fire_department,
                        size: 34,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            week.weekStreak == 1
                                ? '1 semana seguida'
                                : '${week.weekStreak} semanas seguidas',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Esta semana: ${week.workoutsThisWeek} de $goal '
                            '${goal == 1 ? 'treino' : 'treinos'}'
                            '${week.goalMetThisWeek ? ' · meta batida!' : ''}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (week.workoutsThisWeek / goal).clamp(
                                0.0,
                                1.0,
                              ),
                              minHeight: 6,
                              color: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                      ),
                      onPressed: () => showWeeklyGoalDialog(context),
                      child: const Text('Mudar meta'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${earned.length} de ${Achievement.values.length} conquistas',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final a in Achievement.values)
                AchievementCard(
                  icon: achievementIcon(a),
                  color: _kindColor(a.kind),
                  title: a.title,
                  earnedText: earned.containsKey(a)
                      ? 'Conquistada em ${date.format(earned[a]!)}'
                      : null,
                  description: a.description,
                  progressText: progress(a),
                  fraction: fraction(a),
                ),
            ],
          );
        },
      ),
    );
  }
}

Color _kindColor(AchievementKind kind) => switch (kind) {
  AchievementKind.workouts => const Color(0xFF1E88E5),
  AchievementKind.record => const Color(0xFFF5A300),
  AchievementKind.weekStreak => const Color(0xFFE8445A),
};

class AchievementCard extends StatelessWidget {
  const AchievementCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.earnedText,
    required this.description,
    required this.progressText,
    required this.fraction,
  });

  final IconData icon;
  final Color color;
  final String title;

  /// "Conquistada em ..."; `null` = ainda bloqueada.
  final String? earnedText;
  final String description;
  final String progressText;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final earned = earnedText != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: earned
              ? const Color(0xFFF5C451)
              : color.withValues(alpha: 0.18),
          width: earned ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: earned
                        ? const LinearGradient(
                            colors: [Color(0xFFFFD86B), Color(0xFFF5A300)],
                          )
                        : null,
                    color: earned ? null : color.withValues(alpha: 0.12),
                  ),
                  child: Icon(
                    icon,
                    color: earned
                        ? Colors.black87
                        : color.withValues(alpha: 0.7),
                  ),
                ),
                if (!earned)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.lock, size: 14, color: scheme.outline),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    earned ? earnedText! : description,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (!earned) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 6,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.12),
                      ),
                    ),
                    if (progressText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        progressText,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
