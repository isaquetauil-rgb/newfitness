import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/app/widgets/effects.dart';
import 'package:newfitness/core/di/injector.dart';
import 'package:newfitness/features/instructor/presentation/ai_suggestion_sheet.dart';
import 'package:newfitness/features/professional/presentation/professional_dashboard_widgets.dart';
import 'package:newfitness/shared/models/user_profile.dart';
import 'package:newfitness/shared/services/firestore_service.dart';

/// Atalho da tela inicial do profissional.
class _Shortcut {
  const _Shortcut(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final void Function(BuildContext) onTap;
}

/// Tela inicial do personal e da nutricionista: saudação colorida, cartão
/// grande do painel com o número de alunos, atalhos e a dica do dia.
class ProfessionalHome extends StatelessWidget {
  const ProfessionalHome({
    super.key,
    required this.profile,
    this.students,
    this.now,
  });

  final UserProfile profile;

  /// Alunos vinculados (para testes); padrão: o Firestore.
  final Stream<List<Map<String, dynamic>>>? students;
  final DateTime? now;

  bool get _isNutri => profile.role == UserRole.nutritionist;

  static const _instructorTips = [
    'Comente o treino do aluno: um "mandou bem" no dia certo segura a motivação.',
    'Use "Enviar para alunos" nos modelos para montar vários planos de uma vez.',
    'Aluno 7 dias sem treinar? Uma mensagem curta costuma trazer de volta.',
    'O relatório do mês em PDF é ótimo para mostrar a evolução na renovação.',
    'Revise as cargas a cada 3 ou 4 semanas para manter a progressão.',
  ];

  static const _nutriTips = [
    'Peça para o aluno fotografar as refeições: fica fácil ajustar o plano.',
    'Metas pequenas e claras funcionam melhor que dietas muito restritas.',
    'Combine com o personal: treino e alimentação andando juntos dão resultado.',
    'Revise o plano alimentar a cada 15 dias nas primeiras semanas.',
    'Hidratação também conta: lembre o aluno de ligar o lembrete de água.',
  ];

  List<_Shortcut> get _shortcuts => _isNutri
      ? [
          _Shortcut(
            Icons.groups_outlined,
            'Meus alunos',
            DashboardColors.teal,
            (c) => c.go(AppRoutes.nutritionist),
          ),
          _Shortcut(
            Icons.event_outlined,
            'Agenda',
            DashboardColors.indigo,
            (c) => c.push(AppRoutes.agenda),
          ),
          _Shortcut(
            Icons.straighten,
            'Avaliação física',
            DashboardColors.green,
            (c) => c.push(AppRoutes.physicalAssessment),
          ),
          _Shortcut(
            Icons.smart_toy_outlined,
            'Assistente de IA',
            DashboardColors.purple,
            (c) => c.go(AppRoutes.ai),
          ),
          _Shortcut(
            Icons.payments_outlined,
            'Financeiro',
            DashboardColors.amber,
            (c) => c.push(AppRoutes.finance),
          ),
          _Shortcut(
            Icons.campaign_outlined,
            'Avisos',
            DashboardColors.pink,
            (c) => c.push(AppRoutes.timeline),
          ),
          _Shortcut(
            Icons.support_agent,
            'Suporte',
            DashboardColors.blue,
            (c) => c.push(AppRoutes.support),
          ),
          _Shortcut(
            Icons.person_outline,
            'Meu perfil',
            DashboardColors.orange,
            (c) => c.go(AppRoutes.profile),
          ),
        ]
      : [
          _Shortcut(
            Icons.groups_outlined,
            'Meus alunos',
            DashboardColors.blue,
            (c) => c.go(AppRoutes.instructor),
          ),
          _Shortcut(
            Icons.copy_all_outlined,
            'Modelos de treino',
            DashboardColors.purple,
            (c) => c.push(AppRoutes.instructorTemplates),
          ),
          _Shortcut(
            Icons.video_library_outlined,
            'Meus exercícios',
            DashboardColors.pink,
            (c) => c.push(AppRoutes.instructorExercises),
          ),
          _Shortcut(
            Icons.smart_toy_outlined,
            'Assistente de IA',
            DashboardColors.teal,
            (c) => showAiSuggestionSheet(c),
          ),
          _Shortcut(
            Icons.event_outlined,
            'Agenda',
            DashboardColors.indigo,
            (c) => c.push(AppRoutes.agenda),
          ),
          _Shortcut(
            Icons.payments_outlined,
            'Financeiro',
            DashboardColors.amber,
            (c) => c.push(AppRoutes.finance),
          ),
          _Shortcut(
            Icons.straighten,
            'Avaliação física',
            DashboardColors.orange,
            (c) => c.push(AppRoutes.physicalAssessment),
          ),
          _Shortcut(
            Icons.list_alt,
            'Biblioteca',
            DashboardColors.green,
            (c) => c.go(AppRoutes.exercises),
          ),
        ];

