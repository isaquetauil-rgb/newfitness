import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:newfitness/app/widgets/effects.dart';
import 'package:newfitness/features/professional/logic/student_activity.dart';
import 'package:newfitness/features/professional/logic/student_news.dart';

/// Peças do painel do profissional, usadas pelo personal e pela
/// nutricionista.

/// Paleta das cores do painel (legíveis no claro e no escuro).
abstract final class DashboardColors {
  static const blue = Color(0xFF42A5F5);
  static const green = Color(0xFF66BB6A);
  static const orange = Color(0xFFFFA726);
  static const red = Color(0xFFEF5350);
  static const purple = Color(0xFFAB47BC);
  static const teal = Color(0xFF26A69A);
  static const pink = Color(0xFFEC407A);
  static const indigo = Color(0xFF5C6BC0);
  static const amber = Color(0xFFFFCA28);

  /// Faixa de boas-vindas de cada papel.
  static const instructor = [Color(0xFFFF7043), Color(0xFFD81B60)];
  static const nutritionist = [Color(0xFF26A69A), Color(0xFF7CB342)];
  static const admin = [Color(0xFF5C6BC0), Color(0xFF8E24AA)];
  static const student = [Color(0xFF43A047), Color(0xFF1E88E5)];
}

/// Faixa colorida de boas-vindas: "Olá, Ana", a data de hoje e uma frase
/// (ex.: resumo do dia). Ícone grande do papel ao fundo.
class DashboardGreeting extends StatelessWidget {
  const DashboardGreeting({
    super.key,
    required this.name,
    required this.now,
    this.message,
    this.colors,
    this.icon = Icons.waving_hand_outlined,
  });

  final String name;
  final DateTime now;

  /// Frase abaixo da data (opcional).
  final String? message;

  /// Cores do degradê (padrão: a cor do tema).
  final List<Color>? colors;
  final IconData icon;

