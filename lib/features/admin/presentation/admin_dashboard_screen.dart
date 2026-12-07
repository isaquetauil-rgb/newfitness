import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/app/widgets/drawer_menu_button.dart';
import 'package:newfitness/features/account/logic/account_deletion.dart';
import 'package:newfitness/features/admin/logic/admin_provider.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/professional/presentation/professional_dashboard_widgets.dart';
import 'package:newfitness/features/support/data/support_service.dart';
import 'package:newfitness/shared/models/support.dart';
import 'package:newfitness/app/widgets/effects.dart';

/// Painel de administração — visível só para o dono do app
/// (`AuthProvider.isAdmin`). Mostra estatísticas gerais e atalhos para
/// gerenciar usuários e a biblioteca de exercícios.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.supportThreads});

  /// Para testes: conversas do canal de apoio (padrão: Firestore).
  final Stream<List<SupportThread>>? supportThreads;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final Stream<List<SupportThread>> _deletionThreads =
      widget.supportThreads ?? SupportService().watchThreads();
  late Future<AdminStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = context.read<AdminProvider>().loadStats();
  }

  void _reload() {
    setState(() {
      _statsFuture = context.read<AdminProvider>().loadStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthProvider>().profile?.name ?? '';
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        leading: const DrawerMenuButton(),
        title: const Text('Painel admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar estatísticas',
            onPressed: _reload,
          ),
        ],
      ),
      body: ScreenWatermark(
        icon: Icons.admin_panel_settings_outlined,
        child: FutureBuilder<AdminStats>(
          future: _statsFuture,
          builder: (context, snapshot) {
            final stats = snapshot.data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                DashboardGreeting(
                  name: name,
                  now: now,
                  colors: DashboardColors.admin,
                  icon: Icons.admin_panel_settings_outlined,
                  message: stats == null
                      ? null
                      : '🚀 ${stats.totalUsers} '
                            '${stats.totalUsers == 1 ? 'pessoa usa' : 'pessoas usam'} '
                            'o NewFitness',
                ),
                const SizedBox(height: 16),
                _deletionCard(),
                if (snapshot.hasError)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Text(
                            'Não foi possível carregar as estatísticas.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _reload,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tentar de novo'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (stats == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  _stats(context, stats),
                const DashboardSectionTitle('Atalhos'),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DashboardQuickAction(
                        icon: Icons.people_outline,
                        label: 'Usuários',
                        color: DashboardColors.blue,
                        onTap: () => context.push(AppRoutes.adminUsers),
                      ),
                    ),
                    Expanded(
                      child: DashboardQuickAction(
                        icon: Icons.fitness_center,
                        label: 'Exercícios',
                        color: DashboardColors.orange,
                        onTap: () => context.push(AppRoutes.adminExercises),
                      ),
                    ),
                    Expanded(
                      child: DashboardQuickAction(
                        icon: Icons.category_outlined,
                        label: 'Taxonomia',
                        color: DashboardColors.teal,
                        onTap: () => context.push(AppRoutes.adminTaxonomy),
                      ),
                    ),
                    Expanded(
                      child: DashboardQuickAction(
                        icon: Icons.verified_outlined,
                        label: 'Pedidos de profissional',
                        color: DashboardColors.purple,
                        onTap: () =>
                            context.push(AppRoutes.adminProfessionalRequests),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  color: Color.alphaBlend(
                    DashboardColors.pink.withValues(alpha: 0.12),
                    Theme.of(context).colorScheme.surface,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.volunteer_activism_outlined,
                      color: DashboardColors.pink,
                    ),
                    title: const Text('Mensagens dos alunos'),
                    subtitle: const Text('Responder, motivar e dar apoio'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.adminSupport),
                  ),
                ),
                const SizedBox(height: 16),
                DashboardTipCard(
                  tips: _tips,
                  now: now,
                  color: DashboardColors.indigo,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static const _tips = [
    'Confira os pedidos de profissional: personal e nutricionista só '
        'aparecem para os alunos depois da sua aprovação.',
    'Exercício sem vídeo confunde o aluno: veja na biblioteca quais ainda '
        'estão sem.',
    'Responda as mensagens dos alunos no mesmo dia: é o que mais segura '
        'quem está começando.',
    'Pedido de exclusão de conta precisa ser atendido em até 15 dias.',
    'Antes de mudar a biblioteca, rode o script com --conferir para ver o '
        'que vai mudar.',
  ];

  Widget _stats(BuildContext context, AdminStats stats) {
    Widget tile(
      String key,
      String value,
      String label,
      IconData icon,
      Color color,
    ) => DashboardStatTile(
      key: ValueKey(key),
      value: value,
      label: label,
      icon: icon,
      color: color,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UserMix(stats: stats),
        const SizedBox(height: 12),
        // Linhas de 3, na altura do maior texto (sem cortar com letra grande).
        for (final row in _rows([
          tile(
            'stat-students',
            '${stats.totalStudents}',
            'alunos',
            Icons.school_outlined,
            DashboardColors.blue,
          ),
          tile(
            'stat-instructors',
            '${stats.totalInstructors}',
            'personais',
            Icons.sports_gymnastics,
            DashboardColors.orange,
          ),
          tile(
            'stat-nutritionists',
            '${stats.totalNutritionists}',
            'nutricionistas',
            Icons.eco_outlined,
            DashboardColors.green,
          ),
          tile(
            'stat-exercises',
            '${stats.totalExercises}',
            'exercícios',
            Icons.fitness_center,
            DashboardColors.teal,
          ),
          tile(
            'stat-workouts',
            stats.totalWorkoutsLogged?.toString() ?? '—',
            'treinos registrados',
            Icons.local_fire_department_outlined,
            DashboardColors.red,
          ),
          tile(
            'stat-subscriptions',
            stats.activeSubscriptions?.toString() ?? '—',
            'assinaturas ativas',
            Icons.workspace_premium_outlined,
            DashboardColors.amber,
          ),
        ]))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < row.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: row[i]),
                  ],
                ],
              ),
            ),
          ),
        if (!stats.fromServer)
          Padding(
            key: const ValueKey('stats-partial'),
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Contagem feita no app. Treinos e assinaturas de todos os '
              'alunos aparecem quando as funções do servidor forem '
              'publicadas.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  static List<List<Widget>> _rows(List<Widget> tiles) => [
    for (var i = 0; i < tiles.length; i += 3)
      tiles.sublist(i, i + 3 > tiles.length ? tiles.length : i + 3),
  ];

  /// Pedidos de exclusão de conta chegam pelo canal de apoio.
  Widget _deletionCard() => StreamBuilder<List<SupportThread>>(
    stream: _deletionThreads,
    builder: (context, snap) {
      final pending = [
        for (final t in snap.data ?? const <SupportThread>[])
          if (isAccountDeletionRequest(t.lastMessage)) t,
      ];
      if (pending.isEmpty) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          key: const ValueKey('deletion-requests'),
          margin: EdgeInsets.zero,
          color: scheme.errorContainer,
          child: ListTile(
            leading: Icon(
              Icons.person_remove_outlined,
              color: scheme.onErrorContainer,
            ),
            title: Text(
              pending.length == 1
                  ? '1 pedido de exclusão de conta'
                  : '${pending.length} pedidos de exclusão de conta',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            subtitle: Text(
              '${pending.map((t) => t.name).join(', ')}. Confirme pela '
              'conversa e rode tool/excluir_conta.js.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.adminSupport),
          ),
        ),
      );
    },
  );
}

/// Barra colorida com a divisão dos usuários (alunos, personais,
/// nutricionistas).
class _UserMix extends StatelessWidget {
  const _UserMix({required this.stats});

  final AdminStats stats;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Alunos', stats.totalStudents, DashboardColors.blue),
      ('Personais', stats.totalInstructors, DashboardColors.orange),
      ('Nutricionistas', stats.totalNutritionists, DashboardColors.green),
    ];
    final total = parts.fold<int>(0, (sum, p) => sum + p.$2);
    if (total == 0) return const SizedBox.shrink();
    return Card(
      key: const ValueKey('user-mix'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quem usa o app',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 14,
                child: Row(
                  children: [
                    for (final p in parts)
                      if (p.$2 > 0)
                        Expanded(
                          flex: p.$2,
                          child: Container(color: p.$3),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final p in parts)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: p.$3,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${p.$1} ${p.$2} '
                        '(${(p.$2 * 100 / total).round()}%)',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