  @override
  Widget build(BuildContext context) {
    // Refaz a tela ao voltar para esta aba: saudação e datas do momento.
    TickerMode.valuesOf(context);
    final clock = now ?? DateTime.now();
    final colors = _isNutri
        ? DashboardColors.nutritionist
        : DashboardColors.instructor;
    final stream =
        students ??
        (_isNutri
            ? getIt<FirestoreService>().watchNutritionStudents(profile.uid)
            : getIt<FirestoreService>().watchStudents(profile.uid));
    final shortcuts = _shortcuts;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        final count = snap.data?.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: staggered([
            DashboardGreeting(
              name: profile.name.split(' ').first,
              now: clock,
              colors: colors,
              icon: _isNutri ? Icons.eco_outlined : Icons.sports_gymnastics,
              message: _isNutri
                  ? 'Acompanhe a alimentação dos seus alunos'
                  : 'Acompanhe seus alunos e monte os treinos',
            ),
            const SizedBox(height: 14),
            _PanelHeroCard(
              key: const ValueKey('pro-home-panel'),
              colors: colors,
              count: count,
              title: _isNutri ? 'Painel de nutrição' : 'Painel dos alunos',
              onTap: () => context.go(
                _isNutri ? AppRoutes.nutritionist : AppRoutes.instructor,
              ),
            ),
            const DashboardSectionTitle('Atalhos'),
            _ShortcutGrid(shortcuts: shortcuts),
            const SizedBox(height: 8),
            DashboardTipCard(
              tips: _isNutri ? _nutriTips : _instructorTips,
              now: clock,
              color: _isNutri ? DashboardColors.teal : DashboardColors.amber,
            ),
            if (!_isNutri) ...[
              const SizedBox(height: 12),
              _TrainToo(onTap: () => context.go(AppRoutes.workout)),
            ],
          ]),
        );
      },
    );
  }
}

class _PanelHeroCard extends StatelessWidget {
  const _PanelHeroCard({
    super.key,
    required this.colors,
    required this.count,
    required this.title,
    required this.onTap,
  });

  final List<Color> colors;
  final int? count;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = count;
    final subtitle = n == null
        ? 'Carregando...'
        : n == 0
        ? 'Nenhum aluno ainda — compartilhe seu código'
        : n == 1
        ? '1 aluno vinculado'
        : '$n alunos vinculados';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.last, colors.first],
            ),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Text(
                  n == null ? '–' : '$n',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_forward, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutGrid extends StatelessWidget {
  const _ShortcutGrid({required this.shortcuts});

  final List<_Shortcut> shortcuts;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          children: [
            for (var row = 0; row < shortcuts.length; row += 4)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = row; i < row + 4; i++)
                    Expanded(
                      child: i < shortcuts.length
                          ? DashboardQuickAction(
                              icon: shortcuts[i].icon,
                              color: shortcuts[i].color,
                              label: shortcuts[i].label,
                              onTap: () => shortcuts[i].onTap(context),
                            )
                          : const SizedBox(),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TrainToo extends StatelessWidget {
  const _TrainToo({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: DashboardColors.green.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.fitness_center, color: DashboardColors.green),
        ),
        title: const Text(
          'Bora treinar também?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: const Text('Registre o seu próprio treino'),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