  static const _weekdays = [
    'segunda-feira',
    'terça-feira',
    'quarta-feira',
    'quinta-feira',
    'sexta-feira',
    'sábado',
    'domingo',
  ];
  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  String get _period {
    final h = now.hour;
    if (h < 12) return 'Bom dia';
    if (h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    final scheme = Theme.of(context).colorScheme;
    final gradient =
        colors ??
        [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.6)!];
    const onColor = Colors.white;
    return Container(
      key: const ValueKey('dashboard-greeting'),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        boxShadow: [
          BoxShadow(
            color: gradient.first.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            bottom: -30,
            child: Icon(
              icon,
              size: 130,
              color: onColor.withValues(alpha: 0.14),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _period,
                  style: TextStyle(
                    color: onColor.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  first.isEmpty ? 'Olá!' : 'Olá, $first',
                  style: const TextStyle(
                    color: onColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_weekdays[now.weekday - 1]}, ${now.day} de ${_months[now.month - 1]}',
                  style: TextStyle(color: onColor.withValues(alpha: 0.85)),
                ),
                if (message != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      message!,
                      style: const TextStyle(
                        color: onColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Número grande com rótulo (ex.: "12 alunos"), num cartão da cor
/// [color]. Tocável quando [onTap].
class DashboardStatTile extends StatelessWidget {
  const DashboardStatTile({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    this.color,
    this.highlight = false,
    this.onTap,
  });

  final String value;
  final String label;
  final IconData icon;

  /// Cor do cartão (padrão: a do tema).
  final Color? color;

  /// Destaca (cor de atenção) quando o número pede ação.
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = highlight ? DashboardColors.red : (color ?? scheme.primary);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: Color.alphaBlend(c.withValues(alpha: 0.16), scheme.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: onTap,
        child: CardWatermark(
          icon: icon,
          color: c,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: c),
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: c,
                  ),
                ),
                Text(
                  label,
                  maxLines: 3,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Atalho quadrado com ícone colorido e texto curto.
class DashboardQuickAction extends StatelessWidget {
  const DashboardQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Cor do ícone (padrão: a do tema).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c, Color.lerp(c, Colors.black, 0.25)!],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: c.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dica do dia (troca a cada dia, pelo dia do ano).
class DashboardTipCard extends StatelessWidget {
  const DashboardTipCard({
    super.key,
    required this.tips,
    required this.now,
    this.color = DashboardColors.amber,
  });

  final List<String> tips;
  final DateTime now;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (tips.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final day = now.difference(DateTime(now.year)).inDays;
    return Card(
      key: const ValueKey('dashboard-tip'),
      margin: EdgeInsets.zero,
      color: Color.alphaBlend(color.withValues(alpha: 0.14), scheme.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lightbulb_rounded, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dica do dia',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(tips[day % tips.length]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Destaques da semana: quem mais registrou (🥇🥈🥉) e quem precisa de
/// atenção. Some quando não há nada para mostrar.
class ProfessionalHighlights extends StatelessWidget {
  const ProfessionalHighlights({
    super.key,
    required this.students,
    required this.activity,
    required this.now,
    required this.one,
    required this.many,
    required this.statusLine,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> students;
  final Map<String, StudentActivity?>? activity;
  final DateTime now;

  /// "treino" / "treinos", "refeição" / "refeições".
  final String one;
  final String many;
  final String Function(StudentActivity a, DateTime now) statusLine;
  final void Function(Map<String, dynamic> student) onOpen;

  @override
  Widget build(BuildContext context) {
    final act = activity;
    if (act == null || students.isEmpty) return const SizedBox.shrink();
    StudentActivity? of(Map<String, dynamic> s) => act[s['uid'] as String];
    final top = [
      for (final s in students)
        if ((of(s)?.countThisWeek ?? 0) > 0) s,
    ]..sort((a, b) => of(b)!.countThisWeek.compareTo(of(a)!.countThisWeek));
    final attention = [
      for (final s in students)
        if (of(s)?.needsAttentionAt(now) ?? false) s,
    ];
    if (top.isEmpty && attention.isEmpty) return const SizedBox.shrink();
    const medals = ['🥇', '🥈', '🥉'];
    String name(Map<String, dynamic> s) =>
        (s['name'] as String?)?.trim().isNotEmpty == true
        ? s['name'] as String
        : 'Aluno';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (top.isNotEmpty) ...[
          const DashboardSectionTitle('Destaques da semana'),
          _ColoredPanel(
            key: const ValueKey('week-top'),
            color: DashboardColors.green,
            children: [
              for (var i = 0; i < top.length && i < 3; i++)
                ListTile(
                  dense: true,
                  leading: Text(
                    medals[i],
                    style: const TextStyle(fontSize: 24),
                  ),
                  title: Text(
                    name(top[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Text(
                    '${of(top[i])!.countThisWeek} '
                    '${of(top[i])!.countThisWeek == 1 ? one : many}',
                    style: const TextStyle(
                      color: DashboardColors.green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => onOpen(top[i]),
                ),
            ],
          ),
        ],
        if (attention.isNotEmpty) ...[
          const DashboardSectionTitle('Quem precisa de você'),
          _ColoredPanel(
            key: const ValueKey('attention-preview'),
            color: DashboardColors.orange,
            children: [
              for (final s in attention.take(3))
                ListTile(
                  dense: true,
                  leading: StudentStatusDot(status: of(s)!.statusAt(now)),
                  minLeadingWidth: 12,
                  title: Text(
                    name(s),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(statusLine(of(s)!, now)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpen(s),
                ),
              if (attention.length > 3)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    'e mais ${attention.length - 3} na lista abaixo',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Cartão com faixa colorida à esquerda.
/// "Novidades dos alunos": treinos terminados nos últimos dias, com a
/// evolução em relação à última vez. Some quando não há novidade.
class StudentNewsPanel extends StatelessWidget {
  const StudentNewsPanel({
    super.key,
    required this.news,
    required this.now,
    required this.onOpen,
  });

  final List<StudentNews> news;
  final DateTime now;
  final void Function(String uid) onOpen;

  @override
  Widget build(BuildContext context) {
    if (news.isEmpty) return const SizedBox.shrink();
    // Laranja escuro no tema claro, para ler bem sobre o fundo branco.
    final noticeColor = Theme.of(context).brightness == Brightness.dark
        ? DashboardColors.orange
        : const Color(0xFFB45309);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DashboardSectionTitle('Novidades dos alunos'),
        _ColoredPanel(
          key: const ValueKey('student-news'),
          color: DashboardColors.blue,
          children: [
            for (final n in news)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor:
                      (n.isHighlight
                              ? DashboardColors.green
                              : DashboardColors.blue)
                          .withValues(alpha: 0.18),
                  child: Icon(
                    n.isHighlight ? Icons.trending_up : Icons.fitness_center,
                    size: 18,
                    color: n.isHighlight
                        ? DashboardColors.green
                        : DashboardColors.blue,
                  ),
                ),
                title: Text(
                  n.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: n.changeNotice == null
                    ? Text(n.subtitle(now))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.subtitle(now)),
                          Row(
                            key: ValueKey('change-notice-${n.workout.id}'),
                            children: [
                              Icon(
                                Icons.compare_arrows,
                                size: 14,
                                color: noticeColor,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  n.changeNotice!,
                                  style: TextStyle(
                                    color: noticeColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(n.uid),
              ),
          ],
        ),
      ],
    );
  }
}

class _ColoredPanel extends StatelessWidget {
  const _ColoredPanel({super.key, required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: Color.alphaBlend(color.withValues(alpha: 0.08), scheme.surface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 5)),
        ),
        child: Column(children: children),
      ),
    );
  }
}

/// Código de convite com "Copiar" e "Compartilhar" (WhatsApp etc.).
class ProfessionalInviteCard extends StatelessWidget {
  const ProfessionalInviteCard({
    super.key,
    required this.code,
    required this.shareText,
  });

  final String code;

  /// Mensagem enviada ao compartilhar (já com o código).
  final String shareText;

  bool get _hasCode => code.trim().isNotEmpty && code != '—';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Icon(Icons.qr_code_2, size: 32, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Seu código de convite',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  SelectableText(
                    // Sem código: o servidor ainda não o emitiu.
                    _hasCode ? code : 'Ainda não disponível',
                    style: TextStyle(
                      fontSize: _hasCode ? 22 : 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: _hasCode ? 2 : 0,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Copiar',
              onPressed: _hasCode
                  ? () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Código copiado')),
                      );
                    }
                  : null,
            ),
            IconButton(
              key: const ValueKey('share-invite'),
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Compartilhar convite',
              onPressed: _hasCode
                  ? () => SharePlus.instance.share(ShareParams(text: shareText))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bolinha + texto da situação do aluno.
class StudentStatusDot extends StatelessWidget {
  const StudentStatusDot({super.key, required this.status});

  final StudentStatus? status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      StudentStatus.active => Colors.green,
      StudentStatus.inactive => scheme.error,
      StudentStatus.neverTrained || StudentStatus.noPlan => Colors.orange,
      null => scheme.outlineVariant,
    };
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Título de seção ("Alunos", "Atalhos").
class DashboardSectionTitle extends StatelessWidget {
  const DashboardSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
