import 'package:flutter/material.dart';

/// Paleta das telas: cada seção/ícone ganha uma cor viva (iguais no claro e
/// no escuro, para continuarem reconhecíveis).
class AppPalette {
  static const green = Color(0xFF2EB872);
  static const blue = Color(0xFF1E88E5);
  static const indigo = Color(0xFF3D5AFE);
  static const purple = Color(0xFF8E44AD);
  static const pink = Color(0xFFE84393);
  static const orange = Color(0xFFF39C12);
  static const coral = Color(0xFFE6674A);
  static const teal = Color(0xFF00A896);
  static const amber = Color(0xFFF5B700);
  static const slate = Color(0xFF607D8B);
}

/// Ícone dentro de um quadrado arredondado colorido (para listas de
/// configurações, cartões e itens de menu).
class ColorIconBadge extends StatelessWidget {
  const ColorIconBadge(
    this.icon, {
    super.key,
    required this.color,
    this.size = 40,
    this.muted = false,
  });

  final IconData icon;
  final Color color;
  final double size;

  /// Versão apagada (ex.: conquista ainda bloqueada), mas ainda colorida.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = muted ? color.withValues(alpha: 0.55) : color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: muted ? 0.10 : 0.15),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: c, size: size * 0.55),
    );
  }
}

/// Tela vazia amigável: ícone grande num círculo com degradê, título,
/// explicação e (opcional) um botão de ação.
class FriendlyEmpty extends StatelessWidget {
  const FriendlyEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.color = AppPalette.green,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.compact = false,
    this.extra,
  });

  /// Algo a mais embaixo do texto (ex.: sugestões de perguntas).
  final Widget? extra;

  final IconData icon;
  final String title;
  final String? message;
  final Color color;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// Menor, para caber dentro de uma seção (sem centralizar na tela).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final circle = compact ? 56.0 : 112.0;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: circle,
          height: circle,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withValues(alpha: 0.28),
                color.withValues(alpha: 0.10),
              ],
            ),
          ),
          child: Icon(icon, size: circle * 0.48, color: color),
        ),
        SizedBox(height: compact ? 10 : 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style:
              (compact
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.titleLarge)
                  ?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
        if (extra != null) ...[const SizedBox(height: 18), extra!],
        if (actionLabel != null && onAction != null) ...[
          SizedBox(height: compact ? 10 : 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            onPressed: onAction,
            icon: Icon(actionIcon ?? Icons.add),
            label: Text(actionLabel!),
          ),
        ],
      ],
    );
    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Center(child: content),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
        child: content,
      ),
    );
  }
}

/// Cor de um grupo muscular (pelo nome, sem acento e sem maiúsculas).
Color muscleGroupColor(String group) {
  final g = group
      .toLowerCase()
      .replaceAll(RegExp('[áàâã]'), 'a')
      .replaceAll(RegExp('[éê]'), 'e')
      .replaceAll(RegExp('[íî]'), 'i')
      .replaceAll(RegExp('[óôõ]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u')
      .replaceAll('ç', 'c');
  bool has(List<String> words) => words.any(g.contains);
  if (has(['peito', 'peitoral'])) return AppPalette.coral;
  if (has(['costa', 'dorsal', 'lombar', 'trapezio', 'romboide'])) {
    return AppPalette.blue;
  }
  if (has(['ombro', 'deltoide', 'manguito'])) return AppPalette.orange;
  if (has(['biceps', 'triceps', 'braco', 'antebraco'])) {
    return AppPalette.purple;
  }
  if (has(['gluteo'])) return AppPalette.pink;
  if (has([
    'perna',
    'quadriceps',
    'posterior',
    'panturrilha',
    'adutor',
    'abdutor',
    'tibial',
  ])) {
    return AppPalette.green;
  }
  if (has(['abdom', 'core', 'obliquo'])) return AppPalette.amber;
  if (has(['corpo todo', 'cardio', 'serratil'])) return AppPalette.teal;
  return AppPalette.indigo;
}

/// Ícone de um grupo muscular.
IconData muscleGroupIcon(String group) {
  final c = muscleGroupColor(group);
  if (c == AppPalette.teal) return Icons.directions_run;
  if (c == AppPalette.amber) return Icons.self_improvement;
  if (c == AppPalette.green || c == AppPalette.pink) {
    return Icons.directions_walk;
  }
  return Icons.fitness_center;
}
