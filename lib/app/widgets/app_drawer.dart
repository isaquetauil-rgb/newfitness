import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:newfitness/app/theme/muted_color.dart';
import 'package:newfitness/app/routes/app_routes.dart';
import 'package:newfitness/app/theme/app_theme.dart';
import 'package:newfitness/app/widgets/tab_switch_signal.dart';
import 'package:newfitness/features/auth/logic/auth_provider.dart';
import 'package:newfitness/features/gym/presentation/gym_panel_demo_screen.dart';
import 'package:newfitness/shared/models/user_profile.dart';

/// Menu lateral do app — substitui a antiga barra de navegação inferior.
/// Enxuto: até 6 itens à vista por perfil; o resto fica em grupos que
/// abrem ao tocar ("Minha evolução", "Alimentação", "Meu treino", "Mais").
/// Os itens que já são abas do [StatefulShellRoute] navegam via
/// `navigationShell.goBranch`; os demais (Timeline, Avaliação física,
/// Financeiro, Agenda) são telas cheias fora do shell, abertas via
/// `context.push`.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(BuildContext context, int index) {
    Navigator.pop(context);
    navigationShell.goBranch(index);
  }

  void _goBranchTab(
    BuildContext context,
    int index,
    ValueNotifier<int?> tabSignal,
    int tabIndex,
  ) {
    tabSignal.value = tabIndex;
    _goBranch(context, index);
  }

  void _pushRoute(BuildContext context, String route) {
    Navigator.pop(context);
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;
    final isInstructor = profile?.role == UserRole.instructor;
    final isNutritionist = profile?.role == UserRole.nutritionist;
    final isProfessional = isInstructor || isNutritionist;
    final isAdmin = auth.isAdmin;

    // Itens de treino e evolução do próprio usuário. Para o aluno ficam à
    // vista; para o profissional, dentro de "Meu treino".
    final evolution = _DrawerGroup(
      key: const ValueKey('drawer-evolution'),
      icon: Icons.show_chart,
      label: 'Minha evolução',
      color: AppTheme.progressAccent,
      children: [
        _DrawerTile(
          icon: Icons.insights_outlined,
          label: 'Gráficos e histórico',
          onTap: () => _goBranch(context, 3),
        ),
        _DrawerTile(
          icon: Icons.photo_camera_outlined,
          label: 'Fotos de evolução',
          onTap: () => _goBranchTab(context, 3, TabSwitchSignal.progress, 1),
        ),
        _DrawerTile(
          icon: Icons.monitor_weight_outlined,
          label: 'Medidas',
          onTap: () => _pushRoute(context, AppRoutes.physicalAssessment),
        ),
        _DrawerTile(
          icon: Icons.accessibility_new,
          label: 'Mapa muscular',
          onTap: () => _pushRoute(context, AppRoutes.bodyMap),
        ),
        _DrawerTile(
          icon: Icons.military_tech_outlined,
          label: 'Conquistas',
          onTap: () => _pushRoute(context, AppRoutes.achievements),
        ),
      ],
    );
    final food = _DrawerGroup(
      key: const ValueKey('drawer-food'),
      icon: Icons.restaurant_menu_outlined,
      label: 'Alimentação',
      color: AppTheme.progressAccent,
      children: [
        _DrawerTile(
          icon: Icons.menu_book_outlined,
          label: 'Plano alimentar',
          onTap: () => _pushRoute(context, AppRoutes.nutrition),
        ),
        _DrawerTile(
          icon: Icons.restaurant_outlined,
          label: 'Fotos das refeições',
          onTap: () => _goBranchTab(context, 5, TabSwitchSignal.ai, 1),
        ),
      ],
    );
    final training = _DrawerTile(
      icon: Icons.fitness_center,
      label: 'Treino',
      color: AppTheme.trainingAccent,
      onTap: () => _goBranch(context, 1),
    );
    final readyWorkouts = _DrawerTile(
      icon: Icons.auto_awesome_outlined,
      label: 'Treinos prontos',
      onTap: () => _pushRoute(context, AppRoutes.workoutTemplates),
    );
    final agenda = _DrawerTile(
      icon: Icons.event_outlined,
      label: 'Agenda',
      onTap: () => _pushRoute(context, AppRoutes.agenda),
    );
    final timeline = _DrawerTile(
      icon: Icons.forum_outlined,
      label: 'Linha do tempo',
      onTap: () => _pushRoute(context, AppRoutes.timeline),
    );
    final finance = _DrawerTile(
      icon: Icons.payments_outlined,
      label: 'Financeiro',
      onTap: () => _pushRoute(context, AppRoutes.finance),
    );
    final reminders = _DrawerTile(
      icon: Icons.notifications_outlined,
      label: 'Lembretes',
      onTap: () => _goBranch(context, 4),
    );
    final ai = _DrawerTile(
      icon: Icons.smart_toy_outlined,
      label: 'Assistente de IA',
      onTap: () => _goBranch(context, 5),
    );
    final exercises = _DrawerTile(
      icon: Icons.list_alt,
      label: isInstructor ? 'Meus exercícios' : 'Exercícios',
      onTap: () => _goBranch(context, 2),
    );

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            _DrawerHeader(profile: profile),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _DrawerTile(
                    icon: Icons.home_outlined,
                    label: 'Início',
                    onTap: () => _goBranch(context, 0),
                  ),
                  if (isAdmin)
                    _DrawerTile(
                      icon: Icons.admin_panel_settings_outlined,
                      label: 'Admin',
                      onTap: () => _goBranch(context, 7),
                    ),
                  if (isInstructor) ...[
                    _DrawerTile(
                      icon: Icons.groups_outlined,
                      label: 'Alunos',
                      color: AppTheme.trainingAccent,
                      onTap: () => _goBranch(context, 6),
                    ),
                    agenda,
                    _DrawerTile(
                      icon: Icons.content_copy_outlined,
                      label: 'Modelos de treino',
                      onTap: () =>
                          _pushRoute(context, AppRoutes.instructorTemplates),
                    ),
                    finance,
                    timeline,
                  ] else if (isNutritionist) ...[
                    _DrawerTile(
                      icon: Icons.groups_outlined,
                      label: 'Meus pacientes',
                      color: AppTheme.progressAccent,
                      onTap: () => _goBranch(context, 9),
                    ),
                    agenda,
                    timeline,
                    finance,
                  ] else ...[
                    training,
                    evolution,
                    food,
                    agenda,
                    timeline,
                  ],
                  if (isProfessional)
                    _DrawerGroup(
                      key: const ValueKey('drawer-my-training'),
                      icon: Icons.directions_run,
                      label: 'Meu treino',
                      children: [training, evolution, food],
                    ),
                  _DrawerGroup(
                    key: const ValueKey('drawer-more'),
                    icon: Icons.more_horiz,
                    label: 'Mais',
                    children: [
                      if (!isNutritionist) readyWorkouts,
                      exercises,
                      reminders,
                      if (!isProfessional) finance,
                      ai,
                      // Demonstração para mostrar a academias (só o admin).
                      if (isAdmin)
                        _DrawerTile(
                          icon: Icons.storefront_outlined,
                          label: 'Painel da academia (demo)',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const GymPanelDemoScreen(),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  const Divider(),
                  _DrawerTile(
                    icon: Icons.person_outline,
                    label: 'Perfil',
                    onTap: () => _goBranch(context, 8),
                  ),
                  _DrawerTile(
                    icon: Icons.volunteer_activism_outlined,
                    label: 'Fale com a equipe',
                    onTap: () => _pushRoute(context, AppRoutes.support),
                  ),
                  _DrawerTile(
                    icon: Icons.logout,
                    label: 'Sair',
                    onTap: () {
                      Navigator.pop(context);
                      context.read<AuthProvider>().signOut();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grupo que abre e fecha no menu ("Minha evolução", "Mais"...).
class _DrawerGroup extends StatelessWidget {
  const _DrawerGroup({
    super.key,
    required this.icon,
    required this.label,
    required this.children,
    this.color,
  });

  final IconData icon;
  final String label;
  final List<Widget> children;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Theme(
      // Sem as linhas que o ExpansionTile desenha ao abrir.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Icon(icon, color: color),
        title: Text(label),
        childrenPadding: const EdgeInsets.only(left: 16),
        children: children,
      ),
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({required this.profile});

  final UserProfile? profile;

  @override
  Widget build(BuildContext context) {
    final name = profile?.name ?? '';
    final initials = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Theme.of(context).colorScheme.primary,
            child: Text(
              initials,
              style: const TextStyle(fontSize: 22, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name.isEmpty ? 'Usuário' : name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            overflow: TextOverflow.ellipsis,
          ),
          if (profile?.email != null)
            Text(
              profile!.email,
              style: TextStyle(fontSize: 13, color: context.mutedColor),
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Acento de módulo (ver [AppTheme.trainingAccent]/[AppTheme.progressAccent])
  /// — quando nulo, usa a cor padrão do tema (itens sem módulo próprio).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label),
      onTap: onTap,
    );
  }
}
